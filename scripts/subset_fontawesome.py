#!/usr/bin/env python3
"""
Cut the site's copy of Font Awesome down to the icons the built site uses.

Every page loads Font Awesome's all.min.css, which defines some 2,000 icons,
and the browser then downloads the solid, regular and brands fonts, about
300 KB together, to draw a few dozen of them. The repository keeps the full
files in static/vendor/font-awesome/<version>/, so a local build or preview
shows any icon an author adds. The deploy runs this script on the built site
in ./public, after `hugo --minify`, and rewrites the copy there in place:

* The built site is scanned for the icons in use. Every .html, .js, .css,
  .json and .xml file counts, since a page can write an icon's class into its
  markup, a script, the search index or a fragment that a script fetches. A
  class is any `fa-<name>` that is not part of a longer word (`fa-house`,
  `fab fa-github`, Mermaid's `fa:fa-car`), whichever style class goes with
  it. Files that are themselves a copy of Font Awesome (the thesis bundles
  version 4.7) are skipped, as they would name every icon. Matching a word
  that is not an icon costs nothing: only names that Font Awesome defines are
  kept.
* Icons drawn by CSS instead of a class are kept as well: the code points in
  the `content` (or `--fa`) of any CSS rule that sets a Font Awesome font
  family, such as the theme's search box and alert boxes, which use
  'Font Awesome 5 Free'. Any code point from Unicode's Private Use Area in
  the site's own CSS (its stylesheets outside the folders of dependencies,
  and the <style> blocks of the pages that load this Font Awesome) is kept
  too, in case the font family is set in a separate rule.
* A script that builds an icon's class from pieces ('fa-' + name) hides the
  name from the scan. None of the site's scripts does this; the names any
  such script needs belong in ALLOWLIST below.
* In the CSS, each rule that only maps icon classes to a code point
  (`.fa-house,.fa-home{--fa:"\\f015"}`) is dropped unless one of its classes
  is in use. Every other rule (the base, style, size, animation and
  accessibility classes and every @font-face) is kept as it is.
* Each font named by an @font-face rule (the .woff2 files browsers load, and
  the .ttf fallbacks) is subset to the code points of the kept icons, with
  fontTools. Every font keeps every kept code point it has, whatever the
  style it serves, so that an icon used in one style and later added in
  another still has its glyph in the second font. The font URLs in the CSS
  get a query naming the new file's hash, so that a browser holding an
  earlier subset fetches the matching font.

It never stops the deploy. On any error, or if a check fails (no icons
found, a subset font missing a glyph it should keep, CSS that no longer
reproduces its source), it prints a warning and leaves every file as it
was, so the site keeps the full Font Awesome. Files are replaced only once
all of them are ready, each with an atomic rename; were that interrupted
between files, every icon in use would still be drawn, since each new file
keeps all of those. Run twice, it notices its own mark and does nothing.

Usage: subset_fontawesome.py [SITE_DIR]   (default: public)
Needs fontTools and brotli (for woff2), pinned in .github/workflows/deploy.yml.
"""
import glob
import hashlib
import os
import re
import sys
import traceback

# Icon names (without the fa- prefix) to keep whatever the scan finds: those a
# script assembles at run time, which the scan cannot see. None at present.
ALLOWLIST = frozenset()

SCANNED_EXTENSIONS = (".html", ".htm", ".js", ".mjs", ".css", ".json", ".xml")
MARK = "/* Icons subset by scripts/subset_fontawesome.py"
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"

# A class token: fa- followed by a name, not preceded by a letter, digit, hyphen
# or underscore (so `sofa-bed` and `--fa-primary` do not count).
CLASS_TOKEN = re.compile(r"(?<![A-Za-z0-9_-])fa-([a-z0-9]+(?:-[a-z0-9]+)*)")
# The banner every Font Awesome stylesheet starts with (versions 4 to 6).
FA_BANNER = re.compile(r"Font Awesome (?:Free |Pro )?\d[\d.]* by @(?:fontawesome|davegandy)")
FA_FAMILY = re.compile(r"Font ?Awesome|--fa-font|--fa-style-family", re.I)
ICON_SELECTOR = re.compile(r"^\.fa-([a-z0-9]+(?:-[a-z0-9]+)*)(?:::?(?:before|after))?$")
ICON_PROPERTIES = {"content", "--fa", "--fa--fa"}
CSS_URL = re.compile(r"url\(\s*(['\"]?)([^'\")]+)\1\s*\)")
STYLE_BLOCK = re.compile(r"<style\b[^>]*>(.*?)</style\s*>", re.S | re.I)
# Folders that hold a dependency's own files rather than the site's CSS.
DEPENDENCY_DIRS = re.compile(r"(^|/)(vendor|libs|rmarkdown-libs|[^/]*_files)/")
PRIVATE_USE = (range(0xE000, 0xF900), range(0xF0000, 0x110000))


