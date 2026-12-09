#!/usr/bin/env python3
"""
Well-formedness check for the XML files of the built site, and a check of what
the feed items carry.

A feed that is not well-formed XML is rejected whole by the reader that fetches
it, and nothing on the site says so. One item that holds a character or a
sequence that XML forbids is enough to break every feed that carries it, the R
category feed that R-bloggers republishes among them. This parses every .xml
file under the site directory (the feeds and the sitemap) and reports each one
that the parser rejects, with the position of the first error.

A feed item carries a page's content without the page's styles and scripts. A
figure drawn as inline SVG comes twice, wide and narrow, and a style inside the
page's article shows one of them, while a reader shows both. A Mermaid diagram
is drawn by a script from its source, which a reader shows as code. The feed
templates drop the narrow copies and replace each diagram with a link
(partials/functions/get_feed_content.html); this reports any item that still
carries either, with its feed, title and link.

Exit code: 0 (advisory) by default, with a warning annotation for each file or
item and a line in the job summary when run in GitHub Actions. Set
FEED_CHECK_STRICT=1 to exit 1 instead, which stops the deploy.

Usage: check_feeds.py [SITE_DIR]   (default: public)
"""
import os
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter

SITE_DIR = sys.argv[1] if len(sys.argv) > 1 else "public"
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"
STRICT = os.environ.get("FEED_CHECK_STRICT") == "1"

# The class that marks each kind of content a reader cannot show as the page
# does, and how a report describes it.
FAULTS = {
    "fig-narrow": "the narrow copy of {} inline figure(s) as well as the wide one",
    "mermaid": "the source of {} Mermaid diagram(s), which a reader shows as code",
}
# A class attribute, quoted either way or bare. Markup that a post quotes as
# text is still escaped in the item's content (&lt;div class=...), so it is
# not matched.
CLASS_ATTRIBUTE = re.compile(r"""\sclass\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))""", re.IGNORECASE)


def item_faults(tree):
    """Yield (title, link, faults) for each item of a feed that carries a fault."""
    for item in tree.iterfind("./channel/item"):
        counts = Counter()
        for match in CLASS_ATTRIBUTE.finditer(item.findtext("description") or ""):
            classes = "".join(group or "" for group in match.groups()).split()
            counts.update(name for name in FAULTS if name in classes)
        if counts:
            faults = " and ".join(FAULTS[name].format(counts[name]) for name in FAULTS if counts[name])
            yield item.findtext("title") or "", item.findtext("link") or "", faults


def main():
    if not os.path.isdir(SITE_DIR):
        sys.exit(f"{SITE_DIR} is not a directory")
    checked = 0
    rejected = []
    faulty = []
    for folder, _, names in os.walk(SITE_DIR):
        for name in sorted(names):
            if not name.endswith(".xml"):
                continue
            checked += 1
            path = os.path.join(folder, name)
            try:
                tree = ET.parse(path)
            # ValueError and LookupError are encodings that the parser does not
            # support or know, and OSError a file that cannot be read: reported
            # like any other, not raised.
            except (ET.ParseError, ValueError, LookupError, OSError) as error:
                rejected.append((os.path.relpath(path, SITE_DIR), str(error)))
                continue
            faulty.extend((os.path.relpath(path, SITE_DIR), *item) for item in item_faults(tree))
    rejected.sort()
    faulty.sort()

    print(f"Parsed {checked} XML file(s) in {SITE_DIR}: {len(rejected)} not well-formed.")
    for path, error in rejected:
        print(f"  {path}: {error}")
        if IN_CI:
            print(f"::warning title=XML file is not well-formed::{path}: {error}")

    print(f"{len(faulty)} feed item(s) carry content that a reader cannot show as the page does.")
    for path, title, link, faults in faulty:
        print(f"  {path}: '{title}' ({link}) carries {faults}.")
        if IN_CI:
            print(f"::warning title=Feed item carries content that a reader cannot show::"
                  f"{path}: '{title}' ({link}) carries {faults}.")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if (rejected or faulty) and summary:
        # A summary that cannot be written must not end the advisory check.
        try:
            with open(summary, "a", encoding="utf-8") as handle:
                if rejected:
                    handle.write(f"{len(rejected)} XML file(s) of the build are not well-formed, "
                                 "so their readers reject them:\n")
                    handle.writelines(f"- `{path}` ({error})\n" for path, error in rejected)
                if faulty:
                    handle.write(f"{len(faulty)} feed item(s) carry content that a reader "
                                 "cannot show as the page does:\n")
                    handle.writelines(f"- `{path}`: {title} ({link}) carries {faults}.\n"
                                      for path, title, link, faults in faulty)
        except OSError as error:
            print(f"::warning::Could not write the job summary: {error}")

    if (rejected or faulty) and STRICT:
        sys.exit(1)


if __name__ == "__main__":
    main()
