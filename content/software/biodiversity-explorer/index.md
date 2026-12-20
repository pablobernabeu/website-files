---
title: 'Biodiversity Explorer: An interactive map of GBIF occurrences across the megadiverse countries'
type: software
software_kind: web-application
abstract: 'Biodiversity Explorer is an open-source web application for exploring species occurrence records across the 17 megadiverse countries, which are together home to most of the world''s species. It combines records from the Global Biodiversity Information Facility (GBIF) with the IUCN Red List category of each species, so that the colours on the map show how threatened the recorded species are. Users can filter the records by taxonomic group, conservation status and year, focus on one species, compare countries side by side and download the current selection together with its provenance.'
authors:
date: "2026-11-01"
doi: "10.5281/zenodo.25460576"
featured: false
image:
  caption: ''
  focal_point: ""
  preview_only: true
summary: 'Open-source web application for exploring GBIF occurrence records and IUCN Red List categories across the 17 megadiverse countries, built in R with Shiny, Rhino and Leaflet.'
categories:
- web application
- research and teaching applications
- data visualisation
tags:
- web application
- biodiversity
- conservation
- IUCN Red List
- GBIF
- iNaturalist
- citizen science
- open data
- nature
- maps
- accessibility
- R
- R Shiny
- Rhino
- Leaflet
- SQLite
- JavaScript
- CSS
- Cypress
open_materials: true
url_code: 'https://github.com/pablobernabeu/biodiversity-explorer'
links:
- name: Web application
  url: 'https://pablobernabeu.github.io/biodiversity'
diagram: true
apa_captions: true
---


