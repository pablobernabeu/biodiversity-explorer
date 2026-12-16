# Technical notes

These notes explain the design decisions behind Biodiversity Explorer and its
data package, `gbifexplorer`, for readers who want to reuse the code or check
how the bundled data were made. The [README](../README.md) covers installation,
use and the commands that run the tests.

## Data pipeline

One script, [`app/logic/create_database.R`](../app/logic/create_database.R),
rebuilds the bundled database by calling `gbifexplorer::build_sample()` and
then `validate_sample()`. For each country, the sampler requests one page of
records per taxonomic group and per year, so the sample spans both taxonomy and
time. It keeps only records licensed CC0 or CC BY and resolves one
conservation status per species. With the default settings, it then keeps up
to five of the most recorded species in each group and country, and fills any
remaining places, up to 35 species per country, with threatened species. Each
species keeps at most 40 records and gains a common name and a representative
photo, credited to its creator with its licence. Species without a usable photo
are dropped.

The database also records how it was made. A `meta` table holds the build
date, the package version, the extraction method, the year range, the
licences, the curation limits and the rule used to resolve conservation status.
When the records came from a GBIF download, it also holds the download's DOI.
The app's About panel displays this manifest, and every CSV export carries it
in its header.

`build_sample()` can extract the records in two ways. The default `search`
method pages through GBIF's public occurrence API. It needs no account, but
GBIF limits the rate of requests. The `download` method makes a single
server-side request, which needs a GBIF account and returns a DOI for the exact
extract. The committed sample was built with the search method and has no
download DOI. The [submission guide](../paper/submission-guide.md) explains how
to give it one by registering it as a GBIF derived dataset.

## Conservation status

Each species receives one conservation status, taken from GBIF's species
endpoint (`/species/{key}/iucnRedListCategory`). The IUCN annotations on
individual occurrences are sparse. An early version of the pipeline relied on
them and labelled the lion "Not assessed", although the Red List classes it as
Vulnerable. The commonest annotation among a species' occurrences now serves
only as a fallback, used when the endpoint returns no category.

Two labels describe species without an assessment, and the app keeps them
apart. "Not Evaluated" is the IUCN's formal NE category, which GBIF reports for
species that the Red List has not yet assessed. "Not assessed" means that GBIF
carries no category for the species at all.

One further rule settles a conflict between the records and the Red List. A
species that GBIF lists as Extinct is labelled "Not assessed" if it was
observed alive in the ten years before the build. Museum specimens do not count
as evidence, because museums hold material of many extinct species. Such a
conflict means that the records use the name more broadly than the Red List
does. In the committed sample, the rule applies to one species. iNaturalist
files all Galápagos giant tortoises under *Chelonoidis niger*, a name the Red
List reserves for the extinct Floreana tortoise. The rule leaves "Extinct in
the Wild" alone, because species in that category survive in captivity and can
be recorded there.

## The gbifexplorer package

The sampling, curation and analysis functions live in
[`gbifexplorer`](../gbifexplorer/), an R package in this repository with its
own documentation, vignette and tests. The app imports the package and adds the
interface on top of it. Anyone who wants a curated teaching sample from GBIF
can install the package and build one without the app. The vignette walks
through the analysis functions on a small sample that ships with the package
and needs no network access.

## Storage

The sample is a SQLite database, written with DBI and RSQLite. Its occurrence
table is indexed on country and species and on taxonomic group, and the file is
compacted with `VACUUM` when it is written. The app reads the whole table once
at start-up, closes the connection straight away and filters in memory with
data.table. The indexes therefore matter only for direct SQL queries on the
file, such as the per-country summary that `validate_sample()` prints after
each build.

## Application design

The app is built on Appsilon's Rhino framework. Its `box` modules keep the pure
functions in `app/logic` apart from the Shiny modules in `app/view`. The map,
summary, timeline and table all read the current selection of country,
taxonomic groups, statuses and years from one reactive expression. The country
comparison shows every country's mix of conservation statuses, so it applies
only the group and year filters. A separate species focus drives the highlight
on the map, the detail card and the timeline.

The map is drawn once and recentres when the country changes. Other changes to
the selection go through a Leaflet proxy, which redraws only the markers and
leaves the reader's pan and zoom as they were. The less precise a record's
coordinates, the fainter its marker. Imprecise records thus stay visible
without carrying equal weight. Each basemap credits the sources that Esri
currently lists for its tiles.

A full-screen map is of little use to someone with a screen reader, so the same
selection is also available as a sortable, paginated HTML table in a dialogue
box. A live region announces the table's summary as it changes. The legend,
popups and detail card name each conservation status in text beside its
colour, which also helps colour-blind readers. Animations, including the map's
fly-to, are switched off for anyone whose system asks for reduced motion.

The brand colours are defined in R, as `BRAND` in
[`app/logic/constants.R`](../app/logic/constants.R), so that the charts drawn
with ggplot2 share the interface's palette. The stylesheet repeats them as CSS
custom properties, and a test fails if the two copies disagree.

The full filter state is written to the page address, so any view can be shared
as a link and is restored when the link opens. A broken photo link gives way to
a labelled placeholder. A start-up check stops the app if its map settings and
the package's list of countries ever disagree.

## Testing

The package and the app each have a testthat suite. The package suite runs on
mock data and needs no network access. It covers curation, filtering, summaries
and licence normalisation. The app suite exercises every Shiny module with
`shiny::testServer()`, checks the schema of the bundled database and fails if
any bundled occurrence carries a licence other than CC0 or CC BY. A Cypress
test drives the running app in a browser. GitHub Actions runs the linters, both
suites and the Cypress test on every push to `main` and on every pull request.
