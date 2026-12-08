#!/usr/bin/env Rscript
#
# repair_abstract_markup.R
#
# Repair the markup defects in abstracts already stored in each bundle's
# related-references.html.
#
# The collector now cleans every abstract it fetches with
# clean_abstract_markup(), but abstracts stored before that keep what older
# collectors left in them, and the lint pass cannot reach them, because it
# never touches the <script> metadata block (see is_citation_line() in
# scripts/collect_related_references.R). The defects, as the reader shows them:
#
#   - escaped tags shown as text: "<b><i>Introduction:</i></b> Exposure ..."
#   - words run together where a block tag was removed without a space:
#     "connectivity.MethodsWe utilized", "BackgroundTreatment development"
#   - a literal backslash-n from a deposit's own escaping: "velocità\ne"
#   - LaTeX left as text: "\r{ho}=0.88" for rho, "Focali\-zam-se"
#   - the deposit's indentation, kept in plain-text abstracts: not seen by
#     readers, but it bloats the page's metadata and makes the reader fold it
#     at every page load
#   - with --refetch, words an older collector ran together when it removed
#     italic tags with the whitespace around them ("polysemy oftundmadiffer",
#     "(teadma‘to know’,aru saama‘to understand’)"), and formulas stored twice,
#     as TeX and as MathML text ("$$N_T$$ N T"). Neither can be repaired from
#     the stored text, so the abstract is fetched from Crossref again and
#     cleaned as the collector now cleans it.
#
# Every repair is guarded: it is kept only when the reader would see the same
# letters before and after, so that only spacing, markup and escapes change. A
# re-fetched abstract may also drop a stored formula's TeX copy.
#
# Only the affected abstract values are rewritten, in place, inside the
# one-line JSON. Every other byte of each file stays as it was, including the
# key order, the "<\/" escapes and the line endings, and the rewritten line
# must parse to exactly the expected metadata before the file is written.
#
# Usage, from the repository root:
#   Rscript scripts/repair_abstract_markup.R                      # report only
#   Rscript scripts/repair_abstract_markup.R --apply              # rewrite the files
#   Rscript scripts/repair_abstract_markup.R --refetch --apply    # also re-fetch
#
# Run it after `git pull --rebase`: the scheduled collector rewrites these
# blocks, and an entry whose stored value has changed since it was read is
# skipped, not overwritten.

suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
apply_changes <- "--apply" %in% args
refetch_on <- "--refetch" %in% args

# Use the collector's own cleaner, so a repaired abstract is the one a fresh
# collection would store. Only top-level function definitions are evaluated;
# the collector's body would otherwise run a full collection.
collector <- "scripts/collect_related_references.R"
if (!file.exists(collector)) {
  stop("Run this from the repository root: ", collector, " not found")
}
for (expr in parse(text = paste(
  readLines(collector, encoding = "UTF-8", warn = FALSE), collapse = "\n"))) {
  if (is.call(expr) && as.character(expr[[1]])[1] %in% c("<-", "=") &&
      length(expr) == 3L && is.call(expr[[3]]) &&
      as.character(expr[[3]][[1]])[1] == "function") {
    eval(expr, envir = globalenv())
  }
}

UA <- "RelatedRefs/1.0 (+https://pablobernabeu.github.io)"

# ---------------------------------------------------------------------------
#  What the reader sees
# ---------------------------------------------------------------------------

