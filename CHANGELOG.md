# Changelog

All notable changes to Biodiversity Explorer are recorded here. The format
follows [Keep a Changelog](https://keepachangelog.com/), and the project aims to
follow semantic versioning.

## [Unreleased]

### Documentation

- The README, `CITATION.cff`, the paper and the app's *About & data sources*
  panel cite the software by its Zenodo DOI,
  <https://doi.org/10.5281/zenodo.25460576>, which resolves to the latest
  release. Version 1.0.0 has its own DOI,
  <https://doi.org/10.5281/zenodo.25460577>.

## [1.0.0] - 2026-12-20

### Added

- Countries can be chosen on the map, with a click on a country's name or
  anywhere on its land. Dragging, zooming and double-clicking the sea never
  change the country. The 'Country' list still works and always agrees with the
  map.
- A bar above the map names the countries shown. After a change of country, it
  offers to go back or to keep the previous country as well, up to three at
  once. The figures, the timeline, the species card and the observations table
  then give each country separately, because the samples are capped and cannot
  be added up. 'World map' zooms out to all 17 countries, or on a phone to as
  many as fit around the countries shown.
- Links, CSV exports and the country comparison carry several countries. Links
  made before still work.
- Years range slider. The map, summary, timeline, data table and country
  comparison all respect the selected window. A narrowed range travels in the
  shareable link, and the CSV export header records it.
- A dismissible welcome card that orients first-time visitors and stays hidden
  once dismissed.
- `gbifexplorer` 0.3.0 adds a Fish group (ray-finned fishes, and sharks and
  rays) to the default sampled taxa, so a rebuilt database spans seven groups.
  The committed sample predates it and keeps six.
- Colour-by-taxon toggle on the map. Points can be coloured either by
  conservation status (the IUCN Red List palette) or by taxonomic group, and the
  legend switches to match.
- Coordinate uncertainty and basis of record are carried through the data
  pipeline and shown in the record popups and the detail card. Less precise
  points fade on the map, and records with unknown precision form their own
  faint class.
- Each record's popup shows the photo taken with that record, where GBIF holds
  one under a Creative Commons licence, so the sightings of a species no longer
  all look alike. A record without a photo of its own shows the species photo,
  labelled as not from that record. The popup also notes when the organism was
  found dead. The committed database gained these photos, with every record
  kept, through the new `refresh_photos()` in `gbifexplorer` 0.4.0.
- A screen covers every photo that shows a dead animal, in the popups and in the
  species card. It says what the photo shows, and a click reveals it. The photos
  are marked from the GBIF record or from a visual check, described in
  `docs/TECHNICAL.md`. They make up about 2% of the photos.
- A box under each covered photo, 'Show all photos of dead animals', reveals
  them all: those on the page and those in every popup and card opened later.
  The browser keeps the choice for later visits, and clearing the box covers
  them again.
- The species card and the record popups step to their neighbours, with arrow
  buttons on the card, the arrow keys or a sideways swipe on a phone. The card
  goes through the species list in order. A popup goes through the records
  around the one first opened, nearest first, which also reaches records from
  one place whose dots overlap. The buttons stay in place from one step to the
  next, and the map moves under the popup.
- A record without a photo of its own shows a photo of its species taken
  nearby, from a research-grade iNaturalist observation of a wild organism,
  annotated as alive for animals. The popup says how far away it was taken and
  links to that observation. Neighbouring records therefore show different
  photos, where the species photo used to repeat on as many as 115 records. The
  committed database gained these photos through the new `add_nearby_photos()`
  in `gbifexplorer` 0.5.0.
- On phones, the colour key has a close button, and also closes with Escape or a
  press anywhere else. A press on the map then only closes the key, so it cannot
  switch the country by mistake.

### Changed

- Filters stay in place when the country changes. If no record matches them, the
  map says so and offers to clear them. A focused species also stays while the
  new country has records of it, and the app says when it does not.
- The map moves only when a newly chosen country would otherwise be out of sight
  or too small, and it keeps clear of the panels.
- The dots on the map now fade gently in and out in four groups. They used to
  swell one by one, which slowed dragging to between two and four frames a
  second on a laptop, against about 55 now. The swelling also hid the fainter
  shade of the less precise records, which now shows.
- The contents of a popup are sent when it is opened. A change of country used
  to send every popup in advance, so it now takes about a tenth of the data.
- On phones, the controls and the colour key start closed, so the map is visible
  from the start. Popups open below the map's zoom and basemap buttons, which
  could cover a popup's close button.
- On phones, the species card steps aside while a record's popup is open and
  comes back when it closes. The map's zoom and basemap buttons sit below the
  card while it shows. Opening the controls or the colour key puts the welcome
  card away, as it would otherwise lie over them.
- The main dropdown is labelled "Country" (previously "Region"), which is what
  it selects.
- The "Light" basemap uses the keyless Esri World Gray Canvas, because CartoDB
  Positron now requires an API key.
- Each basemap credits the sources Esri lists for it today. The defaults bundled
  with leaflet named data partners Esri no longer uses.
- The country comparison adapts to the width of its window. The status legend
  wraps into as many columns as fit, long titles and captions wrap, and
  categories absent from the selection still show their colour key.
- Conservation status is now resolved once per species from GBIF's authoritative
  `/species/{key}/iucnRedListCategory` endpoint, through `gbifexplorer` 0.2.0.
  Well-known assessed species such as the lion now carry their real category
  (Vulnerable) instead of reading "Not assessed".
- Country-to-continent metadata comes from a single source,
  `gbifexplorer::megadiverse_countries()`, so the map and the filters can no
  longer drift apart. A start-up check fails loudly if they ever do.
- Rebuilt the committed sample database on 2026-11-01: 17,466 observations of
  463 species across six taxonomic groups and 130 source datasets, spanning
  2019 to 2024.

### Fixed

- On phones, a record's popup opened under the species card, which hid the
  popup's name, photo and close button. The card also covered the map's zoom
  and basemap buttons.
- On a first visit, the welcome card could lie over a record's popup. Opening a
  popup now puts the card away.
- The badge that Posit Connect Cloud adds to the bottom-right corner on its Free
  plan covered the colour key's button on phones and the foot of the key on
  wider screens. The key now moves up out of the badge's way until a visitor
  dismisses the badge.
- On wide screens, a popup opened beside the species card could slide under it,
  out of reach of its close button and its step to the next record. Popups now
  open clear of the card and the legend.
- A link to a focused species opens with that species in focus. The species
  could be dropped while the lists were still loading.
- Species photos come, wherever possible, from those that the iNaturalist
  community curated for each species, through `gbifexplorer` 0.4.0. The sampler
  used to take the first photo that GBIF returned, which could show a museum
  specimen or a dead animal, as it did for the Asiatic toad.
- In a short window, the species card cut off its last lines, with the number of
  observations. Its photo is now shorter there, and the card scrolls.
- The colour legend stays in its corner when the species card opens. It used to
  jump to the left.
- Photos in the popups take a fixed height, so a tall photo no longer pushes the
  top of the popup off the map.
- Names, credits and links that come from outside contributors are escaped
  before they appear in the popups.
- The welcome card could sit beneath the control panel on mid-width screens
  (around 1024 px wide), hiding its "Got it" button. It now stacks above the
  panels.
- Accessibility fixes from the final review. Muted labels now clear WCAG AA
  contrast. Reduced-motion preferences also cover the entrance animations, hover
  effects and the map fly-to. The sidebar toggle exposes its expanded state,
  copy buttons announce "Copied!", and charts carry text alternatives.
- The taxon palette now separates groups by lightness as well as hue, so it
  reads for colour-blind viewers.
- The comparison chart no longer clips at the right edge of its window.
- The timeline and comparison charts draw their subtitles, captions and axis
  labels in the same darker grey as the interface. The R copy of the palette had
  kept the lighter grey that the accessibility fixes replaced, which falls short
  of WCAG AA contrast on white. A test now checks that the two copies agree.
- Corrected the per-species IUCN lookup, which previously queried a GBIF
  endpoint that carries no conservation category, so most species fell back to
  sparse per-occurrence annotations or to "Not assessed".
- Removed a spurious "Extinct" classification (a common weed) that came from a
  single bad per-occurrence annotation. It is now correctly "Not Evaluated".
- The Galápagos giant tortoise (*Chelonoidis niger*) no longer appears as
  Extinct. Its records come from iNaturalist, which files all living Galápagos
  giant tortoises under that name, while the Red List reserves it for the
  extinct Floreana tortoise. Through `gbifexplorer` 0.3.1, a species that GBIF
  lists as Extinct but which was observed alive in the decade before the build
  is labelled "Not assessed". The committed database was corrected to match.

### Infrastructure

- R, JavaScript and Sass now pass Rhino's linters (`lint_r`, `lint_js`,
  `lint_sass`) with no errors.
