box::use(
  jsonlite[fromJSON],
  testthat[expect_equal, expect_identical, expect_setequal, expect_true, test_path, test_that],
)

box::use(
  app/logic/constants[
    BRAND,
    CONTINENT_LEVELS,
    COUNTRY_CONTINENT,
    COUNTRY_META,
    IUCN_ABBR,
    IUCN_COLORS,
    IUCN_STATUS,
    THREATENED_STATUS,
    country_phrase,
    format_km,
    format_uncertainty,
    humanize_basis,
    join_names,
    status_label
  ],
)

test_that("format_km rounds a distance as far as the places allow", {
  expect_equal(format_km(c(0.4, 12.3, 99.6, 143, 1234.5, NA)),
               c("under 1 km", "12 km", "100 km", "140 km", "1,230 km", ""))
})

test_that("humanize_basis and format_uncertainty format GBIF quality fields", {
  expect_equal(humanize_basis("HUMAN_OBSERVATION"), "Human observation")
  expect_equal(humanize_basis("PRESERVED_SPECIMEN"), "Preserved specimen")
  expect_equal(humanize_basis(NA_character_), "unknown record type")
  expect_equal(format_uncertainty(150), "±150 m")
  expect_equal(format_uncertainty(2400), "±2.4 km")
  expect_equal(format_uncertainty(NA_real_), "precision unknown")
})

test_that("every conservation status has a colour and an abbreviation entry", {
  expect_setequal(names(IUCN_COLORS), IUCN_STATUS)
  expect_true(all(grepl("^#[0-9A-Fa-f]{6}$", IUCN_COLORS)))
  expect_setequal(names(IUCN_ABBR), IUCN_STATUS)
})

test_that("status_label pairs a status with its abbreviation as a text channel", {
  expect_equal(status_label("Vulnerable"), "Vulnerable (VU)")
  expect_equal(status_label("Critically Endangered"), "Critically Endangered (CR)")
  # "Not assessed" is our honest no-data bucket and has no official abbreviation.
  expect_equal(status_label("Not assessed"), "Not assessed")
  # Vectorised over the full scale.
  expect_equal(length(status_label(IUCN_STATUS)), length(IUCN_STATUS))
})

test_that("threatened statuses are a subset of all statuses", {
  expect_true(all(THREATENED_STATUS %in% IUCN_STATUS))
})

test_that("the R brand palette matches the stylesheet's colour tokens", {
  # The charts draw with BRAND and the interface with these CSS properties, so a
  # colour changed in one place only would make the two disagree.
  scss <- readLines(test_path("..", "..", "app", "styles", "main.scss"))
  css_color <- function(token) {
    line <- grep(sprintf("^\\s*--bio-%s:", token), scss, value = TRUE)
    hex <- sub(".*:\\s*#([0-9A-Fa-f]+);.*", "\\1", line)
    if (nchar(hex) == 3) hex <- paste(rep(strsplit(hex, "")[[1]], each = 2), collapse = "")
    toupper(paste0("#", hex))
  }
  tokens <- c(primary = "primary", primary_d = "primary-d", accent = "accent",
              ink = "ink", muted = "muted", paper = "paper", panel = "panel-solid")
  expect_setequal(names(BRAND), names(tokens))
  for (name in names(tokens)) {
    expect_identical(toupper(BRAND[[name]]), css_color(tokens[[name]]), info = name)
  }
})

test_that("country metadata covers the 17 megadiverse countries with valid views", {
  expect_true(length(COUNTRY_META) == 17L)
  expect_true(all(c("Brazil", "Madagascar", "Indonesia") %in% names(COUNTRY_META)))
  for (meta in COUNTRY_META) {
    expect_true(is.numeric(meta$lat) && abs(meta$lat) <= 90)
    expect_true(is.numeric(meta$lng) && abs(meta$lng) <= 180)
    expect_true(meta$side %in% c("left", "right", "centre"))
    expect_true(is.numeric(meta$dy))
  }
})

test_that("country -> continent comes from one source and matches the map metadata", {
  # COUNTRY_CONTINENT is derived from gbifexplorer::megadiverse_countries(); it
  # must cover exactly the countries the map centres on (the startup stopifnot
  # enforces this), and every continent must be one of the ordered UI regions.
  expect_setequal(names(COUNTRY_CONTINENT), names(COUNTRY_META))
  expect_true(all(COUNTRY_CONTINENT %in% CONTINENT_LEVELS))
  expect_identical(
    CONTINENT_LEVELS,
    c("South America", "North America", "Africa", "Asia", "Oceania")
  )
})

test_that("country names read naturally inside a sentence", {
  expect_equal(country_phrase(c("Peru", "Philippines")), c("Peru", "the Philippines"))
  expect_true(all(sub("^the ", "", country_phrase(names(COUNTRY_META))) == names(COUNTRY_META)))
  expect_equal(join_names("Peru"), "Peru")
  expect_equal(join_names(c("Brazil", "Peru")), "Brazil and Peru")
  expect_equal(join_names(c("Brazil", "India", "Peru")), "Brazil, India and Peru")
})

test_that("the outlines behind the map cover the same countries", {
  shapes <- fromJSON(test_path("..", "..", "app", "static", "data", "country-shapes.json"),
                     simplifyVector = FALSE)
  expect_setequal(names(shapes), names(COUNTRY_META))
  # Each ring is a flat list of lng, lat pairs.
  sizes <- lengths(unlist(shapes, recursive = FALSE))
  expect_true(all(sizes %% 2 == 0 & sizes >= 8))
})
