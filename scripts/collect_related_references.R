# collect_related_references.R
#
# Automated collection of related references, run twice daily by
# .github/workflows/collect-related-references.yml.
# - Discovers every publication under content/publication/, and every software
#   page under content/software/ that already has a related-references.html or
#   a related references folder (see list_bundle_dirs)
# - For bundles with an existing related references R script, extracts the
#   query from that script
# - For bundles without one, auto-generates a Scopus query from the page's
#   title and DOI
# - Searches Scopus via a commit-pinned scopus_search_plus helper
# - Retrieves APA 7 formatted citations via CrossRef content negotiation
# - Appends citations not already listed to each bundle's
#   related-references.html
# - Records the query in that file for the page's query viewer, and rewrites
#   the record when the query changes
# - Persists unfetched DOI candidates so time-limited runs resume collection
#   before moving on to newly discovered results
#
# Usage:
#   Rscript scripts/collect_related_references.R                 # all bundles
#   Rscript scripts/collect_related_references.R --pub NAME      # one bundle, by folder name
#   Rscript scripts/collect_related_references.R --pub software/NAME   # one bundle, section given
#   Rscript scripts/collect_related_references.R --lint-only     # repair files only
#
# --pub must be followed by a bundle name. Without one, the script stops,
# since carrying on would collect for every bundle.
#
# Environment variables:
#   SCOPUS_API_KEY  — Elsevier Scopus API key (required)

library(rscopus)
library(dplyr)
library(jsonlite)

# Null-coalescing operator
`%||%` <- function(a, b) if (!is.null(a)) a else b

# Re-run the lint rules over the existing files without contacting Scopus or
# CrossRef, so a repair can be reproduced offline and after a rebase.
lint_only <- "--lint-only" %in% commandArgs(trailingOnly = TRUE)

# ---- Scopus API key ----

if (!lint_only) {
  api_key <- Sys.getenv("SCOPUS_API_KEY", unset = "")
  if (nchar(api_key) == 0) {
    api_key <- Sys.getenv("RSCOPUS_KEY", unset = "")
  }
  if (nchar(api_key) == 0) {
    stop("No Scopus API key found. Set the SCOPUS_API_KEY environment variable.")
  }
  rscopus::set_api_key(api_key)
}

# ---- Source the custom Scopus search helper ----

rscopus_plus_commit <- "b81c4b576dfba942c820766ea30229f8db2b77e5"
rscopus_plus_base <- paste0(
  "https://raw.githubusercontent.com/pablobernabeu/rscopus_plus/",
  rscopus_plus_commit,
  "/"
)
if (!lint_only) source(paste0(rscopus_plus_base, "scopus_search_plus.R"))

#' Query Scopus and return the unique, non-missing DOI values in memory.
#' Keeping this adapter free of file I/O prevents timestamped search snapshots
#' from accumulating in publication bundles.
search_scopus_dois <- function(query, run_period,
                               search = scopus_search_plus) {
  results <- search(
    query,
    paste0(min(run_period), "-", max(run_period)),
    quota = 20,
    verbose = TRUE
  )
  if (!is.data.frame(results) || !"doi" %in% names(results)) {
    stop("Scopus search returned no DOI column")
  }
  dois <- results$doi
  unique(dois[!is.na(dois) & nzchar(trimws(dois))])
}

# ===========================================================================
#  DISCOVERY
# ===========================================================================

#' Find the index file for a publication folder.
#' Returns the path to the first existing file among index.md, index.en.Rmd.
find_index_file <- function(pub_dir) {
  candidates <- c(
    file.path(pub_dir, "index.md"),
    file.path(pub_dir, "index.en.Rmd")
  )
  found <- candidates[file.exists(candidates)]
  if (length(found) == 0) return(NULL)
  found[1]
}

#' Find the pre-rendered HTML counterpart for an Rmd index file.
#' Returns NULL for non-Rmd files or if no HTML exists.
find_html_counterpart <- function(index_path) {
  if (!grepl("\\.Rmd$", index_path, ignore.case = TRUE)) return(NULL)
  html_path <- sub("\\.Rmd$", ".html", index_path, ignore.case = TRUE)
  if (file.exists(html_path)) html_path else NULL
}

#' Return the path to the standalone related-references.html for a publication.
#' This file is the single source of truth for all reference content and is
#' injected into the page by the Hugo layout via .Resources.GetMatch.
find_refs_html_file <- function(pub_dir) {
  file.path(pub_dir, "related-references.html")
}

#' Read YAML frontmatter from a markdown / Rmd file.
#' Returns a named list.
read_frontmatter <- function(path) {
  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
  delims <- which(trimws(lines) == "---")
  if (length(delims) < 2) return(list())
  yaml_text <- lines[(delims[1] + 1):(delims[2] - 1)]
  tryCatch(yaml::yaml.load(paste(yaml_text, collapse = "\n")),
           error = function(e) list())
}

#' Find the related-references directory for a publication.
#' Checks both "related references" (space) and "related-references" (hyphen).
find_refs_dir <- function(pub_dir) {
  candidates <- c(
    file.path(pub_dir, "related references"),
    file.path(pub_dir, "related-references")
  )
  found <- candidates[dir.exists(candidates)]
  if (length(found) > 0) return(found[1])
  # Default: create with space (consistent with majority)
  file.path(pub_dir, "related references")
}

#' Whether a bundle already carries related references of its own: the
#' standalone HTML, or a folder under either spelling find_refs_dir() accepts.
#' find_refs_dir() returns a path even when nothing exists there, hence the
#' dir.exists() test.
has_related_references <- function(bundle_dir) {
  file.exists(find_refs_html_file(bundle_dir)) ||
    dir.exists(find_refs_dir(bundle_dir))
}

#' Section folders whose page bundles can carry related references, with
#' publications first so that they keep the processing order they had when
#' they were the only section. This is a function, not a constant, because
#' scripts/repair_truncated_citations.R imports this file's function
#' definitions and nothing else.
bundle_roots <- function() {
  c(publication = "content/publication", software = "content/software")
}

#' List the bundle folders to collect for, publications first.
#' Every publication is included, since a query can be generated from its title
#' and DOI. A software page is included only once it has related references of
#' its own, so that adding a package or app page does not start an unrequested
#' collection for it. The discover job in collect-related-references.yml
#' applies the same rule and must be kept in step with this one.
list_bundle_dirs <- function() {
  roots <- bundle_roots()
  # Outside the repository root, list.dirs() would find nothing and the run
  # would end with "No changes to commit" as if it had succeeded.
  missing <- roots[!dir.exists(roots)]
  if (length(missing) > 0) {
    stop("Section folder not found: ", paste(missing, collapse = ", "),
         ". Run this from the repository root.")
  }
  bundles_in <- function(root) {
    dirs <- list.dirs(root, recursive = FALSE, full.names = TRUE)
    # Exclude hidden or underscore-prefixed entries
    dirs[!grepl("^[_.]", basename(dirs))]
  }
  software <- bundles_in(roots[["software"]])
  c(bundles_in(roots[["publication"]]),
    software[vapply(software, has_related_references, logical(1))])
}

#' List every related-references.html the lint pass maintains. A file of that
#' name is itself what marks a software page as carrying related references,
#' so the software section needs no filter here that publications lack.
list_refs_html_files <- function() {
  list.files(bundle_roots(), pattern = "related-references\\.html$",
             recursive = TRUE, full.names = TRUE)
}

#' Try to extract the Scopus query string from an existing related references
#' R script.  Returns NULL if no script or no query found.
extract_query_from_script <- function(refs_dir) {
  script <- file.path(refs_dir, "related references.R")
  if (!file.exists(script)) return(NULL)

  code <- paste(readLines(script, encoding = "UTF-8", warn = FALSE), collapse = "\n")

  # The query is always assigned as  query = paste( ... )
  # We evaluate the paste() call in a sandboxed environment.
  env <- new.env(parent = baseenv())
  tryCatch({
    m <- regmatches(code, regexpr("query\\s*=\\s*paste\\((.|\n)*?\\)\n", code, perl = TRUE))
    if (length(m) == 0) return(NULL)
    eval(parse(text = m), envir = env)
    return(env$query)
  }, error = function(e) NULL)
}

#' Extract the search_period value from an existing related references R script.
extract_period_from_script <- function(refs_dir) {
  script <- file.path(refs_dir, "related references.R")
  if (!file.exists(script)) return(NULL)
  lines <- readLines(script, encoding = "UTF-8", warn = FALSE)
  m <- grep("^\\s*search_period\\s*=", lines, value = TRUE)
  if (length(m) == 0) return(NULL)
  env <- new.env(parent = baseenv())
  tryCatch({
    eval(parse(text = m[1]), envir = env)
    return(env$search_period)
  }, error = function(e) NULL)
}

# ===========================================================================
#  AUTO-QUERY GENERATION
# ===========================================================================

#' Build an automatic Scopus query from publication metadata.
#' Uses the REF() field operator to find papers that cite this publication
#' by its title or DOI.
build_auto_query <- function(fm) {
  parts <- character(0)

  # 1. Search for papers that reference this publication by title
  title <- fm$title
  if (!is.null(title) && nchar(title) > 0) {
    title <- gsub("[*_`]", "", title)
    if (nchar(title) > 300) title <- substr(title, 1, 300)
    parts <- c(parts, paste0('REF("', title, '")'))
  }

  # 2. Search for papers that reference this publication by DOI
  doi <- fm$doi
  if (!is.null(doi) && nchar(doi) > 0) {
    parts <- c(parts, paste0('REF("', doi, '")'))
  }

  if (length(parts) == 0) return(NULL)
  paste(parts, collapse = " OR ")
}

# ===========================================================================
#  CROSSREF / APA 7
# ===========================================================================

#' Fold a citation onto a single physical line.
#'
#' CrossRef's APA formatter breaks its output across lines whenever the title
#' carries inline markup, putting the tag on a line of its own:
#'
#'   Khan, S., & Gull, A. (2025). Explicit analysis of
#'                       <i>in vivo</i>
#'                       , meteorological and statistical hurdles in ...
#'
#' Every step downstream assumes one citation is one string on one line: the
#' italics patterns in format_citation_for_hugo() use `.`, which does not cross
#' a newline; writeLines() splits any element containing one into separate
#' lines; and the lint pass reads a reference off a single line. Fold before
#' anything else looks at the citation. The punctuation pass afterwards closes
#' the gap the line break leaves in front of the comma above.
fold_citation_lines <- function(citation) {
  if (is.null(citation) || length(citation) == 0L) return(citation)
  folded <- paste(citation, collapse = " ")
  folded <- gsub("[[:space:]]+", " ", folded, perl = TRUE)
  folded <- gsub("[[:space:]]+([,.;:!?)\\]])", "\\1", folded, perl = TRUE)
  folded <- gsub("([(\\[\u201c\u2018\u00ab])[[:space:]]+", "\\1", folded, perl = TRUE)
  # The break also lands just inside an inline tag, between a closing tag and a
  # hyphen, and either side of a subscript: "<sub> <em>p</em> </sub> -quantile"
  # wants to be "<sub><em>p</em></sub>-quantile".
  inline <- "i|b|em|strong|sub|sup|scp"
  folded <- gsub(paste0("(<(?:", inline, ")>)[[:space:]]+"), "\\1", folded, perl = TRUE)
  folded <- gsub(paste0("[[:space:]]+(</(?:", inline, ")>)"), "\\1", folded, perl = TRUE)
  folded <- gsub(paste0("(</(?:", inline, ")>)[[:space:]]+([-\u2010\u2011])"),
                 "\\1\\2", folded, perl = TRUE)
  # A possessive the line break cut from the word it belongs to: the tag shows
  # that "<scp>GPT</scp>\n \u2019s reliance" is "GPT\u2019s", which the text alone cannot
  # (Dutch writes "\u2019s avonds" as a word of its own).
  folded <- gsub(paste0("(</(?:", inline, ")>)[[:space:]]+(['\u2019]s(?![\\p{L}\\p{N}]))"),
                 "\\1\\2", folded, perl = TRUE)
  # Only sub/sup, which sit tight against the text they qualify. Other inline
  # tags are separated by real words, and closing that gap would join them.
  folded <- gsub("(</(?:sub|sup)>)[[:space:]]+(<)", "\\1\\2", folded, perl = TRUE)
  folded <- gsub("(>)[[:space:]]+(<(?:sub|sup)>)", "\\1\\2", folded, perl = TRUE)
  trimws(folded)
}

#' Fetch an APA 7 citation string from CrossRef via DOI content negotiation.
get_apa7_citation <- function(doi, max_retries = 3) {
  for (attempt in seq_len(max_retries)) {
    citation <- tryCatch({
      url <- paste0("https://doi.org/", doi)
      response <- httr::GET(
        url,
        httr::add_headers(Accept = "text/x-bibliography; style=apa"),
        httr::timeout(30)
      )
      if (httr::status_code(response) == 200) {
        # Fold here, before the checks below measure the response.
        fold_citation_lines(httr::content(response, as = "text", encoding = "UTF-8"))
      } else {
        NULL
      }
    }, error = function(e) NULL)

    if (!is.null(citation) && nchar(citation) > 0) {
      # Reject HTML responses (e.g. Chinese journals returning a full page instead of a citation)
      if (grepl('<[!?]|<html|<head|<meta|<body|<script', citation, perl = TRUE, ignore.case = TRUE)) {
        cat("    Warning: DOI server returned HTML instead of a citation for", doi, "\n")
        return(NULL)
      }
      # Reject raw JSON responses (API returning metadata instead of formatted citation)
      if (grepl('^\\s*\\{\\s*"', citation, perl = TRUE)) {
        cat("    Warning: DOI server returned JSON instead of a citation for", doi, "\n")
        return(NULL)
      }
      # Reject suspiciously long responses (a valid APA citation is rarely > 2000 chars)
      if (nchar(citation) > 2000) {
        cat("    Warning: citation too long (", nchar(citation), "chars) for", doi, "- likely malformed\n")
        return(NULL)
      }
      return(citation)
    }
    if (attempt < max_retries) Sys.sleep(2)
  }
  NULL
}

#' Fetch an abstract from Scopus via the Abstract Retrieval API.
#' Returns NULL if no abstract is available.
get_scopus_abstract <- function(doi, max_retries = 2) {
  for (attempt in seq_len(max_retries)) {
    abstract <- tryCatch({
      res <- rscopus::abstract_retrieval(doi, identifier = "doi", verbose = FALSE)
      abs_text <- res$content$`coredata`$`dc:description` %||% ""
      abs_text <- trimws(abs_text)
      if (nchar(abs_text) > 0) abs_text else NULL
    }, error = function(e) NULL)

    if (!is.null(abstract)) return(abstract)
    if (attempt < max_retries) Sys.sleep(1)
  }
  NULL
}

#' Fetch metadata (abstract, type, language) from CrossRef API for a single DOI.
#' Falls back to the Scopus Abstract Retrieval API when CrossRef lacks an
#' abstract (many publishers deposit abstracts only in Scopus).
get_crossref_metadata <- function(doi, max_retries = 2) {
  result <- list(abstract = NULL, type = NULL, language = NULL,
                 retracted = FALSE, pub_year = NA_integer_)

  # --- Try CrossRef first ---
  for (attempt in seq_len(max_retries)) {
    result <- tryCatch({
      url <- paste0("https://api.crossref.org/works/", URLencode(doi, reserved = TRUE))
      response <- httr::GET(
        url,
        httr::add_headers(Accept = "application/json"),
        httr::timeout(15)
      )
      if (httr::status_code(response) == 200) {
        data <- jsonlite::fromJSON(httr::content(response, as = "text", encoding = "UTF-8"),
                                   simplifyVector = FALSE)
        msg <- data$message
        abstract_raw <- msg$`abstract` %||% ""
        abstract_clean <- clean_abstract_markup(abstract_raw)
        # Check for retraction: CrossRef marks retractions via update-to relation
        updates <- msg$`update-to` %||% list()
        is_retracted <- any(sapply(updates, function(u) {
          identical(tolower(u$type %||% ""), "retraction")
        }))
        # Extract earliest publication year for future-year detection
        pub_year <- tryCatch({
          dates <- msg$`published`$`date-parts`[[1]] %||%
                   msg$`published-print`$`date-parts`[[1]] %||%
                   msg$`published-online`$`date-parts`[[1]]
          as.integer(dates[[1]])
        }, error = function(e) NA_integer_)
        list(
          abstract    = if (nchar(abstract_clean) > 0) abstract_clean else NULL,
          type        = msg$type,
          language    = msg$language,
          retracted   = is_retracted,
          pub_year    = pub_year
        )
      } else {
        list(abstract = NULL, type = NULL, language = NULL)
      }
    }, error = function(e) list(abstract = NULL, type = NULL, language = NULL,
                                retracted = FALSE, pub_year = NA_integer_))

    if (!is.null(result$abstract) || !is.null(result$type)) break
    if (attempt < max_retries) Sys.sleep(1)
  }

  # --- Scopus fallback when CrossRef has no abstract ---
  # The fallbacks carry markup too, raw or escaped, so they are cleaned alike.
  if (is.null(result$abstract)) {
    scopus_abs <- clean_abstract_markup(get_scopus_abstract(doi))
    if (!is.null(scopus_abs) && nzchar(scopus_abs)) {
      result$abstract <- scopus_abs
    }
  }

  # --- OpenAlex fallback when CrossRef + Scopus have no abstract ---
  if (is.null(result$abstract)) {
    oa_abs <- tryCatch({
      url <- paste0("https://api.openalex.org/works/doi:", URLencode(doi, reserved = TRUE),
                    "?select=abstract_inverted_index")
      res <- httr::GET(url, httr::add_headers(Accept = "application/json"), httr::timeout(15))
      if (httr::status_code(res) == 200) {
        data <- jsonlite::fromJSON(httr::content(res, as = "text", encoding = "UTF-8"),
                                   simplifyVector = FALSE)
        aii <- data$abstract_inverted_index
        if (!is.null(aii) && length(aii) > 0) {
          # Reconstruct plain text from inverted index (word -> positions)
          positions <- unlist(lapply(names(aii), function(w) {
            setNames(rep(w, length(aii[[w]])), as.character(unlist(aii[[w]])))
          }))
          idx <- as.integer(names(positions))
          paste(positions[order(idx)], collapse = " ")
        } else NULL
      } else NULL
    }, error = function(e) NULL)
    oa_abs <- clean_abstract_markup(oa_abs)
    if (!is.null(oa_abs) && nzchar(oa_abs)) result$abstract <- oa_abs
  }

  result
}

