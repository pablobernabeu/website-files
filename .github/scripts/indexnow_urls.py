#!/usr/bin/env python3
"""
List the addresses of the pages that a deploy changed, for IndexNow.

IndexNow is for pages that were added, updated or deleted, and its FAQ asks
sites not to submit unchanged URLs again and again
(https://www.indexnow.org/faq). Every deploy used to send all the sitemap's
addresses, 455 of them, up to 14 times a day. This reads the deploy's commit
in a clone of the published repository and prints the address of each HTML
page that the commit added or changed and that the sitemap lists.

A change to a stylesheet or script renames its fingerprinted file (or its
'?v=' query) in every page, so those names and any integrity hashes are
blanked before the two versions of a page are compared. A page counts as
changed only if something else in it changed.

Usage: indexnow_urls.py REPO [SHA] [--all]

REPO is a clone of pablobernabeu/pablobernabeu.github.io whose history reaches
the deploy's commit and that commit's parent; a blob-less clone is enough. SHA
is the commit of the source repository that was deployed, which deploy.yml
names in its commit message ('Deploy from <SHA>'). Without SHA the newest
commit is taken. With --all, every address in the sitemap is printed.

The addresses go to standard output, one per line, and the reasoning to
standard error. Nothing is printed when the deploy changed no listed page, or
when no commit names SHA, as happens when a build matched the published site
and the deploy had nothing to commit.
"""
import re
import subprocess
import sys
import urllib.parse

SITE = "https://pablobernabeu.github.io/"

# Asset names that change with the asset's content, not with the page's.
NOISE = [
    # /js/academic.min.<md5>.js
    (re.compile(rb"\.[0-9a-f]{32,64}\.(css|js)\b"), rb".\1"),
    # /css/academic.css?v=<hash>
    (re.compile(rb"\.(css|js)\?v=[0-9a-f]+"), rb".\1"),
    (re.compile(rb'\sintegrity="?sha(?:256|384|512)-[A-Za-z0-9+/=]+"?'), b""),
]


def git(repo, *args, **kwargs):
    return subprocess.run(["git", "-C", repo, *args], check=True,
                          stdout=subprocess.PIPE, **kwargs).stdout


def normalise(html):
    for pattern, replacement in NOISE:
        html = pattern.sub(replacement, html)
    return html


def read_blobs(repo, specs):
    """Return the contents of each '<commit>:<path>' in specs, in order."""
    request = b"".join(spec.encode() + b"\n" for spec in specs)
    output = git(repo, "cat-file", "--batch", input=request)
    blobs, position = [], 0
    for _ in specs:
        header_end = output.index(b"\n", position)
        size = int(output[position:header_end].split()[2])
        start = header_end + 1
        blobs.append(output[start:start + size])
        position = start + size + 1
    return blobs


def changed_pages(repo, commit):
    """Paths of the HTML files that the commit added, or changed beyond asset names."""
    parent = commit + "^"
    fields = git(repo, "diff", "--no-renames", "--name-status", "-z",
                 parent, commit, "--", "*.html").decode().split("\0")
    entries = list(zip(fields[0::2], fields[1::2]))
    added = [path for status, path in entries if status == "A"]
    modified = [path for status, path in entries if status == "M"]
    # In a blob-less clone, one diff fetches every changed file in a single
    # request, where reading them one by one would make a request each.
    git(repo, "diff", "--no-renames", parent, commit, "--", "*.html")
    specs = [f"{rev}:{path}" for path in modified for rev in (parent, commit)]
    blobs = read_blobs(repo, specs)
    changed = [path for path, old, new in zip(modified, blobs[0::2], blobs[1::2])
               if normalise(old) != normalise(new)]
    print(f"The deploy added {len(added)} HTML file(s) and changed {len(modified)}, "
          f"{len(changed)} of them beyond the names of assets.", file=sys.stderr)
    return added + changed


def address(path):
    if path == "index.html" or path.endswith("/index.html"):
        path = path[:-len("index.html")]
    return SITE + path


def main():
    args = [arg for arg in sys.argv[1:] if arg != "--all"]
    if not 1 <= len(args) <= 2:
        sys.exit(__doc__.split("Usage: ")[1].splitlines()[0])
    repo, sha = args[0], (args[1] if len(args) == 2 else "")

    if sha:
        found = git(repo, "log", "--format=%H", "--fixed-strings",
                    f"--grep=Deploy from {sha}").split()
        if not found:
            print(f"No published commit says 'Deploy from {sha}': the deploy had "
                  "nothing to commit. Nothing to submit.", file=sys.stderr)
            return
        commit = found[0].decode()
    else:
        commit = git(repo, "rev-parse", "HEAD").decode().strip()

    sitemap = git(repo, "show", f"{commit}:sitemap.xml").decode("utf-8")
    listed = re.findall(r"<loc>\s*([^<\s]+)\s*</loc>", sitemap)
    if "--all" in sys.argv[1:]:
        print(f"Submitting all {len(listed)} addresses in the sitemap.", file=sys.stderr)
        urls = listed
    else:
        # The sitemap percent-encodes addresses such as /tags/tromsø/.
        by_address = {urllib.parse.unquote(url): url for url in listed}
        urls = sorted(by_address[a] for a in map(address, changed_pages(repo, commit))
                      if a in by_address)
        print(f"{len(urls)} of them are in the sitemap.", file=sys.stderr)
    if urls:
        print("\n".join(urls))


if __name__ == "__main__":
    main()
