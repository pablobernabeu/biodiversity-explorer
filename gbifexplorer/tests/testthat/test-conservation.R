test_that("status vocabularies are coherent", {
  levels <- iucn_status_levels()
  expect_length(levels, 10)
  expect_true(all(threatened_statuses() %in% levels))
  expect_false("Least Concern" %in% threatened_statuses())
  # The two "no assessment" buckets are distinct: a formal IUCN NE vs. a species
  # GBIF carries no category for at all.
  expect_true(all(c("Not Evaluated", "Not assessed") %in% levels))
})

test_that("iucn_label_map covers all real IUCN codes, including NE", {
  m <- gbifexplorer:::iucn_label_map()
  expect_setequal(names(m), c("LC", "NT", "VU", "EN", "CR", "EW", "EX", "DD", "NE"))
  expect_equal(unname(m[["VU"]]), "Vulnerable")
  expect_equal(unname(m[["NE"]]), "Not Evaluated")
  # Every mapped label is a recognised status level.
  expect_true(all(m %in% iucn_status_levels()))
})

test_that("normalize_license maps enums and URLs to short labels", {
  nl <- gbifexplorer:::normalize_license
  expect_equal(nl("CC0_1_0"), "CC0 1.0")
  expect_equal(nl("CC_BY_4_0"), "CC BY 4.0")
  expect_equal(nl("CC_BY_NC_4_0"), "CC BY-NC 4.0")
  expect_equal(nl("http://creativecommons.org/licenses/by-nc/4.0/"), "CC BY-NC 4.0")
  expect_equal(nl("http://creativecommons.org/licenses/by/4.0/"), "CC BY 4.0")
  expect_equal(nl("http://creativecommons.org/publicdomain/zero/1.0/"), "CC0 1.0")
  expect_true(is.na(nl(NULL)))
  expect_true(is.na(nl("")))
})

test_that("taxon_group_of maps classes and kingdoms to friendly groups", {
  tg <- gbifexplorer:::taxon_group_of
  expect_equal(tg("Aves", "Animalia"), "Birds")
  expect_equal(tg("Mammalia", "Animalia"), "Mammals")
  expect_equal(tg("Squamata", "Animalia"), "Reptiles")
  expect_equal(tg(NULL, "Plantae"), "Plants")
  expect_equal(tg("Nonsense", "Animalia"), "Other")
})
