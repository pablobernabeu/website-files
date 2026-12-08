#!/usr/bin/env python3
# Run locally from the repository root: python .github/scripts/check_rmd_twins.py (needs PyYAML).
"""
Check that each R Markdown source under content/ agrees with the .html knitted from it.

Hugo builds the site from the committed .html, not from the .Rmd, so an edit that reaches only
the source never goes live, and an edit made only in the .html is lost at the next knit. For every
content/**/*.Rmd this reports:

  * a missing .html beside it;
  * a stale pair: the last commit to the .Rmd is not an ancestor of the last commit to the .html
    or to its <name>_files folder. A knit that changes only figures leaves the .html
    byte-identical, so a commit to either output counts. This is the deploy's own test;
  * front matter that differs between the two files, compared key by key after parsing. A value
    with inline R (`r ...`) in the .Rmd is evaluated at knit time, so the .html may hold any text
    in its place.

Known differences listed in ALLOWED are reported as warnings. Anything else fails the check
(exit code 1). In GitHub Actions each finding is also an annotation. The deploy does not depend
on this check.
"""
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import yaml

IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"
ROOT = Path(__file__).resolve().parents[2]
SELF = ".github/scripts/check_rmd_twins.py"

# (.Rmd, front-matter key) for each difference that exists today. An entry goes once its post is
# next knitted with the key in the .Rmd; until then the difference is a warning, not a failure.
ALLOWED = {
    # google_scholar: true was added to these three .html files alone in April 2026. Adding it to
    # each .Rmd without a knit would make the pair stale, so it waits for the next knit.
    ("content/post/a-new-function-to-plot-convergence-diagnostics-from-lme4-allfit/index.Rmd",
     "google_scholar"),
    ("content/post/landscape_model/index.Rmd",
     "google_scholar"),
    ("content/post/why-can-t-we-be-friends-plotting-frequentist-lmerTest-and-bayesian-brms-mixed-effects-models/index.en.Rmd",
     "google_scholar"),
}

INLINE_R = re.compile(r"`r[ \t][^`]*`")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def last_commit(*paths):
    return git("log", "-1", "--format=%H", "--", *paths).stdout.strip()


def twin(rmd):
    return rmd[: -len(".Rmd")] + ".html"


def staleness(rmd):
    """Why the pair is stale, or None. The same test as the deploy's."""
    if not (ROOT / twin(rmd)).is_file():
        return "There is no .html beside the .Rmd"
    html_commit = last_commit(twin(rmd), rmd[: -len(".Rmd")] + "_files")
    rmd_commit = last_commit(rmd)
    if not html_commit or not rmd_commit:
        return "The .Rmd or its .html has no Git history"
    if git("merge-base", "--is-ancestor", rmd_commit, html_commit).returncode != 0:
        return "The .Rmd was changed after its .html was last committed"
    return None


def front_matter(path):
    """The front matter as a mapping, and the line of each top-level key; ValueError if unusable."""
    lines = (ROOT / path).read_text(encoding="utf-8-sig").splitlines()
    if not lines or lines[0].rstrip() != "---":
        raise ValueError("has no front matter")
    end = next((i for i in range(1, len(lines)) if lines[i].rstrip() in ("---", "...")), None)
    if end is None:
        raise ValueError("has front matter that is never closed")
    try:
        data = yaml.safe_load("\n".join(lines[1:end])) or {}
    except yaml.YAMLError as error:
        raise ValueError(f"has front matter that is not valid YAML ({error})") from None
    if not isinstance(data, dict):
        raise ValueError("has front matter that is not a mapping")
    key_lines = {}
    for number, line in enumerate(lines[1:end], start=2):
        match = re.match(r"([^\s#:'\"-][^:]*?)\s*:(\s|$)", line)
        if match:
            key_lines.setdefault(match.group(1), number)
    return data, key_lines


def agree(source, knitted):
    if isinstance(source, str) and INLINE_R.search(source):
        pattern = ".*".join(re.escape(part) for part in INLINE_R.split(source))
        text = "" if knitted is None else str(knitted)
        return re.fullmatch(pattern, text, re.DOTALL) is not None
    # Strict on type, since True == 1 in Python but not in the page's front matter.
    if type(source) is not type(knitted):
        return False
    if isinstance(source, dict):
        return source.keys() == knitted.keys() and all(
            agree(source[k], knitted[k]) for k in source)
    if isinstance(source, list):
        return len(source) == len(knitted) and all(map(agree, source, knitted))
    return source == knitted


SHORT = 60    # a value up to this length is printed whole
CONTEXT = 25  # characters printed either side of the first difference in a longer value
ESCAPES = str.maketrans({"\n": "\\n", "\r": "\\r", "\t": "\\t"})


