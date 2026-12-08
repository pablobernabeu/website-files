#!/usr/bin/env python3
"""
Check that the related references on the built pages carry no live markup
beyond what a reference may hold.

A publication page inlines its bundle's related-references.html as raw HTML
(layouts/partials/related-references.html). The references in it are
third-party text, which scripts/collect_related_references.R collects from
Crossref and commits without review, and which turns any markup other than
<em>, <strong>, <sub>, <sup> and the DOI link into text (sanitise_citation_body
and lint rule 15). This check catches a change or a hand edit that gets round
it before the page is published.

Inside each <div class="related-references"> it allows only:
  - <div class="...">, the list's own wrapper;
  - <p>, one per reference;
  - <em>, <strong>, <sub> and <sup>;
  - <a href="https://doi.org/..." class="uri">, the DOI link;
  - <script type="application/json"> with class ref-metadata or scopus-queries.
None but these may carry attributes. Any other tag fails, as does an attribute
whose name starts with 'on', a value that holds 'javascript:', a comment or
other markup declaration, and any end tag
inside a reference other than those of the inline tags above: a stray </div>
would close the block early and put what follows it out of reach of this
check. For the same reason a ref-metadata block found outside the block fails.

Exit code: 1 when any page fails, 0 otherwise.

Usage: check_related_references_markup.py [SITE_DIR]   (default: public)
"""
import os
import re
import sys
from html.parser import HTMLParser

SITE_DIR = sys.argv[1] if len(sys.argv) > 1 else "public"
IN_CI = os.environ.get("GITHUB_ACTIONS") == "true"

BLOCK = re.compile(r"""class=["']?related-references\b""")
INLINE = {"em", "strong", "sub", "sup"}
DOI_HREF = re.compile(r"https://doi\.org/[^\s\"'<>`]+")
SCRIPT_CLASSES = {"ref-metadata", "scopus-queries"}


class ReferenceChecker(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.depth = 0          # nesting of <div> inside the block; 0 is outside
        self.in_reference = False
        self.references = 0
        self.problems = []

    def problem(self, reason):
        tag = self.get_starttag_text() or ""
        line, _ = self.getpos()
        self.problems.append(f"line {line}: {reason}: {tag[:120]}")

    def handle_starttag(self, tag, attrs):
        names = {name for name, _ in attrs}
        values = dict(attrs)
        classes = (values.get("class") or "").split()
        if self.depth == 0:
            if tag == "div" and "related-references" in classes:
                self.depth = 1
            elif tag == "script" and "ref-metadata" in classes:
                self.problem("reference metadata outside the related-references block")
            return

        for name, value in attrs:
            if name.startswith("on"):
                self.problem(f"event attribute '{name}'")
            # Browsers ignore white space and control characters in a scheme.
            if value and "javascript:" in re.sub(r"[\x00-\x20]", "", value).lower():
                self.problem(f"'javascript:' in '{name}'")

        if tag == "p":
            ok = not attrs and not self.in_reference
            self.in_reference = True
            self.references += 1
        elif tag in INLINE:
            ok = not attrs and self.in_reference
        elif tag == "a":
            ok = (self.in_reference and names == {"href", "class"}
                  and values["class"] == "uri"
                  and DOI_HREF.fullmatch(values["href"] or "") is not None)
        elif tag == "div":
            ok = names <= {"class"} and not self.in_reference
            self.depth += 1
        elif tag == "script":
            ok = (not self.in_reference and names <= {"type", "class", "data-src"}
                  and values.get("type") == "application/json"
                  and len(classes) == 1 and classes[0] in SCRIPT_CLASSES)
        else:
            ok = False
        if not ok:
            self.problem(f"<{tag}> not allowed here")

    # A reference never holds a comment, declaration or processing instruction,
    # and browsers end some of these sooner than this parser does ('<!-->' is a
    # whole comment to a browser), so markup that follows would be read here as
    # inert text while it runs on the page.
    def handle_comment(self, data):
        self.markup_declaration(f"<!--{data[:100]}")

    def handle_decl(self, decl):
        self.markup_declaration(f"<!{decl[:100]}")

    def unknown_decl(self, data):
        self.markup_declaration(f"<![{data[:100]}")

    def handle_pi(self, data):
        self.markup_declaration(f"<?{data[:100]}")

    def markup_declaration(self, text):
        if self.depth:
            self.problems.append(f"line {self.getpos()[0]}: not allowed here: {text}")

    def handle_endtag(self, tag):
        if self.depth == 0:
            return
        if self.in_reference and tag not in INLINE | {"a", "p"}:
            self.problems.append(f"line {self.getpos()[0]}: </{tag}> inside a reference")
        if tag == "p":
            self.in_reference = False
        elif tag == "div":
            self.depth -= 1


def main():
    if not os.path.isdir(SITE_DIR):
        sys.exit(f"{SITE_DIR} is not a directory")
    pages = 0
    references = 0
    failed = []
    for folder, _, names in os.walk(SITE_DIR):
        for name in sorted(names):
            if not name.endswith(".html"):
                continue
            path = os.path.join(folder, name)
            with open(path, encoding="utf-8", errors="replace") as handle:
                text = handle.read()
            if not BLOCK.search(text):
                continue
            checker = ReferenceChecker()
            checker.feed(text)
            checker.close()
            pages += 1
            references += checker.references
            if checker.problems:
                failed.append((os.path.relpath(path, SITE_DIR), checker.problems))
    failed.sort()

    count = sum(len(problems) for _, problems in failed)
    print(f"Checked {references} related reference(s) on {pages} page(s) in "
          f"{SITE_DIR}: {count} problem(s).")
    for path, problems in failed:
        for problem in problems:
            print(f"  {path}: {problem}")
            if IN_CI:
                print(f"::error title=Markup in a related reference::{path}: {problem}")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if failed and summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(f"{count} piece(s) of markup in the related references are not "
                         "allowed there:\n")
            handle.writelines(f"- `{path}`: {problem}\n"
                              for path, problems in failed for problem in problems)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