In [**Biodiversity Explorer**](https://pablobernabeu.github.io/biodiversity), each dot on the map is a real observation of an animal or a plant, coloured by the category of its species on the IUCN Red List of Threatened Species. The map covers the 17 megadiverse countries, which are together home to at least two thirds of all non-fish vertebrate species and three quarters of all higher plant species (Mittermeier et al., 1997; [UNEP-WCMC, 2020](https://www.biodiversitya-z.org/content/megadiverse-countries)). Choosing a country brings up its records, and their colours show at a glance how threatened the recorded species are (Figure 1).

<figure>
<img src="featured.png" alt="Map of Madagascar with records coloured by IUCN Red List category, beside a panel of filters and summary figures and a colour key that names each category with its abbreviation" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>Records From Madagascar Coloured by IUCN Red List Category. The panel on the left holds the filters and a summary of the selection, and the key on the right pairs each colour with the abbreviation of its category.</figcaption>
</figure>

The application is intended for teaching, outreach and exploratory work in ecology and conservation. It runs in the browser on computers and phones, needs no account, and keeps the current view in its web address, so that a lecturer can give students a link to the exact view they should explore.

## How It Works

The diagram below traces the data from the GBIF occurrence API to the application.

{{< diagram >}}
graph TD
  A["GBIF occurrence API"] --> B["Sample per country,<br/>taxonomic class and year"]
  B --> C["Keep openly licensed<br/>records (CC0 and CC BY)"]
  C --> D["One IUCN Red List<br/>category per species"]
  D --> E["Photos: the record's own,<br/>one taken nearby<br/>or one of the species"]
  E --> F["SQLite database with<br/>a provenance manifest"]
  F --> G["Shiny application: map, filters,<br/>species card, timeline<br/>and comparison"]
{{< /diagram >}}

The sample is drawn by `gbifexplorer`, an R package kept in the same repository as the application. For each country, the package pages the GBIF occurrence API separately for each taxonomic class and each year. Sampling along both axes stops common birds from crowding out the other groups, and it keeps the most recent year from filling the timeline, since GBIF returns the newest records first. Occurrence records carry a conservation status only sparsely, so the package takes one category per species from the IUCN Red List as published through GBIF ([International Union for Conservation of Nature, 2026](https://doi.org/10.15468/0qnb58)). A species without a category is labelled 'Not assessed', which avoids implying a formal assessment. Each record keeps its own photo where it has one under a Creative Commons licence. A record without one shows a photo of its species taken nearby, from a research-grade iNaturalist observation of a wild organism, and any remaining records fall back to a photo of their species.

The bundled sample holds 17,466 observations of 463 species, drawn from 130 source datasets and spanning the years 2019 to 2024. Caps on each country keep the database to about 10 MB, so it travels with the code and the application runs as soon as the repository is cloned. The caps also make the sample a curated one. A country's share of threatened species therefore describes its sample, not the country as a whole, and the application says so wherever it shows such shares. For a fixed extract that can be cited, the same function can instead request a download from GBIF, which comes with its own DOI.

## Exploring the Records

Up to three countries can be shown at once, and each keeps its own figures, because samples capped by country cannot be added up (Figure 2). The records can be narrowed by taxonomic group, conservation status and range of years, and these filters stay in place when the country changes.

<figure>
<img loading="lazy" decoding="async" src="img/countries-side-by-side.png" alt="Map of Brazil, Colombia and Peru with a button for each country above it, and a table in the panel giving the observations, species and threatened species of each country separately" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>Brazil, Colombia and Peru Side by Side. The bar above the map removes a country, goes back a step or zooms out to all 17 countries, and the panel gives the figures of each country separately.</figcaption>
</figure>

Focusing on a species highlights its records, dims the rest and opens a card with its photo, its Red List category and its taxonomy (Figure 3). The arrows on the card, the arrow keys or a swipe on a phone move to the previous or next species.

<figure>
<img loading="lazy" decoding="async" src="img/species-card.png" alt="Map of eastern Madagascar with the records of the Indri highlighted in red, and a card showing a photo of the Indri, its scientific name, its category of Critically Endangered, its group and family, and arrows to step between the 35 species" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>The Indri in Focus. The card gives the photo, Red List category and taxonomy of the species, and its arrows step through the 35 species sampled in Madagascar.</figcaption>
</figure>

Clicking a dot opens the record behind it, with its photo, its date and type, the precision of its coordinates and a link to the record on GBIF (Figure 4). The arrows at the foot of the popup step through the surrounding records, nearest first. Photos are shown from their sources and credited to their authors, never copied. A photo that shows a dead animal stays covered until the user chooses to see it, either one photo at a time or all such photos at once.

<figure>
<img loading="lazy" decoding="async" src="img/record-popup.png" alt="Popup for a record of the Indri, showing a photo of the species, its credit and licence, the category, date and country of the record, the precision of its coordinates, a link to the record on GBIF and arrows to step through 40 records" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>A Record of the Indri. This record has no photo of its own, so the popup shows a photo of the species from an iNaturalist record 2 km away and links to that record.</figcaption>
</figure>

A timeline shows the number of observations in each year, and a comparison chart shows how the sampled species of each country are distributed across the Red List categories, grouped by region (Figure 5). GBIF's own charts count records, so a few heavily recorded species can dominate them. This chart counts each species once by default, and it can switch to counting observations. Each country is labelled with the size of its sample.

<figure>
<img loading="lazy" decoding="async" src="img/country-comparison.png" alt="Stacked bar chart of the share of each country's sampled species in each IUCN Red List category, with the 17 countries grouped by region and each labelled with its number of species" style="max-width:100%; border-radius:6px; margin: 1em 0;">
<figcaption>Conservation Status of the Sampled Species, by Country. Each bar divides a country's sampled species among the IUCN Red List categories, and the number beside each country is the number of species in its sample.</figcaption>
</figure>

## Accessibility, Sharing and Citation

Colour is never the only cue to conservation status. Every key, badge and popup pairs the colour with the abbreviation of the category, such as LC for Least Concern or CR for Critically Endangered. The controls carry labels, changes to the map are announced to screen readers, and the countries can be chosen from a list as well as on the map, so a keyboard is enough to use the application. Because a map cannot be read by a screen reader, a button opens the current selection as a table that can be sorted and paged.

The current view, including the countries, the filters and any species in focus, is kept in the web address, and a button copies it. The selection can be downloaded as a CSV file whose header records the source licences, the GBIF dataset keys and the settings with which the sample was built. The application's About panel shows the same record, along with a BibTeX entry.

## Data and Licences

Only occurrence records licensed CC0 1.0 or CC BY 4.0 enter the sample, so the data can be redistributed with attribution to GBIF and to the source datasets. The photographs are not redistributed. The application shows each one from its source and credits its author and licence. Many of the photographs carry a non-commercial licence (CC BY-NC), so the deployed application is meant for non-commercial, educational and research use. The identifiers of the people who recorded the observations are left out of the database.

## Source Code and Contributions

The application is written in R with Shiny ([Chang et al., 2026](https://doi.org/10.32614/CRAN.package.shiny)), organised with the Rhino framework ([Nowicki et al., 2026](https://doi.org/10.32614/CRAN.package.rhino)), and its map is drawn with Leaflet. The data engine, from the GBIF sampler to the functions that filter and summarise the records, is the separate `gbifexplorer` package, which can be installed, tested and reused on its own. Unit tests written with testthat and end-to-end tests written with Cypress run on GitHub Actions at every push, and the application is hosted on Posit Connect Cloud. The [source code is available on GitHub](https://github.com/pablobernabeu/biodiversity-explorer) under the MIT licence ([Bernabeu, 2026](https://doi.org/10.5281/zenodo.25460577)). Feature requests, bug reports and other suggestions can be submitted as [issues](https://github.com/pablobernabeu/biodiversity-explorer/issues).

## References

Bernabeu, P. (2026). *Biodiversity Explorer: An interactive map of GBIF occurrences across the megadiverse countries* (Version 1.0.0) [Computer software]. Zenodo. https://doi.org/10.5281/zenodo.25460577

Chang, W., Cheng, J., Allaire, J. J., Sievert, C., Schloerke, B., Aden-Buie, G., Xie, Y., Allen, J., McPherson, J., Dipert, A., & Borges, B. (2026). *shiny: Web application framework for R* (Version 1.14.0) [Computer software]. Comprehensive R Archive Network (CRAN). https://doi.org/10.32614/CRAN.package.shiny

International Union for Conservation of Nature. (2026). *The IUCN Red List of Threatened Species* (Version 2026-1) [Data set]. GBIF. https://doi.org/10.15468/0qnb58

Mittermeier, R. A., Robles Gil, P., & Mittermeier, C. G. (1997). *Megadiversity: Earth's biologically wealthiest nations*. CEMEX.

Nowicki, J., Żyła, K., Siemiński, L., Rogala, M., Vibal, R., Makowski, T., & Basa, R. (2026). *rhino: A framework for enterprise Shiny applications* (Version 1.12.0) [Computer software]. Comprehensive R Archive Network (CRAN). https://doi.org/10.32614/CRAN.package.rhino

UNEP-WCMC. (2020, December 24). *Megadiverse countries*. Biodiversity A–Z. https://www.biodiversitya-z.org/content/megadiverse-countries
