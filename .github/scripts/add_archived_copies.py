#!/usr/bin/env python3
"""
Add the Wayback Machine's latest copy of each dead page to lychee's report.

A dead link is fixed by pointing it at a working address, and for a page that
is gone the archived copy is often the best one. For each URL that lychee's
Markdown report lists under 'Errors per input', this asks the Wayback
Machine's availability API (https://archive.org/help/wayback_api.php) for its
most recent capture, and when there is one it adds a line beneath the dead
link with the capture's address and date. Timeouts are left alone, since a
slow site is not a dead one.

The capture may show an older or a different version of the page, so it is a
suggestion to check before swapping it in.

The report is rewritten in place. A lookup that fails only leaves its link
without a suggestion, and the script always exits 0, so that the archive being
down never stops the report from being filed.

Usage: add_archived_copies.py REPORT
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

API = "https://archive.org/wayback/available?"
TIMEOUT = 30
TRIES = 2

# '* [404] <https://...> (at 12:7) | Rejected status code: ...', or with
# lychee's task mode, '- [ ] [404] <https://...> ...'.
ERROR_LINE = re.compile(r"^(?P<indent>\s*)[*-] (?:\[[ xX]\] )?\[[^\]]+\] <(?P<url>https?://[^>]+)>")


def latest_capture(url):
    """Return (address, date) of the newest capture with status 200, or None."""
    query = urllib.parse.urlencode({"url": url})
    for attempt in range(TRIES):
        try:
            with urllib.request.urlopen(API + query, timeout=TIMEOUT) as response:
                closest = json.load(response)["archived_snapshots"].get("closest") or {}
            break
        # Anything from a refused connection to an unexpected answer.
        except Exception as error:
            if attempt + 1 == TRIES:
                print(f"No usable answer from the Wayback Machine for {url}: {error}",
                      file=sys.stderr)
                return None
            time.sleep(5)
    if not closest.get("available") or str(closest.get("status")) != "200":
        return None
    address = re.sub(r"^http://", "https://", str(closest.get("url", "")))
    try:
        date = datetime.strptime(str(closest.get("timestamp", ""))[:8], "%Y%m%d")
    except ValueError:
        return None
    return address, f"{date.day} {date:%B %Y}"


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.strip().splitlines()[-1])
    path = sys.argv[1]
    try:
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().splitlines()
    except FileNotFoundError:
        print(f"{path} does not exist; nothing to annotate.")
        return

    # Only the 'Errors per input' section lists dead links.
    section = None
    dead = {}
    for index, line in enumerate(lines):
        if line.startswith("## "):
            section = line[3:].strip()
        elif section == "Errors per input":
            match = ERROR_LINE.match(line)
            if match:
                dead.setdefault(match["url"], []).append(index)
    if not dead:
        return

    # A handful of parallel lookups keeps a long report to a minute or two
    # without hammering the archive.
    with ThreadPoolExecutor(max_workers=4) as pool:
        captures = dict(zip(dead, pool.map(latest_capture, dead)))

    additions = {}
    for url, indices in dead.items():
        if captures[url] is None:
            continue
        address, date = captures[url]
        for index in indices:
            indent = ERROR_LINE.match(lines[index])["indent"]
            additions[index] = f"{indent}  * Archived copy of {date}: <{address}>"

    output = []
    for index, line in enumerate(lines):
        output.append(line)
        if line.startswith("## Errors per input") and additions:
            output += ["", "Where the Wayback Machine has archived the page behind a dead "
                       "link, its latest copy is listed beneath the link. Check that the "
                       "copy shows the page cited before using it."]
        if index in additions:
            output.append(additions[index])
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(output) + "\n")
    print(f"{len(dead)} dead link(s); an archived copy was found for "
          f"{sum(capture is not None for capture in captures.values())}.")


if __name__ == "__main__":
    main()
