#!/usr/bin/env python3
# Run locally from the repository root: python .github/scripts/update_package_versions.py --dry-run
"""
Keep the package pages citing the current CRAN and PyPI release of each package.

A package page under content/software/ cites its R package, its Python package or both, through a
.bib file behind each Citation button and an APA reference in the page itself. Both name a
version. An R package is cited by its CRAN DOI (10.32614/CRAN.package.<name>), which every version
shares. PyPI assigns no DOI, so a Python package is cited by the DOI of Zenodo's record of the
release, which is different for each version. Its .bib has a Zenodo DOI and the note
'Python package', and its title starts with the package's name.

This reads the current release of each from its registry (the package's DESCRIPTION file on CRAN,
the JSON API on PyPI). Where the release is newer than the version cited, it rewrites the version
in the .bib and in the page's reference to the same entry and, for a Python package, replaces the
DOI with that of Zenodo's record of the new release.

Some things are reported and left for a hand edit:

  * a release from a later year than the one cited, since the year, the 2026a/2026b letters and
    the in-text citations change together;
  * a registry title that no longer matches the cited title (titles are in sentence case here);
  * a Python release that Zenodo has not archived yet, since it has no DOI to cite;
  * a reference that cannot be found in the page, is found more than once or disagrees with its
    .bib, and a registry version that is older than the cited one or not a plain release.

Posts are not read: each cites the version it was rendered with.

--dry-run reports without writing. --summary FILE writes a Markdown account of the changes, which
the workflow uses as the pull request description. A registry that cannot be reached is reported
and its entries are left as they are, so the exit code is 0 unless the script itself fails.
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOFTWARE = ROOT / "content" / "software"
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"
USER_AGENT = "package-version-check/1.0 (Python urllib)"

CRAN_DOI = re.compile(r"10\.32614/CRAN\.package\.([A-Za-z0-9.]+)")
ZENODO_DOI = re.compile(r"10\.5281/zenodo\.(\d+)")
ZENODO_API = "https://zenodo.org/api/records"
BIB_FIELD = re.compile(r"^(\s*)(\w+)(\s*=\s*)\{(.*)\}(\s*,?\s*)$")
REF_VERSION = re.compile(r"\(Version ([^)\s]+)\)")
RELEASE = re.compile(r"\d+(\.\d+)*")


def fetch(url, attempts=3):
    """The body at url, retried on network errors; HTTPError 404 at once."""
    for attempt in range(1, attempts + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read().decode("utf-8")
        except urllib.error.HTTPError as err:
            if err.code == 404 or attempt == attempts:
                raise
        except OSError:  # URLError, timeouts and dropped connections
            if attempt == attempts:
                raise
        time.sleep(10 * attempt)


def cran_release(name):
    """CRAN's DESCRIPTION file, which carries the version, title and publication date."""
    fields, key = {}, None
    for line in fetch(f"https://cloud.r-project.org/web/packages/{name}/DESCRIPTION").splitlines():
        if line[:1] in (" ", "\t") and key:
            fields[key] += " " + line.strip()
        elif ":" in line:
            key, _, value = line.partition(":")
            key = key.strip()
            fields[key] = value.strip()
    return {
        "version": fields.get("Version", ""),
        "title": fields.get("Title", ""),
        "date": fields.get("Date/Publication", "")[:10],
        "page": f"https://CRAN.R-project.org/package={name}",
    }


def pypi_release(name):
    """PyPI's JSON API. info.version is the latest release that is neither a pre-release nor
    yanked; urls lists that release's files, whose upload time dates it."""
    data = json.loads(fetch(f"https://pypi.org/pypi/{name}/json"))
    info, files = data["info"], data.get("urls") or []
    version = info.get("version", "")
    return {
        "version": "" if info.get("yanked") else version,
        "title": info.get("summary") or "",
        "date": (files[0].get("upload_time_iso_8601") or "")[:10] if files else "",
        "page": f"https://pypi.org/project/{name}/{version}/",
    }


REGISTRIES = {"CRAN": cran_release, "PyPI": pypi_release}