def one_line(value):
    """A front-matter value in YAML flow style, on one line."""
    def dump(**style):
        text = yaml.safe_dump(value, default_flow_style=True, allow_unicode=True, width=10**6,
                              **style)
        return text.strip().removesuffix("...").strip()
    text = dump()
    # A string with line breaks is written over several lines unless it is double-quoted.
    return dump(default_style='"') if "\n" in text else text


def window(text, start):
    left, right = max(0, start - CONTEXT), start + CONTEXT
    return ("..." if left else "") + text[left:right] + ("..." if right < len(text) else "")


def contrast(source, knitted, key):
    """What each file has at key. Long values are cut around their first difference, since a
    summary or a list of tags that differs only near its end would otherwise print the same."""
    if key not in source or key not in knitted:
        a, b = (one_line(m[key]) if key in m else "no such key" for m in (source, knitted))
        a, b = (t if len(t) <= SHORT else t[: SHORT - 3] + "..." for t in (a, b))
        return f"the .Rmd has {a}, the .html has {b}"
    a, b = one_line(source[key]), one_line(knitted[key])
    if max(len(a), len(b)) <= SHORT:
        return f"the .Rmd has {a}, the .html has {b}"
    if isinstance(source[key], str) and isinstance(knitted[key], str):
        # The raw text, so that the position counts characters of the value itself.
        start = len(os.path.commonprefix([source[key], knitted[key]]))
        a, b = ("'" + window(v, start).translate(ESCAPES) + "'"
                for v in (source[key], knitted[key]))
        return f"from character {start + 1}, the .Rmd has {a}, the .html has {b}"
    start = len(os.path.commonprefix([a, b]))
    return f"the .Rmd has {window(a, start)}, the .html has {window(b, start)}"


def front_matter_findings(rmd):
    """(path, line, key, message) for each disagreement between the two front-matter blocks."""
    try:
        source, source_lines = front_matter(rmd)
    except ValueError as error:
        return [(rmd, None, None, f"The .Rmd {error}.")]
    try:
        knitted, knitted_lines = front_matter(twin(rmd))
    except ValueError as error:
        return [(twin(rmd), None, None, f"The .html {error}.")]
    out = []
    for key in sorted(source.keys() | knitted.keys(), key=str):
        if key in source and key in knitted and agree(source[key], knitted[key]):
            continue
        message = (f"Front matter differs from the .html at '{key}': "
                   f"{contrast(source, knitted, key)}.")
        if key in source:
            out.append((rmd, source_lines.get(str(key)), key, message))
        else:
            out.append((twin(rmd), knitted_lines.get(str(key)), key, message))
    return out


def escape(text, prop=False):
    text = text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    return text.replace(":", "%3A").replace(",", "%2C") if prop else text


def report(level, path, line, message):
    if IN_CI:
        where = f"file={escape(path, True)}" + (f",line={line}" if line else "")
        print(f"::{level} {where},title=Rmd twin check::{escape(message)}")
    else:
        print(f"{level.upper()}: {path}" + (f":{line}" if line else "") + f": {message}")


def main():
    if git("rev-parse", "--is-shallow-repository").stdout.strip() != "false":
        report("error", SELF, None, "The staleness test needs the full commit history, and this "
                                    "checkout is shallow or not a Git repository.")
        return 1

    rmds = sorted(
        Path(folder, name).relative_to(ROOT).as_posix()
        for folder, _dirs, names in os.walk(ROOT / "content")
        for name in names if name.endswith(".Rmd"))

    # Each git call walks the history on its own, so run them side by side.
    with ThreadPoolExecutor(max_workers=8) as pool:
        stale = dict(zip(rmds, pool.map(staleness, rmds)))

    errors = warnings = 0
    seen = set()
    for rmd in rmds:
        if stale[rmd]:
            report("error", rmd, None,
                   f"{stale[rmd]}. Knit the post and commit the .html together with the .Rmd.")
            errors += 1
        if not (ROOT / twin(rmd)).is_file():
            continue
        for path, line, key, message in front_matter_findings(rmd):
            if (rmd, key) in ALLOWED:
                seen.add((rmd, key))
                report("warning", path, line,
                       f"{message} A known difference, allowed until the post is next knitted.")
                warnings += 1
            else:
                report("error", path, line, message)
                errors += 1

    for rmd, key in sorted(ALLOWED - seen):
        report("notice", SELF, None, f"'{key}' no longer differs in {rmd}: remove it from ALLOWED.")

    print(f"Checked {len(rmds)} .Rmd/.html pairs: {errors} failure(s), {warnings} warning(s).")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
