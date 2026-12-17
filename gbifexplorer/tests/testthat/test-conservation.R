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

test_that("licence labels cover the formats that GBIF media use", {
  cl <- gbifexplorer:::cc_license_label
  expect_equal(cl("http://creativecommons.org/licenses/by-nc-nd/3.0/"), "CC BY-NC-ND 3.0")
  expect_equal(cl("https://creativecommons.org/licenses/by-sa/4.0/legalcode"), "CC BY-SA 4.0")
  expect_equal(cl(paste("CC BY 4.0 (Creative Commons Attribution 4.0 International),",
                        "https://creativecommons.org/licenses/by/4.0/")), "CC BY 4.0")
  expect_equal(cl("Jane Doe (cc-by-sa)"), "CC BY-SA")
  expect_equal(cl("by-nc-nd"), "CC BY-NC-ND")
  expect_equal(cl("cc-by-nc 4.0"), "CC BY-NC 4.0")
  expect_equal(cl("cc0 4.0"), "CC0 1.0")
  expect_equal(cl("Creative Commons Attribution NonCommercial ShareAlike (2024)"),
               "CC BY-NC-SA")
  # Restrictions are kept however they are written, and a code that cannot be
  # read in full is no licence at all.
  expect_equal(cl("CC BY NonCommercial 4.0"), "CC BY-NC")
  expect_equal(cl("CC BY\u2013NC\u2013ND 4.0"), "CC BY-NC-ND 4.0")
  expect_equal(cl("CC BY - NC - SA 4.0"), "CC BY-NC-SA 4.0")
  expect_equal(cl("CC BY-NC/SA"), "CC BY-NC-SA")
  expect_equal(cl("Creative Commons Attribution-NonCommercial 4.0 (CC BY-NC 4.0)"),
               "CC BY-NC 4.0")
  for (unclear in c("CC BY (NC)", "CC BY 4.0 NC", "Creative Commons Attribution-NC 4.0",
                    "Creative Commons Attribution NC ND 4.0",
                    paste("Creative Commons Attribution - Pas d'Utilisation",
                          "Commerciale 4.0 International"),
                    "http://creativecommons.org/licenses/by_nc/4.0/")) {
    expect_true(is.na(cl(unclear)), info = unclear)
  }
  # Every label is read back as itself.
  labels <- c("CC0 1.0", "CC BY 4.0", "CC BY-NC-ND 3.0", "CC BY-SA",
              "Public Domain Mark 1.0")
  expect_equal(vapply(labels, cl, character(1), USE.NAMES = FALSE), labels)
  expect_equal(cl("(c) Field Museum of Natural History - CC BY-NC 4.0"), "CC BY-NC 4.0")
  expect_true(is.na(cl("CC BY-NCSA")))
  expect_true(is.na(cl("https://creativecommons.org/licenses/by-ncsa/4.0/")))
  # The "by" of an ordinary sentence is not a CC BY licence.
  copyright <- "Copyright by the creator. For license details, see https://example.org"
  expect_true(is.na(cl(copyright)))
  expect_true(is.na(cl("CreativeCommon")))
  expect_true(is.na(cl("All rights reserved")))
  expect_equal(gbifexplorer:::normalize_license(copyright), copyright)
})

test_that("taxon_group_of maps classes and kingdoms to friendly groups", {
  tg <- gbifexplorer:::taxon_group_of
  expect_equal(tg("Aves", "Animalia"), "Birds")
  expect_equal(tg("Mammalia", "Animalia"), "Mammals")
  expect_equal(tg("Squamata", "Animalia"), "Reptiles")
  expect_equal(tg(NULL, "Plantae"), "Plants")
  expect_equal(tg("Nonsense", "Animalia"), "Other")
})