def zenodo_doi(cited_doi, version):
    """The DOI of Zenodo's record of a version, or None if there is none. The record cited now
    names the concept that groups every version of the package. A version archived twice has two
    records, and the later one is taken. 25 is the most that Zenodo lists without an account, and
    the newest come first."""
    record = ZENODO_DOI.fullmatch(cited_doi).group(1)
    concept = json.loads(fetch(f"{ZENODO_API}/{record}"))["conceptrecid"]
    found = json.loads(fetch(f"{ZENODO_API}?q=conceptrecid:{concept}"
                             "&all_versions=true&sort=mostrecent&size=25"))
    records = [hit["id"] for hit in found["hits"]["hits"]
               if hit["metadata"].get("version", "").lstrip("v") == version]
    return f"10.5281/zenodo.{max(records)}" if records else None


def release_key(version):
    """A version as a tuple of integers for comparison, or None if it is not a plain release."""
    if not RELEASE.fullmatch(version):
        return None
    parts = [int(p) for p in version.split(".")]
    return tuple(parts + [0] * (4 - len(parts)))


def plain(title):
    """A title reduced for comparison: no braces, quotes, case or final full stop."""
    title = re.sub(r"[{}'\"]", "", title)
    return re.sub(r"\s+", " ", title).strip().rstrip(".").lower()


class Files:
    """The text of each file read, kept with its own line endings until it is written."""

    def __init__(self):
        self.text, self.changed = {}, set()

    def read(self, path):
        if path not in self.text:
            with open(path, encoding="utf-8", newline="") as fh:
                self.text[path] = fh.read()
        return self.text[path]

    def update(self, path, text):
        if text != self.read(path):
            self.text[path] = text
            self.changed.add(path)

    def write(self):
        for path in sorted(self.changed):
            with open(path, "w", encoding="utf-8", newline="") as fh:
                fh.write(self.text[path])


def bib_entries(files):
    """Each package .bib under content/software/ with its registry, package and fields."""
    for bib in sorted(SOFTWARE.glob("*/*.bib")):
        fields = {}
        for line in files.read(bib).splitlines():
            m = BIB_FIELD.match(line)
            if m:
                fields[m.group(2).lower()] = m.group(4)
        if "version" not in fields:
            continue
        doi = CRAN_DOI.fullmatch(fields.get("doi", ""))
        if doi:
            yield bib, "CRAN", doi.group(1), fields
        elif (ZENODO_DOI.fullmatch(fields.get("doi", ""))
              and fields.get("note") == "Python package"):
            name = re.sub(r"[{}]", "", fields.get("title", "")).split(":")[0].strip()
            yield bib, "PyPI", name, fields


def pages_of(bundle):
    """The page files of a bundle: index.md, or an .Rmd with the .html knitted from it, which
    must change together."""
    return sorted(p for p in bundle.glob("index*") if p.suffix in (".md", ".Rmd", ".html"))


def reference_marker(doi):
    """Matches a DOI, and not a longer one that begins with it."""
    return re.compile(re.escape(doi) + r"(?![\w.])")


def set_bib_field(text, field, value):
    def repl(m):
        return f"{m.group(1)}{m.group(2)}{m.group(3)}{{{value}}}{m.group(5)}"
    lines = text.splitlines(keepends=True)
    for i, line in enumerate(lines):
        body = line.rstrip("\r\n")
        m = BIB_FIELD.match(body)
        if m and m.group(2).lower() == field:
            lines[i] = BIB_FIELD.sub(repl, body) + line[len(body):]
    return "".join(lines)


