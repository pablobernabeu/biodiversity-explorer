# Technical notes

Reference notes on how Biodiversity Explorer is built, written so they can be
lifted into a technical write-up. Each entry is a short, self-contained
description of a choice that was made and why.

## The three distinctive choices

Lead with these: they are the most defensible and the least common.

### A reproducible GBIF-to-SQLite pipeline with a provenance manifest

One version-controlled script rebuilds the whole dataset from the live GBIF
API, sampling stratified across taxonomy and time so the result stays diverse,
and writes a build-provenance manifest (extraction method, year range, curation
caps, licences, and how IUCN status was resolved) into the database itself.
Every data export and the in-app 'About' panel can then show exactly how the
sample was made. Two extraction paths exist: a no-account 'search' method for
convenience, and a 'download' method that issues a single server-side GBIF
request, sidesteps rate limiting, and mints a citable DOI.

### Honest per-species IUCN resolution

Conservation status is resolved once per species from GBIF's authoritative
per-species endpoint, rather than by aggregating the sparse per-occurrence
annotations, which would mislabel well-known threatened species (under the
naive approach the lion came out 'unassessed'). A species GBIF does not assess
is marked an honest 'Not assessed', kept distinct from the formal 'Not
Evaluated', rather than being passed off as evaluated.

### A reusable engine package

The curation and analysis logic is factored out of the app into 'gbifexplorer',
a standalone, documented, separately tested, and independently citable R
package. The app is a thin reference implementation on top of it rather than a
monolith, so the methodology is reusable on its own to turn GBIF into tractable
teaching datasets.

## SQLite

The bundled sample is a real SQLite database, not a flat file. It is written
with DBI and RSQLite, indexed on the columns the analytical queries hit,
compacted with VACUUM, and carries a companion 'meta' table so the data file
documents its own provenance. The app loads it once through a scoped,
self-closing connection.

One point to state precisely: the app loads the whole table in a single query
and then filters in memory, so the indexes do not speed up the app's own query
path. They serve direct SQL and the validation step, and VACUUM shrinks the
shipped file. The accurate description is 'a proper, directly-queryable,
indexed, compacted, self-documenting artifact that the app loads once into
memory', not 'indexes make the app fast'.

## The rest

- **In-memory data layer.** The dataset is small enough to live in memory as a
  data.table, so filtering is instant and the entire data layer is a set of
  pure, side-effect-free functions that are straightforward to test in
  isolation.
- **Licence-aware data.** Only openly licensed GBIF records (CC0 and CC BY) are
  pulled, so the bundled dataset is redistributable with attribution; source
  dataset keys are kept for citation, and photographs are linked to source and
  credited rather than copied.
- **Map.** Markers are redrawn through a Leaflet proxy rather than by
  re-rendering the map, so panning and zooming survive a filter change; less
  precise occurrences fade by their coordinate uncertainty, so data quality is
  visible rather than implied.
- **Architecture.** Built on Appsilon's Rhino framework, with pure logic
  separated from self-contained view modules through the 'box' module system,
  and a single 'filtered' reactive as the source of truth that every view
  derives from.
- **Accessibility.** Because a full-bleed map is invisible to a screen reader,
  the same selection is reachable as a semantic, sortable, paginated table
  announced through a live region; status is encoded in colour and text
  together so it survives colour-blindness; motion respects
  'prefers-reduced-motion'.
- **Design system.** A hand-written SCSS design system with a single source of
  truth: the colour, radius, and shadow tokens are mirrored between the R
  constants and the stylesheet, so they cannot drift.
- **Quality.** A testthat unit and integration suite (including a test that
  fails if a non-redistributable licence ever reaches the bundled data) plus a
  Cypress browser test that drives the live app, run on every push through
  GitHub Actions alongside linting.
- **Reproducibility and provenance.** The environment is pinned with renv, and
  every data export carries a provenance and citation header (source, licences,
  dataset keys, and the build manifest) so a downloaded slice never loses its
  attribution or its recipe.
- **Details.** Broken photo links degrade to a labelled placeholder; a start-up
  assertion fails loudly if two country lists ever drift apart; the full filter
  state round-trips through the URL so any view is shareable and restores on
  load.

## A note on the test count

Quote the test count by running the suites and reading the PASS totals that
testthat prints, or quote the source-countable figure (the number of
`test_that` blocks), so the number cannot be challenged.
