# The live download path (fetch_via_download) needs GBIF credentials and so is
# not exercised here; but the column mapping that turns a GBIF download into the
# internal schema is pure and fully testable.

test_that("map_download maps a GBIF download to the curate() schema", {
  occ <- data.table::data.table(
    gbifID = c(101, 102),
    datasetKey = c("ds-1", "ds-2"),
    speciesKey = c("100", "200"),
    species = c("Panthera onca", "Ara macao"),
    class = c("Mammalia", "Aves"),
    order = c("Carnivora", "Psittaciformes"),
    family = c("Felidae", "Psittacidae"),
    kingdom = c("Animalia", "Animalia"),
    countryCode = c("BR", "BR"),
    eventDate = c("2020-05-01", "2021-06-15"),
    decimalLatitude = c(-15.0, -10.0),
    decimalLongitude = c(-47.0, -55.0),
    iucnRedListCategory = c("NT", "LC"),
    license = c("CC_BY_4_0", "http://creativecommons.org/publicdomain/zero/1.0/")
  )
  countries <- data.table::data.table(code = "BR", name = "Brazil")

  raw <- gbifexplorer:::map_download(occ, countries)

  expect_true(all(c("gbif_id", "scientific_name", "taxon_group", "country",
                    "iucn_category", "occurrence_license", "dataset_key") %in%
                  names(raw)))
  expect_equal(raw$country, c("Brazil", "Brazil"))
  expect_equal(raw$taxon_group, c("Mammals", "Birds"))
  expect_equal(raw$occurrence_license, c("CC BY 4.0", "CC0 1.0"))
  expect_equal(raw$dataset_key, c("ds-1", "ds-2"))
  expect_equal(raw$occurrence_url[1], "https://www.gbif.org/occurrence/101")
})

test_that("map_download tolerates a missing optional column", {
  occ <- data.table::data.table(
    gbifID = 1, speciesKey = "1", species = "Genus species",
    class = "Aves", order = "O", family = "F", kingdom = "Animalia",
    countryCode = "MG", eventDate = "2019-01-01",
    decimalLatitude = -18, decimalLongitude = 47,
    license = "CC_BY_4_0", datasetKey = "d"
    # no iucnRedListCategory column
  )
  countries <- data.table::data.table(code = "MG", name = "Madagascar")
  raw <- gbifexplorer:::map_download(occ, countries)
  expect_true(is.na(raw$iucn_category))
  expect_equal(raw$country, "Madagascar")
})