#' The text the reader would show for a stored abstract, closely enough to
#' compare two versions: tags out, entities decoded, whitespace folded.
reader_text <- function(x) {
  x <- gsub("<[^>]+>", "", x, perl = TRUE)
  for (pass in 1:5) {
    before <- x
    hits <- gregexpr("&#[xX]?[0-9A-Fa-f]+;", x, perl = TRUE)
    regmatches(x, hits) <- lapply(regmatches(x, hits), function(h) {
      vapply(h, function(e) {
        d <- gsub("^&#|;$", "", e)
        code <- if (grepl("^[xX]", d)) strtoi(sub("^[xX]", "", d), 16L) else suppressWarnings(as.integer(d))
        if (is.na(code) || code <= 0) e else intToUtf8(code)
      }, character(1), USE.NAMES = FALSE)
    })
    named <- c(lt = "<", gt = ">", quot = "\"", apos = "'", nbsp = "\u00A0",
               ndash = "\u2013", mdash = "\u2014", lsquo = "\u2018", rsquo = "\u2019",
               ldquo = "\u201C", rdquo = "\u201D", hellip = "\u2026", amp = "&")
    for (nm in names(named)) x <- gsub(paste0("&", nm, ";"), named[[nm]], x, ignore.case = TRUE)
    if (identical(x, before)) break
  }
  trimws(gsub("\\s+", " ", x, perl = TRUE))
}

ws_free <- function(x) gsub("\\s+", "", x, perl = TRUE)

#' The letters a reader sees, without tag-shaped strings and without spacing.
#' Two versions with the same letters differ only in markup and spacing.
letters_seen <- function(x) {
  ws_free(gsub("</?[A-Za-z][\\w:.-]*(?:\\s[^<>]*)?/?>", "", reader_text(x), perl = TRUE))
}

# ---------------------------------------------------------------------------
#  Repairs. Each returns the new abstract, or NULL when it does not apply or
#  its guard fails.
# ---------------------------------------------------------------------------

#' Section headings that a block tag kept apart before an older collector
#' removed it, as a list of alternatives, inside a function for the same
#' reason the collector keeps its tables in functions.
heading_words <- function(start = FALSE) {
  words <- c("Background", "Methods?", "Results?", "Conclusions?", "Objectives?",
             "Aims?", "Discussion", "Design", "Participants", "Setting", "Purpose",
             "Introduction", "Findings", "Implications", "Limitations",
             "Significance", "Measures", "Interventions?", "Originality",
             "Approach", "Context", "Importance")
  if (start) {
    words <- c(words, "BACKGROUND", "OBJECTIVES?", "PURPOSE", "INTRODUCTION",
               "SUMMARY", "Summary")
  }
  paste0("(?:", paste(words, collapse = "|"), ")")
}

#' In this order: the markup repair compares the letters a reader sees, so the
#' repairs that change letters ("\n", LaTeX) must have run first.
repairs <- list(
  # A literal backslash-n, where the abstract holds no TeX it could belong to.
  newline = function(old) {
    if (!escaped_newlines(old)) return(NULL)
    new <- gsub(" {2,}", " ", gsub("(?:&#13;)?\\\\n", " ", old, perl = TRUE))
    if (!identical(ws_free(gsub("(?:&#13;)?\\\\n", "", old, perl = TRUE)), ws_free(new))) {
      return(NULL)
    }
    new
  },
  # LaTeX outside maths: "\r{ho}", "\-", "\slash".
  latex = function(old) {
    if (!grepl("\\", old, fixed = TRUE)) return(NULL)
    new <- decode_latex_text(old, plain = TRUE)
    if (identical(new, old)) NULL else new
  },
  # Escaped tags shown as text, and raw tags whose removal runs words together.
  markup = function(old) {
    if (!grepl(paste0("(?i)&(?:amp;)*lt;/?(?:jats:)?(?:p|sec|title|label|caption|",
                      "list|list-item|disp-quote|break|br|div|h[1-6]|table|tr|td|",
                      "th|i|em|b|strong|sub|sup|scp|sc|u|span)\\b|",
                      "</?(?:(?:jats|mml):[A-Za-z]|p|br|break|div|span|h[1-6]|i|em|",
                      "b|strong|sub|sup|u|sc|scp|italic|bold|underline|tex|title|",
                      "sec|uri|inf)\\b"),
               old, perl = TRUE)) return(NULL)
    new <- clean_abstract_markup(old)
    if (identical(reader_text(new), reader_text(old))) return(NULL)
    if (!identical(letters_seen(new), letters_seen(old))) return(NULL)
    new
  },
  # A heading run into the sentences either side of it. Only spaces are
  # inserted, and only between a sentence end and a capitalised word.
  headings = function(old) {
    new <- gsub(paste0("(?<=[\\p{Ll}\\d%)\\]][.?!])(", heading_words(), ")(:?)",
                       "(?=\\p{Lu}\\p{Ll})"), " \\1\\2 ", old, perl = TRUE)
    new <- sub(paste0("^((?:Abstract|ABSTRACT)[:.]?\\s*)?(", heading_words(TRUE), ")(:?)",
                      "(?=\\p{Lu}\\p{Ll})"), "\\1\\2\\3 ", new, perl = TRUE)
    if (identical(new, old) || !identical(ws_free(new), ws_free(old))) return(NULL)
    new
  },
  # The indentation an older collector kept from the deposit, and the space it
  # left inside brackets and before commas, folded as clean_abstract_markup()
  # folds them. Only in plain text: with no tag, entity, TeX or backslash, the
  # reader's own folding is the last thing to touch the text, so what it shows
  # cannot change, while the page's metadata gets smaller and the reader skips
  # the folding.
  spacing = function(old) {
    if (grepl("[<&\\\\$]", old, perl = TRUE)) return(NULL)
    new <- gsub("[ \t\n\v\f\r]+", " ", old, perl = TRUE)
    new <- gsub("([(\\[]) ", "\\1", new, perl = TRUE)
    new <- gsub(" ([,;)\\]])", "\\1", new, perl = TRUE)
    new <- gsub("^ | $", "", new, perl = TRUE)
    if (identical(new, old)) NULL else new
  }
)

