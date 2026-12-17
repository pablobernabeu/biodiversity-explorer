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
licences, the curation limits and the rules used to resolve conservation status
and to choose photos. When the records came from a GBIF download, it also holds
the download's DOI. The app's About panel displays this manifest, and every CSV
export carries it in its header.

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

## Photographs

Each species has a representative photo for its detail card. The sampler used
to take the first photo that GBIF returned for the species. That photo could
show a museum specimen or a dead animal, as it did for the Asiatic toad. The
sampler now asks iNaturalist first. Its community chooses a set of photos for
each taxon, and the sampler takes the first of them under a Creative Commons
licence. The taxon must carry the exact scientific name or list it as a
synonym, because the search can rank other taxa first. A name that matches
more than one taxon may be a homonym, so it is not used. When iNaturalist
offers no photo, the sampler takes a Creative Commons photo from GBIF. It
prefers human observations to specimens and skips organisms recorded as dead.

Every popup used to show the species photo, so all the records of a species
looked alike. Each record now keeps its own photo where GBIF holds one, and the
popup credits it as a photo from that record. A record without a photo of its
own shows the species photo, labelled as not from that record. The popup also
notes when the organism was found dead, as recorded in the Darwin Core
`vitality` field. Every photo in a popup takes the same height, so a tall photo
does not push the popup off the map.

Photos whose licence is missing or unrecognised are left out, because showing
them would need the creator's permission. GBIF records licences in many forms,
from URLs and codes to spelled-out names, and one parser reads them all into
short labels such as 'CC BY-NC 4.0'. Scans of museum ledgers and specimen tags,
which GBIF also files as images, are skipped. So are photos on three servers
that refuse to send their images to other websites. iNaturalist photos are
linked in their 500-pixel size, so they load faster than the originals.

`refresh_photos()` applies these rules to an existing database without
rebuilding it. The committed sample was refreshed in this way on 2026-12-16, so
its records and statuses did not change. In it, 9,381 of the 17,466 records
have a photo of their own. Of the 463 species, 441 have a photo from
iNaturalist and 20 a photo from GBIF. The other two, *Culicoides imicola* and
*Pristimantis carranguerorum*, have no photo that can be shown, and the app
says so.

### Photos of dead animals

Some records document roadkill, strandings or museum specimens. Their photos
stay in the sample, but a screen covers each one, says that the photo shows a
dead animal and reveals it on a click. The photo does not load before the click.
Plants are never covered, so herbarium sheets show as usual.

Two columns mark these photos, `occurrence_image_shows_dead` for the record's
own photo and `image_shows_dead` for the species photo. A photo is marked when
GBIF records the animal as dead or as a collected specimen. Most records leave
`vitality` empty, however, so the photos were also checked by sight with an AI
model (Claude Opus 5.5) in December 2026. The model viewed 7,814 animal photos
as thumbnails and judged the 402 doubtful ones again at a larger size. The
photos it found are listed in
[`dead_animal_photos.csv`](../gbifexplorer/inst/extdata/dead_animal_photos.csv),
with a note of what each shows. Doubtful cases are listed as `uncertain` and
covered too.

In the committed sample, 225 of the 9,381 record photos (2.4%) and 7 of the 461
species photos are covered. The check has limits. The photos included 149 of
animals that GBIF records as dead, and the thumbnails alone revealed 124 of
them. Most of the other 25 show an animal that looks alive. Of the photos of
animals that GBIF records as alive, 300 were viewed and 974 were not. Photos
added by a later rebuild or refresh are marked from their records only, until
someone checks them and extends the list.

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
mock data and needs no network access. It covers curation, photo selection,
filtering, summaries and licence normalisation. The app suite exercises every
Shiny module with `shiny::testServer()` and checks the schema of the bundled
database. It fails if any bundled occurrence carries a licence other than CC0
or CC BY, or if any record photo lacks a Creative Commons licence. It also fails
if more than a tenth of the photos show dead animals. A Cypress test drives the
running app in a browser. GitHub Actions runs the linters, both
suites and the Cypress test on every push to `main` and on every pull request.