- The shared test fixture is now a `box` module
  (`tests/testthat/fixtures/mock_data.R`) that each test file imports
  explicitly.
- Removed an inert map-resize handler from the JavaScript bundle. The leaflet
  widget already resizes the map.
- CI installs the GDAL, GEOS, PROJ and udunits system libraries, which `sf` and
  `terra` (both pulled in by `leaflet`) load at run time.
- CI runs on Ubuntu 24.04, up from 22.04.
- The Cypress end-to-end spec matches the current interface.
- CI runs the end-to-end tests with `cypress-io/github-action` v7. Under the
  Node.js 24 runtime of GitHub's current runners, version 6 gave up at the first
  refused connection, before the app had started, where it used to wait.
- CI uses `actions/checkout` v7 and `actions/setup-node` v7, both built for the
  Node.js 24 runtime, and builds the JavaScript with Node.js 24, since Node.js
  20 reached end of life in April 2026.
- Re-snapshotted `renv.lock` against R 4.6.2 so that `renv::restore()`
  reproduces the environment from a clean clone. The lockfile previously
  targeted R 4.4.2. rsconnect deploys from the lockfile and stops if the local
  library differs from it, so the two must agree before a deploy. renv now
  ignores rsconnect itself, which only the deploying machine needs.
- `renv.lock` pins `gbifexplorer` 0.5.0 to a commit in this repository, so
  that `renv::restore()` works from a public clone.
