# Column names referenced via data.table non-standard evaluation. Declaring
# them keeps `R CMD check` quiet about "no visible binding for global variable".
utils::globalVariables(c(
  ".", ".I", ".N", ".SD",
  "event_date", "year", "scientific_name", "latitude", "longitude", "gbif_id",
  "iucn_category", "country", "taxon_group", "taxon_class", "taxon_order",
  "taxon_family", "display_name", "vernacular_name", "image_url",
  "image_creator", "image_license", "species_key", "occurrence_license",
  "dataset_key", "n", "is_threatened", "priority", "total", "species",
  "proportion", "observations", "species_total", "observations_total",
  "species_share", "observation_share", "vitality", "occurrence_image_url",
  "occurrence_image_creator", "occurrence_image_license",
  "occurrence_image_shows_dead", "basis_of_record", "image_shows_dead", "N", "new_url",
  "new_creator", "new_license", "iconic", "was_flagged", "row", "photo_id",
  "nearby_image_url", "nearby_image_creator", "nearby_image_license",
  "nearby_image_record", "nearby_image_km", "nearby_image_shows_dead"
))
