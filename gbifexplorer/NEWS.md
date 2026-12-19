# gbifexplorer 0.5.0

* New `add_nearby_photos()` gives each record without a photo of its own a
  photo of its species taken nearby by someone else, so that the records of a
  species no longer all show the same species photo. The photos come from
  research-grade iNaturalist observations of wild organisms under a Creative
  Commons licence, taken within about 500 km of a country's records of the
  species. For animals, only observations annotated as alive are used, so that
  no photo of a dead animal comes in unflagged. Each record takes the nearest
  photo that no closer record has taken. When there are too few, the species
  photo serves the records furthest from them. Six new columns hold the photo,
  its creator and licence, the observation it comes from and its distance from
  the record (`nearby_image_url`, `nearby_image_creator`,
  `nearby_image_license`, `nearby_image_record`, `nearby_image_km` and
  `nearby_image_shows_dead`).
* `build_sample()` and `refresh_photos()` add these photos at the end. The
  provenance manifest's `photo_selection` entry describes them, and a new
  `nearby_photos_added` entry records when they were added.

# gbifexplorer 0.4.0

* `build_sample()` chooses better species photos. It used to take the first
  GBIF photo of the species, which could show a museum specimen or a road-killed
  animal. It now takes the first photo under a Creative Commons licence among
  those that the iNaturalist community chose for the taxon, matching the
  scientific name exactly or through an unambiguous synonym. Failing that, it
  takes a Creative Commons photo of the species from GBIF, preferring human
  observations and skipping organisms recorded as dead. iNaturalist photos are
  stored in their 500-pixel size, so they load faster than the originals.
* Each record now carries its own photo, where GBIF holds one under a
  recognised Creative Commons licence (`occurrence_image_url`,
  `occurrence_image_creator` and `occurrence_image_license`). It also carries
  its Darwin Core `vitality`, saying whether the organism was found alive or
  dead.
* Photos that show a dead animal are flagged, in `image_shows_dead` for the
  species photo and `occurrence_image_shows_dead` for the record's own, so that
  an app can warn before showing them. The flags come from the record's vitality
  and type, and from a list of such photos in the Biodiversity Explorer sample.
* Scans of museum ledgers and specimen tags are no longer used as photos, nor
  are images on servers that refuse to display them on other sites.
* New `refresh_photos()` updates the photos of an existing database in place,
  keeping every row.
* Licence labels are read more reliably. Versions such as 3.0, codes inside
  other text ('Jane Doe (cc-by-sa)') and spelled-out names are recognised, and
  text that merely contains the word 'by', as in 'Copyright by the creator', is
  no longer mistaken for CC BY. Photos without a recognised Creative Commons
  licence are left out.
* The provenance manifest gains a `photo_selection` entry.

# gbifexplorer 0.3.1

* `build_sample()` no longer labels a species Extinct when the sample holds
  recent observations of it. Records can use a name more broadly than the Red
  List does. iNaturalist files all living Galápagos giant tortoises under
  *Chelonoidis niger*, which the Red List reserves for the extinct Floreana
  tortoise, so GBIF reported those sightings as Extinct. A species listed as
  Extinct but observed alive in the ten years before the build is now labelled
  "Not assessed". Preserved specimens do not count as evidence of a living
  population.
* The documentation of `conservation_by_country()` now describes GBIF's own
  Red List charts accurately: they count records, whereas this function counts
  each species once per country.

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
