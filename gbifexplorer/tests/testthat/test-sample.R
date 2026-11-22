test_that("default helpers describe the megadiverse sample", {
  mc <- megadiverse_countries()
  expect_equal(nrow(mc), 17)
  expect_true(all(c("code", "name", "continent") %in% names(mc)))
  expect_true("Madagascar" %in% mc$name)

  taxa <- default_taxa()
  expect_true(all(c("Birds", "Mammals", "Reptiles", "Plants") %in% names(taxa)))
})

test_that("curate produces a clean, enriched, capped sample (no network)", {
  curate <- gbifexplorer:::curate
  vern  <- function(k) "Common"
  image <- function(k) list(url = paste0("http://img/", k),
                            creator = "A. Author", license = "CC BY-NC 4.0")
  # No authoritative per-species category, so resolution uses the per-occurrence
  # fallback (and "Not assessed" where GBIF annotated nothing).
  iucn  <- function(k) NA_character_

  curated <- curate(
    mock_raw(), vernacular_lookup = vern, image_lookup = image,
    iucn_lookup = iucn, min_obs = 2L, max_obs = 10L, max_per_group = 5L,
    max_per_country = 10L, min_threatened = 2L, quiet = TRUE
  )

  expect_gt(nrow(curated), 0)
  expect_false("species_key" %in% names(curated))
  expect_true(all(c("display_name", "image_url", "image_creator",
                    "image_license", "occurrence_license", "dataset_key",
                    "iucn_category", "coordinate_uncertainty",
                    "basis_of_record") %in% names(curated)))
  # Vernacular name was applied to the display label.
  expect_true(all(grepl("^Common \\(", curated$display_name)))
  # Each species is resolved to a single, valid IUCN status.
  expect_true(all(curated$iucn_category %in% iucn_status_levels()))
  # The per-species observation cap is respected.
  per_species <- curated[, .N, by = scientific_name]
  expect_true(all(per_species$N <= 10))
})

test_that("curate trusts the authoritative per-species IUCN lookup over records", {
  curate <- gbifexplorer:::curate
  vern  <- function(k) "Common"
  image <- function(k) list(url = paste0("http://img/", k),
                            creator = "A", license = "CC BY 4.0")
  # The species API says every species is Vulnerable; that must win regardless of
  # what the per-occurrence annotations in mock_raw say.
  curated <- curate(
    mock_raw(), vernacular_lookup = vern, image_lookup = image,
    iucn_lookup = function(k) "VU", min_obs = 2L, max_obs = 10L,
    max_per_group = 5L, max_per_country = 10L, min_threatened = 2L, quiet = TRUE
  )
  expect_gt(nrow(curated), 0)
  expect_true(all(curated$iucn_category == "Vulnerable"))
})
