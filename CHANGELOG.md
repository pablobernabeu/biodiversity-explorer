# Changelog

All notable changes to Biodiversity Explorer are recorded here. The format
follows [Keep a Changelog](https://keepachangelog.com/), and the project aims to
follow semantic versioning.

## [Unreleased]

### Added

- Colour-by-taxon toggle on the map. Points can be coloured either by
  conservation status (the IUCN Red List palette) or by taxonomic group, and the
  legend switches to match.
- Coordinate uncertainty and basis of record are carried through the data
  pipeline and shown in the record popups and the detail card. Less precise
  points fade on the map, and records with unknown precision form their own
  faint class.

### Changed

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

- Corrected the per-species IUCN lookup, which previously queried a GBIF endpoint
  that carries no conservation category, so most species fell back to sparse
  per-occurrence annotations or to "Not assessed".
- Removed a spurious "Extinct" classification (a common weed) that came from a
  single bad per-occurrence annotation. It is now correctly "Not Evaluated".

### Infrastructure

- Re-snapshotted `renv.lock` against R 4.6.1 so that `renv::restore()`
  reproduces the environment from a clean clone. The lockfile previously targeted
  R 4.4.2.
