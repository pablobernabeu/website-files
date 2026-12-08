---
title: "theoryforge: Systematic theory development"
type: software
software_kind:
  - package
  - web-application
aliases:
  - '/publication/theoryforge/'
authors:
  - 'Bernabeu, P.'
date: '2026-09-01'
apa_captions: true
slug: theoryforge
publication: 'Version 0.6.0 [Computer software]. Comprehensive R Archive Network (CRAN) and PyPI'
doi: 10.32614/CRAN.package.theoryforge
doi_group: R
citations:
  - label: 'Citation (CRAN)'
    file: cite-cran.bib
    group: R
  - label: 'Citation (PyPI)'
    file: cite-pypi.bib
    group: Python
categories:
  - software
tags:
  - software
  - R
  - Python
  - theory
  - metascience
  - preregistration
abstract: 'Twin R and Python packages for representing scientific theories as versioned, machine-checkable objects. theoryforge validates theory files, evaluates their specification, derives testable implications, compares amendments, and exports diagrams and preregistration materials.'
summary: 'Versioned, machine-checkable scientific theories in R and Python.'
featured: no
open_materials: true
url_code: https://github.com/pablobernabeu/theoryforge
links:
  - name: R documentation
    url: https://pablobernabeu.github.io/theoryforge/r/
    group: R
    short: Documentation
  - name: Python documentation
    url: https://pablobernabeu.github.io/theoryforge/python/
    group: Python
    short: Documentation
  - name: Browser apps
    url: https://pablobernabeu.github.io/theoryforge/
  - name: CRAN
    url: https://CRAN.R-project.org/package=theoryforge
    group: R
  - name: PyPI
    url: https://pypi.org/project/theoryforge/
    group: Python
  - name: Blog post
    url: /2026/theoryforge-a-theory-you-can-check/
package_docs:
  - name: R documentation
    url: https://pablobernabeu.github.io/theoryforge/r/
  - name: Python documentation
    url: https://pablobernabeu.github.io/theoryforge/python/
  - name: Browser apps
    url: https://pablobernabeu.github.io/theoryforge/
image:
  caption: ''
  focal_point: 'Center'
  preview_only: true
projects: []
---

## Overview

theoryforge (Bernabeu, 2026a, 2026b) represents a scientific theory as a versioned, machine-checkable document. Constructs, propositions, predictions, alternatives and provenance are linked by identifiers, so the package can validate the specification, derive implications, compare amendments and export a reviewable dossier. The checks assess the completeness and internal coherence of a specification, which is a separate matter from whether the theory is true. Figure 1 sets out that workflow, from the theory file to the dossier.

<figure>
<img src="images/theoryforge-workflow.svg" alt="Workflow diagram: a structured theory file is validated, used to derive testable implications, compared with a rival theory and preserved as a versioned dossier" width="1200" height="470" loading="lazy" decoding="async" style="display:block;width:100%;height:auto;">
<figcaption>The theoryforge Workflow, From Theory File to Dossier. The dashed return path carries an amended theory back through the same checks that the first version passed.</figcaption>
</figure>

## Reproducible Theory Development

Store the theory document, schema version, validation report, derived implications, data-generating assumptions and checksum together. The [R documentation](https://pablobernabeu.github.io/theoryforge/r/), [Python documentation](https://pablobernabeu.github.io/theoryforge/python/), [browser apps](https://pablobernabeu.github.io/theoryforge/) and [companion blog post](/2026/theoryforge-a-theory-you-can-check/) show how the same specification supports formalisation, testing and preregistration.

## References

Bernabeu, P. (2026a). *theoryforge: Systematic theory development* (Version 0.6.0) [Computer software]. Comprehensive R Archive Network (CRAN). https://doi.org/10.32614/CRAN.package.theoryforge

Bernabeu, P. (2026b). *theoryforge: Systematic theory development* (Version 0.6.0) [Computer software]. PyPI. https://pypi.org/project/theoryforge/0.6.0/
