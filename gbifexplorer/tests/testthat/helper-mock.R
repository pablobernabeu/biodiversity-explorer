# A small curated-style occurrence table for testing the exploration functions.
mock_occ <- function() {
  data.table::data.table(
    gbif_id = 1:6,
    scientific_name = c("Indri indri", "Lemur catta", "Ramphastos toco",
                        "Panthera onca", "Ara macao", "Bufotes viridis"),
    display_name = c("Indri (Indri indri)", "Ring-tailed Lemur (Lemur catta)",
                     "Toco Toucan (Ramphastos toco)", "Jaguar (Panthera onca)",
                     "Scarlet Macaw (Ara macao)", "Green Toad (Bufotes viridis)"),
    taxon_group = c("Mammals", "Mammals", "Birds", "Mammals", "Birds", "Amphibians"),
    country = c("Madagascar", "Madagascar", "Brazil", "Brazil", "Brazil", "Brazil"),
    year = c(2018L, 2019L, 2020L, 2021L, 2017L, 2016L),
    iucn_category = c("Critically Endangered", "Endangered", "Least Concern",
                      "Near Threatened", "Least Concern", "Least Concern")
  )
}

# A raw-style pull (pre-curation) for testing the internal curate() step.
mock_raw <- function() {
  base <- data.table::data.table(
    gbif_id = 1:20,
    occurrence_url = paste0("https://www.gbif.org/occurrence/", 1:20),
    species_key = rep(c("100", "200", "300"), length.out = 20),
    scientific_name = rep(c("Species one", "Species two", "Species three"),
                          length.out = 20),
    taxon_class = "Aves",
    taxon_order = "Passeriformes",
    taxon_family = "Fam",
    taxon_group = "Birds",
    country = "Testland",
    event_date = sprintf("20%02d-05-01T10:00", 15:34 %% 10 + 15),
    latitude = 1.0,
    longitude = 2.0,
    iucn_category = rep(c("LC", "EN", NA), length.out = 20),
    occurrence_license = "CC BY 4.0",
    dataset_key = "abc",
    coordinate_uncertainty = rep(c(50, 1000, NA_real_, 250), length.out = 20),
    basis_of_record = rep(c("HUMAN_OBSERVATION", "PRESERVED_SPECIMEN"),
                          length.out = 20)
  )
  base
}
