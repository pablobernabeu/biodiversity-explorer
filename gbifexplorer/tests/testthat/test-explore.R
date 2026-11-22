test_that("filter_observations filters and composes dimensions", {
  d <- mock_occ()
  expect_equal(nrow(filter_observations(d)), 6)
  expect_equal(nrow(filter_observations(d, country = "Brazil")), 4)
  expect_equal(nrow(filter_observations(d, groups = "Mammals")), 3)
  expect_equal(nrow(filter_observations(d, status = "Critically Endangered")), 1)
  expect_equal(
    nrow(filter_observations(d, species = "Jaguar (Panthera onca)")), 1
  )
  expect_equal(
    nrow(filter_observations(d, country = "Brazil", groups = "Birds")), 2
  )
  expect_equal(nrow(filter_observations(d, country = "", groups = character(0))), 6)
})

test_that("summarise_selection computes headline metrics", {
  s <- summarise_selection(mock_occ())
  expect_equal(s$observations, 6)
  expect_equal(s$species, 6)
  # Indri (CR) + Ring-tailed Lemur (EN); jaguar is Near Threatened, not threatened.
  expect_equal(s$threatened, 2)
  expect_equal(s$years, c(2016L, 2021L))

  empty <- summarise_selection(mock_occ()[0])
  expect_equal(empty$observations, 0)
  expect_true(all(is.na(empty$years)))
})

test_that("conservation_by_country gives per-country status shares", {
  cbc <- conservation_by_country(mock_occ())
  expect_true(all(c("country", "iucn_category", "species", "proportion") %in% names(cbc)))
  # Each country's proportions sum to 1.
  sums <- cbc[, .(p = sum(proportion)), by = country]
  expect_true(all(abs(sums$p - 1) < 1e-9))
  # Brazil has 4 species across 3 statuses.
  expect_equal(sum(cbc[country == "Brazil"]$species), 4)
})

test_that("conservation_by_country exposes sample sizes and both shares", {
  cbc <- conservation_by_country(mock_occ())
  expect_true(all(
    c("species", "observations", "species_total", "observations_total",
      "species_share", "observation_share") %in% names(cbc)
  ))
  # Observation shares also sum to 1 per country.
  obs_sums <- cbc[, .(p = sum(observation_share)), by = country]
  expect_true(all(abs(obs_sums$p - 1) < 1e-9))
  # proportion is the species-share alias.
  expect_equal(cbc$proportion, cbc$species_share)
})

test_that("load_meta reads a manifest, or returns NULL without one", {
  tmp <- tempfile(fileext = ".db")
  on.exit(unlink(tmp), add = TRUE)
  con <- DBI::dbConnect(RSQLite::SQLite(), tmp)
  DBI::dbWriteTable(con, "occurrence", data.frame(x = 1L))
  expect_null(load_meta(tmp))
  DBI::dbWriteTable(con, "meta",
                    data.frame(key = c("build_date", "extraction_method"),
                               value = c("2026-01-01", "search")))
  DBI::dbDisconnect(con)
  m <- load_meta(tmp)
  expect_equal(unname(m[["build_date"]]), "2026-01-01")
  expect_equal(unname(m[["extraction_method"]]), "search")
})