#' Return TRUE if the string contains CJK, Arabic, or other non-Latin scripts.
#' Used to detect non-English papers when no language tag is available.
contains_non_latin_script <- function(text) {
  if (is.null(text) || nchar(text) == 0) return(FALSE)
  # CJK Unified Ideographs, Hiragana, Katakana, Arabic, Cyrillic, Korean Hangul
  grepl("[\u3000-\u9FFF\uAC00-\uD7AF\u0600-\u06FF\u0400-\u04FF]",
        text, perl = TRUE)
}

#' Decode the HTML entities that CrossRef leaves in citation text.
#' Container titles are deposited pre-escaped ("Neuroscience &amp; Biobehavioral
#' Reviews") and the APA formatter title-cases the entity name, so the citation
#' arrives holding "&Amp;". Decoding here lets citation_md_to_html() escape the
#' text exactly once, which is what makes the browser show a plain "&".
#' Escaping is occasionally layered more than once ("&amp;amp;"), hence the
#' repeated passes. "&lt;" and "&gt;" are deliberately left encoded, and the
#' numeric references to the same signs ("&#60;", "&#x3e;") become them, since
#' a deposit's markup must reach the page as text. Their names are lower-cased,
#' since the formatter title-cases them as well and "&Lt;" is a different
#' entity, the much-less-than sign.
decode_html_entities <- function(text, max_passes = 5L) {
  if (is.null(text) || length(text) == 0) return(text)

  named <- c(apos = "'", quot = "\"", nbsp = "\u00A0", ndash = "\u2013",
             mdash = "\u2014", lsquo = "\u2018", rsquo = "\u2019",
             ldquo = "\u201C", rdquo = "\u201D", hellip = "\u2026", amp = "&")

  decode_once <- function(x) {
    # Numeric character references, decimal (&#8217;) and hexadecimal (&#x2019;)
    refs <- gregexpr("&#[xX]?[0-9A-Fa-f]+;", x, perl = TRUE)
    regmatches(x, refs) <- lapply(regmatches(x, refs), function(hits) {
      vapply(hits, function(hit) {
        digits <- gsub("^&#|;$", "", hit)
        code <- if (grepl("^[xX]", digits)) {
          strtoi(sub("^[xX]", "", digits), base = 16L)
        } else {
          suppressWarnings(as.integer(digits))
        }
        if (is.na(code) || code <= 0) {
          hit
        } else if (code == 60L) {
          "&lt;"
        } else if (code == 62L) {
          "&gt;"
        } else {
          intToUtf8(code)
        }
      }, character(1), USE.NAMES = FALSE)
    })
    # "&amp;" is decoded last so that "&amp;lt;" yields the literal text "&lt;"
    # rather than "<".
    for (nm in names(named)) {
      x <- gsub(paste0("&", nm, ";"), named[[nm]], x, ignore.case = TRUE)
    }
    x
  }

  for (pass in seq_len(max_passes)) {
    decoded <- decode_once(text)
    if (identical(decoded, text)) break
    text <- decoded
  }
  text <- gsub("&lt;", "&lt;", text, ignore.case = TRUE)
  gsub("&gt;", "&gt;", text, ignore.case = TRUE)
}

#' Decode the simple LaTeX accents that some deposits carry, as in
#' "Rodr\'{i}guez", "{\'E}cole" or "\v{C}ech". Only the braced forms are read,
#' since a bare "\'e" is as likely to be an escaped apostrophe ("l\'enfant").
#' The APA formatter capitalises the letter after a brace as if it began a
#' word, so "Rodr\'{i}guez" arrives as "Rodr\'{I}Guez". An accented capital
#' that follows a lower-case letter is therefore lowered, together with the
#' capital the formatter gave the letter after it.
decode_latex_accents <- function(text) {
  if (length(text) != 1L || is.na(text) || !grepl("\\", text, fixed = TRUE)) {
    return(text)
  }
  # Each accent's base letters, and their accented forms in the same order.
  # Defined here, not at the top level, because repair_truncated_citations.R
  # imports this file's functions and nothing else.
  accents <- list(
    "'"  = c("AEIOUYaeiouyCcNnSsZz", "\u00C1\u00C9\u00CD\u00D3\u00DA\u00DD\u00E1\u00E9\u00ED\u00F3\u00FA\u00FD\u0106\u0107\u0143\u0144\u015A\u015B\u0179\u017A"),
    "`"  = c("AEIOUaeiou", "\u00C0\u00C8\u00CC\u00D2\u00D9\u00E0\u00E8\u00EC\u00F2\u00F9"),
    "^"  = c("AEIOUaeiou", "\u00C2\u00CA\u00CE\u00D4\u00DB\u00E2\u00EA\u00EE\u00F4\u00FB"),
    "\"" = c("AEIOUaeiouy", "\u00C4\u00CB\u00CF\u00D6\u00DC\u00E4\u00EB\u00EF\u00F6\u00FC\u00FF"),
    "~"  = c("ANOano", "\u00C3\u00D1\u00D5\u00E3\u00F1\u00F5"),
    "c"  = c("CcSs", "\u00C7\u00E7\u015E\u015F"),
    "v"  = c("CcSsZzEeRrNn", "\u010C\u010D\u0160\u0161\u017D\u017E\u011A\u011B\u0158\u0159\u0147\u0148")
  )
  pattern <- paste0(
    # {\'e}, {\'{e}}, {\'\i}, {\c c}
    "\\{\\\\(?:[`'^\"~]|[cv](?=[\\s{]))\\s*(?:\\{(?:\\\\i|[A-Za-z])\\}|\\\\i|[A-Za-z])\\}",
    # \'{e}, \'{\i}, \c{c}
    "|\\\\[`'^\"~cv]\\{(?:\\\\i|[A-Za-z])\\}"
  )
  hits <- gregexpr(pattern, text, perl = TRUE)
  if (hits[[1L]][1L] == -1L) return(text)
  regmatches(text, hits) <- lapply(regmatches(text, hits), function(found) {
    vapply(found, function(hit) {
      core <- gsub("[{}[:space:]]", "", hit, perl = TRUE)
      accent <- substr(core, 2L, 2L)
      letter <- sub("^\\\\i$", "i", substring(core, 3L))
      at <- regexpr(letter, accents[[accent]][1L], fixed = TRUE)
      if (at < 0L) return(hit)
      # Marked, so that the case repair below touches decoded letters only.
      paste0("\u0001", substr(accents[[accent]][2L], at, at), "\u0002")
    }, character(1L), USE.NAMES = FALSE)
  })
  text <- gsub("(\\p{Ll})\u0001(\\p{Lu})\u0002(\\p{Lu}(?=\\p{Ll}))?",
               "\\1\\L\\2\\3", text, perl = TRUE)
  gsub("[\u0001\u0002]", "", text)
}

#' Decode the LaTeX that some deposits carry as text, outside TeX maths. Beyond
#' the braced accents (decode_latex_accents), this reads control words for
#' letters and symbols ("composé\slash imparfait", "Bj{\o}rn"), "\&" and "\%",
#' a discretionary hyphen between letters ("Focali\-zam-se"), font commands
#' with a plain argument, and Greek names that an earlier converter split into
#' an accent and its argument ("\r{ho}" for \rho). $...$, $$...$$, \(...\) and
#' \[...\] are passed over, and so is any command not listed here, since
#' "\citet{...}" has no faithful text form.
#' @param amp What "\&" becomes: "&" in a citation before citation_md_to_html()
#'   escapes it and in an abstract, "&amp;" in a line already written as HTML.
#' @param plain TRUE for an abstract, whose font commands keep only their text.
decode_latex_text <- function(text, amp = "&", plain = FALSE) {
  if (length(text) != 1L || is.na(text) || !grepl("\\", text, fixed = TRUE)) {
    return(text)
  }
  # Defined here, not at the top level, because repair_truncated_citations.R
  # imports this file's functions and nothing else.
  greek <- c(
    alpha = "\u03B1", beta = "\u03B2", gamma = "\u03B3", delta = "\u03B4",
    epsilon = "\u03B5", zeta = "\u03B6", eta = "\u03B7", theta = "\u03B8",
    iota = "\u03B9", kappa = "\u03BA", lambda = "\u03BB", mu = "\u03BC",
    nu = "\u03BD", xi = "\u03BE", pi = "\u03C0", rho = "\u03C1",
    sigma = "\u03C3", tau = "\u03C4", upsilon = "\u03C5", phi = "\u03C6",
    chi = "\u03C7", psi = "\u03C8", omega = "\u03C9",
    Gamma = "\u0393", Delta = "\u0394", Theta = "\u0398", Lambda = "\u039B",
    Xi = "\u039E", Pi = "\u03A0", Sigma = "\u03A3", Upsilon = "\u03A5",
    Phi = "\u03A6", Psi = "\u03A8", Omega = "\u03A9"
  )
  words <- c(
    slash = "/", textendash = "\u2013", textemdash = "\u2014",
    textquoteleft = "\u2018", textquoteright = "\u2019",
    textquotedblleft = "\u201C", textquotedblright = "\u201D",
    textellipsis = "\u2026", ss = "\u00DF", o = "\u00F8", O = "\u00D8",
    aa = "\u00E5", AA = "\u00C5", ae = "\u00E6", AE = "\u00C6",
    oe = "\u0153", OE = "\u0152", l = "\u0142", L = "\u0141", i = "\u0131",
    newline = " ", noindent = "", greek
  )
  em <- if (plain) c("", "") else c("<em>", "</em>")
  strong <- if (plain) c("", "") else c("<strong>", "</strong>")
  fonts <- list(emph = em, textit = em, textsl = em, textbf = strong,
                textsc = c("", ""), textrm = c("", ""), textup = c("", ""),
                textnormal = c("", ""))
  lookup <- function(s, pattern, value) {
    hits <- gregexpr(pattern, s, perl = TRUE)
    if (hits[[1L]][1L] == -1L) return(s)
    regmatches(s, hits) <- lapply(regmatches(s, hits), function(found) {
      vapply(found, value, character(1L), USE.NAMES = FALSE)
    })
    s
  }
  decode_part <- function(s) {
    if (!grepl("\\", s, fixed = TRUE)) return(s)
    s <- decode_latex_accents(s)
    # "\r{ho}", "\k{appa}": a Greek name read as an accent and its argument.
    # \t is passed over, since "\t{au}" is a tie as readily as a broken \tau.
    s <- lookup(s, "\\\\[A-Za-su-z]\\{[A-Za-z]+\\}", function(h) {
      name <- gsub("[\\\\{}]", "", h)
      if (name %in% names(greek)) greek[[name]] else h
    })
    # {\o}, {\ss}
    s <- lookup(s, "\\{\\\\[A-Za-z]+\\}", function(h) {
      name <- gsub("[\\\\{}]", "", h)
      if (name %in% names(words)) words[[name]] else h
    })
    # \o, \slash{}, and \ss followed by the spaces TeX swallows after it.
    s <- lookup(s, "\\\\[A-Za-z]+(?:\\{\\}|[ \\t]+)?", function(h) {
      name <- sub("^\\\\([A-Za-z]+).*$", "\\1", h, perl = TRUE)
      if (name %in% names(words)) words[[name]] else h
    })
    # \emph{...} and the like, when the argument holds no command or brace.
    s <- lookup(s, "\\\\[a-z]+\\{[^{}\\\\$]*\\}", function(h) {
      name <- sub("^\\\\([a-z]+)\\{.*$", "\\1", h, perl = TRUE)
      if (!name %in% names(fonts)) return(h)
      inner <- sub("^[^{]*\\{(.*)\\}$", "\\1", h, perl = TRUE)
      paste0(fonts[[name]][1L], inner, fonts[[name]][2L])
    })
    s <- gsub("\\&", amp, s, fixed = TRUE)
    s <- gsub("\\%", "%", s, fixed = TRUE)
    gsub("(?<=\\p{L})\\\\-(?=\\p{L})", "", s, perl = TRUE)
  }
  math <- paste0("\\$\\$[\\s\\S]*?\\$\\$|\\$[^$]+\\$|",
                 "\\\\\\([\\s\\S]*?\\\\\\)|\\\\\\[[\\s\\S]*?\\\\\\]")
  spans <- gregexpr(math, text, perl = TRUE)
  kept <- regmatches(text, spans)[[1L]]
  between <- vapply(regmatches(text, spans, invert = TRUE)[[1L]], decode_part,
                    character(1L), USE.NAMES = FALSE)
  out <- between[1L]
  for (k in seq_along(kept)) out <- paste0(out, kept[k], between[k + 1L])
  out
}

#' Repair quote marks that a deposit got wrong, leaving real quotations alone.
#' Crossref passes them through as deposited: "in‘t Veld", "it‘s", "it´s",
#' "`A Fair Game?’", "‘‘Hold up half the sky’’", "”My AI is Lying to Me”".
#' An opening ‘ at the start of a word is never changed, since it may open a
#' gloss (‘to feel’) or stand for an ayn (‘Arabiyyat), and ’ is never changed
#' at all. Called from normalise_crossref_markup(), so URLs are never read.
fix_quote_marks <- function(text) {
  if (length(text) != 1L || is.na(text) ||
      !grepl("[\u2018\u201d`\u00b4]", text, perl = TRUE)) {
    return(text)
  }
  # In this order: the particle rule must see "in‘t" before the contraction
  # rule turns it into "in’t".
  rules <- list(
    # A Dutch particle run into 't: "in‘t Veld" -> "in ’t Veld"
    c("(?<![\\p{L}\\p{N}])((?i:in|van|op|aan|uit|voor|over|onder|bij|tot))[\u2018`]t(?= \\p{Lu})",
      "\\1 \u2019t"),
    # 't and 's- opening a name: "‘t Hart" -> "’t Hart", "‘s-Hertogenbosch"
    c("(?<![\\p{L}\\p{N}])[\u2018`](t(?= \\p{Lu})|s-(?=\\p{Lu}))", "\u2019\\1"),
    # 's after a letter or digit, and n't: "it‘s", "can‘t", "it´s"
    c("(?<=[\\p{L}\\p{N}])[\u2018\u00b4](?=s(?![\\p{L}\\p{N}]))|(?<=n)[\u2018\u00b4](?=t(?![\\p{L}\\p{N}]))",
      "\u2019"),
    # 'd 'll 're 've 'm, after an English pronoun only, so that "Sa‘d" keeps
    # its ayn
    c("(?<![\\p{L}\\p{N}])((?i:I|you|we|they|he|she|it|who|that|there|what))[\u2018\u00b4]((?i:d|ll|re|ve|m))(?![\\p{L}\\p{N}])",
      "\\1\u2019\\2"),
    # ‘ or ´ closing a word: "teachers‘ views", "educators´ effectiveness"
    c("(?<=\\p{L})[\u2018\u00b4](?=[\\s,.;:!?)\\]]|$)", "\u2019"),
    # TeX ``...'' -> “...”
    c("(?<![\\p{L}\\p{N}`\\\\])``([\\p{L}\\p{N}][^`\u2018\u2019\u201c\u201d']*?)(?:''|\u2019\u2019|\u201d)(?![\\p{L}\\p{N}])",
      "\u201c\\1\u201d"),
    # `...' -> ‘...’, allowing apostrophes between letters inside
    c("(?<![\\p{L}\\p{N}`\\\\])`([\\p{L}\\p{N}](?:[^`\u2018\u2019'\u00b4\u201c\u201d]|(?<=\\p{L})['\u2019](?=\\p{L}))*?)['\u2019\u00b4](?![\\p{L}\\p{N}])",
      "\u2018\\1\u2019"),
    # ‘‘...’’ -> “...”
    c("\u2018\u2018([^\u2018\u2019\u201c\u201d]+?)\u2019\u2019", "\u201c\\1\u201d")
  )
  for (r in rules) text <- gsub(r[1L], r[2L], text, perl = TRUE)
  # A reversed opening double quote: ”My AI is Lying to Me” -> “My ...”.
  # Swedish and Finnish set ”...” on purpose, so text with their letters is
  # left as it is.
  if (!grepl("[\u00e5\u00e4\u00f6\u00c5\u00c4\u00d6]", text, perl = TRUE)) {
    text <- gsub(paste0("(?<![^\\s(\\[\u2013\u2014-])\u201d(?=[\\p{L}\\p{N}])",
                        "([^\u201c\u201d\u201e]*?)\u201d(?![\\p{L}\\p{N}])"),
                 "\u201c\\1\u201d", text, perl = TRUE)
  }
  text
}