- `renv.lock` pins `terra` 1.9-60, which compiles against the GDAL 3.4 of
  Posit Connect Cloud's Ubuntu 22.04 image. Version 1.9-34 used a GDAL 3.8
  function signature without checking the installed version, so the deployment
  stopped while compiling it.
- `dependencies.R` now lists `gbifexplorer`. renv takes the project's
  dependencies from that file alone, so a fresh `renv::snapshot()` would have
  dropped the package from the lockfile, and the deployed app with it.
- The deployment bundle leaves out the one-time data-build script and local
  editor settings. rsconnect reads a separate `.rscignore` in each directory,
  so the root file's entry for `app/logic/create_database.R` had no effect.
- The live demo now runs on Posit Connect Cloud, and the README links to it.
  It also has a short address, <https://pablobernabeu.github.io/biodiversity>,
  which forwards to the app with the view that a link carries.

### Documentation

- Revised the software paper in `paper/` to match the current app and sample. It
  now cites every entry in `references.bib`.
- Checked each reference against its DOI, registry or publisher record. Software
  is cited at the version used.
- The README, paper and package documentation now describe GBIF's own Red List
  charts accurately. Those charts count records, whereas the country comparison
  counts each species once by default.
- Revised the submission guide in `paper/` against the current requirements of
  Biodiversity Data Journal and the Journal of Open Source Software. It now
  includes steps for citing the sample as a GBIF derived dataset and for
  keeping the live demo running through review.
- Rewrote the technical notes in `docs/TECHNICAL.md` for readers who want to
  reuse the code or check how the sample was made, and linked them from the
  README. The README's architecture tree now includes the download method and
  the observations table, and its test counts are current.
- Copy-edited the README throughout. Its longest sentences are split, and plain
  sentences replace its dashes and bolded labels.
