---
title: "mixedcheck: Design audits and random-effects plans for mixed-effects models"
type: software
software_kind:
  - package
authors:
  - 'Bernabeu, P.'
date: '2027-01-07'
draft: true
apa_captions: true
slug: mixedcheck
publication: 'GitHub'
categories:
  - software
tags:
  - software
  - R
  - Python
  - linear mixed-effects models
  - random effects
  - study design
abstract: 'Twin R and Python packages that audit the design of a study before a mixed-effects model is fitted. mixedcheck plans the random effects of the model without reading the outcome and writes results documents that record each access to the outcome.'
summary: 'Design audits and random-effects plans for mixed-effects models in R and Python.'
featured: no
open_materials: true
url_code: https://github.com/pablobernabeu/mixedcheck
links:
  - name: R documentation
    url: https://pablobernabeu.github.io/mixedcheck/r/
    group: R
    short: Documentation
    list: false
  - name: Python documentation
    url: https://pablobernabeu.github.io/mixedcheck/python/
    group: Python
    short: Documentation
    list: false
  - name: Blog post
    url: /2027/mixedcheck-plan-the-random-effects-before-the-data-arrive/
image:
  caption: ''
  focal_point: 'Center'
  preview_only: true
projects: []
---

## Overview

mixedcheck (Bernabeu, 2026) examines the design of a study before a mixed-effects model is fitted to its data. From the data or an empty layout, a formula and a declaration of the design, it writes a plan for the random effects without reading the outcome. The plan states the most complex random effects that the design supports and the order in which they may be simplified. It also names the terms that every simplification keeps and the rule that will choose among the resulting models. The R and Python packages share their checks and write the same plan from the same inputs. The current version writes and checks plans but fits no models, and its plans are not yet meant for preregistration.

## Order of Simplification

Figure 1 shows a plan for a semantic-priming study in which 30 participants respond to 24 words. Each rung is one model. The random intercepts and the slopes of the priming effect stay in every rung, since the study sets out to estimate that effect. The correlations between random effects and the slopes of the covariates may go, in a fixed order.

<figure>
<img src="images/ladder-1.png" alt="Grid of six random effects by five rungs. The intercepts and the slopes of prime for participants and for items are framed as protected in every rung, whereas correlations and the slopes of the covariates are removed one step at a time. Both lme4 and brms can fit every rung" loading="lazy" decoding="async" style="display:block;width:100%;height:auto;">
<figcaption>Random Effects of Each Rung of a Plan. Thick frames mark the random effects that no rung removes. The last two rows show whether each modelling package can fit the rung.</figcaption>
</figure>

## Design Audits

An audit compares a formula with the design and reports what the design cannot support. Examples are random effects that the data cannot separate from one another, slopes for predictors that do not vary within the group, and rows that share an identifier. The [companion blog post](/2027/mixedcheck-plan-the-random-effects-before-the-data-arrive/) shows a case, and the [R documentation](https://pablobernabeu.github.io/mixedcheck/r/) and [Python documentation](https://pablobernabeu.github.io/mixedcheck/python/) list every check.

## References

Bernabeu, P. (2026). *mixedcheck: Design audits and random-effects plans for mixed-effects models* [Computer software]. https://pablobernabeu.github.io/mixedcheck/