def warn(message):
    print(f"::warning::{message}" if IN_CI else f"WARNING: {message}")


# --- CSS parsing -------------------------------------------------------------

def skip_string(css, i):
    """Returns the index just after the string that starts at css[i]."""
    quote = css[i]
    i += 1
    while i < len(css):
        if css[i] == "\\":
            i += 2
            continue
        if css[i] == quote:
            return i + 1
        i += 1
    raise ValueError("unterminated string in CSS")


def skip_comment(css, i):
    end = css.find("*/", i + 2)
    if end < 0:
        raise ValueError("unterminated comment in CSS")
    return end + 2


def block_end(css, i):
    """Returns the index just after the block whose { is at css[i]."""
    depth = 0
    while i < len(css):
        c = css[i]
        if c in "\"'":
            i = skip_string(css, i)
            continue
        if css.startswith("/*", i):
            i = skip_comment(css, i)
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError("unbalanced braces in CSS")


def split_css(css):
    """Splits a stylesheet into top-level chunks that join back into it exactly.

    Each chunk is (kind, text), kind being 'space', 'comment', 'at' (an at-rule,
    with its block if it has one) or 'rule' (selectors and declaration block)."""
    chunks = []
    i, n = 0, len(css)
    while i < n:
        if css[i].isspace():
            j = i
            while j < n and css[j].isspace():
                j += 1
            chunks.append(("space", css[i:j]))
        elif css.startswith("/*", i):
            j = skip_comment(css, i)
            chunks.append(("comment", css[i:j]))
        else:
            j = i
            while j < n and css[j] not in "{;":
                if css[j] in "\"'":
                    j = skip_string(css, j)
                elif css.startswith("/*", j):
                    j = skip_comment(css, j)
                else:
                    j += 1
            if j >= n:
                raise ValueError("CSS ends inside a rule")
            if css[j] == ";":
                if css[i] != "@":
                    raise ValueError("stray declaration at the top level of the CSS")
                j += 1
            else:
                j = block_end(css, j)
            chunks.append(("at" if css[i] == "@" else "rule", css[i:j]))
        i = j
    if "".join(text for _, text in chunks) != css:
        raise ValueError("the CSS does not split into chunks that reproduce it")
    return chunks


def split_declarations(body):
    """Splits a declaration block's body at the semicolons outside strings."""
    parts, start, i = [], 0, 0
    while i < len(body):
        c = body[i]
        if c in "\"'":
            i = skip_string(body, i)
            continue
        if c == ";":
            parts.append(body[start:i])
            start = i + 1
        i += 1
    parts.append(body[start:])
    return [p.strip() for p in parts if p.strip()]


def css_strings(value):
    """Returns the decoded text of each quoted string in a CSS value."""
    out = []
    for m in re.finditer(r"\"((?:[^\"\\]|\\.)*)\"|'((?:[^'\\]|\\.)*)'", value, re.S):
        raw = m.group(1) if m.group(1) is not None else m.group(2)
        out.append(re.sub(
            r"\\([0-9a-fA-F]{1,6})[ \t\n\r\f]?|\\(.)",
            lambda e: chr(int(e.group(1), 16)) if e.group(1) else e.group(2),
            raw, flags=re.S))
    return out


def icon_rule(text):
    """For a rule that only maps icon classes to code points, returns
    (names, code points); for any other rule, None."""
    brace = text.index("{")
    selectors = [s.strip() for s in text[:brace].split(",")]
    names = []
    for selector in selectors:
        m = ICON_SELECTOR.match(selector)
        if not m:
            return None
        names.append(m.group(1))
    codepoints = set()
    declarations = split_declarations(text[brace + 1:-1])
    if not declarations:
        return None
    for declaration in declarations:
        prop, _, value = declaration.partition(":")
        strings = css_strings(value)
        if prop.strip().lower() not in ICON_PROPERTIES or len(strings) != 1:
            return None
        codepoints.update(ord(c) for c in strings[0])
    return names, codepoints


# --- Scanning the built site -------------------------------------------------

def site_files(site_dir):
    for dirpath, _dirs, filenames in os.walk(site_dir):
        for fn in filenames:
            if fn.lower().endswith(SCANNED_EXTENSIONS):
                yield os.path.join(dirpath, fn)


