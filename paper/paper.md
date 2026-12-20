---
title: "Biodiversity Explorer: An interactive map of GBIF occurrences across the megadiverse countries"
tags:
  - R
  - Shiny
  - biodiversity
  - GBIF
  - IUCN Red List
  - conservation
  - data visualisation
authors:
  - name: Pablo Bernabeu
    orcid: 0000-0003-1083-2460
    affiliation: 1
affiliations:
  - name: "University of Oxford, Department of Education"
    index: 1
date: 13 December 2026
bibliography: references.bib
---

# Summary

`Biodiversity Explorer` is an open-source web application, written in
[R](https://www.r-project.org) [@rcore] with Shiny [@shiny], for exploring
species occurrence records across the world's 17 *megadiverse countries*.
Together, these countries are home to at least two thirds of all non-fish
vertebrate species and three quarters of all higher plant species
[@mittermeier1997; @unepwcmc2020]. The application combines georeferenced
occurrence records from the Global Biodiversity Information Facility (GBIF)
[@gbif] with each species' category on the IUCN Red List of Threatened Species
[@iucn]. By default, the map colours each observation by the extinction risk of
its species. Users choose a country and filter its records by taxonomic group,
conservation status and year. They can focus on one species to see its
photograph, range and observation timeline, or compare countries side by side.
The current selection can be exported as a CSV file or shared as a link. The
application ships with a small sample database, so it runs as soon as the
repository is cloned, and a single script regenerates that database from the
live GBIF API.

# Statement of need

GBIF aggregates more than 3.7 billion occurrence records [@gbif], but turning
them into an accessible picture of conservation status still requires
programming. Many visualisations of these records show where species occur
without showing how threatened they are. Some send a request to the live API for
every view, and others cannot be run from a copy of their code, because the data
behind them are too large to share.

`Biodiversity Explorer` addresses these gaps for teaching, outreach and rapid
exploration. Colour-coding by Red List category makes threatened species stand
out on the map of a country such as Madagascar or Indonesia. Its scope, the 17
megadiverse countries, follows an established definition and spans the Americas,
Africa, Asia and Oceania. The repository also includes a curated sample of
17,466 occurrences of 463 species in an SQLite database, so the app, and any
teaching exercise built on it, runs without a data download. A documented script
can rebuild the sample from GBIF with the same settings, which are stored with
the data.

The intended users are educators and students, people working in science
communication and outreach, and naturalists. Developers may also use the code
as a worked, tested example of a Shiny data application.

# Comparison with existing tools

The GBIF portal [@gbif] is the authoritative interface to these data. Its
occurrence search shows records in a table, an image gallery, a map or a summary
dashboard, and filters them by country, taxon and IUCN Red List category, among
other fields. General-purpose R packages such as `rgbif` [@rgbif] and `spocc`
[@spocc] give programmatic access to GBIF and other sources of occurrence data.
Among Shiny applications, Wallace [@kass2023] offers a reproducible toolbox and
educational resource for modelling species niches and distributions.

`Biodiversity Explorer` complements these tools with a narrower design. It ships
a small, curated sample of GBIF records with its code, so it needs neither
programming nor a data download. It also leads with conservation status, where
general tools lead with search. The main contribution is a GBIF sampler that
turns billions of records into a small, openly licensed and self-documenting
dataset suited to teaching. The application adds a focused, educational view of
conservation status across the megadiverse countries.

# Functionality

The interface places a panel of filters and summaries over a full-screen map and
offers the following features.

- An interactive [Leaflet](https://leafletjs.com) [@leaflet] map on a light or
  satellite basemap, with occurrences coloured by IUCN status or by taxonomic
  group. Records with less precise coordinates are drawn fainter. Each record
  opens a popup with its own photograph, or else one of its species taken
  nearby, and a link to its page on GBIF. Photographs of dead animals stay
  covered until the user chooses to see them, one at a time or all at once.
- Countries chosen by a click on the map or from a list. Up to three can be
  shown at once, with separate figures for each.
- Filters for taxonomic group, conservation status and year. The group and
  status lists offer the values found in the countries shown, and the species
  list offers only species that match the country, group and status filters.
- A species *focus* mode that highlights one species, flies the map to its range
  and opens a card with its photograph, conservation status and taxonomy.
- Summary figures for the current selection (observations, species, threatened
  species and year range) and a timeline of observations per year.
- A cross-country chart, grouped by region, showing how each country's sampled
  species or observations divide among the IUCN Red List categories. GBIF's
  own Red List charts count records, so a few heavily recorded species can
  dominate them, whereas this chart counts each species once by default. A
  selector narrows the chart to any subset of countries. The chart also shows
  each country's sample size and notes that its shares describe the curated
  sample and do not estimate national prevalence.
- A plain, sortable table of the current selection for screen-reader,
  keyboard-only and low-bandwidth users. Each status is shown in its IUCN Red
  List colour together with its abbreviation, so no information depends on
  colour alone.
- A CSV export of the current selection with a header recording its provenance
  and how to cite it, a link that reopens the current view, and a panel that
  documents the data sources and licences.

# Implementation and reproducibility

The GBIF sampler and the data layer form a separate R package, `gbifexplorer`,
with its own tests, and the Shiny application depends on it. The sampler can
therefore be installed and tested without the application. The application is
built on the Rhino framework [@rhino]. Rhino separates code that does not depend
on Shiny (*logic*) from the modules that build the interface (*view*), and
organises both with the `box` module system [@box]. The interface uses `bslib`
[@bslib] for theming over a hand-written Sass design system and draws its charts
with `ggplot2` [@ggplot2]. Holding the data in memory as a `data.table`
[@datatable] keeps filtering fast.

The sampler queries GBIF separately for each taxonomic group and year, so the
curated set stays diverse in both taxonomy and time. Each species receives a
single IUCN category, taken from GBIF's species-level record where one exists
and otherwise from the category most often attached to its occurrences. A
species with no category in either source is labelled "Not assessed", so that it
is not confused with the formal IUCN category "Not Evaluated". The same label
replaces a category of Extinct for a species observed alive in the decade before
the build. Such a conflict arises when records use a name more broadly than the
Red List does. iNaturalist [-@inaturalist], for instance, files all Galápagos
giant tortoises under *Chelonoidis niger*, a name the Red List reserves for the
extinct Floreana tortoise. The sampler then adds a common name for each species
and a representative photograph, chosen from those that the iNaturalist
community curated for it or, failing that, from GBIF. Each record keeps its own
photograph, where it has one, and a record without one takes a photograph of
its species taken nearby, from a research-grade iNaturalist observation of a
wild organism. The database also records how it was built,
including the extraction method, year range, sampling caps, licences and the
methods used to resolve each status and to choose the photographs. The
application shows this record in its *About & data sources* panel and writes it
into every export, so the sample documents itself.

Unit and integration tests written with `testthat` [@testthat] cover both the
package and the application, and browser tests written with Cypress [@cypress]
use the running app as a user would. Continuous integration runs all of these
tests on every push. The source code of version 1.0.0, which includes
`gbifexplorer` 0.5.0, is archived on Zenodo [@explorer].

# Data sources and licensing

Occurrence records come from GBIF, and the sampler keeps only those licensed
under CC0 1.0 or CC BY 4.0. The bundled dataset can therefore be redistributed
with attribution to GBIF and to the source datasets, whose identifiers stay with
each record. Conservation status comes from the IUCN Red List [@iucn], as
recorded by GBIF. Photographs come from iNaturalist and GBIF, and only those
under a Creative Commons licence are used. The app shows them by linking to
their original sources, credits their authors and never redistributes them.
Because many of the photographs carry a CC BY-NC licence, the deployed
application is intended for non-commercial, educational and research use.
Basemaps are © Esri and © OpenStreetMap contributors. For a formally citable
dataset, the database can be rebuilt through GBIF's occurrence download service,
which assigns a DOI to each download.

# Acknowledgements

This work builds on data made openly available by the global community of GBIF
data publishers and the contributors of iNaturalist and similar platforms, and
on conservation assessments by the IUCN and its partners. The application uses
the open-source Rhino framework by Appsilon.

# References
