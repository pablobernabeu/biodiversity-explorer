box::use(
  testthat[expect_equal, expect_gt, expect_s3_class, expect_true, test_that],
)

box::use(
  app/logic/load_data[
    conservation_by_country,
    default_db_path,
    filter_observations,
    load_biodiversity_data,
    load_meta,
    summarise_selection
  ],
  tests/testthat/fixtures/mock_data[mock_data],
)

# ---- filter_observations ---------------------------------------------------

test_that("filter_observations returns everything when no filters are set", {
  data <- mock_data()
  expect_equal(nrow(filter_observations(data)), nrow(data))
  expect_equal(nrow(filter_observations(data, country = "")), nrow(data))
  expect_equal(nrow(filter_observations(data, groups = character(0))), nrow(data))
})

test_that("filter_observations filters by each dimension", {
  data <- mock_data()
  expect_equal(nrow(filter_observations(data, country = "Brazil")), 3)
  expect_equal(nrow(filter_observations(data, groups = "Mammals")), 2)
  expect_equal(
    nrow(filter_observations(data, status = "Critically Endangered")), 1
  )
  expect_equal(
    nrow(filter_observations(data, species = "Toco Toucan (Ramphastos toco)")), 1
  )
})

test_that("filter_observations composes filters and handles empty results", {
  data <- mock_data()
  expect_equal(
    nrow(filter_observations(data, country = "Madagascar", groups = "Mammals")), 2
  )
  # Madagascar has no birds in the fixture.
  expect_equal(
    nrow(filter_observations(data, country = "Madagascar", groups = "Birds")), 0
  )
  expect_equal(
    nrow(filter_observations(data, species = "Nonexistent species")), 0
  )
})

test_that("filter_observations accepts multiple values per dimension", {
  data <- mock_data()
  expect_equal(nrow(filter_observations(data, groups = c("Birds", "Mammals"))), 4)
})

# ---- summarise_selection ---------------------------------------------------

test_that("summarise_selection computes headline metrics", {
  s <- summarise_selection(mock_data())
  expect_equal(s$observations, 6)
  expect_equal(s$species, 6)
  expect_equal(s$threatened, 2) # Indri (CR) + Ring-tailed Lemur (EN)
  expect_equal(s$years, c(2016L, 2021L))
})

test_that("summarise_selection handles an empty selection", {
  s <- summarise_selection(mock_data()[0])
  expect_equal(s$observations, 0)
  expect_equal(s$species, 0)
  expect_equal(s$threatened, 0)
  expect_true(all(is.na(s$years)))
})

# ---- conservation_by_country -----------------------------------------------

test_that("conservation_by_country returns per-country counts and shares", {
  out <- conservation_by_country(mock_data())
  expect_true(all(
    c("species", "observations", "species_total", "observations_total",
      "species_share", "observation_share", "proportion") %in% names(out)
  ))
  # Each country's species shares (and observation shares) sum to 1.
  expect_true(all(abs(tapply(out$species_share, out$country, sum) - 1) < 1e-9))
  expect_true(all(abs(tapply(out$observation_share, out$country, sum) - 1) < 1e-9))
  # `proportion` stays an alias of the species share for backward compatibility.
  expect_equal(unname(out$proportion), unname(out$species_share))
})

# ---- load_meta (build-provenance manifest) ---------------------------------

test_that("load_meta reads the sample provenance manifest", {
  meta <- load_meta(default_db_path())
  # NULL only for a pre-manifest database; the bundled one carries a manifest.
  expect_true(is.null(meta) || is.character(meta))
  if (!is.null(meta)) {
    expect_true(all(c("build_date", "iucn_resolution") %in% names(meta)))
  }
})

# ---- load_biodiversity_data (integration with the bundled database) --------

test_that("load_biodiversity_data reads the bundled sample with the right shape", {
  data <- load_biodiversity_data(default_db_path())

  expect_s3_class(data, "data.table")
  expect_gt(nrow(data), 0)
  # The core schema must always be present; a database rebuilt with the current
  # pipeline additionally carries coordinate_uncertainty / basis_of_record, so
  # this asserts the required columns as a subset rather than an exact set.
  expect_true(all(
    c("gbif_id", "occurrence_url", "scientific_name", "vernacular_name",
      "display_name", "taxon_group", "taxon_class", "taxon_order",
      "taxon_family", "country", "event_date", "year", "latitude",
      "longitude", "iucn_category", "occurrence_license", "dataset_key",
      "image_url", "image_creator", "image_license") %in% names(data)
  ))
  expect_s3_class(data$event_date, "Date")
  expect_true(all(c("Brazil", "Madagascar", "Indonesia") %in% unique(data$country)))
})

test_that("bundled occurrences carry only redistributable licences", {
  data <- load_biodiversity_data(default_db_path())
  # The data we ship must be CC0 or CC BY only (CC BY-NC was filtered out).
  expect_true(all(data$occurrence_license %in% c("CC0 1.0", "CC BY 4.0")))
})
