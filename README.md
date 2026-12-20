<img align="left" width="76" height="76" src="https://github.com/pablobernabeu/biodiversity-explorer/raw/refs/heads/main/app/static/favicon.ico">

# Biodiversity Explorer

[![DOI 10.5281/zenodo.25460576](https://zenodo.org/badge/DOI/10.5281/zenodo.25460576.svg)](https://doi.org/10.5281/zenodo.25460576)

An interactive Shiny application for exploring biodiversity across the world's
17 [megadiverse countries](https://en.wikipedia.org/wiki/Megadiverse_countries),
using real occurrence data from the
[Global Biodiversity Information Facility (GBIF)](https://www.gbif.org/).
Between them, these countries hold most of Earth's species.

> Try the
> [live demo](https://pablobernabeu.github.io/biodiversity)
> on Posit Connect Cloud, or [run the app locally](#run-it-locally) from a clone.

<p align="center">
  <img src="docs/screenshots/conservation-map.png" width="100%" alt="Conservation map of Madagascar">
</p>

Every dot is a real observation, coloured by
[IUCN Red List](https://www.iucnredlist.org/) conservation status. Click any of
the 17 countries and the wash of green, amber and red sums up its conservation
story, from Madagascar's threatened lemurs to Indonesia's orangutans and
Brazil's Amazonian endemics.

---

## Highlights

- A small, real GBIF sample is bundled as a committed SQLite database, so the
  app runs as soon as it is cloned, with no large download and no manual setup.
- The scope is a recognised set, the 17 megadiverse countries (Conservation
  International; Mittermeier, 1997). They span five continents and suit a
  biodiversity and conservation app, and the sample is curated to stay light
  enough for a free Shiny host.
- One script rebuilds the database from the live GBIF API, sampling it to stay
  diverse across *time*, *taxonomy* and *conservation status* (see
  [Data pipeline](#data-pipeline)).
- Bundled occurrences are filtered to openly licensed records (CC0 / CC BY), so
  the data can be redistributed. Photos are attributed and linked, never copied
  (see [Licensing & attribution](#licensing--attribution)).
- The app is built on [Rhino](https://appsilon.github.io/rhino/), with `box`
  modules, a pure-logic layer separate from the UI, a `{bslib}` theme and
  hand-written SCSS.
- A full-bleed map sits under floating, frosted-glass panels, and the map, the
  legend, the badges and the charts share one palette and visual language.
- The project carries 464 `{testthat}` tests (305 for the app, 159 for the
  `gbifexplorer` package) and a Cypress end-to-end flow. GitHub Actions runs
  them, together with the `{box.linters}` checks.

## Features

The app opens on Madagascar, with the controls in a panel beside the map.

| | |
|---|---|
| **Explore by country** | Click a country on the map, by its name or anywhere on its land, or choose it from the list. Dragging and zooming only explore, and never change the country. |
| **Keep countries side by side** | A click shows one country. A bar above the map then offers to go back, so a stray click costs nothing, or to keep the previous country as well. Up to three countries can be on the map at once, and each keeps its own figures, because their samples cannot be added up. |
| **Compose filters** | Narrow by taxonomic group (birds, mammals, reptiles, amphibians, insects, plants), by conservation status and by year range. The lists offer what occurs in the countries shown. Your filters stay when you change country, and if nothing matches them there, the map says so and offers to clear them. |
| **Focus a species** | Pick a species to highlight its occurrences, dim the rest, fly the map to its range, and reveal a detail card with its photo, conservation badge and taxonomy. The arrows on the card, the arrow keys or a swipe on a phone step to the previous or next species in the list. |
| **Inspect a record** | Click a point to see the photo taken with that record, its date and type, how precise its coordinates are and a link to the record on GBIF. A record without a photo of its own shows a photo of its species taken nearby, with a link to where it comes from, and records of organisms found dead say so. A photo of a dead animal stays covered until you click to see it, or tick the box under it to see all such photos. The arrows at the foot of the popup, the arrow keys or a swipe on a phone step through the records around it, nearest first. Records from the same place come first, although their dots overlap. |
| **Read the trend** | Open the timeline to see observations per year, coloured to match the species' conservation status. Several countries appear one above the other on the same scale. |
| **Compare countries** | See how each country's sampled species split across IUCN Red List categories, grouped by region. Narrow the chart to any subset of countries and switch between shares of species and shares of observations. GBIF's own Red List charts count records, so a few heavily recorded species can dominate them, whereas this chart counts each species once by default. Every country is labelled with its sample size (*n*), and the chart states that its shares describe the curated sample, not national prevalence. |
| **See the numbers** | Live value boxes track observations, species, threatened-species count and the year range for the current selection. |
| **Read status accessibly** | Conservation status uses the official IUCN Red List colours, but colour is never the only channel. Every legend row, popup and badge pairs the colour with the category abbreviation (LC, NT, VU, EN, CR…). Controls carry real labels, the panels are landmarked, there's a skip-to-controls link, and changes to what the map shows are announced. The list and the bar above the map do everything that a click on a country does, so a keyboard is enough. Because the map itself isn't perceivable to a screen reader, **Browse observations** opens a semantic, sortable, paginated data table, which gives a non-visual, low-bandwidth path through the same selection. |
| **Share a view** | The current selection (countries, groups, status, years, focused species) is encoded in the URL and restored on load. Any configured view can therefore be bookmarked or linked, and a lecturer can hand students an exact view. A **Copy link** button puts it on the clipboard. |
| **Export & cite** | Download the current selection as a CSV file with a provenance header, source licences, dataset keys and the full build manifest (extraction method, year range, curation caps), so the data stays attributable and reproducible. The in-app *About* panel shows the same manifest and a BibTeX entry to copy or download. |

<p align="center">
  <img src="docs/screenshots/overview.png" width="100%" alt="Map of Brazil, Colombia and Peru, with a button for each country above it and a table of their separate figures">
  <br><em>Three countries side by side. The bar above the map removes any of them, goes back a step or zooms out to all 17.</em>
</p>

<p align="center">
  <img src="docs/screenshots/species-focus.png" width="49%" alt="Species focus: the Indri">
  <img src="docs/screenshots/timeline.png" width="49%" alt="Observation timeline">
</p>

<p align="center">
  <img src="docs/screenshots/compare.png" width="80%" alt="Cross-country conservation comparison">
  <br><em>Cross-country comparison of each country's sampled species across IUCN categories, grouped by region.</em>
</p>

## Run it locally

The bundled database means there is nothing to download first.

```r
# 1. Install the pinned dependencies (uses the committed renv.lock)
renv::restore()

# 2. Install the local data-engine package
install.packages("gbifexplorer", repos = NULL, type = "source")

# 3. Launch the app
shiny::runApp()
```

Then open the local URL that R prints.

## Data pipeline

The app's first version read a 500 MB Darwin Core archive that had to be
downloaded by hand and was git-ignored, so the repository could not be
run as cloned. This version replaces that with a reproducible fetch from the
GBIF REST API, implemented as `gbifexplorer::build_sample()`, which produces a
small database committed to the repository.

```r
# Rebuild the bundled database from scratch (needs network access)
Rscript app/logic/create_database.R
# ...which is simply:
library(gbifexplorer)
build_sample("app/logic/data/biodiversity.db")   # 17 countries, seven groups, 2019–2024
```

[`build_sample()`](gbifexplorer/R/sample.R) is a small ETL in three stages:

1. **Extract.** For each of the 17 countries, it pages the GBIF occurrence API
   *per taxonomic class, per year*. Sampling along both axes is deliberate: GBIF
   returns newest-first, so year buckets keep the timeline from collapsing into
   the current year, and querying each class separately stops common birds from
   crowding out mammals, reptiles and amphibians.
2. **Transform.** Records are flattened and de-duplicated, and one IUCN status is
   resolved per species from GBIF's authoritative per-species IUCN record.
   Occurrence records annotate status only sparsely, so aggregating them would
   silently mislabel assessed species such as the lion. A species GBIF holds no
   category for is labelled *"Not assessed"* instead of claiming a formal
   assessment. The same label replaces a category of Extinct for a species
   observed alive in the decade before the build. iNaturalist, for example,
   files all Galápagos giant tortoises under *Chelonoidis niger*, a name the Red
   List reserves for the extinct Floreana tortoise. A curated, balanced set is
   then selected per country. The selection keeps the most-observed species in
   every group, *plus* threatened species even when they are scarce, so
   charismatic rarities such as the Indri are never dropped. Each species also
   gets an English common name and a representative photo, taken from those
   that the iNaturalist community chose for it, or else from GBIF. Each record
   keeps its own photo, where GBIF holds one under a Creative Commons licence.
   A record without one takes a photo of its species that someone took nearby,
   from a research-grade iNaturalist observation of a wild organism.
3. **Load.** The result, plus a build-provenance manifest (`meta` table:
   extraction method, year range, curation caps, licences, resolution method), is
   written to an indexed SQLite database and `VACUUM`-ed, so the sample is
   self-describing. `load_meta()` reads it back, and the app shows it in *About*
   and adds it to every CSV export.

`build_sample()` has two extraction methods. The default, `search`, pages the
public occurrence API, which needs no account but is subject to GBIF's rate
limiting. The `download` method gives a reproducible, citable dataset and is
the one to use for publication:

```r
build_sample("biodiversity.db", method = "download")  # needs rgbif + a free GBIF login
```

It replaces thousands of API calls with a single server-side GBIF download, so
it isn't rate-limited, and it returns a DOI (written to
`gbif_download_doi.txt`). Because the raw extract can be large, it is also the
method to run on a capable machine (HPC or cloud). It needs the `rgbif` package
and GBIF credentials in `GBIF_USER`, `GBIF_PWD` and `GBIF_EMAIL`.

The bundled sample holds 17,466 observations across 463 species and six
taxonomic groups, drawn from 130 source datasets and spanning 2019–2024, with
conservation statuses from Least Concern to Critically Endangered.
Per-country caps keep each country to a few hundred up to ~1,400 observations,
so the whole database is ~10 MB, small enough to commit and to run comfortably
on a free Shiny host.

> The committed database was built on 2026-11-01 with `gbifexplorer` 0.2.0. It
> resolves one authoritative IUCN category per species from GBIF. Each record
> also carries its coordinate uncertainty and basis of record, which the popups
> and the detail card show and the map uses to fade less precise points. The
> sample's one Extinct label, on the Galápagos giant tortoise, was corrected to
> *"Not assessed"* with 0.3.1 on 2026-12-15. The photos were refreshed with
> 0.4.0 on 2026-12-16, which gave each record its own photo where it has one,
> replaced the species photos, wherever possible, with ones curated on
> iNaturalist and marked the photos that show dead animals. With 0.5.0 on
> 2026-12-19, records without a photo of their own gained one taken nearby.
> Because the `search` method pages the live GBIF API, the exact counts shift a
> little on each rebuild.
> Since `gbifexplorer` 0.3.0, the default taxa also include fish, so a rebuild
> covers seven groups, one more than the committed sample.
> The `download` method reproduces a fixed extract and mints a citable DOI.
> Personal recorder identifiers (`recordedBy`) are left out on purpose, to keep
> personal data out of a public repository.

## Architecture

The project is a reusable package plus a reference application. The data
engine (the GBIF sampler and the pure data layer) lives in the
[`gbifexplorer`](gbifexplorer/) package. The [`app/`](app/) is a thin Rhino UI
on top of it. The package [vignette](gbifexplorer/vignettes/workflow.Rmd) walks
the analysis workflow (`load_occurrences` → `filter_observations` →
`summarise_selection` → `conservation_by_country`) against a small bundled
sample, so it runs without network access.

```
gbifexplorer/                  # reusable R package, the data engine
└── R/
    ├── gbif.R                 # GBIF REST API helpers
    ├── download.R             # GBIF download method (one extract, with a DOI)
    ├── sample.R               # build_sample(): reproducible curated sampler
    ├── explore.R              # load / filter / summarise / conservation_by_country
    └── conservation.R         # IUCN status vocabulary

app/                           # the Rhino reference application
├── main.R                     # composes the shell + wires modules together
├── logic/
│   ├── constants.R            # presentation tokens (colours, country map metadata)
│   ├── load_data.R            # re-exports the package + bundled-database path
│   ├── create_database.R      # thin wrapper around gbifexplorer::build_sample()
│   └── create_country_shapes.R # country outlines, which tell where a click falls
├── js/                        # choosing countries, moving the map, popups, steps between cards
├── view/                      # Shiny modules, each self-contained
│   ├── filters.R              # the composable control panel (returns reactives)
│   ├── map.R                  # Leaflet map (proxy-updated, conservation-coded)
│   ├── country_bar.R          # the bar above the map: keep, remove or go back
│   ├── photo.R                # photos, and the screen over those of dead animals
│   ├── summary.R              # reactive value boxes
│   ├── timeline.R             # per-year observation chart
│   ├── detail.R               # focused-species card
│   ├── compare.R              # cross-country conservation comparison
│   └── table.R                # sortable table of the selection, for screen readers
└── styles/main.scss           # the design system (compiled to static/css)
```

With the engine split out, the curation and analysis logic can be installed,
tested and cited on its own. The package ships a separate test suite, and the
app is left as a demonstration of it.

The app's reactive graph starts from a single `filtered` reactive (countries,
groups, statuses and years). The map, value boxes, timeline and observations
table all derive from it, while a separate *species focus* drives highlighting,
the detail card and the timeline. The map is rendered once and updated through
a `leafletProxy`, so the user's pan and zoom are never reset underneath them.
The dataset is small enough to live in memory, so filtering is instant and the
data layer stays a set of pure functions.

The [technical notes](docs/TECHNICAL.md) explain these and other design
decisions in more detail.

## Testing

```r
testthat::test_local("gbifexplorer")   # the package: sampler + data functions
rhino::test_r()                        # the app: every module + bundled schema
rhino::lint_r()                        # box.linters style checks
```

The package tests cover the pure engine (`filter_observations`,
`summarise_selection`, `conservation_by_country`, licence normalisation, photo
selection, the curation step). The app tests exercise every Shiny module with
`shiny::testServer`, verify the bundled database's schema, and assert that the
shipped occurrences carry only redistributable licences. A Cypress spec
([`tests/cypress/e2e/app.cy.js`](tests/cypress/e2e/app.cy.js)) drives the
running app through its shell, map tiles and legend, value boxes and timeline.
A second one
([`tests/cypress/e2e/countries.cy.js`](tests/cypress/e2e/countries.cy.js))
chooses countries by mouse, keyboard, link and on a phone-sized screen. A third
([`tests/cypress/e2e/cards.cy.js`](tests/cypress/e2e/cards.cy.js)) steps
between records and between species with the buttons, the keys and a swipe.
Everything runs on push via [GitHub Actions](.github/workflows/rhino-test.yml).

## Tech stack

`R` · [`gbifexplorer`](gbifexplorer/) (this repo) ·
[Rhino](https://appsilon.github.io/rhino/) · `box` · Shiny · `bslib` + SCSS ·
`leaflet` · `data.table` · `ggplot2` · `RSQLite` · `testthat` · Cypress

## Licensing & attribution

Care has been taken so the project can be shared and published without licensing
trouble. Licences differ by component:

| Component | Licence | Notes |
|---|---|---|
| **Source code** | [MIT](LICENSE) | Free to reuse. |
| **Bundled occurrence data** (`biodiversity.db`) | CC0 1.0 / CC BY 4.0 | The pipeline pulls only openly licensed GBIF records (CC BY-NC is excluded), so the data is redistributable *with attribution* to GBIF and the source datasets (kept in the `dataset_key` column). |
| **Photographs** | Creative Commons, often CC BY-NC | Not redistributed. The app shows each photo by linking to its source, and credits its author and licence in the popup and the detail card. Photos without a recognised Creative Commons licence are left out. |
| **Conservation status** | © [IUCN Red List](https://www.iucnredlist.org/) | |
| **Basemaps** | © Esri and © OpenStreetMap contributors | |
| **Country outlines** (`country-shapes.json`) | Public domain | Simplified from [Natural Earth](https://www.naturalearthdata.com/) 1:50m, version 5.1.2. They are never drawn, and only tell which country a click falls in. |

Because many of the photographs are licensed CC BY-NC, the **deployed app is
intended for non-commercial, educational and research use**. The occurrence
data itself carries no such restriction. Every source is also documented in the
app's *About & data sources* panel, and the CSV export embeds a citation header.

To cite this work, please cite its archived release:

> Bernabeu, P. (2026). *Biodiversity Explorer: An interactive map of GBIF
> occurrences across the megadiverse countries* [Computer software]. Zenodo.
> <https://doi.org/10.5281/zenodo.25460576>

This DOI resolves to the latest version, and each release also has a DOI of
its own on Zenodo. [`CITATION.cff`](CITATION.cff) gives the same details, which
GitHub offers through the *Cite this repository* button. When citing the data, please also
cite [GBIF.org](https://www.gbif.org/citation-guidelines) and the IUCN Red
List. For a dataset with its own DOI, regenerate the database through the GBIF
*downloads* API (see [`paper/`](paper/)).

## Publishing this app

The app is meant as a reusable scientific tool, and [`paper/`](paper/) holds a
manuscript draft and a submission guide. The recommended outlet is the
[Biodiversity Data Journal](https://bdj.pensoft.net/), as a *Software
Description* article. The guide also covers the *Journal of Open Source
Software* route and the Zenodo steps for archiving the code with a DOI.
