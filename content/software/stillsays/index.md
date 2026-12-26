---
title: 'StillSays: Compare a text with its translation'
type: software
software_kind: web-application
abstract: 'StillSays compares a document with its translation, or with a simpler rewrite of it in English, and points to the numbers, dates, times, links, negatives and passages that do not match. It is for people who have to send out a version that they cannot fully check, such as staff in councils, clinics, schools and charities. The comparison runs in the browser, and nothing is uploaded. The site publishes how often the checks miss an error and how often they flag a text without one.'
authors:
date: "2026-12-20"
featured: false
image:
  caption: ''
  focal_point: ""
  preview_only: true
summary: 'Browser tool that compares a document with its translation or plain-English rewrite and points to numbers, dates, links and negatives that do not match, without uploading anything.'
categories:
- web application
- language technology
tags:
- web application
- translation
- plain English
- multilingualism
- quality assurance
- evaluation
- privacy
- accessibility
- TypeScript
- WebAssembly
open_materials: true
url_code: 'https://github.com/pablobernabeu/stillsays'
links:
- name: Web application
  url: 'https://pablobernabeu.github.io/stillsays/'
- name: Test results
  url: 'https://pablobernabeu.github.io/stillsays/evidence.html'
apa_captions: true
---


[**StillSays**](https://pablobernabeu.github.io/stillsays/) (Bernabeu, 2026) puts a document beside its translation, or beside a simpler version of it in English, and looks for differences that can be found by rule. Each difference is worded as a question that can be put to a speaker of the language or to the author (Figure 1). The comparison happens on the visitor's own computer, so the tool can be used in offices where documents may not be sent to an online service.

<figure>
<img src="featured.png" alt="Three findings in a letter in English and Spanish: a telephone number whose last digits differ, a lost 'not' and 28 days that became 18, each with the two passages side by side and a question for a speaker of Spanish" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>Three Findings in a Short Letter. Each card shows the two passages side by side, marks the words that do not match and suggests a question for a speaker of the language.</figcaption>
</figure>

## Checks and Languages

StillSays compares numbers, dates, times, links, addresses, telephone numbers and negatives, and it notices passages without a counterpart. In English rewrites, it also compares words of obligation, such as 'must' and 'should'. Translations can be checked between English and 31 languages, although some checks are left out in a language where the tests found them unreliable. An optional step translates the other language back into rough English, also on the visitor's computer, with the engine of [Firefox Translations](https://github.com/mozilla/translations). The tool can then look for missing sentences.

## Test Results

The checks were tested by planting about 24,000 errors, one at a time, in texts that had played no part in writing the rules. In each of the six languages with such texts, the checks found at least 99% of the changed numbers and every changed date. They are much weaker on other errors. With word lists alone, they found only 30% of the negatives removed from Arabic translations.

Real translations are harder. Where professional annotators had marked the errors in translations, most of them made by machine, StillSays pointed to about 1 in 4 of the serious errors that involved a figure, a date, a negative or something left out. On 109 leaflets and guides from GOV.UK, a language model judged 47 of the 67 main findings to be false and 9 to be real, and no person has checked its verdicts. The [evidence page](https://pablobernabeu.github.io/stillsays/evidence.html) gives the figures for each language.

## Limits

StillSays does not judge whether a translation is good. It says nothing about names, tone, fluency or a wrongly chosen word, and an empty list means only that its checks found nothing. Where a mistake could harm somebody, as in health information, consent forms, legal notices or safety instructions, a qualified translator who did not make the translation should check it.

## Source Code and Contributions

The tool is written in TypeScript and has no runtime dependencies. The [source code is available on GitHub](https://github.com/pablobernabeu/stillsays) under the MIT licence, with the scripts and the results of the tests. Missed errors and corrections to the word lists can be submitted as [issues](https://github.com/pablobernabeu/stillsays/issues). A sister project, [UK Guidance Changes](/software/uk-guidance-changes/), uses the same engine to label changes in the wording of GOV.UK guidance.

## Reference

Bernabeu, P. (2026). *StillSays* (Version 0.1.1) [Computer software]. https://pablobernabeu.github.io/stillsays/