#' Repair the inline markup that CrossRef passes through as text. The collector
#' applies this to each new citation after decode_html_entities(), where the
#' markup reads "&lt;i&gt;" beside a bare "&", and lint rule 12 to each line of
#' related-references.html, where the writer has escaped it once more
#' ("&amp;lt;i&amp;gt;") or, in older lines, not ("&lt;i&gt;").
#'
#' - Escaped <i>, <em>, <b>, <strong>, <sub> and <sup> become the tags the
#'   pipeline uses, a pair at a time, and a stray half of a pair is dropped so
#'   that nothing is left open. Nothing else that looks like an escaped tag is
#'   decoded: "&lt;qu&gt;" in one title is a grapheme, not markup.
#' - <scp> wrappers, escaped or not, are dropped and their text kept, and a
#'   <break/> becomes a space. An older collector left some wrappers glued to
#'   the words either side ("in<scp>gender‐dominant</scp>public"), so a space
#'   goes back where the wrapped text is lower case at a glued edge.
#' - LaTeX is decoded (see decode_latex_text), and a single letter set as TeX
#'   maths ("$p$") is italicised.
#' - Misused quote marks are repaired (see fix_quote_marks).
#'
#' The APA formatter adds no full stop after a title that ends in an escaped
#' tag, so the title runs into the container ("... plant &lt;i&gt;Arenaria
#' oreophila&lt;/i&gt; Chinese Journal of Plant Ecology, 49(12)") and the
#' container's italics then take in the title as well. A closing tag followed
#' by a capital, with no sentence break after it, ended the title, so the full
#' stop is put back there. URLs are passed over untouched.
#' @param amp What a LaTeX "\&" becomes: "&" for a citation the collector holds,
#'   "&amp;" for a line of related-references.html.
normalise_crossref_markup <- function(text, amp = "&") {
  if (length(text) != 1L || is.na(text)) return(text)
  # The escape can be layered, and its name title-cased ("&Lt;I&gt;"). A letter
  # must follow "&lt;" directly, which keeps "p &lt; .05" out of reach.
  lt <- "&(?:amp;)*lt;"
  gt <- "&(?:amp;)*gt;"
  if (!grepl(paste0("(?i)", lt, "/?[a-z]|</?(?:scp|break|br)\\b|\\\\|\\$[a-z]\\$|",
                    "[\u2018\u201D`\u00B4]"),
             text, perl = TRUE)) {
    return(text)
  }
  tags <- c(i = "em", em = "em", b = "strong", strong = "strong",
            sub = "sub", sup = "sup")
  # Anything after the tag name must read as an attribute, so that a
  # comparison such as "a &lt;b and c&gt; d" is not taken for a <b>.
  attrs <- "(?:\\s+[A-Za-z][\\w:-]*=[^&<>]*)?"
  # Case is matched only inside these groups, since \p{Lu} below must not be
  # made caseless.
  opening <- function(name) paste0("(?i:", lt, name, attrs, gt, ")")
  closing <- function(name) paste0("(?i:", lt, "/", name, "\\s*", gt, ")")

  any_tag <- paste0("(?:", paste(c(names(tags), "scp"), collapse = "|"), ")")
  text <- gsub(paste0("(", closing(any_tag), ")(?=\\s+[\\p{Lu}\\d][^.?!]*\\.?\\s*$)"),
               "\\1.", text, perl = TRUE)

  repair <- function(s) {
    given <- s
    # A possessive set off from the tag before it ("GPT</scp> ’s"), as
    # fold_citation_lines() repairs for raw tags.
    s <- gsub(paste0("(", closing(any_tag), "|(?i:</", any_tag, ">))\\s+",
                     "(?=['\u2019]s(?![\\p{L}\\p{N}]))"), "\\1", s, perl = TRUE)
    for (name in names(tags)) {
      s <- gsub(paste0(opening(name), "\\s*(.*?)\\s*", closing(name)),
                paste0("<", tags[[name]], ">\\1</", tags[[name]], ">"), s, perl = TRUE)
    }
    # A wrapper glued to text that continues a word ("<scp>B</scp>roca",
    # "mi<scp>RNA</scp>s", "<scp>COVID</scp>‐19") has a capital on its inner
    # side or punctuation outside, so a space goes in only where two or more
    # lower-case letters meet a letter outside, and never before a plural
    # ending. A one-letter descriptor ("<scp>l</scp>-lysine") stays glued.
    scp_open <- paste0("(?i:<|", lt, ")(?i:scp)", attrs, "(?i:>|", gt, ")")
    scp_close <- paste0("(?i:<|", lt, ")/(?i:scp)\\s*(?i:>|", gt, ")")
    s <- gsub(paste0("(?<=\\p{L})(", scp_open, ")(?=\\p{Ll}\\p{L})"), " \\1", s, perl = TRUE)
    s <- gsub(paste0("(?<=\\p{L}\\p{Ll})(", scp_close, ")(?=\\p{L})(?!e?s(?!\\p{L}))"),
              "\\1 ", s, perl = TRUE)
    s <- gsub(paste0("(?i:", lt, "/?", any_tag, attrs, "\\s*/?", gt, ")"), "",
              s, perl = TRUE)
    s <- gsub(paste0("(?i:<|", lt, ")/?(?i:scp)", attrs, "(?i:>|", gt, ")"), "",
              s, perl = TRUE)
    s <- gsub(paste0("\\s*(?i:<|", lt, ")(?i:break|br)", attrs, "\\s*/?(?i:>|", gt, ")\\s*"),
              " ", s, perl = TRUE)
    s <- decode_latex_text(s, amp = amp)
    s <- gsub("(?<!\\$)\\$([A-Za-z])\\$(?!\\$)", "<em>\\1</em>", s, perl = TRUE)
    s <- fix_quote_marks(s)
    # A dropped tag leaves the spaces either side of it together.
    if (identical(s, given)) s else gsub(" {2,}", " ", s)
  }
  urls <- gregexpr("https?://[^\\s<>\"]+|<a\\s[^>]*>", text, perl = TRUE)
  kept <- regmatches(text, urls)[[1L]]
  between <- vapply(regmatches(text, urls, invert = TRUE)[[1L]], repair,
                    character(1L), USE.NAMES = FALSE)
  out <- between[1L]
  for (k in seq_along(kept)) out <- paste0(out, kept[k], between[k + 1L])
  out
}

#' Italicise the container and volume of an APA 7 reference: ". Journal Name,
#' Volume(Issue), Pages" at the end of the text, falling back to ". Container,
#' N-M" for proceedings and chapters and to ". Journal Name" for articles
#' online ahead of print. The volume must not be followed by a dash, which
#' would make it the first page of a range. Used by format_citation_for_hugo()
#' on new citations, and by lint rules 12 and 14 on stored lines.
#'
#' Italics already inside the container are taken out before it is wrapped,
#' since an <em> inside another sets nothing apart and leaves rule 6 counting
#' tags that close the wrong span. A deposit that italicises its own journal
#' name brings them, as does a title that has run into its container.
#'
#' CrossRef's formatter adds no full stop after a title that ends in "?"
#' ("Is it? Journal, 3(1)"), so a "?" and a space end the title as ". " does.
#' A "?" that no space follows stays in the container ("What Is a Cadence?,
#' 287-338"). With neither volume nor pages, the text after the "?" may be the
#' work's own publisher or repository ("Why Do Actors Train? Bloomsbury"), so
#' that split is made only for `type`s that sit inside a container. "!" is not
#' read as an end, because one container in the collection has it ("Tuning
#' up! The Innovative Potential of Musikvermittlung").
#'
#' A title the formatter has already italicised, followed by one roman
#' segment, is a book, dataset or report whose publisher follows it
#' ("<em>Gesture</em>. Zenodo"), and APA leaves the publisher roman, so the
#' last fallback does not take that segment.
#' @param type The work's CrossRef type, when known.
add_apa_italics <- function(citation, open = "<em>", close = "</em>", type = NULL) {
  em <- function(x) paste0(open, gsub("</?em>", "", x), close)
  stop_q <- "(\\.\\s+|\\?['\"\u2019\u201d]?\\s+)"
  container_q <- "((?:[^.?]|\\?(?!['\"\u2019\u201d]?\\s))+?)"
  part_of <- length(type) == 1L && !is.na(type) &&
    tolower(type) %in% c("journal-article", "proceedings-article", "book-chapter")
  bare <- if (part_of) paste0(stop_q, container_q) else "(\\.\\s+)([^.]+?)"
  patterns <- c(
    journal = paste0(stop_q, container_q, ",\\s*(\\d{1,4})(?![\u2013\u2014-])",
                     "(\\([^)]+\\))?((?:,\\s*[\\w\\d\u2013-]+(?:[\u2013-]\\d+)?)*)$"),
    # An issue with no volume ("Rusin, (70), 214-231") stays roman.
    issue   = paste0(stop_q, container_q, ",\\s*(\\(\\d[^)]*\\))",
                     "((?:,\\s*[\\w\\d\u2013-]+(?:[\u2013-]\\d+)?)*)$"),
    pages   = paste0(stop_q, container_q, ",\\s*(\\d+[\u2013\u2014-]\\d+)\\s*$"),
    title   = paste0(bare, "$")
  )
  italic_title <- paste0("\\(\\d{4}[a-z]?(?:,[^)]*)?\\)\\.\\s+<em>[^<]*",
                         "(?:</em>(?:\\s*\\([^)]*\\))?\\.|[?!]</em>)\\s+[^.<]+$")
  for (kind in names(patterns)) {
    if (kind == "title" && grepl(italic_title, citation, perl = TRUE)) break
    at <- regexec(patterns[[kind]], citation, perl = TRUE)
    if (at[[1L]][1L] == -1L) next
    # g[1] is the whole match, and the groups follow it.
    g <- regmatches(citation, at)[[1L]]
    tail <- switch(kind,
      journal = paste0(", ", em(g[4L]), g[5L], g[6L]),
      issue   = paste0(", ", g[4L], g[5L]),
      pages   = paste0(", ", g[4L]),
      title   = ""
    )
    return(paste0(substr(citation, 1L, at[[1L]][1L] - 1L), g[2L], em(g[3L]), tail))
  }
  citation
}

#' Take off the container and volume italics that add_apa_italics() writes, so
#' that lint rules 12 and 14 can italicise a line afresh once its title has
#' changed.
#' The container may hold escaped markup but no tag, hence [^<]*.
#' @param body A reference's text before its DOI link, without the full stop
#'   that ends it.
strip_apa_italics <- function(body) {
  patterns <- c(
    "<em>([^<]*)</em>(,\\s*)<em>(\\d{1,4})</em>((?:\\([^)]*\\))?(?:,[^,<]*)*)$",
    "<em>([^<]*)</em>(,\\s*\\d+[\u2013\u2014-]\\d+\\s*)$",
    "<em>([^<]*)</em>$"
  )
  replacements <- c("\\1\\2\\3\\4", "\\1\\2", "\\1")
  for (k in seq_along(patterns)) {
    if (grepl(patterns[k], body, perl = TRUE)) {
      return(sub(patterns[k], replacements[k], body, perl = TRUE))
    }
  }
  body
}

#' Reduce an abstract to the plain text the reader shows, whichever service it
#' came from. A tag that ends a block (a paragraph, a heading, a <break/>)
#' becomes a space, so that a heading never runs into the sentence after it.
#' An inline tag goes without one, because the deposit spaces the words it
#' wraps itself, on lines of their own:
#'
#'   cognition verbs of Estonian (
#'                   <jats:italic>teadma</jats:italic>
#'                   ‘to know’,
#'
#' An earlier collector took that whitespace out with the tags and stored
#' "(teadma‘to know’,"; folding it to single spaces stores "(teadma ‘to know’,".
#'
#' Whether the literal backslash-n sequences in an abstract are line breaks
#' escaped by a deposit ("velocità&#13;\ne accuratezza", "from one\nor
#' several"), as opposed to TeX ("\nabla", "\nu"). A "&#13;" before one settles
#' it. Otherwise it takes two or more, no "$", no other backslash, and no TeX
#' command that starts with n.
escaped_newlines <- function(text) {
  if (!grepl("\\n", text, fixed = TRUE)) return(FALSE)
  if (grepl("&#13;\\n", text, fixed = TRUE)) return(TRUE)
  !grepl("\\$|\\\\(?!n)", text, perl = TRUE) &&
    !grepl("\\\\n(?:abla|u|e|eq|ot|i|eg|exists|mid|leq|geq|parallel)(?![A-Za-z])",
           text, perl = TRUE) &&
    lengths(regmatches(text, gregexpr("\\n", text, fixed = TRUE))) >= 2L
}

#' Some deposits instead set every italic word flush against its neighbours
#' ("the verbs<jats:italic>aamadan</jats:italic>‘come’"). An abstract with at
#' least two such tags and none spaced is of that kind, and its tags are
#' spaced before they go. One flush tag alone may italicise part of a word
#' ("un<jats:italic>like</jats:italic>ly"), so it is left.
#'
#' Raw tags are removed only by name, from the JATS, MathML and HTML elements
#' that deposits use, so that tag-shaped prose survives: "(<rs>, <sj>)" in one
#' abstract is a list of graphemes. Escaped tags are removed only from a
#' shorter list. The reader decodes entities after it strips tags, so an
#' escaped "&lt;i&gt;" reached the page as "<i>", while "p &lt; .05" must still
#' reach it as "p < .05". Other entities are left for the reader to decode.
#'
#' A formula deposited twice in <jats:alternatives>, as TeX and as MathML,
#' reached the reader as both ("$$\lambda$$ λ"); only the MathML's text is
#' kept. A formula deposited as TeX alone keeps its TeX. A literal "\n" left by
#' a deposit's own escaping becomes a space, only where the abstract holds no
#' TeX that "\nu" or "\nabla" could belong to.
#'
#' static/js/related-references.js cleans abstracts it fetches itself in the
#' same way, in cleanAbstract().
clean_abstract_markup <- function(text) {
  if (is.null(text) || length(text) != 1L || is.na(text)) return(text)
  lt <- "&(?:amp;)*lt;"
  gt <- "&(?:amp;)*gt;"
  block <- paste0("(?:jats:)?(?:p|sec|title|label|caption|list|list-item|",
                  "disp-quote|break|br|div|h[1-6]|table|tr|td|th|ul|ol|li|",
                  "blockquote|abstract)")
  known <- paste0("(?:(?:jats|mml):[A-Za-z][\\w.-]*|p|br|break|div|span|h[1-6]|",
                  "i|em|b|strong|sub|sup|u|sc|scp|small|font|a|italic|bold|",
                  "underline|monospace|tex|tex-math|inline-formula|alternatives|",
                  "title|sec|label|caption|list|list-item|disp-quote|table|",
                  "thead|tbody|tr|td|th|ul|ol|li|blockquote|uri|ext-link|xref|",
                  "inf|abstract|math|mi|mo|mn|ms|mtext|mrow|msub|msup|msubsup|",
                  "mfrac|msqrt|mroot|mover|munder|munderover|mstyle|mspace|",
                  "mtable|mtr|mtd|semantics|annotation)")
  inline <- "(?:i|em|b|strong|sub|sup|scp|sc|u|span)"
  # A name straight after "<" and nothing but attributes after it, so that
  # "p < .05" or "a<b and c>d" in a plain-text abstract stays text.
  raw_end <- "(?:\\s+[A-Za-z][\\w:.-]*\\s*=[^<>]*)?\\s*/?>"
  esc_end <- paste0("(?:\\s+[A-Za-z][\\w:.-]*=[^&<>]*)?\\s*/?", gt)

  alts <- gregexpr("(?is)<(?:jats:)?alternatives\\b[^>]*>.*?</(?:jats:)?alternatives\\s*>",
                   text, perl = TRUE)
  if (alts[[1L]][1L] != -1L) {
    regmatches(text, alts) <- lapply(regmatches(text, alts), function(found) {
      vapply(found, function(a) {
        at <- regexpr("(?is)<(?:mml:)?math\\b.*?</(?:mml:)?math\\s*>", a, perl = TRUE)
        if (at == -1L) return(a)
        # The MathML's own indentation goes, so N_T reads "NT", while
        # relations are spaced: "r = .71".
        math <- gsub(">\\s+<", "><", regmatches(a, at), perl = TRUE)
        math <- gsub(paste0("(?i)<(?:mml:)?mo\\b[^>]*>\\s*",
                            "([=\u00D7\u00B1\u2248\u2260\u2264\u2265<>]|&lt;|&gt;)",
                            "\\s*</(?:mml:)?mo\\s*>"), " \\1 ", math, perl = TRUE)
        math <- gsub("<[^>]+>", "", math, perl = TRUE)
        trimws(gsub("\\s+", " ", math, perl = TRUE))
      }, character(1L), USE.NAMES = FALSE)
    })
  }

  fmt <- "jats:(?:italic|bold|sc|underline|monospace)"
  if (sum(gregexpr(paste0("(?i)<", fmt, "\\b"), text, perl = TRUE)[[1L]] > 0L) >= 2L &&
      !grepl(paste0("(?i)\\s<", fmt, "\\b|</", fmt, ">\\s"), text, perl = TRUE)) {
    text <- gsub(paste0("(?<=[\\p{L}\\p{N},.;:!?\u2019\u201D)])((?i:<", fmt, ")\\b[^>]*>)",
                        "(?=[\\p{L}\\p{N}])"), " \\1", text, perl = TRUE)
    text <- gsub(paste0("(?<=[\\p{L}\\p{N}.,;:!?])((?i:</", fmt, ">))",
                        "(?=[\\p{L}\\p{N}\u2018\u201C(])"), "\\1 ", text, perl = TRUE)
  }

  if (escaped_newlines(text)) {
    text <- gsub("(?:&#13;)?\\\\n", " ", text, perl = TRUE)
  }

  text <- gsub(paste0("</?", block, raw_end), " ", text,
               perl = TRUE, ignore.case = TRUE)
  text <- gsub(paste0("</?", known, raw_end), "", text,
               perl = TRUE, ignore.case = TRUE)
  text <- gsub(paste0("(?i:", lt, "/?", block, esc_end, ")"), " ", text, perl = TRUE)
  text <- gsub(paste0("(?i:", lt, "/?", inline, esc_end, ")"), "", text, perl = TRUE)
  text <- decode_latex_text(text, plain = TRUE)
  text <- gsub("(?<!\\$)\\$([A-Za-z])\\$(?!\\$)", "\\1", text, perl = TRUE)
  text <- gsub("[[:space:]]+", " ", text, perl = TRUE)
  text <- gsub("([(\\[]) ", "\\1", text, perl = TRUE)
  text <- gsub(" ([,;)\\]])", "\\1", text, perl = TRUE)
  trimws(text)
}