def css_codepoints(css, own):
    """Code points that a stylesheet draws with a Font Awesome font: those in the
    content or --fa of a rule that sets a Font Awesome family, plus, in the site's
    own CSS (own=True), any from the Private Use Area."""
    found = set()
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    for m in re.finditer(r"\{([^{}]*)\}", css):
        body = m.group(1)
        values = re.findall(r"(?:^|;)\s*(?:content|--fa(?:--fa)?)\s*:([^;]*)", body, re.I)
        if not values:
            continue
        points = {ord(c) for v in values for s in css_strings(v) for c in s}
        if FA_FAMILY.search(body):
            found |= points
        elif own:
            found |= {p for p in points if any(p in r for r in PRIVATE_USE)}
    return found


def scan(site_dir, css_path):
    """Returns (tokens, code points, number of files read) for the site around
    the Font Awesome stylesheet at css_path."""
    skip = os.path.abspath(css_path)
    href = "/" + os.path.relpath(css_path, site_dir).replace(os.sep, "/")
    tokens, codepoints, count = set(), set(), 0
    for path in site_files(site_dir):
        if os.path.abspath(path) == skip:
            continue
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        rel = os.path.relpath(path, site_dir).replace(os.sep, "/")
        is_html = path.lower().endswith((".html", ".htm"))
        # Another copy of Font Awesome names every icon, so it is left out: a
        # stylesheet or script that carries its banner, or such a copy inlined
        # in a page's <style>.
        if is_html:
            text = STYLE_BLOCK.sub(
                lambda m: "" if FA_BANNER.search(m.group(1)) else m.group(0), text)
        elif FA_BANNER.search(text):
            continue
        count += 1
        tokens.update(CLASS_TOKEN.findall(text))
        if is_html:
            # A page's <style> counts as the site's own CSS only if the page loads
            # this Font Awesome: a self-contained R Markdown page carries, say,
            # Bootstrap 3's glyph icons, which are also in the Private Use Area.
            own = href in text
            for block in STYLE_BLOCK.findall(text):
                codepoints |= css_codepoints(block, own)
        elif path.lower().endswith(".css"):
            codepoints |= css_codepoints(text, not DEPENDENCY_DIRS.search(rel))
    return tokens, codepoints, count


# --- Subsetting --------------------------------------------------------------

def subset_font(path, codepoints):
    """Writes a subset of the font at path to a temporary file beside it.

    Returns (temporary path, original size, new size), or None when the font
    gains nothing. Raises if the subset lacks a glyph it should keep."""
    from fontTools import subset
    from fontTools.ttLib import TTFont

    ext = os.path.splitext(path)[1].lower()
    flavor = {".woff2": "woff2", ".woff": "woff", ".ttf": None, ".otf": None}[ext]
    options = subset.Options()
    options.flavor = flavor
    options.layout_features = ["*"]
    options.name_IDs = ["*"]  # keeps the copyright and licence records
    options.name_languages = ["*"]
    options.name_legacy = True
    options.notdef_outline = True
    options.legacy_kern = True
    options.symbol_cmap = True

    with TTFont(path) as original:
        available = set(original.getBestCmap())
    wanted = sorted(codepoints & available)
    tmp = path + ".subset-tmp"
    with subset.load_font(path, options) as font:
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=wanted)
        subsetter.subset(font)
        subset.save_font(font, tmp, options)

    with TTFont(tmp) as result:
        kept = set(result.getBestCmap())
    missing = set(wanted) - kept
    if missing:
        os.remove(tmp)
        raise ValueError(f"{os.path.basename(path)} lost {len(missing)} glyph(s) it should keep, "
                         f"e.g. U+{min(missing):04X}")
    before, after = os.path.getsize(path), os.path.getsize(tmp)
    if after >= before:
        os.remove(tmp)
        return None
    return tmp, before, after


