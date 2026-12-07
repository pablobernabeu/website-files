#!/usr/bin/env python3
"""
Well-formedness check for the XML files of the built site.

A feed that is not well-formed XML is rejected whole by the reader that fetches
it, and nothing on the site says so. One item that holds a character or a
sequence that XML forbids is enough to break every feed that carries it, the R
category feed that R-bloggers republishes among them. This parses every .xml
file under the site directory (the feeds and the sitemap) and reports each one
that the parser rejects, with the position of the first error.

Exit code: 0 (advisory) by default, with a warning annotation for each file and
a line in the job summary when run in GitHub Actions. Set FEED_CHECK_STRICT=1
to exit 1 instead, which stops the deploy.

Usage: check_feeds.py [SITE_DIR]   (default: public)
"""
import os
import sys
import xml.etree.ElementTree as ET

SITE_DIR = sys.argv[1] if len(sys.argv) > 1 else "public"
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"
STRICT = os.environ.get("FEED_CHECK_STRICT") == "1"


def main():
    if not os.path.isdir(SITE_DIR):
        sys.exit(f"{SITE_DIR} is not a directory")
    checked = 0
    rejected = []
    for folder, _, names in os.walk(SITE_DIR):
        for name in sorted(names):
            if not name.endswith(".xml"):
                continue
            checked += 1
            path = os.path.join(folder, name)
            try:
                ET.parse(path)
            # ValueError and LookupError are encodings that the parser does not
            # support or know, and OSError a file that cannot be read: reported
            # like any other, not raised.
            except (ET.ParseError, ValueError, LookupError, OSError) as error:
                rejected.append((os.path.relpath(path, SITE_DIR), str(error)))
    rejected.sort()

    print(f"Parsed {checked} XML file(s) in {SITE_DIR}: {len(rejected)} not well-formed.")
    for path, error in rejected:
        print(f"  {path}: {error}")
        if IN_CI:
            print(f"::warning title=XML file is not well-formed::{path}: {error}")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if rejected and summary:
        # A summary that cannot be written must not end the advisory check.
        try:
            with open(summary, "a", encoding="utf-8") as handle:
                handle.write(f"{len(rejected)} XML file(s) of the build are not well-formed, "
                             "so their readers reject them:\n")
                handle.writelines(f"- `{path}` ({error})\n" for path, error in rejected)
        except OSError as error:
            print(f"::warning::Could not write the job summary: {error}")

    if rejected and STRICT:
        sys.exit(1)


if __name__ == "__main__":
    main()
