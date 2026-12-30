#!/usr/bin/env python3
"""Replace the CV on the website with a new PDF.

The website serves static/cv-pablo-bernabeu.pdf, at /cv-pablo-bernabeu.pdf and
/cv/. This script checks that the new file is a complete PDF, copies it there,
commits it on master and pushes, which deploys the site. Run it from anywhere:

    python scripts/update_cv.py path/to/new-cv.pdf

With --no-push, it stops after the copy and leaves the commit to you. Running it
again with the same file changes nothing.
"""

import argparse
import filecmp
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = Path("static/cv-pablo-bernabeu.pdf")
MAX_MB = 25


def problem(pdf: Path) -> str:
    """Say what is wrong with the file, or return an empty string."""
    if not pdf.is_file():
        return f"{pdf} does not exist"
    data = pdf.read_bytes()
    if not data.startswith(b"%PDF"):
        return f"{pdf.name} is not a PDF"
    # A file cut short in a copy or a download keeps its header and loses its end.
    if b"%%EOF" not in data[-2048:]:
        return f"{pdf.name} is incomplete: it has no end-of-file marker"
    if len(data) > MAX_MB * 1024 * 1024:
        return f"{pdf.name} is larger than {MAX_MB} MB"
    return ""


def git(*arguments: str) -> str:
    done = subprocess.run(
        ["git", *arguments], cwd=ROOT, check=True, capture_output=True, text=True
    )
    return done.stdout.strip()


def main() -> int:
    parser = argparse.ArgumentParser(description="Replace the CV on the website.")
    parser.add_argument("pdf", type=Path, help="the new CV")
    parser.add_argument("--no-push", action="store_true", help="only copy the file")
    options = parser.parse_args()

    fault = problem(options.pdf)
    if fault:
        print(f"Nothing was changed: {fault}.")
        return 1
    if not options.no_push:
        branch = git("branch", "--show-current")
        if branch != "master":
            print(f"Nothing was changed: this clone is on '{branch}', not on 'master'.")
            return 1
        git("pull", "--quiet", "--ff-only", "origin", "master")
    target = ROOT / TARGET
    if target.exists() and filecmp.cmp(options.pdf, target, shallow=False):
        print("The website already has this CV.")
        return 0
    shutil.copyfile(options.pdf, target)
    print(f"Copied {options.pdf.name} ({target.stat().st_size / 1024:,.0f} KB) to {TARGET}.")
    if options.no_push:
        return 0
    git("add", str(TARGET))
    git("commit", "--quiet", "-m", "Update the CV", "--", str(TARGET))
    git("push", "--quiet", "origin", "master")
    print("Committed and pushed. The site shows it once the deployment ends.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        print(f"'{' '.join(error.cmd)}' failed:\n{error.stderr}")
        sys.exit(1)
