# Column names referenced via data.table non-standard evaluation. Declaring
# them keeps `R CMD check` quiet about "no visible binding for global variable".
utils::globalVariables(c(
  ".", ".N", ".SD",
  "event_date", "year", "scientific_name", "latitude", "longitude", "gbif_id",
  "iucn_category", "country", "taxon_group", "taxon_class", "taxon_order",
  "taxon_family", "display_name", "vernacular_name", "image_url",
  "image_creator", "image_license", "species_key", "occurrence_license",
  "dataset_key", "n", "is_threatened", "priority", "total", "species",
  "proportion", "observations", "species_total", "observations_total",
  "species_share", "observation_share"
))
