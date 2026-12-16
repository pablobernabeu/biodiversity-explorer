<img align="left" width="76" height="76" src="https://github.com/pablobernabeu/biodiversity-explorer/raw/refs/heads/main/app/static/favicon.ico">

# Biodiversity Explorer

An interactive Shiny application for exploring biodiversity across the world's
**17 [megadiverse countries](https://en.wikipedia.org/wiki/Megadiverse_countries)** —
the nations that between them hold the majority of Earth's species — using real
occurrence data from the
[Global Biodiversity Information Facility (GBIF)](https://www.gbif.org/).

> **Live demo:** being redeployed. In the meantime, the app
> [runs locally](#run-it-locally) straight from a clone.

<p align="center">
  <img src="docs/screenshots/conservation-map.png" width="100%" alt="Conservation map of Madagascar">
</p>

Every dot is a real observation, coloured by
[IUCN Red List](https://www.iucnredlist.org/) conservation status. Pick any of
the 17 countries and the wash of green, amber and red tells its conservation
story at a glance, from Madagascar's threatened lemurs to Indonesia's
orangutans and Brazil's Amazonian endemics.

---

## Highlights

- **Runs the moment you clone it.** A small, real GBIF sample is bundled as a
  committed SQLite database, so there is no large download and no manual setup.
- **A principled scope.** The 17 megadiverse countries are a recognised set
  (Conservation International; Mittermeier, 1997), globally distributed and a
  natural fit for a biodiversity-and-conservation app, and curated to stay
  light enough for a free Shiny host.
- **Reproducible data pipeline.** One script rebuilds the database from the live
  GBIF API, sampled to stay diverse across *time*, *taxonomy* and *conservation
  status* (see [Data pipeline](#data-pipeline)).
- **Licence-aware.** Bundled occurrences are filtered to openly licensed records
  (CC0 / CC BY) so the data is redistributable. Photos are attributed and linked,
  never copied (see [Licensing & attribution](#licensing--attribution)).
- **Built on [Rhino](https://appsilon.github.io/rhino/).** Clean `box` modules,
  a pure-logic layer separated from the UI, a `{bslib}` theme and hand-written
  SCSS.
- **Deliberately designed.** A full-bleed map under floating, frosted-glass
  panels, a cohesive palette and a consistent visual language shared between the
  map, the legend, the badges and the charts.
- **Tested.** 232 `{testthat}` tests (165 for the app, 67 for the `gbifexplorer`
  package) plus a Cypress end-to-end flow, linted with `{box.linters}`, all wired
  into GitHub Actions CI.

## What you can do

| | |
|---|---|
| **Explore by country** | Choose from the 17 megadiverse countries, and the map recentres and every control updates to what's available there. |
| **Compose filters** | Narrow by taxonomic group (birds, mammals, reptiles, amphibians, insects, plants), by conservation status and by year range. Choices update reactively so you're never offered an empty option. |
| **Focus a species** | Pick a species to highlight its occurrences, dim the rest, fly the map to its range, and reveal a detail card with its photo, conservation badge and taxonomy. |
| **Read the trend** | Open the timeline to see observations per year, coloured to match the species' conservation status. |
| **Compare countries** | See how each country's sampled species split across IUCN Red List categories, grouped by region. Narrow the chart to any subset of countries and switch between shares of species and shares of observations. GBIF's own Red List charts count records, so a few heavily recorded species can dominate them, whereas this chart counts each species once by default. Every country is labelled with its sample size (*n*), and the chart states that its shares describe the curated sample, not national prevalence. |
| **See the numbers** | Live value boxes track observations, species, threatened-species count and the year range for the current selection. |
| **Read status accessibly** | Conservation status uses the official IUCN Red List colours, but colour is never the only channel: every legend row, popup and badge pairs the colour with the category abbreviation (LC, NT, VU, EN, CR…). Controls carry real labels, the panels are landmarked, there's a skip-to-controls link, and the summary is a live region. Because the map itself isn't perceivable to a screen reader, **Browse observations** opens a semantic, sortable, paginated data table — a fully non-visual, low-bandwidth path through the same selection. |
| **Share a view** | The current selection (country, groups, status, years, focused species) is encoded in the URL and restored on load, so any configured view is bookmarkable and linkable — a lecturer can hand out an exact view. A **Copy link** button puts it on the clipboard. |
| **Export & cite** | Download the current selection as CSV — with a provenance header, source licences, dataset keys **and the full build manifest** (extraction method, year range, curation caps) so the data stays attributable and reproducible. The in-app *About* panel shows the same manifest and a copyable/downloadable BibTeX entry. |

<p align="center">
  <img src="docs/screenshots/species-focus.png" width="49%" alt="Species focus: the Indri">
  <img src="docs/screenshots/timeline.png" width="49%" alt="Observation timeline">
</p>

<p align="center">
  <img src="docs/screenshots/compare.png" width="80%" alt="Cross-country conservation comparison">
  <br><em>Cross-country comparison — each country's sampled species across IUCN categories, grouped by region.</em>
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

Then open the printed local URL. That's it.

## Data pipeline

The app's first version read a 500 MB Darwin Core archive that had to be
downloaded by hand and was git-ignored, so the repository could not be
run as cloned. This version replaces that with a **reproducible fetch from the
GBIF REST API**, implemented as `gbifexplorer::build_sample()` and producing a
small database committed to the repo.

```r
# Rebuild the bundled database from scratch (needs network access)
Rscript app/logic/create_database.R
# ...which is simply:
library(gbifexplorer)
build_sample("app/logic/data/biodiversity.db")   # 17 countries, seven groups, 2019–2024
```

[`build_sample()`](gbifexplorer/R/sample.R) is a small ETL in three stages:

1. **Extract.** For each of the 17 countries it pages the GBIF occurrence API
   *per taxonomic class, per year*. Sampling along both axes is deliberate: GBIF
   returns newest-first, so year buckets keep the timeline from collapsing into
   the current year, and querying each class separately stops common birds from
   crowding out mammals, reptiles and amphibians.
2. **Transform.** Records are flattened and de-duplicated, and one IUCN status is
   resolved **per species** from GBIF's authoritative per-species IUCN record.
   Occurrence records annotate status only sparsely, so aggregating them would
   silently mislabel assessed species such as the lion. A species GBIF holds no
   category for is labelled *"Not assessed"* instead of claiming a formal
   assessment. The same label replaces a category of Extinct for a species
   observed alive in the decade before the build. iNaturalist, for example,
   files all Galápagos giant tortoises under *Chelonoidis niger*, a name the Red
   List reserves for the extinct Floreana tortoise. A curated, balanced set is
   then selected per country (the most-observed species in every group, *plus*
   threatened species kept even when scarce, so charismatic rarities like the
   Indri are never dropped), and each species is enriched with an English common
   name and a representative photo.
3. **Load.** The result, plus a **build-provenance manifest** (`meta` table:
   extraction method, year range, curation caps, licences, resolution method), is
   written to an indexed SQLite database and `VACUUM`-ed, so the sample is
   self-describing. `load_meta()` reads it back, and the app surfaces it in *About*
   and every CSV export.

**Two extraction methods.** The default pages the public occurrence API (no
account needed, but subject to GBIF's rate limiting). For a **reproducible,
citable** dataset — recommended for publication — pass `method = "download"`:

```r
build_sample("biodiversity.db", method = "download")  # needs rgbif + a free GBIF login
```

This requests a single **server-side GBIF download** instead of thousands of API
calls, so it isn't rate-limited and it returns a **DOI** (written to
`gbif_download_doi.txt`). Because the raw extract can be large, it is also the
method to run on a capable machine (HPC or cloud). It needs the `rgbif` package
and GBIF credentials in `GBIF_USER` / `GBIF_PWD` / `GBIF_EMAIL`.

The bundled sample is **17,466 observations across 463 species and six
taxonomic groups**, drawn from **130 source datasets** and spanning 2019–2024,
with conservation statuses from Least Concern to Critically Endangered.
Per-country caps keep each country to a few hundred up to ~1,400 observations,
so the whole database is **~8 MB**, small enough to commit and to run
comfortably on a free Shiny host.

> **Note.** The committed database (built 2026-11-01 with `gbifexplorer` 0.2.0)
> resolves one authoritative IUCN category per species from GBIF and carries each
> record's **coordinate uncertainty and basis of record** (surfaced in popups and
> the detail card, and used to fade less precise points). Its one Extinct label,
> on the Galápagos giant tortoise, was corrected to *"Not assessed"* with 0.3.1
> on 2026-12-15. Because the `search` method pages the live GBIF API, the exact
> counts shift a little on each rebuild.
> Since `gbifexplorer` 0.3.0, the default taxa also include fish, so a rebuild
> covers seven groups rather than the committed sample's six.
> The `download` method reproduces a fixed extract and mints a citable DOI.
> Personal recorder identifiers (`recordedBy`) are deliberately **not** carried,
> to avoid committing personal data to a public repository.

## Architecture

The project is a **reusable package plus a reference application**. The data
engine (the GBIF sampler and the pure data layer) lives in the
[`gbifexplorer`](gbifexplorer/) package. The [`app/`](app/) is a thin Rhino UI
on top of it. The package [vignette](gbifexplorer/vignettes/workflow.Rmd) walks
the analysis workflow (`load_occurrences` → `filter_observations` →
`summarise_selection` → `conservation_by_country`) against a small bundled
sample, so it runs without network access.

```
gbifexplorer/                  # reusable R package — the data engine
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
│   └── create_database.R      # thin wrapper around gbifexplorer::build_sample()
├── view/                      # Shiny modules, each self-contained
│   ├── filters.R              # the composable control panel (returns reactives)
│   ├── map.R                  # Leaflet map (proxy-updated, conservation-coded)
│   ├── summary.R              # reactive value boxes
│   ├── timeline.R             # per-year observation chart
│   ├── detail.R               # focused-species card
│   ├── compare.R              # cross-country conservation comparison
│   └── table.R                # sortable table of the selection, for screen readers
└── styles/main.scss           # the design system (compiled to static/css)
```

Splitting the engine out means the curation/analysis logic is independently
installable, testable and citable (the package ships its own test suite), and
the app becomes a demonstration of it rather than a monolith.

**Reactive design.** A single `filtered` reactive (country + group + status +
years) is the source of truth. The map, value boxes, timeline and observations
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
`summarise_selection`, `conservation_by_country`, licence normalisation, the
curation step). The app tests exercise every Shiny module with
`shiny::testServer`, verify the bundled database's schema, and assert that the
shipped occurrences carry only redistributable licences. A Cypress spec
([`tests/cypress/e2e/app.cy.js`](tests/cypress/e2e/app.cy.js)) drives the real
app — shell, map tiles, value boxes and the timeline modal. Everything runs on
push via [GitHub Actions](.github/workflows/rhino-test.yml).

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
| **Bundled occurrence data** (`biodiversity.db`) | CC0 1.0 / CC BY 4.0 | The pipeline pulls **only** openly licensed GBIF records (CC BY-NC is excluded), so the data is redistributable *with attribution* to GBIF and the source datasets (kept in the `dataset_key` column). |
| **Photographs** | mostly CC BY-NC 4.0 | **Not redistributed** — displayed by linking to the original source, and credited to each author in the popup and detail card. |
| **Conservation status** | © [IUCN Red List](https://www.iucnredlist.org/) | |
| **Basemaps** | © Esri and © OpenStreetMap contributors | |

Because the photographs are predominantly CC BY-NC, the **deployed app is intended
for non-commercial, educational and research use**. The occurrence data itself
carries no such restriction. Every source is also documented in the app's
*About & data sources* panel, and the CSV export embeds a citation header.

**Citing this work** — see [`CITATION.cff`](CITATION.cff). When citing the data,
please also cite [GBIF.org](https://www.gbif.org/citation-guidelines) and the
IUCN Red List. For a fully citable dataset, regenerate the database through the
GBIF *downloads* API to obtain a DOI (see [`paper/`](paper/)).

## Publishing this app

This is a reusable scientific tool, and [`paper/`](paper/) contains a
manuscript draft and a submission guide. The recommended outlet is the
**[Biodiversity Data Journal](https://bdj.pensoft.net/)** (*Software Description*
article type), with notes on the *Journal of Open Source Software* route and the
Zenodo archival/DOI steps.
