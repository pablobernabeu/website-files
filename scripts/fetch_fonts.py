#!/usr/bin/env python3
"""Write local copies of the web fonts that the theme's font set names.

The site serves its fonts itself, so that a visitor's browser does not contact
Google Fonts on every page. This script asks Google Fonts for the stylesheet of
the families in the font set (the google_fonts value in
themes/hugo-academic/data/fonts/minimal.toml), downloads every font file that
stylesheet names into static/fonts/ and writes the same stylesheet, pointing at
the local copies, to static/css/fonts.css. The @font-face rules are kept as
Google Fonts gives them (subsets by unicode-range, one rule for each weight),
so the pages render exactly as they did with the fonts fetched from Google.

themes/hugo-academic/layouts/partials/site_head.html links static/css/fonts.css
when that file exists and falls back to Google Fonts when it does not, so
deleting the file undoes the change.

Run the script again after changing the font set, or to pick up newer versions
of the fonts. File names carry the version that Google Fonts reports (for
example roboto-v51-normal-latin.woff2), so an updated font gets a new address.
Files from earlier versions are removed.

The three families of the current font set (Montserrat, Roboto and Roboto Mono)
are licensed under the SIL Open Font License 1.1, whose text is kept beside the
fonts as static/fonts/OFL-<family>.txt. Check the licence of any family you add
(https://github.com/google/fonts lists each family under ofl/ or apache/).

Usage: python3 scripts/fetch_fonts.py [path/to/font-set.toml]
Requires only the standard library.
"""
import os
import re
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_SET = os.path.join(ROOT, "themes", "hugo-academic", "data", "fonts", "minimal.toml")
FONT_DIR = os.path.join(ROOT, "static", "fonts")
STYLESHEET = os.path.join(ROOT, "static", "css", "fonts.css")

# Google Fonts chooses the format by the browser that asks. A current Chrome
# receives WOFF2 files split into subsets, which every browser of the last
# several years can use.
USER_AGENT = ("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
              "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36")


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main():
    font_set = sys.argv[1] if len(sys.argv) > 1 else FONT_SET
    with open(font_set, encoding="utf-8") as handle:
        match = re.search(r'^google_fonts\s*=\s*"([^"]+)"', handle.read(), flags=re.M)
    if not match:
        sys.exit(f"No google_fonts value in {font_set}")
    families = match.group(1)
    # The same address that the theme requested: | separates the families.
    url = ("https://fonts.googleapis.com/css?family="
           + families.replace("|", "%7C") + "&display=swap")
    css = fetch(url).decode("utf-8")

    rule = re.compile(r"/\* ([\w-]+) \*/\s*@font-face \{(.*?)\}", flags=re.S)
    names = {}  # remote address -> local file name
    for subset, body in rule.findall(css):
        fields = dict(re.findall(r"([\w-]+):\s*([^;]+);", body))
        remote = re.search(r"url\((https://fonts\.gstatic\.com/[^)]+)\)", fields["src"]).group(1)
        if remote in names:
            continue
        family = fields["font-family"].strip("'\"").lower().replace(" ", "-")
        version = remote.split("/")[-2]
        name = f"{family}-{version}-{fields['font-style']}-{subset}.woff2"
        if name in names.values():
            # A family served as one file for each weight, not as a variable font.
            name = name.replace(".woff2", f"-{fields['font-weight']}.woff2")
        if name in names.values():
            sys.exit(f"Two font files would both be called {name}")
        names[remote] = name

    os.makedirs(FONT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(STYLESHEET), exist_ok=True)
    for remote, name in names.items():
        data = fetch(remote)
        if data[:4] != b"wOF2":
            sys.exit(f"{remote} is not a WOFF2 file")
        with open(os.path.join(FONT_DIR, name), "wb") as handle:
            handle.write(data)
        css = css.replace(f"url({remote})", f"url(../fonts/{name})")
    if "fonts.gstatic.com" in css:
        sys.exit("The stylesheet still names a remote font file")

    for old in os.listdir(FONT_DIR):
        if old.endswith(".woff2") and old not in names.values():
            os.remove(os.path.join(FONT_DIR, old))

    header = ("/* Web fonts served from this site. Written by scripts/fetch_fonts.py from the\n"
              "   Google Fonts stylesheet for " + families.replace("|", ", ").replace("+", " ") + ".\n"
              "   Do not edit by hand: run the script again instead. */\n")
    with open(STYLESHEET, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(header + css)
    total = sum(os.path.getsize(os.path.join(FONT_DIR, name)) for name in names.values())
    print(f"Wrote {len(names)} font files ({total // 1024} KB) and {os.path.relpath(STYLESHEET, ROOT)}")


if __name__ == "__main__":
    main()