def process(css_path, site_dir):
    with open(css_path, encoding="utf-8") as fh:
        css = fh.read()
    if MARK in css:
        print(f"{css_path} is already subset.")
        return
    chunks = split_css(css)
    icons = {}  # chunk index -> (names, code points)
    defined = set()
    for i, (kind, text) in enumerate(chunks):
        if kind == "rule":
            found = icon_rule(text)
            if found:
                icons[i] = found
                defined.update(found[0])
    if len(icons) < 100:
        raise ValueError(f"only {len(icons)} icon rules recognised in {css_path}; "
                         f"the stylesheet's layout has changed")

    tokens, extra_codepoints, scanned = scan(site_dir, css_path)
    used = (tokens | ALLOWLIST) & defined
    if not used:
        raise ValueError(f"no Font Awesome icon found in the {scanned} files scanned")
    unknown_allowed = ALLOWLIST - defined
    if unknown_allowed:
        warn(f"ALLOWLIST names icons that Font Awesome does not define: "
             f"{', '.join(sorted(unknown_allowed))}")

    kept_rules = {i for i, (names, _) in icons.items() if used & set(names)}
    codepoints = set(extra_codepoints)
    for i in kept_rules:
        codepoints |= icons[i][1]

    # Fonts named by the @font-face rules, relative to the stylesheet.
    css_dir = os.path.dirname(css_path)
    fonts = {}
    for kind, text in chunks:
        if kind == "at" and text.lower().startswith("@font-face"):
            for _, url in CSS_URL.findall(text):
                file = url.split("?")[0].split("#")[0]
                path = os.path.normpath(os.path.join(css_dir, file))
                if os.path.splitext(file)[1].lower() in (".woff2", ".woff", ".ttf", ".otf") \
                        and os.path.isfile(path):
                    fonts[url] = path

    ready = []  # (temporary path, final path)
    try:
        versions = {}
        report = []
        for path in sorted(set(fonts.values())):
            result = subset_font(path, codepoints)
            if result is None:
                report.append(f"  {os.path.relpath(path, site_dir)}: left whole (no saving)")
                continue
            tmp, before, after = result
            ready.append((tmp, path))
            with open(tmp, "rb") as fh:
                versions[path] = hashlib.sha256(fh.read()).hexdigest()[:10]
            report.append(f"  {os.path.relpath(path, site_dir)}: {before:,} -> {after:,} bytes")

        def with_version(m):
            quote, url = m.group(1), m.group(2)
            path = fonts.get(url)
            if path in versions and "?" not in url and "#" not in url:
                url = f"{url}?v={versions[path]}"
            return f"url({quote}{url}{quote})"

        out = []
        for i, (kind, text) in enumerate(chunks):
            if i in icons and i not in kept_rules:
                continue
            if kind == "at" and text.lower().startswith("@font-face"):
                text = CSS_URL.sub(with_version, text)
            out.append(text)
        new_css = "".join(out).rstrip() + (
            f"\n{MARK}: {len(kept_rules)} of {len(icons)} icon rules kept. */\n")
        # The new stylesheet must still parse, keep every rule but the dropped
        # icon rules, and define every icon in use.
        new_chunks = split_css(new_css)
        if sum(1 for k, _ in new_chunks if k != "space") != \
                sum(1 for k, _ in chunks if k != "space") - (len(icons) - len(kept_rules)) + 1:
            raise ValueError("the rewritten CSS does not have the expected rules")
        still = set()
        for kind, text in new_chunks:
            if kind == "rule":
                found = icon_rule(text)
                if found:
                    still.update(found[0])
        if not used <= still:
            raise ValueError("the rewritten CSS lost an icon in use")
        css_tmp = css_path + ".subset-tmp"
        with open(css_tmp, "w", encoding="utf-8", newline="") as fh:
            fh.write(new_css)
        ready.append((css_tmp, css_path))
    except BaseException:
        for tmp, _ in ready:
            if os.path.exists(tmp):
                os.remove(tmp)
        raise

    # Fonts first, then the stylesheet: at every step, each icon in use is drawn.
    replaced = 0
    try:
        for tmp, final in ready:
            os.replace(tmp, final)
            replaced += 1
    except BaseException:
        for tmp, _ in ready[replaced:]:
            if os.path.exists(tmp):
                os.remove(tmp)
        if replaced:
            warn(f"Only {replaced} of {len(ready)} Font Awesome files were replaced. Each of "
                 f"them still has every icon in use, so the site draws them all.")
        raise

    css_before, css_after = len(css.encode("utf-8")), len(new_css.encode("utf-8"))
    print(f"Font Awesome subset, {os.path.relpath(css_path, site_dir)} "
          f"({scanned} files scanned):")
    print(f"  {len(used)} icon classes in use, in {len(kept_rules)} of {len(icons)} icon rules; "
          f"{len(codepoints)} code points kept in the fonts")
    print(f"  {os.path.relpath(css_path, site_dir)}: {css_before:,} -> {css_after:,} bytes")
    for line in report:
        print(line)
    print("  Icons kept: " + " ".join(sorted(used)))
    css_only = sorted(extra_codepoints - {cp for i in kept_rules for cp in icons[i][1]})
    if css_only:
        print("  Code points drawn from CSS: " + " ".join(f"U+{cp:04X}" for cp in css_only))


def main():
    site_dir = sys.argv[1] if len(sys.argv) > 1 else "public"
    stylesheets = sorted(glob.glob(os.path.join(site_dir, "vendor", "font-awesome", "*",
                                                "css", "all.min.css")))
    if not stylesheets:
        print(f"No copy of Font Awesome under {site_dir}/vendor/font-awesome; nothing to subset.")
        return 0
    for css_path in stylesheets:
        try:
            process(css_path, site_dir)
        except Exception as error:  # never stop the deploy: the full files stay
            traceback.print_exc()
            warn(f"Font Awesome was not subset ({error}). {css_path} and its fonts are "
                 f"published as they were, apart from any file reported as replaced.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
