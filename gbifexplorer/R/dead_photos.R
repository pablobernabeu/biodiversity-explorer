# Photos of dead animals (internal).
#
# Wildlife records include roadkill, strandings and museum specimens. The
# explorer covers a photo of a dead animal until the user chooses to see it, so
# every photo in a sample carries a flag.

# Photos in the bundled samples that show a dead animal although their records
# do not say so, found by a visual check with an AI model (see
# docs/TECHNICAL.md in the repository).
known_dead_photos <- function() {
  utils::read.csv(
    system.file("extdata", "dead_animal_photos.csv", package = "gbifexplorer",
                mustWork = TRUE),
    encoding = "UTF-8"
  )
}

# Whether each photo shows a dead animal (vectorised), or NA where there is no
# photo. GBIF's `vitality` field says so for some records, but most leave it
# empty. An animal collected as a specimen also counts as dead, and the list
# above fills in for the rest. Plants and fungi never count, so a herbarium sheet
# is not flagged.
shows_dead_animal <- function(url, taxon_group, vitality = NA, basis_of_record = NA) {
  dead <- tolower(vitality) %in% "dead" |
    basis_of_record %in% c("PRESERVED_SPECIMEN", "FOSSIL_SPECIMEN", "MATERIAL_SAMPLE") |
    url %in% known_dead_photos()$photo_url
  ifelse(is.na(url) | !nzchar(url), NA, dead & !taxon_group %in% c("Plants", "Fungi"))
}

# Add `occurrence_image_shows_dead` to an occurrence table. Databases built
# before version 0.3.0 may lack the basis of record.
flag_record_photos <- function(data) {
  basis <- if ("basis_of_record" %in% names(data)) data$basis_of_record else NA
  data[, occurrence_image_shows_dead := shows_dead_animal(
    occurrence_image_url, taxon_group, vitality, basis
  )]
}