#' Abstracts whose stored text shows what only a re-fetch can repair: a word
#' run into a gloss in quotes ("teadma‘to know’"), a closing quote run into
#' the next word ("’,aru"), or a formula stored as TeX and again as text.
needs_refetch <- function(old) {
  grepl("\\p{Ll}{2}[\u2018\u201C]\\p{Ll}[^\u2018\u2019\u201C\u201D]{0,40}[\u2019\u201D]|[\u2019\u201D],\\p{Ll}|\\$\\$",
        old, perl = TRUE)
}

#' Fetch the abstract again and clean it as the collector now does. Kept only
#' when the reader would see the same letters, apart from a TeX copy of a
#' formula that is now dropped.
refetch <- function(old, doi) {
  raw <- tryCatch({
    res <- httr::GET(paste0("https://api.crossref.org/works/", URLencode(doi, reserved = TRUE)),
                     httr::user_agent(UA), httr::timeout(20))
    if (httr::status_code(res) != 200) NULL else
      jsonlite::fromJSON(httr::content(res, as = "text", encoding = "UTF-8"),
                         simplifyVector = FALSE)$message$abstract
  }, error = function(e) NULL)
  Sys.sleep(0.3)
  if (is.null(raw) || !nzchar(raw)) return(NULL)
  new <- clean_abstract_markup(raw)
  drop_tex <- function(x) gsub("\\$\\$.*?\\$\\$", "", x, perl = TRUE)
  if (!identical(ws_free(reader_text(new)), ws_free(drop_tex(reader_text(old))))) return(NULL)
  if (identical(reader_text(new), reader_text(old))) return(NULL)
  new
}

# ---------------------------------------------------------------------------
#  In-place JSON splicing
# ---------------------------------------------------------------------------

enc <- function(s) as.character(jsonlite::toJSON(s, auto_unbox = TRUE))