def check(files, bib, registry, name, fields, release, changes, notes):
    """Compare one .bib entry with its registry and record the edits it needs."""
    rel = bib.relative_to(ROOT).as_posix()
    label = f"{name} ({registry})"
    cited, current = fields["version"], release["version"]
    # The cited title follows the package name. A PyPI summary may run on past it.
    title, wanted = plain(release["title"]), plain(fields.get("title", "")).split(": ", 1)[-1]
    if title and not (title == wanted or registry == "PyPI" and title.startswith(wanted)):
        notes.append(f"{label}: the title on {registry} is now '{release['title']}', "
                     f"while {rel} cites '{fields.get('title', '')}'.")
    if not current or release_key(current) is None or release_key(cited) is None:
        notes.append(f"{label}: cannot compare the cited version '{cited}' with "
                     f"'{current or 'none'}' on {registry}.")
        return
    if release_key(current) <= release_key(cited):
        if release_key(current) < release_key(cited):
            notes.append(f"{label}: {rel} cites {cited}, but {registry} has {current}.")
        return

    cited_doi = new_doi = fields["doi"]
    if registry == "PyPI":
        try:
            new_doi = zenodo_doi(cited_doi, current)
        except (OSError, ValueError, KeyError) as err:
            notes.append(f"{label}: could not read Zenodo ({err}), so {rel} still cites {cited}.")
            return
        if not new_doi:
            notes.append(f"{label}: {current} is on PyPI, but Zenodo has no record of it, so "
                         f"{rel} still cites {cited}.")
            return

    # The reference in the page that cites the same entry, found by its DOI.
    marker = reference_marker(cited_doi)
    edits = []
    for page in pages_of(bib.parent):
        lines = files.read(page).splitlines(keepends=True)
        hits = [i for i, line in enumerate(lines)
                if marker.search(line) and REF_VERSION.search(line)]
        page_rel = page.relative_to(ROOT).as_posix()
        if len(hits) != 1:
            notes.append(f"{label}: {page_rel} has {len(hits)} references to it, not one, "
                         f"so it still cites {cited}.")
            return
        line = lines[hits[0]]
        if REF_VERSION.search(line).group(1) != cited:
            notes.append(f"{label}: {page_rel} cites {REF_VERSION.search(line).group(1)} and "
                         f"{rel} cites {cited}, so neither was changed.")
            return
        line = REF_VERSION.sub(f"(Version {current})", line, count=1)
        lines[hits[0]] = marker.sub(new_doi, line)
        edits.append((page, "".join(lines)))

    if not edits:
        notes.append(f"{label}: {rel} has no page beside it, so it still cites {cited}.")
        return
    text = set_bib_field(files.read(bib), "version", current)
    if new_doi != cited_doi:
        text = set_bib_field(text, "doi", new_doi)
        text = set_bib_field(text, "url", f"https://doi.org/{new_doi}")
    files.update(bib, text)
    for page, page_text in edits:
        files.update(page, page_text)

    year = release["date"][:4]
    if year and year != fields.get("year"):
        notes.append(f"{label}: {current} was released in {year}, but the references give "
                     f"{fields.get('year')}. The year, its letter (as in 2026a) and the in-text "
                     f"citations in {pages_of(bib.parent)[0].relative_to(ROOT).as_posix()} "
                     f"need changing together.")
    changes.append((name, registry, cited, current, release))


def summary(changes, notes, files):
    out = []
    if changes:
        out += ["The package pages now cite the current release on each registry.", "",
                "| Package | Registry | Cited | Current | Released |",
                "|---|---|---|---|---|"]
        for name, registry, cited, current, release in sorted(changes, key=lambda c: c[:2]):
            out.append(f"| {name} | {registry} | {cited} | [{current}]({release['page']}) "
                       f"| {release['date'] or 'unknown'} |")
        out += ["", "Files changed: " + ", ".join(
            f"`{p.relative_to(ROOT).as_posix()}`" for p in sorted(files.changed)) + "."]
    else:
        out.append("No citation needs a newer version.")
    if notes:
        out += ["", "Left as they are:", ""] + [f"- {n}" for n in notes]
    if changes:
        out += ["", "Posts are unchanged: each cites the version it was rendered with.", "",
                "This pull request was opened with GITHUB_TOKEN, so no other workflow runs on "
                "it. The spell check and the CRAN name check run on master after the merge, "
                "together with the deploy."]
    return "\n".join(out) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="report without writing")
    parser.add_argument("--summary", help="write a Markdown account of the changes here")
    args = parser.parse_args()

    files, changes, notes, cache = Files(), [], [], {}
    entries = list(bib_entries(files))
    for bib, registry, name, fields in entries:
        if (registry, name) not in cache:
            try:
                cache[registry, name] = REGISTRIES[registry](name)
            except (OSError, ValueError, KeyError) as err:
                cache[registry, name] = None
                notes.append(f"{name} ({registry}): could not read the registry ({err}).")
        if cache[registry, name]:
            check(files, bib, registry, name, fields, cache[registry, name], changes, notes)

    for name, registry, cited, current, _ in changes:
        print(f"{name} ({registry}): {cited} -> {current}")
    for note in notes:
        print(f"Note: {note}")
        if IN_CI:
            print(f"::warning::{note}")
    print(f"Package versions: {len(entries)} citation(s) read, {len(changes)} to update"
          + (" (dry run, nothing written)." if args.dry_run else "."))
    if not changes:
        print("No change.")
    if not args.dry_run:
        files.write()
    text = summary(changes, notes, files)
    if args.summary:
        Path(args.summary).write_text(text, encoding="utf-8")
    if IN_CI and os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as fh:
            fh.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
