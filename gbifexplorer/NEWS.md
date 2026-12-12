# gbifexplorer 0.3.0

* `default_taxa()` adds a Fish group, made up of the ray-finned fishes
  (Actinopterygii) and the sharks and rays (Elasmobranchii), so samples built
  with the defaults now span seven taxonomic groups. Chimaeras (Holocephali)
  are not included.
* `load_meta()` now has a help page, and the documentation of
  `conservation_by_country()` and `iucn_status_levels()` matches their current
  output.

# gbifexplorer 0.2.0

* `build_sample()` now resolves each species' IUCN Red List category from GBIF's
  dedicated `/species/{key}/iucnRedListCategory` endpoint. The previous code
  queried `/species/{key}`, which carries no category, so the per-species
  resolution never took effect and categories came only from the sparse
  per-occurrence annotations.
* The occurrence sampler now carries `coordinate_uncertainty` and
  `basis_of_record` through to the output database, so downstream tools can show
  record precision and record type.

# gbifexplorer 0.1.0

* First version: a reproducible GBIF occurrence sampler with per-species IUCN
  status resolution, common-name and photograph enrichment, indexed SQLite
  output, and the exploration and conservation data layer
  (`load_occurrences()`, `filter_observations()`, `summarise_selection()`,
  `conservation_by_country()`).