#' Replace one entry's abstract inside the one-line JSON, touching only the
#' bytes of that string value. NULL when the value cannot be found
#' unambiguously, so that the entry is skipped rather than guessed at.
splice <- function(json, doi, old, new) {
  key <- paste0(enc(doi), ":{")
  at <- gregexpr(key, json, fixed = TRUE)[[1L]]
  if (length(at) != 1L || at[1L] < 0L) return(NULL)
  start <- at[1L] + nchar(key)
  needle <- paste0("\"abstract\":", enc(old))
  rest <- substring(json, start)
  hit <- regexpr(needle, rest, fixed = TRUE)
  if (hit < 0L) return(NULL)
  # Only this entry's own members may lie between its key and the value.
  between <- substr(rest, 1L, hit - 1L)
  member <- "\"[^\"]+\":(?:\"(?:[^\"\\\\]|\\\\.)*\"|-?\\d+(?:\\.\\d+)?|true|false|null),"
  if (!grepl(paste0("^(?:", member, ")*$"), between, perl = TRUE)) return(NULL)
  paste0(substr(json, 1L, start - 1L + hit - 1L), "\"abstract\":", enc(new),
         substring(rest, hit + nchar(needle)))
}

# ---------------------------------------------------------------------------

files <- list_refs_html_files()
counts <- c(markup = 0L, newline = 0L, latex = 0L, headings = 0L, spacing = 0L, refetch = 0L,
            skipped = 0L)
fetched <- new.env(parent = emptyenv())

for (path in files) {
  bytes <- readBin(path, "raw", file.info(path)$size)
  text <- rawToChar(bytes)
  Encoding(text) <- "UTF-8"
  m <- regexpr("(<script[^>]*class=\"ref-metadata\"[^>]*>\r?\n)([^\r\n]*)(\r?\n</script>)",
               text, perl = TRUE)
  if (m < 0L) next
  cs <- attr(m, "capture.start")
  cl <- attr(m, "capture.length")
  json <- substr(text, cs[2], cs[2] + cl[2] - 1L)
  meta <- jsonlite::fromJSON(json, simplifyVector = FALSE)
  expected <- meta
  pub <- basename(dirname(path))
  changed <- 0L

  for (doi in names(meta)) {
    # Exact indexing: $abstract would partial-match abstractAttempts.
    old <- meta[[doi]][["abstract", exact = TRUE]]
    if (!is.character(old) || !nzchar(old)) next
    new <- old
    kinds <- character(0)
    if (refetch_on && needs_refetch(old)) {
      key <- tolower(doi)
      if (!exists(key, envir = fetched)) assign(key, refetch(old, doi), envir = fetched)
      r <- get(key, envir = fetched)
      if (!is.null(r)) { new <- r; kinds <- c(kinds, "refetch") }
    }
    for (k in names(repairs)) {
      r <- repairs[[k]](new)
      if (!is.null(r)) { new <- r; kinds <- c(kinds, k) }
    }
    if (identical(new, old)) next
    spliced <- splice(json, doi, old, new)
    if (is.null(spliced)) {
      counts[["skipped"]] <- counts[["skipped"]] + 1L
      cat("  Skipped (value not found unambiguously):", pub, doi, "\n")
      next
    }
    json <- spliced
    expected[[doi]][["abstract"]] <- new
    for (k in kinds) counts[[k]] <- counts[[k]] + 1L
    changed <- changed + 1L
    cat("  ", pub, " ", doi, " [", paste(kinds, collapse = "+"), "]\n", sep = "")
  }

  if (changed == 0L) next
  if (!identical(jsonlite::fromJSON(json, simplifyVector = FALSE), expected)) {
    stop("The rewritten metadata for ", pub, " does not parse to the expected entries")
  }
  if (apply_changes) {
    out <- paste0(substr(text, 1L, cs[2] - 1L), json, substring(text, cs[2] + cl[2]))
    writeBin(charToRaw(enc2utf8(out)), path)
    cat("Repaired", changed, "abstracts:", pub, "\n")
  } else {
    cat("Would repair", changed, "abstracts:", pub, "\n")
  }
}

cat("\n=== Summary (abstracts per repair; one abstract can take several) ===\n")
print(counts)
if (!apply_changes) cat("\nReport only. Re-run with --apply to write.\n")