#' Remove the empty author slots that CrossRef's APA formatter leaves where a
#' work deposits an organisation under "name" instead of family and given
#' names: an affiliation filed as an author ("Tomsk State University") or a
#' study group ("for the Alzheimer's Disease Neuroimaging Initiative"). The
#' formatter prints such an entry as nothing, so the list opens with ", " or
#' closes with ", & ." ("Antović, M., & . (2025)"). The slot is dropped and the
#' "&" moves to the last real author. The bare "&" of a new citation and the
#' "&amp;" of a stored line are read alike, and only the text before the first
#' parenthesised date. A list whose last author cannot be told apart is
#' returned unchanged: a stray "& ." is visible and fixable, a name silently
#' joined to its neighbour is not.
repair_empty_author_slots <- function(text) {
  if (!is.character(text) || length(text) != 1L || is.na(text)) return(text)
  parts <- regmatches(text, regexec(
    "^(.*?)(\\s*\\((?:\\d{4}|[Nn]\\.[Dd]\\.)[^)]*\\).*)$", text, perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(text)
  field <- parts[2L]
  rest  <- parts[3L]
  amp <- "&(?:amp;)*"

  # An empty first slot: ", Rezanova, Z. I., ..." or ", & Rahmani Doqaruni, V."
  field <- sub(paste0("^\\s*,\\s*(?:", amp, "\\s+)?"), "", field, perl = TRUE)

  # Nothing but empty slots: no author is left, which the callers reject.
  if (grepl(paste0("^\\s*(?:", amp, ")?\\s*\\.?\\s*$"), field, perl = TRUE)) {
    return(sub("^\\s+", "", rest, perl = TRUE))
  }

  # An empty last slot: "..., Xiang, J.-Y., & ." (or "&." once
  # fold_citation_lines() has closed the space before the full stop).
  tail_re <- paste0("^(.*?),\\s*(", amp, ")\\s*\\.\\s*$")
  if (grepl(tail_re, field, perl = TRUE)) {
    core <- sub(tail_re, "\\1", field, perl = TRUE)
    sym  <- sub(tail_re, "\\2", field, perl = TRUE)
    if (grepl(amp, core, perl = TRUE)) return(text)
    if (grepl("\\.\\.\\.|\u2026|\\bet al\\.", core, perl = TRUE)) {
      # APA 7 sets no "&" after an ellipsis or "et al."
      field <- core
    } else if (grepl("^(.*\\.),\\s+([^,]+,\\s+[^,]+)$", core, perl = TRUE)) {
      field <- sub("^(.*\\.),\\s+([^,]+,\\s+[^,]+)$",
                   paste0("\\1, ", sym, " \\2"), core, perl = TRUE)
    } else if (grepl("^[^,]+,\\s+[^,]+$", core, perl = TRUE)) {
      field <- core
    } else {
      return(text)
    }
    # The full stop before the date belonged to the empty slot.
    if (!grepl("\\.$", field, perl = TRUE)) field <- paste0(field, ".")
  }
  paste0(field, rest)
}

# The archive names that CrossRef's deposit schema (5.4.0) allows. Its APA
# formatter prints the last name a work lists after the reference, where APA 7
# has nothing ('Cognitive Science, 45(10), 1-20. Portico.'), and the italics
# patterns then read the name as the container. Only these names are taken
# off, and only as the last part of a reference, so 'Portico' in a title stays.
# None is printed there as a publisher: Portico, the one CrossRef member among
# them, publishes journal articles, and APA names no publisher for those.
CROSSREF_ARCHIVES <- c("ADS", "BL", "Cariniana Network", "CLOCKSS", "DWT",
                       "HathiTrust", "Internet Archive", "KB", "LOCKSS", "LOC",
                       "NAA", "NARA", "NDPP", "NSK", "PKP PN", "Portico", "PSNC",
                       "Scholars Portal", "TNA")
ARCHIVE_LABEL <- paste0("(?:", paste(CROSSREF_ARCHIVES, collapse = "|"), ")")

#' Format a citation for embedding in Hugo markdown with DOI angle-bracket link.
#' @param type The work's CrossRef type, when known, which add_apa_italics()
#'   reads to tell a container from a publisher after a title ending in "?".
format_citation_for_hugo <- function(citation, doi, type = NULL) {
  if (is.null(citation)) return(NULL)

  # Every citation reaching here should already be folded, but a citation can
  # arrive from a cached backlog written before folding existed.
  citation <- fold_citation_lines(citation)

  citation <- decode_html_entities(citation)

  doi_url <- paste0("https://doi.org/", doi)

  # Remove trailing DOI URL already appended by CrossRef (various formats, case-insensitive)
  doi_pattern <- paste0("\\s*https?://doi\\.org/", doi, "\\s*$")
  citation <- gsub(doi_pattern, "", citation, ignore.case = TRUE)

  citation <- trimws(citation)

  # Remove the archive name that CrossRef's APA formatter puts last (see
  # CROSSREF_ARCHIVES), keeping the full stop before it.
  citation <- gsub(paste0("\\.\\s*", ARCHIVE_LABEL, "\\.?(?=\\s*(?:https?://\\S+\\s*)?$)"),
                   ".", citation, perl = TRUE)
  citation <- trimws(citation)

  # Repair escaped tags, <scp> and <break/> wrappers and LaTeX accents before
  # anything below reads the title or the container.
  citation <- normalise_crossref_markup(citation)

  # Normalise CrossRef's <i>/<b> title markup to the <em>/<strong> the rest of
  # the pipeline uses. Lint rule 6 balances <em> and counts nothing else, so an
  # <i> left here would be invisible to it.
  citation <- gsub("<i>", "<em>", citation, ignore.case = TRUE)
  citation <- gsub("</i>", "</em>", citation, ignore.case = TRUE)
  citation <- gsub("<b>", "<strong>", citation, ignore.case = TRUE)
  citation <- gsub("</b>", "</strong>", citation, ignore.case = TRUE)

  # Strip month/day from parenthetical dates, keeping year only: (2023, March 15) -> (2023)
  citation <- gsub("\\((\\d{4})[a-z]?),\\s*[A-Za-z]+\\.?\\s*\\d{0,2}\\)", "(\\1)", citation)

  # Before the author checks below, so that a list made only of empty slots is
  # left with no author and rejected.
  citation <- repair_empty_author_slots(citation)

  citation <- sub("\\.$", "", citation)

  # Add APA 7 italics to the container and volume. They are written as tags,
  # not as Markdown asterisks for citation_md_to_html() to convert, because a
  # title can hold an asterisk of its own: "What the F*** Is so Funny?" came
  # out as "What the F</em>*<em> Is so Funny?".
  citation <- add_apa_italics(citation, "<em>", "</em>", type)
  # Reject ahead-of-print placeholders: volume 0 or page 0 signals no real metadata yet
  if (grepl(",\\s*0\\s*(\\(|,|\\.|$)", citation, perl = TRUE)) {
    return(NULL)
  }
  # Reject citations with no author: APA starts with "(" when author is missing
  if (grepl("^\\s*\\(", citation, perl = TRUE)) {
    return(NULL)
  }
  # Reject citations where the title occupies the author field.
  # Valid APA author fields are either:
  #   - personal:      contain a comma-initial like ", J."
  #   - institutional: end with "." and contain no "?" (e.g. "World Health Organization.")
  # Titles masquerading as authors (CrossRef artefact) typically contain "?" and
  # lack any comma-initial, so they fail both conditions.
  pre_year <- sub("\\(\\d{4}.*", "", citation, perl = TRUE)
  has_personal_author      <- grepl(",\\s*[A-Z]\\.", pre_year, perl = TRUE)
  has_institutional_author <- grepl("\\.\\s*$", pre_year) && !grepl("[?:]", pre_year)
  if (!has_personal_author && !has_institutional_author) {
    return(NULL)
  }
  # Reject suspiciously short citations (valid APA journal articles are rarely
  # < 60 chars). Measured without tags, which now carry the italics.
  if (nchar(gsub("<[^>]+>", "", citation)) < 60) {
    return(NULL)
  }
  paste0(citation, ". <", doi_url, ">")
}

# ===========================================================================
#  RELATED-REFERENCES.HTML AND DOI BACKLOG READ / WRITE
# ===========================================================================
#
# Several functions below take the file as `index_path`. Citations and their
# JSON blocks were written into each page's index file until they moved to a
# standalone related-references.html in April 2026, and the parameter kept its
# old name. It now always points to related-references.html.

#' Keep only the markup a reference may carry: bare <em>, <strong>, <sub> and
#' <sup>. The page inlines related-references.html as raw HTML, and the text
#' comes from third-party deposits, so any other tag is turned into text.
#' Wrappers whose content belongs in the reference are reduced to it first:
#' small capitals and other styling from JATS or an older pandoc step, MathML,
#' and links, which a reference holds only by mistake (an e-mail address that
#' pandoc read in an affiliation). Ampersands are left as they are.
#' @param html A reference's HTML without its DOI link, or a part of one.
sanitise_citation_body <- function(html) {
  if (length(html) != 1L || is.na(html) || !grepl("[<>]", html, perl = TRUE)) {
    return(html)
  }
  given <- html
  html <- gsub("\\s*<(?:break|br)\\b[^<>]*>\\s*", " ", html,
               perl = TRUE, ignore.case = TRUE)
  html <- gsub(paste0("</?(?:scp|sc|span|font|u|tt|a|ovl|mml:[A-Za-z][\\w.-]*|math|",
                      "m(?:[inos]|text|row|sub|sup|subsup|frac|sqrt|root|style|",
                      "space|over|under|underover|table|tr|td|fenced|padded))\\b[^<>]*>"),
               "", html, perl = TRUE, ignore.case = TRUE)
  # A dropped tag leaves the spaces either side of it together.
  if (!identical(html, given)) html <- gsub(" {2,}", " ", html, perl = TRUE)
  # Italics and bold under other names, in capitals or with attributes, become
  # the bare tags kept below; otherwise they would show on the page as text.
  html <- gsub("<(/?)(?:i|italic|em)\\b[^<>]*>", "<\\1em>", html,
               perl = TRUE, ignore.case = TRUE)
  html <- gsub("<(/?)(?:b|bold|strong)\\b[^<>]*>", "<\\1strong>", html,
               perl = TRUE, ignore.case = TRUE)
  html <- gsub("<(/?)(sub|sup)\\b[^<>]*>", "<\\1\\L\\2>", html,
               perl = TRUE, ignore.case = TRUE)
  hits <- gregexpr("</?(?:em|strong|sub|sup)>", html, perl = TRUE)
  kept <- regmatches(html, hits)[[1L]]
  between <- regmatches(html, hits, invert = TRUE)[[1L]]
  between <- gsub(">", "&gt;", gsub("<", "&lt;", between, fixed = TRUE), fixed = TRUE)
  out <- between[1L]
  for (k in seq_along(kept)) out <- paste0(out, kept[k], between[k + 1L])
  out
}

#' Sanitise a stored reference line (lint rule 15). The <p> and </p> around
#' each reference and every DOI link in the form citation_md_to_html() writes
#' are kept, and sanitise_citation_body() reads the text between them.
sanitise_citation_line <- function(ln) {
  guard <- paste0("</?p>|<a href=\"https://doi\\.org/[^\"<>`\\s]+\" class=\"uri\">",
                  "[^<>]*</a>")
  hits <- gregexpr(guard, ln, perl = TRUE)
  kept <- regmatches(ln, hits)[[1L]]
  between <- vapply(regmatches(ln, hits, invert = TRUE)[[1L]], sanitise_citation_body,
                    character(1L), USE.NAMES = FALSE)
  out <- between[1L]
  for (k in seq_along(kept)) out <- paste0(out, kept[k], between[k + 1L])
  out
}

#' Percent-encode the characters that could end a DOI link's href or open a
#' tag: '"', '<', '>', '`' and white space. SICI DOIs hold angle brackets
#' ("10.1002/(SICI)1097-4571(199806)49:8<693::AID-ASI4>3.0.CO;2-0").
encode_doi_url <- function(url) {
  hits <- gregexpr("[\"<>`\\s]", url, perl = TRUE)
  regmatches(url, hits) <- lapply(regmatches(url, hits), function(chars) {
    vapply(chars, function(ch) {
      paste0("%", toupper(as.character(charToRaw(ch))), collapse = "")
    }, character(1L), USE.NAMES = FALSE)
  })
  url
}

#' Undo encode_doi_url() on a DOI read back from a link, so that it compares
#' equal to the DOI a search returns.
decode_doi_url <- function(doi) {
  hits <- gregexpr("%(?:22|3[CcEe]|60|0[9AaBbCcDd]|20)", doi, perl = TRUE)
  regmatches(doi, hits) <- lapply(regmatches(doi, hits), function(codes) {
    vapply(codes, function(code) rawToChar(as.raw(strtoi(substring(code, 2L), 16L))),
           character(1L), USE.NAMES = FALSE)
  })
  doi
}

#' Convert a formatted citation to HTML for insertion into .html files: the
#' final "<https://doi.org/...>" becomes a link, "&" becomes "&amp;", and the
#' rest is sanitised (see sanitise_citation_body). The italics are already
#' tags: an asterisk is the citation's own text and stays one.
citation_md_to_html <- function(citation) {
  # Escape ampersands. The citation has already been through
  # decode_html_entities(), so every "&" here is a literal ampersand, except in
  # the "&lt;" and "&gt;" it leaves encoded. Escaping those too put "&lt;qu&gt;"
  # on the page in place of "<qu>".
  amp <- function(x) gsub("&(?!lt;|gt;)", "&amp;", x, perl = TRUE)
  # The DOI link that format_citation_for_hugo() appends is split off, so that
  # it is the only link the reference keeps. Greedy, so that it is the last.
  parts <- regmatches(citation, regexec("^(.*)\\s<(https?://doi\\.org/.+)>\\s*$",
                                        citation, perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(sanitise_citation_body(amp(citation)))
  url <- gsub("&", "&amp;", encode_doi_url(parts[3L]), fixed = TRUE)
  paste0(sanitise_citation_body(amp(parts[2L])), " ",
         '<a href="', url, '" class="uri">', url, "</a>")
}

#' Extract the DOIs already listed in a bundle's related-references.html, plus
#' any DOIs skipped by hand in the bundle's skip.csv.
#' Handles both markdown angle-bracket format and HTML <a> tag format.
#' @param index_path Path to the bundle's related-references.html. A missing
#'   file yields no DOIs.
#' @return Lower-cased, trimmed, unique DOIs.
extract_existing_dois <- function(index_path) {
  if (!file.exists(index_path)) return(character(0))
  content <- readLines(index_path, encoding = "UTF-8", warn = FALSE)
  # Match markdown: <https://doi.org/...>
  matches1 <- regmatches(content, gregexpr("<https://doi\\.org/([^>]+)>", content))
  # Match HTML: href="https://doi.org/..."
  matches2 <- regmatches(content, gregexpr('href="https?://doi\\.org/([^"]+)"', content))
  dois <- c(unlist(matches1), unlist(matches2))
  dois <- gsub("^<https://doi\\.org/", "", dois)
  dois <- gsub(">$", "", dois)
  dois <- gsub('^href="https?://doi\\.org/', "", dois)
  dois <- decode_doi_url(gsub('"$', "", dois))

  # Also load any manually skipped DOIs from skip.csv in the related references
  # folder beside the file, under either spelling. Despite its name, refs_dir
  # here is the bundle folder.
  refs_dir <- dirname(index_path)
  refs_dirs <- c(
    file.path(refs_dir, "related references"),
    file.path(refs_dir, "related-references")
  )
  for (rd in refs_dirs) {
    skip_file <- file.path(rd, "skip.csv")
    if (file.exists(skip_file)) {
      skip_dois <- tryCatch({
        d <- read.csv(skip_file, stringsAsFactors = FALSE)
        if ("doi" %in% names(d)) d$doi else d[[1]]
      }, error = function(e) character(0))
      dois <- c(dois, skip_dois)
    }
  }

  unique(tolower(trimws(dois)))
}

#' Normalise a DOI vector while preserving its first-seen order.
normalise_doi_vector <- function(dois) {
  dois <- tolower(trimws(as.character(unlist(dois, use.names = FALSE))))
  unique(dois[!is.na(dois) & nzchar(dois)])
}

#' Read DOI candidates that a previous collection run did not finish fetching.
#' The queue sits next to the per-publication query assets so it is committed
#' with the publication and survives the next scheduled GitHub Actions run.
#' Excluded DOI values are terminal policy rejections and must not be queued or
#' re-fetched when a later Scopus search returns them again.
read_ref_collection_backlog <- function(refs_dir) {
  empty <- list(
    pending = character(0),
    excluded = character(0),
    initial_search_complete = FALSE,
    valid = TRUE
  )
  backlog_path <- file.path(refs_dir, "pending-dois.json")
  if (!file.exists(backlog_path)) return(empty)
  backlog <- tryCatch(
    jsonlite::fromJSON(backlog_path),
    error = function(e) {
      message("  Warning: could not read pending DOI backlog: ", e$message)
      list(valid = FALSE)
    }
  )
  if (is.list(backlog) && isFALSE(backlog$valid)) {
    empty$valid <- FALSE
    return(empty)
  }
  # Accept a legacy top-level DOI array if a manually created file exists.
  if (!is.list(backlog) || is.null(names(backlog))) {
    return(list(
      pending = normalise_doi_vector(backlog),
      excluded = character(0),
      initial_search_complete = length(backlog) > 0,
      valid = TRUE
    ))
  }
  list(
    pending = normalise_doi_vector(backlog$pending),
    excluded = normalise_doi_vector(backlog$excluded),
    initial_search_complete = isTRUE(backlog$initial_search_complete),
    valid = TRUE
  )
}

#' Persist DOI candidates still awaiting a citation fetch.
#' The JSON is deliberately stable (no timestamp), so an
#' unchanged backlog does not create a needless workflow commit.
write_ref_collection_backlog <- function(refs_dir, pending,
                                          excluded = character(0),
                                          initial_search_complete = FALSE) {
  desired <- list(
    pending = normalise_doi_vector(pending),
    excluded = normalise_doi_vector(excluded),
    initial_search_complete = isTRUE(initial_search_complete)
  )
  current <- read_ref_collection_backlog(refs_dir)
  if (!current$valid) {
    stop("Refusing to overwrite unreadable pending DOI backlog")
  }
  current$valid <- NULL
  if (identical(current, desired)) return(FALSE)

  backlog_path <- file.path(refs_dir, "pending-dois.json")
  json_text <- jsonlite::toJSON(desired, auto_unbox = TRUE, pretty = FALSE)
  temp_path <- tempfile(pattern = "pending-dois-", tmpdir = refs_dir,
                        fileext = ".tmp")
  writeLines(as.character(json_text), temp_path, useBytes = TRUE)
  if (!file.rename(temp_path, backlog_path)) {
    # GitHub Actions runs on Linux, where rename replaces atomically. This
    # fallback keeps local Windows runs usable when the destination is open.
    copied <- file.copy(temp_path, backlog_path, overwrite = TRUE)
    unlink(temp_path)
    if (!copied) stop("Could not write pending DOI backlog")
  }
  TRUE
}

#' Insert new citations into the standalone related-references.html file.
#' Creates the file with the full skeleton if it does not yet exist.
#' New citations are converted from markdown to HTML <p> tags.
insert_references_into_refs_html <- function(refs_html_path, new_citations) {
  if (length(new_citations) == 0) return(FALSE)

  if (!file.exists(refs_html_path)) {
    # Create the file from scratch with the standard skeleton
    new_section <- c(
      "<h2 style=\"margin-top:2rem !important;font-size:1.5rem;\">Related references</h2>",
      "",
      "<div class = 'related-references'>",
      "",
      "<div class = 'hanging-indent'>",
      ""
    )
    for (cit in new_citations) {
      new_section <- c(new_section, paste0("<p>", citation_md_to_html(cit), "</p>"), "")
    }
    new_section <- c(new_section, "</div>", "", "</div>")
    writeLines(new_section, refs_html_path, useBytes = TRUE)
    return(TRUE)
  }

  content <- readLines(refs_html_path, encoding = "UTF-8", warn = FALSE)

  # Find the hanging-indent div (handles both quote styles and attribute order)
  hanging_line <- grep("hanging-indent", content)
  hanging_line <- hanging_line[grepl("<div", content[hanging_line])]
  if (length(hanging_line) == 0) {
    message("  Warning: no hanging-indent div found in ", refs_html_path)
    return(FALSE)
  }

  # First </div> after the hanging-indent opening is where new refs go
  closing_divs <- grep("^</div>", content)
  closing_divs_after <- closing_divs[closing_divs > hanging_line[1]]
  if (length(closing_divs_after) == 0) return(FALSE)

  insert_before <- closing_divs_after[1]

  insert_lines <- character(0)
  for (cit in new_citations) {
    insert_lines <- c(insert_lines, paste0("<p>", citation_md_to_html(cit), "</p>"), "")
  }

  content <- c(
    content[1:(insert_before - 1)],
    insert_lines,
    content[insert_before:length(content)]
  )

  writeLines(content, refs_html_path, useBytes = TRUE)
  TRUE
}

# ===========================================================================
#  METADATA JSON BLOCK (embedded in related-references.html for JS to read)
# ===========================================================================

#' Read existing ref-metadata JSON from the <script> block in a bundle's
#' related-references.html.
#' @param index_path Path to the bundle's related-references.html.
#' @return A named list (DOI -> list(abstract, type, ...)), empty when the
#'   block is absent or unreadable.
read_ref_metadata <- function(index_path) {
  content <- readLines(index_path, encoding = "UTF-8", warn = FALSE)
  start <- grep('<script[^>]*class="ref-metadata"', content)
  if (length(start) == 0) return(list())

  end <- grep("</script>", content)
  end <- end[end > start[1]]
  if (length(end) == 0) return(list())

  json_lines <- content[(start[1] + 1):(end[1] - 1)]
  json_text <- paste(json_lines, collapse = "\n")
  tryCatch(
    jsonlite::fromJSON(json_text, simplifyVector = FALSE),
    error = function(e) list()
  )
}

#' Insert or update the <script class="ref-metadata"> JSON block in a bundle's
#' related-references.html. The block goes inside the
#' <div class="related-references"> div but *after* the citations, immediately
#' before the section's closing tag.
#'
#' Position matters for how the page loads. The block reaches 7.9 MB on the
#' largest publication, some 78% of that page, and while it sat at the top of
#' the section a reader's browser had to tokenise every byte of it before it
#' reached the first citation. Measured on the thesis page, the citations
#' finished parsing at 249 ms with the block first and at 102 ms with it last,
#' and over a real connection the gap is however long it takes to fetch 2.6 MB
#' of gzipped JSON rather than milliseconds. The reader's JavaScript finds the
#' block by class, so moving it costs nothing.
#'
#' The site build keeps the block out of the page:
#' layouts/partials/related-references.html publishes it beside the page as
#' related-references.json and leaves the element empty, with the file's
#' address in data-src. Position therefore matters only where the block is
#' still inlined. The partial finds the block with the pattern that
#' scripts/prune_reference_abstracts.py uses, so a change to the tag written
#' below needs matching in both.
#' @param index_path Path to the bundle's related-references.html, rewritten in
#'   place.
#' @param metadata Named list (DOI -> entry) to store. An empty list writes
#'   nothing.
#' @return TRUE when the file was written, FALSE otherwise.
write_ref_metadata <- function(index_path, metadata) {
  if (length(metadata) == 0) return(FALSE)

  content <- readLines(index_path, encoding = "UTF-8", warn = FALSE)

  # Remove existing metadata block if present, along with any blank lines that
  # immediately surrounded it. Without this the padding below accumulated a
  # fresh pair of blank lines on every run.
  start <- grep('<script[^>]*class="ref-metadata"', content)
  if (length(start) > 0) {
    end <- grep("</script>", content)
    end <- end[end > start[1]]
    if (length(end) > 0) {
      first <- start[1]
      last <- end[1]
      while (first > 1 && !nzchar(trimws(content[first - 1]))) first <- first - 1
      while (last < length(content) && !nzchar(trimws(content[last + 1]))) last <- last + 1
      content <- content[-(first:last)]
    }
  }

  # The section must exist before anything is written into it.
  if (length(grep("related-references", content)) == 0) return(FALSE)

  # Convert metadata to compact JSON
  json_text <- jsonlite::toJSON(metadata, auto_unbox = TRUE, pretty = FALSE)

  insert_lines <- c(
    "",
    '<script type="application/json" class="ref-metadata">',
    as.character(json_text),
    "</script>",
    ""
  )

  # Insert before the last closing tag, which ends the related-references div;
  # the one before it ends the hanging-indent div holding the citations.
  close_divs <- grep("^\\s*</div>\\s*$", content)
  insert_at <- if (length(close_divs) > 0) close_divs[length(close_divs)] - 1 else length(content)
  if (insert_at < 0) insert_at <- 0

  head_lines <- if (insert_at > 0) content[1:insert_at] else character(0)
  tail_lines <- if (insert_at < length(content)) content[(insert_at + 1):length(content)] else character(0)
  content <- c(head_lines, insert_lines, tail_lines)

  writeLines(content, index_path, useBytes = TRUE)
  TRUE
}

# ===========================================================================
#  SCOPUS QUERY JSON BLOCK (embedded for JS viewer)
# ===========================================================================

#' Decide whether the <script class="scopus-queries"> block in a bundle's
#' related-references.html needs writing for the query this run searched with.
#'
#' Only the query is compared. An auto-generated query's period ends in the
#' current year, so comparing periods would rewrite every such block each
#' January and reset its collection date although the query had not changed.
#' @param index_path Path to the bundle's related-references.html.
#' @param query The Scopus query string used on this run.
#' @return "absent" when the file has no block, "current" when the stored query
#'   matches `query`, "changed" when a readable block holds a different query or
#'   none, and "unreadable" when a block is there but cannot be parsed.
scopus_queries_status <- function(index_path, query) {
  content <- readLines(index_path, encoding = "UTF-8", warn = FALSE)
  start <- grep('<script[^>]*class="scopus-queries"', content)
  if (length(start) == 0) return("absent")
  end <- grep("</script>", content)
  end <- end[end > start[1]]
  # write_scopus_queries() removes an old block up to the first closing tag
  # after its opening one. If this block were collapsed onto a single line,
  # that tag would belong to the ref-metadata block at the foot of the file,
  # and every citation in between would go with it. Rewriting is therefore
  # allowed only when what lies between the tags parses as JSON.
  if (length(end) == 0 || end[1] - start[1] < 2) return("unreadable")
  stored <- tryCatch(
    jsonlite::fromJSON(paste(content[(start[1] + 1):(end[1] - 1)], collapse = "\n"),
                       simplifyVector = FALSE),
    error = function(e) NULL
  )
  if (!is.list(stored)) return("unreadable")
  # Exact [[ ]] indexing, since $ partial-matches names.
  stored_query <- stored[["query"]]
  if (is.character(stored_query) && length(stored_query) == 1L &&
      identical(enc2utf8(stored_query), enc2utf8(query))) {
    "current"
  } else {
    "changed"
  }
}

#' Insert or update the <script class="scopus-queries"> JSON block in a bundle's
#' related-references.html, just inside the <div class="related-references">
#' section.
#' @param index_path Path to the bundle's related-references.html, rewritten in
#'   place.
#' @param query The Scopus query string.
#' @param query_source "script" when the query came from the bundle's related
#'   references R script, "auto" when it was built from the page's front matter.
#' @param search_period A "YYYY-YYYY" string or a vector of years.
#' @param script_path Repository path the viewer links to as the collection
#'   script, or NULL to omit the link.
#' @param date_collected Date recorded as the collection date.
#' @return TRUE when the file was written, FALSE when it has no
#'   related-references section.
write_scopus_queries <- function(index_path, query, query_source,
                                 search_period, script_path = NULL,
                                 date_collected = Sys.Date()) {
  content <- readLines(index_path, encoding = "UTF-8", warn = FALSE)

  # Remove existing block if present, along with the blank lines that surrounded
  # it. The padding added below was never removed, so each run left two more
  # blank lines behind; one file had reached a run of 393.
  start <- grep('<script[^>]*class="scopus-queries"', content)
  if (length(start) > 0) {
    end <- grep("</script>", content)
    end <- end[end > start[1]]
    if (length(end) > 0) {
      first <- start[1]
      last <- end[1]
      while (first > 1 && !nzchar(trimws(content[first - 1]))) first <- first - 1
      while (last < length(content) && !nzchar(trimws(content[last + 1]))) last <- last + 1
      content <- content[-(first:last)]
    }
  }

  # Find insertion point: right after <div class = 'related-references'>
  related_div <- grep("related-references", content)
  if (length(related_div) == 0) return(FALSE)

  period_str <- if (is.character(search_period) && grepl("-", search_period)) {
    search_period
  } else {
    sp <- as.integer(search_period)
    paste0(min(sp), "-", max(sp))
  }
  info <- list(
    source  = query_source,
    query   = query,
    period  = period_str,
    collected = as.character(date_collected)
  )
  if (!is.null(script_path)) info$scriptPath <- script_path
  json_text <- jsonlite::toJSON(info, auto_unbox = TRUE, pretty = FALSE)

  insert_lines <- c(
    "",
    '<script type="application/json" class="scopus-queries">',
    as.character(json_text),
    "</script>",
    ""
  )

  insert_at <- related_div[1]
  tail_lines <- if (insert_at < length(content)) content[(insert_at + 1):length(content)] else character(0)
  content <- c(
    content[1:insert_at],
    insert_lines,
    tail_lines
  )

  writeLines(content, index_path, useBytes = TRUE)
  TRUE
}

# ===========================================================================
#  MAIN
# ===========================================================================

current_year <- as.integer(format(Sys.Date(), "%Y"))
any_changes <- FALSE

# Global time budget, counted from the start of this script. The ten minutes
# it leaves inside the collect job's 355-minute timeout must also cover the
# setup steps that run first and the lint pass after the loop. A job cancelled
# at the timeout skips the change check and artifact upload that follow this
# script, and so persists nothing.
run_start_time <- proc.time()[["elapsed"]]
TIME_BUDGET_SECS <- 345 * 60  # 345 minutes (job timeout is 355 min)

time_remaining <- function() {
  TIME_BUDGET_SECS - (proc.time()[["elapsed"]] - run_start_time)
}

# Maximum number of DOIs to backfill metadata for in a single run.  Broad-topic
# publications can accumulate thousands of related references; backfilling them
# all in one job risks exceeding the time budget, and a job that is cancelled
# part-way persists nothing (its file changes are never uploaded).  Capping the
# work per run spreads the one-time catch-up over successive scheduled runs
# while keeping each run comfortably inside its budget.  Once the backlog is
# cleared, steady-state runs only backfill the handful of newly added DOIs, so
# the cap rarely binds again.
BACKFILL_CAP <- 400L

# ---- CLI argument: optional --pub NAME to process a single bundle ----
args <- commandArgs(trailingOnly = TRUE)
single_pub <- NULL
if ("--pub" %in% args) {
  idx <- which(args == "--pub")
  if (length(idx) > 1) {
    stop("--pub was given more than once. Pass a single bundle name.")
  }
  pub_arg <- if (idx < length(args)) args[idx + 1] else NA_character_
  # A missing name used to leave single_pub NULL, and the script then collected
  # for every bundle. An empty string or a following flag (--pub --lint-only)
  # counts as a missing name too.
  if (is.na(pub_arg) || !nzchar(trimws(pub_arg)) || startsWith(pub_arg, "--")) {
    stop("--pub needs a bundle name, as in --pub NAME or --pub software/NAME.")
  }
  single_pub <- pub_arg
  cat("Single-bundle mode:", single_pub, "\n")
}

pub_dirs <- list_bundle_dirs()

# Filter to a single bundle if requested. A bare folder name is looked up in
# both sections, and SECTION/NAME selects one of them. The workflow always
# passes the qualified form: a package can have a publication and a software
# page under the same folder name, and once both carry related references a
# bare name would stop both of their scheduled jobs.
if (!is.null(single_pub)) {
  bundle_ids <- file.path(basename(dirname(pub_dirs)), basename(pub_dirs))
  matched <- if (grepl("/", single_pub, fixed = TRUE)) {
    bundle_ids == single_pub
  } else {
    basename(pub_dirs) == single_pub
  }
  pub_dirs <- pub_dirs[matched]
  if (length(pub_dirs) == 0) {
    stop("Bundle not found: ", single_pub, ". A software page is collected ",
         "only once it has a related-references.html or a related references folder.")
  }
  if (length(pub_dirs) > 1) {
    stop("Bundle name is ambiguous: ", single_pub, " exists as ",
         paste(bundle_ids[matched], collapse = " and "),
         ". Pass one of those instead.")
  }
}

if (lint_only) pub_dirs <- character(0)

cat("Processing", length(pub_dirs), "bundle folder(s)\n")

for (pub_dir in pub_dirs) {

  pub_name <- basename(pub_dir)
  cat("\n=== Processing:", pub_name, "===\n")

  # Check global time budget before starting a new publication
  if (time_remaining() < 120) {
    cat("  Time budget nearly exhausted (",
        round(time_remaining()), "s left). Stopping.\n")
    break
  }

  # ---- Find index file ----
  index_path <- find_index_file(pub_dir)
  if (is.null(index_path)) {
    cat("  Skipping: no index file found\n")
    next
  }

  fm <- read_frontmatter(index_path)
  if (length(fm) == 0) {
    cat("  Skipping: could not parse frontmatter\n")
    next
  }

  # ---- Standalone related-references.html (single source of truth for refs) ----
  refs_html_path <- find_refs_html_file(pub_dir)

  # ---- Determine related-references directory ----
  refs_dir <- find_refs_dir(pub_dir)

  # ---- Determine query ----
  query <- extract_query_from_script(refs_dir)
  query_source <- "script"

  if (is.null(query)) {
    query <- build_auto_query(fm)
    query_source <- "auto"
  }

  if (is.null(query)) {
    cat("  Skipping: no DOI or title available to build a query\n")
    next
  }

  cat("  Query source:", query_source, "\n")

  # ---- Determine search period ----
  search_period <- NULL
  if (query_source == "script") {
    search_period <- extract_period_from_script(refs_dir)
  }
  if (is.null(search_period)) {
    pub_year <- tryCatch(
      as.integer(substr(as.character(fm$date), 1, 4)),
      error = function(e) NULL
    )
    if (is.null(pub_year) || is.na(pub_year)) pub_year <- current_year - 1
    # Ensure at least a 7-year search window
    search_start <- min(pub_year, current_year - 6L)
    search_period <- search_start:current_year
  }

  cat("  Search period:", min(search_period), "-", max(search_period), "\n")

  # ---- Create refs dir if needed ----
  if (!dir.exists(refs_dir)) dir.create(refs_dir, recursive = TRUE)

  # ---- Existing DOIs (dedup) ----
  existing_dois <- extract_existing_dois(refs_html_path)
  cat("  Existing DOIs in related-references.html:", length(existing_dois), "\n")

  # ---- Pending DOI backlog ----
  # A long first collection can find far more candidates than the job has time
  # to fetch. Keep those DOI values durably so the next scheduled run resumes
  # them instead of narrowing its search window and losing the older tail.
  backlog_path <- file.path(refs_dir, "pending-dois.json")
  backlog_exists <- file.exists(backlog_path)
  backlog <- read_ref_collection_backlog(refs_dir)
  if (!backlog$valid) {
    cat("  Skipping: pending DOI backlog is unreadable and was left untouched\n")
    next
  }
  excluded_dois <- backlog$excluded
  excluded_dois <- excluded_dois[!excluded_dois %in% existing_dois]
  pending_dois <- backlog$pending
  pending_dois <- pending_dois[!pending_dois %in%
    unique(c(existing_dois, excluded_dois))]
  if (length(pending_dois) > 0) {
    cat("  Pending DOI backlog:", length(pending_dois), "DOIs\n")
  }

  # ---- Run Scopus search ----
  # Citation HTML is the durable list state and pending-dois.json records an
  # unfinished fetch batch. This avoids timestamped Scopus snapshots while
  # still allowing a time-limited run to continue collecting later.
  initial_search_complete <- isTRUE(backlog$initial_search_complete) ||
    length(existing_dois) > 0L
  is_first_run <- !initial_search_complete

  # On subsequent runs, use a rolling 3-year lookback window so that
  # 2024/2025 papers not captured on the first run (due to Scopus relevance
  # sorting) are picked up in future runs, while still searching ahead to
  # catch newly published work.
  run_period <- search_period
  if (!is_first_run) {
    run_start <- current_year - 2L   # rolling 3-year lookback
    run_end   <- current_year + 1L
    # Never go before the original search start
    run_start <- max(run_start, min(search_period))
    if (run_start > run_end) run_start <- run_end
    run_period <- run_start:run_end
    cat("  Narrowed run period:", min(run_period), "-", max(run_period), "\n")
  }

  scopus_result <- tryCatch({
    cat(if (is_first_run) "  Initial Scopus search\n" else
      "  Rolling Scopus search\n")
    list(dois = search_scopus_dois(query, run_period), succeeded = TRUE)
  }, error = function(e) {
    cat("  Scopus search error:", e$message, "\n")
    list(dois = character(0), succeeded = FALSE)
  })
  scopus_dois <- scopus_result$dois

  if (length(scopus_dois) == 0) {
    cat("  No DOIs returned from Scopus\n")
    scopus_dois <- character(0)
  }

  # ---- Build the fetch queue ----
  # Existing backlog candidates stay first so the initial full-period search
  # is completely harvested across runs. Fresh rolling-search candidates are
  # then appended for newly published work. Stored citations and manual skips
  # and prior terminal exclusions are excluded before the queue is persisted.
  scopus_dois <- normalise_doi_vector(scopus_dois)
  known_dois <- unique(c(existing_dois, excluded_dois))
  scopus_dois <- scopus_dois[!scopus_dois %in% known_dois]
  new_dois <- unique(c(pending_dois, scopus_dois))
  initial_search_complete <- initial_search_complete ||
    (is_first_run && isTRUE(scopus_result$succeeded))
  persist_backlog <- backlog_exists || length(new_dois) > 0 ||
    length(excluded_dois) > 0 ||
    (initial_search_complete && length(existing_dois) == 0L)
  if (persist_backlog && write_ref_collection_backlog(
    refs_dir, new_dois, excluded_dois, initial_search_complete
  )) {
    any_changes <- TRUE
    cat("  Saved", length(new_dois), "DOIs for resumable collection\n")
  }
  cat("  DOIs awaiting citation fetch:", length(new_dois), "\n")

  # ---- Fetch APA 7 citations and CrossRef metadata for new DOIs ----
  new_citations <- character(0)
  new_metadata <- list()
  discarded_dois <- character(0)
  citation_dois <- character(0)
  inserted_dois <- character(0)
  for (doi in new_dois) {
    if (time_remaining() < 90) {
      cat("  Time budget low (", round(time_remaining()), "s). Stopping new-DOI fetches.\n")
      break
    }
    cat("  Fetching:", doi, "\n")
    # Fetch metadata first so we can check language before fetching the citation
    meta <- get_crossref_metadata(doi)
    # Skip non-English papers: check CrossRef language tag, then title characters
    cr_lang <- meta$language
    if (!is.null(cr_lang) && !grepl("^en", cr_lang, ignore.case = TRUE)) {
      cat("    Skipping: non-English language tag (", cr_lang, ")\n")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    # Skip non-paper CrossRef types that lack meaningful citation metadata
    non_paper_types <- c("component", "dataset", "peer-review", "grant",
                         "report-component", "other")
    if (!is.null(meta$type) && tolower(meta$type) %in% non_paper_types) {
      cat("    Skipping: CrossRef type '", meta$type, "' is not a citable paper\n", sep = "")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    # Skip retracted papers
    if (isTRUE(meta$retracted)) {
      cat("    Skipping: paper has been retracted\n")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    # Skip self-citation (DOI matches this publication's own DOI)
    pub_doi <- tolower(trimws(fm$doi %||% ""))
    if (nchar(pub_doi) > 0 && tolower(trimws(doi)) == pub_doi) {
      cat("    Skipping: self-citation\n")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    # Skip future publication years (data entry errors in CrossRef)
    py <- meta$pub_year
    if (length(py) == 1L && !is.na(py) && py > current_year + 1L) {
      cat("    Skipping: publication year", meta$pub_year, "is implausibly far in the future\n")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    cit <- get_apa7_citation(doi)
    if (!is.null(cit) && contains_non_latin_script(cit)) {
      cat("    Skipping: non-Latin script detected in citation\n")
      discarded_dois <- c(discarded_dois, doi)
      next
    }
    fmt <- format_citation_for_hugo(cit, doi, meta[["type"]])
    if (!is.null(fmt)) {
      new_citations <- c(new_citations, fmt)
      citation_dois <- c(citation_dois, doi)
    } else {
      cat("    Warning: citation unavailable\n")
    }
    # Store metadata (abstract + type + dateAdded) for the JS UI
    entry <- list()
    if (!is.null(meta$abstract)) entry$abstract <- meta$abstract
    if (!is.null(meta$type)) entry$type <- meta$type
    entry$dateAdded <- format(Sys.Date(), "%Y-%m-%d")
    new_metadata[[doi]] <- entry
    Sys.sleep(0.5)
  }

  # ---- Sort & insert new citations ----
  if (length(new_citations) > 0) {
    new_citations <- sort(new_citations)
    cat("  Inserting", length(new_citations), "citations into related-references.html\n")
    if (insert_references_into_refs_html(refs_html_path, new_citations)) {
      any_changes <- TRUE
      inserted_dois <- citation_dois
      cat("  Done\n")
    } else {
      cat("  Failed to update related-references.html\n")
    }
  }

  # Keep candidates until their citation was durably inserted. Deliberately
  # rejected items are removed too; transient citation failures remain queued
  # for a later retry instead of being silently lost.
  resolved_dois <- unique(c(discarded_dois, inserted_dois))
  remaining_dois <- new_dois[!new_dois %in% resolved_dois]
  excluded_dois <- unique(c(excluded_dois, discarded_dois))
  # Only write a final state when this publication already has, or this run
  # created, resumable state. Established lists with no candidates should not
  # acquire an empty sidecar merely because the scheduled action ran.
  if (persist_backlog && write_ref_collection_backlog(
    refs_dir, remaining_dois, excluded_dois, initial_search_complete
  )) {
    any_changes <- TRUE
    cat("  Pending DOI backlog now:", length(remaining_dois), "DOIs\n")
  }

  # A bundle collected for the first time, such as a software page that so far
  # has only its related references folder, gets related-references.html from
  # the first citations inserted above. Until then there is nothing to backfill
  # or embed a query in, and the reads below would stop the run on the missing
  # file.
  if (!file.exists(refs_html_path)) {
    cat("  No related-references.html yet: skipping metadata and query embedding\n")
    next
  }

  # ---- Backfill metadata for existing DOIs without metadata ----
  # Bounded, resumable backfill. Broad-topic publications can have thousands of
  # related references — far more than can be processed in one job — so each run
  # backfills at most BACKFILL_CAP DOIs and records an entry for every DOI it
  # touches. The "missing metadata" backlog therefore shrinks monotonically
  # across successive scheduled runs until it is exhausted. (A cancelled step
  # uploads nothing, so the only durable progress is a run that finishes and
  # commits; the cap keeps every run inside its time budget.) The JS UI still
  # fetches abstracts on demand for any DOI not yet backfilled.
  existing_metadata <- read_ref_metadata(refs_html_path)
  all_dois <- extract_existing_dois(refs_html_path)

  # DOIs completely missing from the metadata block. Highest priority: writing
  # any entry here is what lets a DOI leave the backlog permanently.
  dois_missing_meta <- setdiff(all_dois, tolower(names(existing_metadata)))
  # DOIs present in metadata but still lacking an abstract. Retried only a
  # bounded number of times so that papers with no abstract available anywhere
  # stop being re-queried on every run (which would otherwise keep the backlog
  # permanently non-empty and starve the DOIs further down the list).
  MAX_ABSTRACT_ATTEMPTS <- 3L
  # An entry marked abstractPruned had its abstract deliberately dropped by
  # scripts/prune_reference_abstracts.py because the reference ranks too low to
  # be worth shipping; the reader fetches it on demand instead. Without this
  # guard the backfill would read the missing abstract as a gap, fetch it from
  # CrossRef again and undo the pruning on the next scheduled run.
  #
  # Index with [["..."]] rather than $. R's $ partial-matches, so on an entry
  # that carries abstractAttempts but no abstract, e$abstract returned the
  # attempt count instead of NULL. That read as "already has an abstract", so a
  # DOI was retried once and then dropped out of this set for good, and
  # MAX_ABSTRACT_ATTEMPTS never came into play.
  dois_missing_abstract <- Filter(
    function(d) {
      e <- existing_metadata[[d]]
      is.null(e[["abstract"]]) &&
        !isTRUE(e[["abstractPruned"]]) &&
        (as.integer(e[["abstractAttempts"]] %||% 0L) < MAX_ABSTRACT_ATTEMPTS)
    },
    tolower(names(existing_metadata))
  )
  # New-entry DOIs first, then abstract retries.
  dois_to_backfill <- unique(c(dois_missing_meta, dois_missing_abstract))

  if (length(dois_to_backfill) > 0 && time_remaining() > 60) {
    # Two independent caps: a hard per-run count (BACKFILL_CAP) that bounds the
    # work regardless of nominal time left, and a time-based cap as a secondary
    # guard (~3s per DOI, leaving 60s for file writes).
    time_cap <- max(1L, as.integer((time_remaining() - 60) / 3))
    n_to_fill <- min(length(dois_to_backfill), time_cap, BACKFILL_CAP)
    n_deferred <- length(dois_to_backfill) - n_to_fill
    cat("  Backfilling metadata for", n_to_fill, "of",
        length(dois_to_backfill), "DOIs (",
        length(dois_missing_meta), "new,",
        length(dois_missing_abstract), "missing abstract);",
        n_deferred, "deferred to later runs\n")
    n_done <- 0L
    for (doi in dois_to_backfill[seq_len(n_to_fill)]) {
      if (time_remaining() < 60) {
        cat("  Time budget low (", round(time_remaining()), "s). Stopping backfill.\n")
        break
      }
      meta <- get_crossref_metadata(doi)
      entry <- existing_metadata[[doi]] %||% list()
      if (!is.null(meta$abstract)) entry$abstract <- meta$abstract
      if (!is.null(meta$type)) entry$type <- meta$type
      # Count an abstract-retry attempt when none could be obtained, so that
      # genuinely abstract-less papers eventually drop out of the retry set.
      # Exact indexing again: entry$abstract would partial-match the counter
      # this branch maintains, so it never incremented past one.
      if (is.null(entry[["abstract"]])) {
        entry$abstractAttempts <- as.integer(entry[["abstractAttempts"]] %||% 0L) + 1L
      }
      # Stamp every touched DOI so it leaves the "missing metadata" backlog even
      # when neither an abstract nor a type could be retrieved. This guarantees
      # forward progress: without it, a DOI that CrossRef cannot resolve would be
      # retried on every future run and block the rest of the backlog.
      entry$backfilled <- format(Sys.Date(), "%Y-%m-%d")
      new_metadata[[doi]] <- entry
      n_done <- n_done + 1L
      if (n_done %% 50L == 0L) {
        cat("    ...", n_done, "of", n_to_fill, "backfilled (",
            round(time_remaining()), "s left)\n")
      }
      Sys.sleep(0.5)
    }
  } else if (length(dois_to_backfill) > 0) {
    cat("  Skipping backfill (time budget low:", round(time_remaining()), "s left)\n")
  }

  # ---- Write metadata JSON block (new + backfilled) ----
  if (length(new_metadata) > 0) {
    merged_metadata <- modifyList(existing_metadata, new_metadata)
    write_ref_metadata(refs_html_path, merged_metadata)
    any_changes <- TRUE
    cat("  Updated metadata for", length(new_metadata), "DOIs\n")
  }

  # Embed Scopus query info for the JS viewer, and rewrite it when the query
  # has changed. The block used to be written only when absent, so once a
  # script had been edited, the viewer went on showing the query as it was
  # first embedded. One page displayed 2 titles while its script searched 19.
  sp <- "scripts/collect_related_references.R"
  query_status <- scopus_queries_status(refs_html_path, query)
  if (query_status %in% c("absent", "changed")) {
    write_scopus_queries(refs_html_path, query, query_source, search_period,
                         script_path = sp)
    any_changes <- TRUE
    cat(if (query_status == "absent") "  Embedded Scopus query info\n" else
      "  Updated Scopus query info: the query has changed\n")
  } else if (query_status == "unreadable") {
    cat("  Warning: scopus-queries block could not be parsed and was left untouched\n")
  }
}

# ===========================================================================
#  APA 7 LETTER CASE
# ===========================================================================
#
# CrossRef returns whatever case the publisher deposited, so about a third of
# titles arrive in Title Case where APA 7 requires sentence case. Whether a
# capitalised word is a proper noun cannot be decided from the word alone, so
# each word's case is learned from the abstracts already stored in the
# ref-metadata blocks: running prose in which "English" and "Bayesian" are
# always capitalised while "memory" and "processing" almost never are. Titles
# are not used as evidence, since rewriting them would feed the next run's
# lexicon. A title is rewritten only when every capitalised word in it is
# confidently classified, so one unrecognised word leaves the title untouched.

CASE_MIN_COUNT    <- 5     # attestations required before a word is judged
CASE_LOWER_SHARE  <- 0.95  # lowercase share above which a word is a common word
CASE_PROPER_SHARE <- 0.25  # lowercase share below which a word is a proper noun
# Titles cluster at either end of this measure, with a sparse band between
# roughly 0.3 and 0.65, so the threshold sits in the valley.
CASE_TITLE_SHARE  <- 0.65

APA_HYPHENS  <- "[-\u2010\u2011\u2012\u2013\u2014]"
APA_SENT_END <- "[:?!.\u2014\u2013]['\"\u2019\u201d)]?$"
# A word whose case can be judged: one capital followed by lower case. Acronyms,
# camel case and anything carrying digits fall outside it and are left alone.
APA_PLAIN_WORD <- "^[[:upper:]][[:lower:]'\u2019]+$"

#' Tokenise running prose, dropping the positions where English capitalises
#' whatever the word is: sentence-initial, structured-abstract headings
#' ("Methods:"), and enumerated labels ("Study 1", "Experiment 2").
prose_tokens <- function(text) {
  parts <- strsplit(text, "\\s+")[[1]]
  n <- length(parts)
  if (n < 2) return(character(0))
  keep <- rep(TRUE, n)
  keep[1] <- FALSE
  after_stop <- which(grepl(APA_SENT_END, parts, perl = TRUE)) + 1
  keep[after_stop[after_stop <= n]] <- FALSE
  keep[grepl(":$", parts)] <- FALSE
  keep[grepl("^[(\\[]?[0-9]", c(parts[-1], ""), perl = TRUE)] <- FALSE
  words <- gsub("^[^[:alpha:]]+|[^[:alpha:]'\u2019-]+$", "", parts[keep], perl = TRUE)
  words[nchar(words) >= 3 & grepl("^[[:alpha:]]", words, perl = TRUE)]
}

#' Learn which words are ordinary common words and which are proper nouns.
#' Returns two environments used as sets, so that lookup stays O(1) across the
#' tens of thousands of words checked per run.
build_case_lexicon <- function(refs_files) {
  as_set <- function(x) {
    x <- x[nzchar(x)]
    e <- new.env(hash = TRUE, parent = emptyenv(), size = max(29L, length(x)))
    for (w in x) assign(w, TRUE, envir = e)
    e
  }
  empty <- list(safe = as_set(character(0)), proper = as_set(character(0)))

  abstracts <- unlist(lapply(refs_files, function(f) {
    unlist(lapply(read_ref_metadata(f), function(m) m$abstract %||% NULL))
  }))
  if (length(abstracts) == 0) return(empty)

  tokens <- unlist(lapply(abstracts, prose_tokens))
  if (length(tokens) == 0) return(empty)

  lower <- tolower(tokens)
  total <- table(lower)
  lc    <- table(lower[!grepl("^[[:upper:]]", tokens, perl = TRUE)])
  words <- names(total)
  n_total <- as.numeric(total[words])
  n_lower <- as.numeric(ifelse(words %in% names(lc), lc[words], 0))
  share <- n_lower / n_total

  list(
    safe   = as_set(words[n_lower >= CASE_MIN_COUNT & share >= CASE_LOWER_SHARE]),
    proper = as_set(words[n_total >= CASE_MIN_COUNT & share <= CASE_PROPER_SHARE])
  )
}

classify_word <- function(word, lex) {
  w <- tolower(word)
  if (exists(w, envir = lex$safe, inherits = FALSE)) {
    "safe"
  } else if (exists(w, envir = lex$proper, inherits = FALSE)) {
    "proper"
  } else {
    "unknown"
  }
}

#' Share of a title's content words that carry a capital, ignoring positions
#' where APA 7 requires one anyway. NA when the title is too short to judge.
title_case_share <- function(title) {
  parts <- strsplit(title, "\\s+")[[1]]
  if (length(parts) < 2) return(NA_real_)
  keep <- rep(TRUE, length(parts))
  keep[1] <- FALSE
  after_stop <- which(grepl(APA_SENT_END, parts, perl = TRUE)) + 1
  keep[after_stop[after_stop <= length(parts)]] <- FALSE
  words <- gsub("[^[:alpha:]'\u2019-]", "", parts[keep], perl = TRUE)
  words <- words[nchar(words) >= 3]
  if (length(words) < 4) return(NA_real_)
  mean(grepl("^[[:upper:]]", words, perl = TRUE))
}

#' Rewrite a Title Cased title in APA 7 sentence case. Reports whether every
#' capitalised word could be classified; an incomplete result must be discarded
#' rather than used, since a half-converted title is worse than none.
apa_sentence_case <- function(title, lex) {
  words <- strsplit(title, " ", fixed = TRUE)[[1]]
  if (length(words) < 2) return(list(text = title, complete = FALSE))

  out <- words
  complete <- TRUE
  # CrossRef occasionally prefixes a title with a chapter number, which must not
  # be mistaken for the first word.
  first_word <- which(grepl("[[:alpha:]]", words, perl = TRUE))[1]
  if (is.na(first_word)) return(list(text = title, complete = FALSE))

  for (i in seq_along(words)) {
    word <- words[i]
    core <- gsub("^[^[:alpha:]]+|[^[:alpha:]'\u2019]+$", "", word, perl = TRUE)
    if (!nzchar(core)) next
    segments <- strsplit(core, APA_HYPHENS, perl = TRUE)[[1]]
    separators <- regmatches(core, gregexpr(APA_HYPHENS, core, perl = TRUE))[[1]]
    if (any(!nzchar(segments)) || length(separators) != length(segments) - 1L) next

    # The word opening the title or a new sentence keeps its capital, but the
    # rest of a hyphenated compound does not: "Self-report", not "Self-Report".
    at_start <- i <= first_word || grepl(APA_SENT_END, words[i - 1L], perl = TRUE)
    idx <- if (at_start) seq_along(segments)[-1] else seq_along(segments)
    if (!length(idx)) next

    judged <- grepl(APA_PLAIN_WORD, segments[idx], perl = TRUE)
    # Acronyms, camel case and anything carrying digits are left alone, and do
    # not count against the title: "fMRI" and "COVID-19" are already correct.
    if (!all(judged | grepl("^[[:lower:]]", segments[idx], perl = TRUE))) next

    classes <- vapply(segments[idx][judged], classify_word, character(1),
                      lex = lex, USE.NAMES = FALSE)
    if (any(classes == "unknown")) { complete <- FALSE; next }
    demote <- idx[judged][classes == "safe"]
    if (!length(demote)) next

    segments[demote] <- tolower(segments[demote])
    new_core <- paste0(segments, c(separators, ""), collapse = "")
    out[i] <- sub(core, new_core, word, fixed = TRUE)
  }
  list(text = paste(out, collapse = " "), complete = complete)
}

# The title is the span between the year and the italicised container, which is
# the only boundary that can be located reliably. Lines without it are skipped.
APA_TITLE_PATTERN <- "^(<p[^>]*>.*?\\(\\d{4}[a-z]?\\)\\.\\s+)(.*?)(<em>.*)$"

fix_title_case_in_line <- function(ln, lex) {
  if (!grepl(APA_TITLE_PATTERN, ln, perl = TRUE)) return(ln)
  prefix <- sub(APA_TITLE_PATTERN, "\\1", ln, perl = TRUE)
  span   <- sub(APA_TITLE_PATTERN, "\\2", ln, perl = TRUE)
  suffix <- sub(APA_TITLE_PATTERN, "\\3", ln, perl = TRUE)

  # In an edited-book reference the span runs past the title into the editor
  # field ("... . In B. Editor (Ed.), "), which is not sentence cased.
  editor_at <- regexpr("\\.\\s+In\\s+[A-Z]", span, perl = TRUE)
  editor_tail <- ""
  if (editor_at > 0) {
    editor_tail <- substring(span, editor_at)
    span <- substring(span, 1, editor_at - 1)
  }
  trail <- regmatches(span, regexpr("\\s*$", span))
  span <- substring(span, 1, nchar(span) - nchar(trail))

  # A title deposited wholly in capitals carries no case information to recover.
  if (!nzchar(span) || !grepl("[[:lower:]]", span, perl = TRUE)) return(ln)
  share <- title_case_share(span)
  if (is.na(share) || share < CASE_TITLE_SHARE) return(ln)

  result <- apa_sentence_case(span, lex)
  if (!result$complete || identical(result$text, span)) return(ln)
  paste0(prefix, result$text, trail, editor_tail, suffix)
}

# Work types whose italicised span is the work's own title rather than a
# periodical name. Proceedings are excluded: APA 7 sets them in sentence case
# only when published as a book, and the deposit does not say which.
APA_BOOK_TYPES <- c("book", "book-chapter", "edited-book", "monograph",
                    "reference-book", "dissertation", "report")

#' Apply sentence case to the italicised title of a book or chapter container.
#' A journal name stays in title case, so this runs only on the types above.
fix_container_case_in_line <- function(ln, lex, type) {
  if (!type %in% APA_BOOK_TYPES || !grepl("<em>", ln, fixed = TRUE)) return(ln)
  prefix <- sub("^(.*?<em>).*$", "\\1", ln, perl = TRUE)
  span   <- sub("^.*?<em>(.*?)</em>.*$", "\\1", ln, perl = TRUE)
  suffix <- sub("^.*?<em>.*?(</em>.*)$", "\\1", ln, perl = TRUE)

  # A second italic span straight after the first is the volume number of a
  # periodical, so the deposited type is wrong and the span is a journal name.
  if (grepl("^</em>,\\s*<em>", suffix, perl = TRUE)) return(ln)
  if (!nzchar(span) || !grepl("[[:lower:]]", span, perl = TRUE)) return(ln)

  share <- title_case_share(span)
  if (is.na(share) || share < CASE_TITLE_SHARE) return(ln)
  result <- apa_sentence_case(span, lex)
  if (!result$complete || identical(result$text, span)) return(ln)
  paste0(prefix, result$text, suffix)
}

# Author fields are occasionally deposited wholly in capitals.
APA_AUTHOR_PATTERN <- "^(<p[^>]*>)(.*?)(\\s*\\(\\d{4}[a-z]?\\).*)$"
APA_UPPER <- "A-Z\u00C0-\u00D6\u00D8-\u00DE"

fix_author_case_in_line <- function(ln) {
  if (!grepl(APA_AUTHOR_PATTERN, ln, perl = TRUE)) return(ln)
  prefix  <- sub(APA_AUTHOR_PATTERN, "\\1", ln, perl = TRUE)
  authors <- sub(APA_AUTHOR_PATTERN, "\\2", ln, perl = TRUE)
  suffix  <- sub(APA_AUTHOR_PATTERN, "\\3", ln, perl = TRUE)

  letters_only <- gsub("&amp;|[^A-Za-z]", "", authors)
  if (nchar(letters_only) < 2 || grepl("[a-z]", letters_only)) return(ln)

  # Only ASCII and Latin-1 names are recased; case mapping is locale dependent
  # for scripts such as Turkish, where lowercasing "I" is ambiguous.
  eligible <- paste0("^[", APA_UPPER, "'\u2019-]{2,}[,.]?$")
  recase <- function(w) {
    if (!grepl(eligible, w, perl = TRUE)) return(w)
    core <- sub("[,.]+$", "", w)
    punct <- substring(w, nchar(core) + 1)
    parts <- strsplit(core, "(?<=['\u2019-])", perl = TRUE)[[1]]
    parts <- vapply(parts, function(p) sub("^(.)(.*)$", "\\1\\L\\2", p, perl = TRUE),
                    character(1), USE.NAMES = FALSE)
    out <- paste0(parts, collapse = "")
    paste0(sub("^Mc([a-z])", "Mc\\U\\1", out, perl = TRUE), punct)
  }
  words <- strsplit(authors, " ", fixed = TRUE)[[1]]
  paste0(prefix, paste(vapply(words, recase, character(1), USE.NAMES = FALSE),
                       collapse = " "), suffix)
}

#' Older collectors stored CrossRef's and DataCite's <i> as it came. The reader
#' treats <i> and <em> alike, skipping any line that holds either, so a pair is
#' only renamed. A stray half, which the browser ignores, is dropped.
rename_raw_italics <- function(x) {
  x <- gsub("<i>(.*?)</i>", "<em>\\1</em>", x, ignore.case = TRUE, perl = TRUE)
  gsub("</?i>", "", x, ignore.case = TRUE, perl = TRUE)
}

#' Repair the CrossRef markup in one reference line (lint rule 12). Only the
#' text before the DOI link is read, and the link is kept as it is.
#'
#' A line that gains italics loses the reader's, because applyApaItalics() in
#' static/js/related-references.js passes over any line that already has an
#' <em> or <i>, so its container and volume are italicised here. Container
#' italics already on the line come off first: a title that ran into its
#' container sits inside them, and its new <em> would nest. <i> counts as
#' italics on both sides, so renaming it never re-italicises a line: on the
#' DataCite lines that hold it, the last fallback would take a publisher
#' ("Zenodo") or an issue title for the container. Such a line only gains
#' container italics where its tail is plainly "Container, 12..." and the
#' reader never italicised it, because the <i> was elsewhere in the title.
#' @param type The reference's CrossRef type, passed on to add_apa_italics().
fix_markup_in_line <- function(ln, type = NULL) {
  parts <- regmatches(ln, regexec(
    "^(\\s*<p[^>]*>)(.*?)((?:\\s*<a\\s[^>]*>[^<]*</a>)?\\s*(?:</p>)?\\s*)$",
    ln, perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(ln)
  body <- parts[3L]
  had_i <- grepl("</?i>", body, ignore.case = TRUE, perl = TRUE)
  fixed <- rename_raw_italics(normalise_crossref_markup(body, amp = "&amp;"))
  if (identical(fixed, body)) return(ln)
  count_it <- function(x) {
    lengths(regmatches(x, gregexpr("<(?:em|i)>", x, perl = TRUE, ignore.case = TRUE)))
  }
  stop_mark <- regmatches(body, regexpr("\\.?\\s*$", body, perl = TRUE))
  if (count_it(fixed) > count_it(body)) {
    core <- rename_raw_italics(substr(body, 1L, nchar(body) - nchar(stop_mark)))
    fixed <- normalise_crossref_markup(strip_apa_italics(core), amp = "&amp;")
    fixed <- paste0(add_apa_italics(fixed, type = type), stop_mark)
  } else if (had_i) {
    core <- substr(fixed, 1L, nchar(fixed) - nchar(stop_mark))
    # The tail is taken with sub() first: one pattern for the whole check
    # backtracks badly on long lines.
    tail <- sub("^.*\\.\\s+", "", core, perl = TRUE)
    if (!identical(tail, core) && grepl("^[^<>]+,\\s*\\d[^<>]*$", tail, perl = TRUE)) {
      ital <- add_apa_italics(core, type = type)
      if (grepl("</em>,\\s*(?:<em>)?\\d", ital, perl = TRUE)) fixed <- paste0(ital, stop_mark)
    }
  }
  paste0(parts[2L], fixed, parts[4L])
}

#' Remove the empty author slots in one reference line (lint rule 13); see
#' repair_empty_author_slots().
fix_author_slots_in_line <- function(ln) {
  parts <- regmatches(ln, regexec("^(\\s*<p[^>]*>)(.*)$", ln, perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(ln)
  paste0(parts[2L], repair_empty_author_slots(parts[3L]))
}

#' Correct the container italics that older runs wrote over too much (lint
#' rule 14): a title ending in "?", which has no full stop after it ("<em>Is
#' it? Journal</em>, <em>3</em>"), and an issue with no volume ("<em>Rusin,
#' (70)</em>, 214-231"). The line is italicised afresh, and the result is kept
#' only when the text is unchanged and each tag that moved is a container's
#' opening tag moving right past text that ends in "?" or its closing tag
#' moving left past ", (70)". A line whose italics differ in any other way is
#' left as it is.
#' @param type The reference's CrossRef type: without a volume or pages, the
#'   text after a "?" is a container only for a work that sits in one.
fix_container_italics_in_line <- function(ln, type = NULL) {
  if (!grepl("\\?['\"\u2019\u201d]?\\s[^<]*</em>|,\\s*\\(\\d[^)]*\\)</em>", ln, perl = TRUE)) {
    return(ln)
  }
  parts <- regmatches(ln, regexec(
    "^(\\s*<p[^>]*>)(.*?)((?:\\s*<a\\s[^>]*>[^<]*</a>)?\\s*(?:</p>)?\\s*)$",
    ln, perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(ln)
  body <- parts[3L]
  stop_mark <- regmatches(body, regexpr("\\.?\\s*$", body, perl = TRUE))
  core <- substr(body, 1L, nchar(body) - nchar(stop_mark))
  plain <- strip_apa_italics(core)
  if (identical(plain, core)) return(ln)
  redone <- add_apa_italics(plain, type = type)
  if (identical(redone, core)) return(ln)
  # Each <em> and </em> with its position in the text without them.
  tags_at <- function(x) {
    hits <- gregexpr("</?em>", x, perl = TRUE)[[1L]]
    if (hits[1L] == -1L) return(list(tag = character(0), at = integer(0)))
    tag <- regmatches(x, list(hits))[[1L]]
    list(tag = tag, at = as.integer(hits) - c(0L, cumsum(nchar(tag))[-length(tag)]))
  }
  text <- gsub("</?em>", "", core, perl = TRUE)
  if (!identical(gsub("</?em>", "", redone, perl = TRUE), text)) return(ln)
  was <- tags_at(core)
  now <- tags_at(redone)
  if (!identical(was$tag, now$tag)) return(ln)
  for (k in which(was$at != now$at)) {
    if (was$tag[k] == "<em>") {
      past <- substr(text, was$at[k], now$at[k] - 1L)
      ok <- now$at[k] > was$at[k] && grepl("\\?['\"\u2019\u201d]?\\s+$", past, perl = TRUE)
    } else {
      past <- substr(text, now$at[k], was$at[k] - 1L)
      ok <- now$at[k] < was$at[k] && grepl("^,\\s*\\(\\d[^)]*\\)$", past, perl = TRUE)
    }
    if (!ok) return(ln)
  }
  paste0(parts[2L], redone, stop_mark, parts[4L])
}

#' Take an archive name off a stored reference (lint rule 16) and give back
#' what it displaced. Older runs kept the name that CrossRef's APA formatter
#' prints last (see CROSSREF_ARCHIVES). The reader then left the container
#' roman, or the collector italicised the name in its place
#' ('1-15. <em>CLOCKSS</em>.'), and one run took the full stop before it too
#' ('The FASEB Journal, 37(11) https://doi.org/...'). A line left with no
#' italics is italicised as format_citation_for_hugo() would italicise it,
#' but only when it is part of a journal, proceedings or book, or its type is
#' 'other' or not known (in the collection, chapters of handbooks). The
#' last part of a whole book is its series ('Revisiting Modality. Issues in
#' Hispanic and Lusophone Linguistics'), which add_apa_italics() would
#' italicise in place of the title, and rule 9 would then put the series name
#' in sentence case.
#' Only the text before the first link is read, since a few lines hold the
#' DOI link twice.
#' @param type The reference's CrossRef type, passed on to add_apa_italics().
fix_archive_label_in_line <- function(ln, type = NULL) {
  at <- regexpr("\\s*<a\\s", ln, perl = TRUE)
  if (at == -1L) return(ln)
  parts <- regmatches(ln, regexec("^(\\s*<p[^>]*>)(.*)$", substr(ln, 1L, at - 1L),
                                  perl = TRUE))[[1L]]
  if (length(parts) == 0L) return(ln)
  body <- parts[3L]
  fixed <- sub(paste0("\\.\\s*(?:<em>)?", ARCHIVE_LABEL, "(?:</em>)?\\.?\\s*$"), ".",
               body, perl = TRUE)
  # A reference ends in a full stop before its DOI, or in the '?' or '!' of its title.
  fixed <- sub("([\\p{L}\\p{N})])$", "\\1.", fixed, perl = TRUE)
  if (identical(fixed, body)) return(ln)
  type <- if (length(type) == 1L && !is.na(type)) tolower(type) else ""
  container_known <- type %in% c("journal-article", "proceedings-article",
                                 "book-chapter", "other", "")
  if (container_known && !grepl("<(?:em|i)>", fixed, ignore.case = TRUE, perl = TRUE)) {
    fixed <- paste0(add_apa_italics(sub("\\.$", "", fixed), type = type), ".")
  }
  paste0(parts[2L], fixed, substring(ln, at))
}

# ===========================================================================
#  LINT EXISTING REFERENCES
#  Re-scan every related-references.html in both sections for known bad
#  patterns and fix in place.
# ===========================================================================

cat("\n=== Linting existing references ===\n")

lint_files <- list_refs_html_files()

# Built once from every bundle's abstracts, so that a word's case is judged
# against the whole corpus rather than against one page's topic.
case_lexicon <- build_case_lexicon(lint_files)
cat("Case lexicon:", length(ls(case_lexicon$safe)), "common words,",
    length(ls(case_lexicon$proper)), "proper nouns\n")

for (lf in lint_files) {
  lines <- readLines(lf, encoding = "UTF-8", warn = FALSE)
  changed_lint <- FALSE

  # Strip leading <p> tags to expose raw citation text for author-field checks.
  # All citation lines in related-references.html are wrapped in <p>...</p>.
  inner <- sub("^<p[^>]*>\\s*", "", lines)

  # The removal rules below (2-5) only ever apply to actual citation paragraphs
  # (lines beginning with <p>). The file also holds <script> blocks — the
  # ref-metadata and scopus-queries JSON — whose single content line can
  # coincidentally match a citation pattern (e.g. an embedded abstract that
  # contains a "https://doi.org/..." URL). Guarding every removal with
  # is_citation_line() prevents the lint pass from silently deleting the
  # metadata JSON, which would otherwise wipe every backfilled abstract on each
  # run — the reason metadata never persisted for broad-topic publications.
  is_citation_line <- function(x) grepl("^\\s*<p[^>]*>", x, perl = TRUE)

  # 0. Re-join a citation written across several lines.
  #    Citations used to arrive from CrossRef with newlines inside them (see
  #    fold_citation_lines), and writeLines() then wrote one citation as several
  #    lines: a <p> with no </p>, followed by the rest on bare continuation
  #    lines. Rule 7 below deleted those continuations, taking the end of the
  #    citation -- including the DOI that identifies it -- with them.
  #    Joining first means every rule after this one sees a whole citation, and
  #    leaves rule 7 nothing legitimate to remove. New citations no longer
  #    arrive split; this is the repair path for files already written, and a
  #    guard should any future source split one again.
  n_lines <- length(lines)
  # Preallocated: these files run to tens of thousands of lines and grow every
  # scheduled run, and appending with c() would copy the whole vector each time.
  joined <- character(n_lines)
  n_out <- 0L
  in_script_join <- FALSE
  i <- 1L
  while (i <= n_lines) {
    ln <- lines[i]
    stripped <- trimws(ln)
    if (grepl("^<script", stripped)) in_script_join <- TRUE
    if (grepl("^</script", stripped)) in_script_join <- FALSE
    open_p <- !in_script_join &&
      grepl("^\\s*<p[^>]*>", ln, perl = TRUE) &&
      !grepl("</p>\\s*$", ln, perl = TRUE)
    if (!open_p) {
      n_out <- n_out + 1L
      joined[n_out] <- ln
      i <- i + 1L
      next
    }
    # Absorb the lines that continue this paragraph. A blank line or a block
    # tag ends it: those separate references, and crossing one would fuse two
    # citations into a single false reference.
    acc <- trimws(ln, which = "right")
    j <- i + 1L
    while (j <= n_lines) {
      nxt <- trimws(lines[j])
      if (nchar(nxt) == 0L) break
      if (grepl("^<(?:p[^>]*>|h[1-6]|div|/div|/p>|script|/script|!)", nxt, perl = TRUE)) break
      acc <- paste0(acc, " ", nxt)
      j <- j + 1L
      if (grepl("</p>$", acc, perl = TRUE)) break
    }
    acc <- fold_citation_lines(acc)
    if (!grepl("</p>\\s*$", acc, perl = TRUE)) acc <- paste0(acc, "</p>")
    n_out <- n_out + 1L
    joined[n_out] <- acc
    i <- j
  }
  joined <- joined[seq_len(n_out)]
  if (!identical(joined, lines)) {
    changed_lint <- TRUE
    lines <- joined
    # Rules 2-4 read this alongside `lines`, so rebuild it against the joined text.
    inner <- sub("^<p[^>]*>\\s*", "", lines)
  }

  # 1. Remove duplicate plain DOI URL when a hyperlinked DOI already exists.
  #    Handles both orderings:
  #    a) bare DOI preceding the <a href> link
  #    b) bare DOI following a </a> close-tag (already linked)
  new_lines <- gsub(
    "\\s+https?://doi\\.org/[^\"<>\\s]+\\.?\\s+(<a\\s)",
    " \\1",
    lines,
    ignore.case = TRUE,
    perl = TRUE
  )
  new_lines <- gsub(
    "(</a>)(\\.?\\s+)https?://doi\\.org/[^\"<>\\s]+\\.?",
    "\\1\\2",
    new_lines,
    ignore.case = TRUE,
    perl = TRUE
  )
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 13. Remove the empty author slots CrossRef leaves for organisation-only
  #     authors ("<p>, Rezanova, Z. I., ..., &amp; . (2024)"); see
  #     repair_empty_author_slots(). Numbered after the rules already in place,
  #     but run before rule 3: a line made only of empty slots becomes
  #     "<p>(2024)...", which rule 3 must remove in the same run, or a second
  #     run would change the file again.
  slot_hint <- "^\\s*<p[^>]*>\\s*,|,\\s*&(?:amp;)*\\s*\\.\\s*\\("
  todo <- which(is_citation_line(lines) & grepl(slot_hint, lines, perl = TRUE))
  new_lines <- lines
  new_lines[todo] <- vapply(lines[todo], fix_author_slots_in_line, character(1L),
                            USE.NAMES = FALSE)
  if (any(new_lines != lines)) {
    changed_lint <- TRUE
    lines <- new_lines
    # Rules 2-4 read this alongside `lines`.
    inner <- sub("^<p[^>]*>\\s*", "", lines)
  }

  # 2. Remove ahead-of-print placeholders: lines where volume/issue is "0(0)".
  keep <- !(is_citation_line(lines) & grepl(",\\s*0\\s*\\(0\\)", lines, perl = TRUE))
  if (any(!keep)) { changed_lint <- TRUE }
  lines  <- lines[keep]
  inner  <- inner[keep]

  # 3. Remove citations with no author: citation text (after <p>) starts with
  #    "(" followed by a year or "N.d." and the line contains a DOI link.
  keep <- !(is_citation_line(lines) &
              grepl("^\\s*\\(([0-9]|N\\.d\\.)", inner, perl = TRUE) &
              grepl("https://doi.org/", lines, fixed = TRUE))
  if (any(!keep)) { changed_lint <- TRUE }
  lines  <- lines[keep]
  inner  <- inner[keep]

  # 4. Remove citations where the title occupies the author field (CrossRef artefact).
  #    Valid APA author fields have either personal initials (", J.") or are
  #    institutional names that end with "." and contain no "?" or ":".
  pre_year_lint <- sub("\\(\\d{4}.*", "", inner, perl = TRUE)
  has_personal_lint      <- grepl(",\\s*[A-Z]\\.", pre_year_lint, perl = TRUE)
  has_institutional_lint <- grepl("\\.\\s*$", pre_year_lint) & !grepl("[?:]", pre_year_lint)
  keep <- !(is_citation_line(lines) &
              grepl("https://doi.org/", lines, fixed = TRUE) &
              !has_personal_lint & !has_institutional_lint)
  if (any(!keep)) { changed_lint <- TRUE }
  lines  <- lines[keep]
  inner  <- inner[keep]

  # 5. Remove duplicate references within the same file (keep first occurrence).
  #    DOI URLs in HTML appear as href="https://doi.org/..." — exclude quote/angle chars.
  #    Use substr + attr to keep the result aligned with `lines` (regmatches drops
  #    non-matching elements, which would misalign the index). Only citation
  #    paragraphs participate; <script>/JSON lines are ignored so an abstract's
  #    embedded DOI can neither be removed nor evict a real citation's DOI.
  #
  #    A citation with no DOI falls back to its own text. Truncation used to
  #    remove the DOI, which sits at the end of the line, and a reference with
  #    no DOI is invisible both here and to extract_existing_dois() — so the
  #    collector re-added it on every run and nothing removed the copy. One
  #    reference had accumulated 88 of them.
  m_doi <- regexpr("https://doi\\.org/[^\"<>\\s]+", lines, perl = TRUE)
  doi_hits <- tolower(ifelse(
    is_citation_line(lines) & m_doi > 0L,
    substr(lines, m_doi, m_doi + attr(m_doi, "match.length") - 1L),
    NA_character_
  ))
  text_keys <- ifelse(
    is_citation_line(lines) & is.na(doi_hits),
    paste0("text:", tolower(trimws(sub("</p>\\s*$", "", inner, perl = TRUE)))),
    NA_character_
  )
  seen_refs <- character(0)
  keep <- vapply(seq_along(lines), function(i) {
    d <- if (is.na(doi_hits[i])) text_keys[i] else doi_hits[i]
    if (is.na(d) || nchar(d) == 0L) return(TRUE)
    if (d %in% seen_refs) return(FALSE)
    seen_refs <<- c(seen_refs, d)
    TRUE
  }, logical(1))
  if (any(!keep)) { changed_lint <- TRUE }
  lines <- lines[keep]

  # 6. Close unclosed <em> tags within <p> reference lines.
  #    CrossRef sometimes returns titles with an <em> that is never closed (e.g.
  #    when the title is truncated mid-word, or when <scp> tags are mixed in).
  #    For every line starting with <p>, count open vs close <em> tags; if there
  #    is a deficit, insert the missing </em> closers just before </p>.
  fix_em_line <- function(ln) {
    if (!grepl("^\\s*<p[^>]*>", ln, perl = TRUE)) return(ln)
    n_open  <- lengths(regmatches(ln, gregexpr("<em>",  ln, fixed = TRUE)))
    n_close <- lengths(regmatches(ln, gregexpr("</em>", ln, fixed = TRUE)))
    deficit <- n_open - n_close
    if (deficit <= 0L) return(ln)
    closers <- strrep("</em>", deficit)
    if (grepl("</p>\\s*$", ln, perl = TRUE)) {
      # Insert before the closing </p>
      gsub("</p>\\s*$", paste0(closers, "</p>"), ln, perl = TRUE)
    } else {
      # No </p> — append closers and add </p>
      paste0(trimws(ln, which = "right"), closers, "</p>")
    }
  }
  new_lines <- vapply(lines, fix_em_line, character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 7. Remove orphan inline-tag lines (e.g. "<scp>CEOs</scp>") that appear
  #    between <p> reference lines.  These arise when CrossRef returns a title
  #    split across lines with a <scp> small-caps tag for an acronym; the R
  #    pandoc pipeline writes the continuation on a bare line without a <p>
  #    wrapper, leaving an unattached fragment.  We keep only lines that are
  #    either (a) empty/whitespace, (b) start with a recognised block tag
  #    (<p>, <h2>, <div>, </div>, <script>, </script>, <!), or (c) are the
  #    JSON / JS content that sits inside a <script> block.
  in_script <- FALSE
  keep_orphan <- vapply(lines, function(ln) {
    stripped <- trimws(ln)
    if (grepl("^<script", stripped)) { in_script <<- TRUE;  return(TRUE) }
    if (grepl("^</script", stripped)) { in_script <<- FALSE; return(TRUE) }
    if (in_script) return(TRUE)
    if (nchar(stripped) == 0L) return(TRUE)
    if (grepl("^<(?:p[^>]*>|h[1-6]|div|/div|/p>|!)", stripped, perl = TRUE)) return(TRUE)
    # Rule 0 has already attached every continuation it could reach, so what
    # survives to here is a fragment no open <p> claimed. Delete it only when
    # it is the bare markup this rule was written for. A line carrying real
    # text is the tail of a citation, and deleting those is what destroyed 113
    # references across the site: keep it, and say so, because a visibly
    # malformed page can be repaired and a silently shortened one cannot.
    text_only <- trimws(gsub("<[^>]*>", "", stripped))
    if (nchar(text_only) > 60L) {
      cat("  Warning: orphan text kept in", basename(dirname(lf)), "-",
          substr(text_only, 1L, 80L), "\n")
      return(TRUE)
    }
    FALSE
  }, logical(1L), USE.NAMES = FALSE)
  if (any(!keep_orphan)) { changed_lint <- TRUE }
  lines <- lines[keep_orphan]

  # 8. Repair double-escaped HTML entities in reference lines. CrossRef deposits
  #    container titles pre-escaped and its APA formatter title-cases the entity
  #    name, so "&" arrived as "&Amp;" and was escaped again on insertion,
  #    leaving the page showing "&Amp;" instead of "&". decode_html_entities()
  #    returns "<" and ">" as "&lt;" and "&gt;", so a stored "&amp;#60;img"
  #    becomes text, not a tag.
  fix_entities_line <- function(ln) {
    if (!is_citation_line(ln)) return(ln)
    out <- ln
    # Escaping is occasionally layered more than once, and gsub does not rescan
    # its own output, so collapse repeatedly until the line settles.
    for (pass in seq_len(5L)) {
      collapsed <- gsub("&amp;amp;", "&amp;", out, perl = TRUE, ignore.case = TRUE)
      if (identical(collapsed, out)) break
      out <- collapsed
    }
    refs <- gregexpr("&amp;#[xX]?[0-9A-Fa-f]+;", out, perl = TRUE)
    regmatches(out, refs) <- lapply(regmatches(out, refs), function(hits) {
      decode_html_entities(sub("^&amp;", "&", hits))
    })
    out
  }
  new_lines <- vapply(lines, fix_entities_line, character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # Each reference's CrossRef type, which rules 12, 14 and 9 read.
  ref_types <- vapply(read_ref_metadata(lf),
                      function(m) as.character(m$type %||% "")[1], character(1L))
  names(ref_types) <- tolower(names(ref_types))
  type_of <- function(ln) {
    doi <- if (grepl('href="https?://doi\\.org/', ln, perl = TRUE)) {
      tolower(decode_doi_url(sub('^.*href="https?://doi\\.org/([^"]+)".*$', "\\1", ln,
                                 perl = TRUE)))
    } else ""
    hit <- match(doi, names(ref_types))
    if (is.na(hit)) "" else ref_types[[hit]]
  }

  # 16. Take off the archive name that CrossRef's formatter prints last ('...,
  #     1-20. Portico.'), and restore the full stop and the container italics
  #     it displaced; see fix_archive_label_in_line(). Numbered after the rules
  #     already in place, but run before rule 12, which would italicise the
  #     name as the container, and before rule 9, which finds a title only up
  #     to the container's italics.
  label_hint <- paste0(ARCHIVE_LABEL, "(?:</em>)?\\.?\\s*<a\\s|[\\p{L}\\p{N})]\\s*<a\\s")
  todo <- which(is_citation_line(lines) & grepl(label_hint, lines, perl = TRUE))
  new_lines <- lines
  new_lines[todo] <- vapply(lines[todo], function(ln) fix_archive_label_in_line(ln, type_of(ln)),
                            character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 12. Repair the inline markup that CrossRef passes through as text: escaped
  #     italics ("&lt;i&gt;", "&Lt;I&gt;"), <scp> and <break/> wrappers, LaTeX
  #     and misused quote marks, and rename the raw <i> older collectors kept.
  #     normalise_crossref_markup() does the work, and the collector runs it
  #     on every new citation too; fix_markup_in_line() writes the italics a
  #     line needs once its title has an <em>. Numbered after the rules
  #     already in place, but run before rule 9, which judges a title by its
  #     capitals and must see the repaired title, or a second run would change
  #     the line again. <script> blocks are never read.
  markup_hint <- paste0("(?i)&(?:amp;)*lt;/?[a-z]|</?(?:scp|break|br|i)\\b|\\\\|",
                        "\\$[a-z]\\$|[\u2018\u201d`\u00b4]")
  todo <- which(is_citation_line(lines) & grepl(markup_hint, lines, perl = TRUE))
  new_lines <- lines
  new_lines[todo] <- vapply(lines[todo], function(ln) fix_markup_in_line(ln, type_of(ln)),
                            character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 14. Take container italics off a title ending in "?" and off an issue with
  #     no volume, which older runs italicised with the container; see
  #     fix_container_italics_in_line(). Run before rule 9 for the same reason
  #     as rule 12: only once the title is out of the italics can rule 9 read
  #     it.
  todo <- which(is_citation_line(lines) &
                  grepl("\\?['\"\u2019\u201d]?\\s[^<]*</em>|,\\s*\\(\\d[^)]*\\)</em>",
                        lines, perl = TRUE))
  new_lines <- lines
  new_lines[todo] <- vapply(lines[todo],
                            function(ln) fix_container_italics_in_line(ln, type_of(ln)),
                            character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 9. Convert Title Cased titles to APA 7 sentence case, leaving any title
  #    containing a word the corpus cannot classify exactly as deposited.
  new_lines <- vapply(lines, function(ln) {
    if (!is_citation_line(ln)) return(ln)
    ln <- fix_title_case_in_line(ln, case_lexicon)
    fix_container_case_in_line(ln, case_lexicon, type_of(ln))
  }, character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 10. Recase author fields deposited wholly in capitals ("BYBEE, J.").
  new_lines <- vapply(lines, function(ln) {
    if (!is_citation_line(ln)) return(ln)
    fix_author_case_in_line(ln)
  }, character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 11. Typeset the ASCII dashes that older citations carry ("1013--1032",
  #     "Body--object", "---"). They were written for a Markdown typographer,
  #     but this file is inlined into the page as raw HTML, so no typographer
  #     ever reads it and they reached readers as typed. Tags and URLs are
  #     left alone, because some DOIs contain "--" (10.18260/1-2--57145).
  fix_dashes_line <- function(ln) {
    if (!is_citation_line(ln) || !grepl("--", ln, fixed = TRUE)) return(ln)
    guarded <- gregexpr("<[^>]*>|https?://[^\\s<\"]+", ln, perl = TRUE)
    kept <- regmatches(ln, guarded)[[1L]]
    text <- regmatches(ln, guarded, invert = TRUE)[[1L]]
    text <- gsub("---", "—", text, fixed = TRUE)
    text <- gsub("--", "–", text, fixed = TRUE)
    out <- text[1L]
    for (k in seq_along(kept)) out <- paste0(out, kept[k], text[k + 1L])
    out
  }
  new_lines <- vapply(lines, fix_dashes_line, character(1L), USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  # 15. Keep third-party markup inert: a reference line may hold only <p>, its
  #     DOI link and bare em, strong, sub and sup, and any other tag becomes
  #     text (see sanitise_citation_line). Run last, so that nothing a rule
  #     above decodes reaches the page as markup. The <script> blocks are
  #     passed over explicitly as well as by is_citation_line().
  in_script <- FALSE
  outside_script <- vapply(lines, function(ln) {
    stripped <- trimws(ln)
    if (grepl("^<script", stripped)) in_script <<- TRUE
    inside <- in_script
    if (grepl("</script>\\s*$", stripped)) in_script <<- FALSE
    !inside
  }, logical(1L), USE.NAMES = FALSE)
  todo <- which(is_citation_line(lines) & outside_script)
  new_lines <- lines
  new_lines[todo] <- vapply(lines[todo], sanitise_citation_line, character(1L),
                            USE.NAMES = FALSE)
  if (any(new_lines != lines)) { changed_lint <- TRUE }
  lines <- new_lines

  if (changed_lint) {
    writeLines(lines, lf, useBytes = TRUE)
    any_changes <- TRUE
    cat("  Linted:", basename(dirname(lf)), "\n")
  }
}

cat("\n=== Finished ===\n")
if (any_changes) {
  cat("Changes were made — ready to commit.\n")
} else {
  cat("No changes to commit.\n")
}
