---
title: 'UK Guidance Changes: A daily record of the wording of GOV.UK guidance'
type: software
software_kind: web-application
abstract: 'UK Guidance Changes is an unofficial, independent and dated record of the wording of 330 GOV.UK guidance pages, on benefits, visas, pay, tax, housing, childcare, health costs and courts. A program reads every page once a day and stores any change of wording. The site shows the words that were removed and added, the dates between which the change was made, and whether GOV.UK''s own date of the last major update moved with it. Every recorded wording has an address of its own that can be cited.'
authors:
date: "2026-12-18"
featured: false
image:
  caption: ''
  focal_point: ""
  preview_only: true
summary: 'Unofficial daily record of wording changes on 330 GOV.UK guidance pages, with the text before and after each change and an address to cite for every wording.'
categories:
- web application
- open data
tags:
- web application
- open data
- GOV.UK
- public guidance
- web archive
- change tracking
- accountability
- accessibility
- TypeScript
- GitHub Actions
open_materials: true
url_code: 'https://github.com/pablobernabeu/uk-guidance-changes'
links:
- name: Website
  url: 'https://pablobernabeu.github.io/uk-guidance-changes/'
- name: Data
  url: 'https://pablobernabeu.github.io/uk-guidance-changes/data/'
apa_captions: true
---


People act on what a government page says on the day they read it, and later the page may say something else. [**UK Guidance Changes**](https://pablobernabeu.github.io/uk-guidance-changes/) (Bernabeu, 2026) keeps the wording of 330 GOV.UK guidance pages, day by day, and shows each change beside the text that stood there before (Figure 1). It is meant for advisers, caseworkers, journalists, researchers and anybody else who needs to show the wording of a page on a given day. The record is unofficial, and it is not connected with GOV.UK or any other public body.

<figure>
<img src="featured.png" alt="Entry of the record for the GOV.UK page on benefit overpayments, found on 19 December 2026, with a removed sentence about repaying within 6 months struck out and an added passage about recovering money from future benefits underlined" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>An Entry of the Record. Words that GOV.UK removed are struck out, and words that it added are underlined. The dates on the left give the check that found the change and the last time the old wording was seen.</figcaption>
</figure>

## Purpose

GOV.UK keeps a date of the last major update for every page, but 292 of the 330 pages in the record show no date to readers. When an edit is published as minor, both that date and the page's own list of changes stay as they were. Beside each change of wording, the record gives the date and the notes of the change history as GOV.UK's data hold them.

## Pages and Dates

The pages fall into eight topics: benefits, visas and settlement, pay and employment rights, tax and self-employment, housing and renting, students and childcare, health and care costs, and courts, debt and records. Each page of the record has a form that finds the wording on a chosen day, a list of its changes and a feed of its own.

The daily checks began on 16 December 2026. Earlier changes come from copies that [Common Crawl](https://commoncrawl.org/) made of 121 of the pages. Such a change can only be dated as lying between two readings, often weeks and sometimes months apart, so the site keeps these changes apart from those of the daily checks.

## Labels of the Changes

Fixed rules label each changed passage, for instance as a change of an amount, a date, a duty or a condition. They were compared with a random sample of 100 changed passages that a language model, Claude Opus 5.5, had labelled before it saw the labels of the rules. Of the passages that the rules called more than a minor edit, the model agreed on 56 of 65, and the rules found 56 of the 60 that the model called so. The same model had written the rules, and no person has checked the sample, so the figures show how far the rules agree with one reading, and not how often they are right.

## Data, Code and Licences

The whole record can be [downloaded](https://pablobernabeu.github.io/uk-guidance-changes/data/) in CSV and JSON. The text of the pages is reused under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/), and the dates, labels and summaries that the record adds are under the Creative Commons Attribution 4.0 licence.

The program is written in TypeScript and has no runtime dependencies. A scheduled workflow on GitHub Actions reads the pages through the GOV.UK Content API, stores what changed in the repository and rebuilds the site. The [source code is available on GitHub](https://github.com/pablobernabeu/uk-guidance-changes) under the MIT licence. Mistakes and suggestions for pages can be submitted as [issues](https://github.com/pablobernabeu/uk-guidance-changes/issues). The rules for labels use the engine of a sister project, [StillSays](/software/stillsays/).

Until 26 December 2026, the project was called What It Said.

## Reference

Bernabeu, P. (2026). *UK Guidance Changes* (Version 0.3.0) [Computer software]. https://pablobernabeu.github.io/uk-guidance-changes/
