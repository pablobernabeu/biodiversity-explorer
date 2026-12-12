box::use(
  shiny[reactive, testServer],
  testthat[expect_equal, expect_false, expect_length, expect_match, test_that],
)

box::use(
  app/logic/constants[IUCN_COLORS, TAXON_COLORS],
  app/view/map[build_popups, map_server, marker_colors],
  tests/testthat/fixtures/mock_data[mock_data],
)

# ---- build_popups (pure) ---------------------------------------------------

test_that("build_popups produces one rich popup per row", {
  data <- mock_data()
  popups <- build_popups(data)

  expect_length(popups, nrow(data))
  expect_match(popups[1], "Indri")               # common name
  expect_match(popups[1], "Indri indri")         # scientific name
  expect_match(popups[1], "Critically Endangered") # status
  expect_match(popups[1], "https://example.org/img/1.jpg") # photo
  expect_match(popups[1], "gbif.org/occurrence/1")         # source link
  expect_match(popups[1], "A. Photographer")     # photo credit (CC attribution)
  expect_match(popups[1], "CC BY-NC 4.0")        # photo licence
})

test_that("build_popups shows record type + precision when the fields exist", {
  data <- mock_data()
  data$coordinate_uncertainty <- c(50, NA, 1500, 250, 30, 8000)
  data$basis_of_record <- rep(c("HUMAN_OBSERVATION", "PRESERVED_SPECIMEN"),
                              length.out = nrow(data))
  popups <- build_popups(data)
  expect_match(popups[1], "Human observation")
  expect_match(popups[1], "±50 m")
  expect_match(popups[2], "precision unknown")  # NA is its own class
  expect_match(popups[3], "±1.5 km")            # >= 1000 m renders in km
})

test_that("build_popups omits the precision line for older databases", {
  popups <- build_popups(mock_data())           # no coordinate_uncertainty column
  expect_false(grepl("bio-popup__meta", popups[1]))
})

# ---- marker_colors (pure) --------------------------------------------------

test_that("marker_colors switches palette by colour mode", {
  data <- mock_data()
  by_status <- marker_colors(data, "status")
  by_taxon  <- marker_colors(data, "taxon")
  expect_equal(by_status, unname(IUCN_COLORS[data$iucn_category]))
  expect_equal(by_taxon,  unname(TAXON_COLORS[data$taxon_group]))
  expect_false(identical(by_status, by_taxon))  # genuinely different colourings
  # any non-"taxon" mode falls back to the conservation palette
  expect_equal(marker_colors(data, "anything-else"), by_status)
})

# ---- map_server (smoke) ----------------------------------------------------

test_that("map_server renders the base map for the selected country", {
  testServer(
    map_server,
    args = list(
      filtered = reactive(mock_data()[country == "Brazil"]),
      focused = reactive(""),
      selected_country = reactive("Brazil")
    ),
    {
      expect_false(is.null(output$map))
    }
  )
})

test_that("map_server handles an empty selection and a focused species", {
  testServer(
    map_server,
    args = list(
      filtered = reactive(mock_data()[country == "Madagascar"]),
      focused = reactive("Indri (Indri indri)"),
      selected_country = reactive("Madagascar")
    ),
    {
      expect_false(is.null(output$map))
    }
  )
  testServer(
    map_server,
    args = list(
      filtered = reactive(mock_data()[0]),
      focused = reactive(""),
      selected_country = reactive("Peru")
    ),
    {
      expect_false(is.null(output$map)) # base map still renders with no points
    }
  )
})

test_that("map_server accepts a colour-by-taxon mode", {
  testServer(
    map_server,
    args = list(
      filtered = reactive(mock_data()[country == "Brazil"]),
      focused = reactive(""),
      selected_country = reactive("Brazil"),
      color_by = reactive("taxon")
    ),
    {
      expect_false(is.null(output$map))
    }
  )
})
