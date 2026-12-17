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

test_that("build_popups shows a record's own photo and labels the species photo", {
  data <- mock_data()
  data$scientific_name[3] <- data$scientific_name[2]
  popups <- build_popups(data)
  expect_match(popups[2], "https://example.org/own/2.jpg")
  expect_match(popups[2], "Photo from this record &middot; &copy; G. Spotter &middot; CC BY 4.0")
  expect_false(grepl("example.org/img/2.jpg", popups[2], fixed = TRUE))
  # Two records of one species show their own, different photos.
  expect_match(popups[3], "https://example.org/own/3.jpg")
  # Without a photo of its own, a record shows the species photo, labelled.
  expect_match(popups[1], "Species photo, not from this record &middot; &copy; A. Photographer")
  # Databases built before records carried photos keep the plain credit.
  own_photo <- c("occurrence_image_url", "occurrence_image_creator",
                 "occurrence_image_license")
  legacy <- build_popups(mock_data()[, !own_photo, with = FALSE])
  expect_match(legacy[2], "https://example.org/img/2.jpg")
  expect_match(legacy[2], "'bio-popup__credit'>Photo &copy; B. Naturalist")
})

test_that("build_popups covers photos of dead animals", {
  popups <- build_popups(mock_data())
  covered <- grepl("class='photo-screen'", popups, fixed = TRUE)
  # Record 4 falls back on a species photo that shows a dead animal, and the
  # photo of record 6 is its own. Record 5 was found dead but shows a photo of a
  # living animal, so it needs no screen.
  expect_equal(covered, c(FALSE, FALSE, FALSE, TRUE, FALSE, TRUE))
  expect_match(popups[6], "This photo shows a dead animal")
  # The photo waits in data-src, so nothing loads before the click.
  expect_match(popups[6], "data-src='https://example.org/own/6.jpg'")
  expect_false(grepl(" src='", popups[6], fixed = TRUE))
  expect_match(popups[6], "rel='noopener' hidden>", fixed = TRUE)
  expect_match(popups[2], " src='https://example.org/own/2.jpg'")
  # Databases without the flags show every photo.
  flags <- c("image_shows_dead", "occurrence_image_shows_dead")
  expect_false(any(grepl("photo-screen", build_popups(mock_data()[, !flags, with = FALSE]))))
})

test_that("build_popups says when there is no photo to show", {
  data <- mock_data()
  data$image_url[1] <- NA
  popup <- build_popups(data)[1]
  expect_false(grepl("<img", popup, fixed = TRUE))
  expect_match(popup, "<div class='bio-popup__credit'>No photo available</div>")
})

test_that("build_popups escapes text and links that come from contributors", {
  data <- mock_data()[2:3]
  data$occurrence_image_creator <- c("<img src=x onerror=alert(1)>", "D'Arcy & Sons")
  data$occurrence_image_url[1] <- "https://example.org/a.jpg' onerror='alert(1)"
  data$occurrence_image_url[2] <- "javascript:alert(1)"
  data$vernacular_name[1] <- "<b>Lemur</b>"
  popups <- build_popups(data)
  expect_match(popups[1], "&copy; &lt;img src=x onerror=alert(1)&gt;", fixed = TRUE)
  expect_match(popups[1], "a.jpg&#39; onerror=&#39;alert(1)", fixed = TRUE)
  expect_match(popups[1], "&lt;b&gt;Lemur&lt;/b&gt;", fixed = TRUE)
  expect_match(popups[2], "D'Arcy &amp; Sons", fixed = TRUE)
  expect_false(grepl("javascript:", popups[2], fixed = TRUE))
})

test_that("build_popups notes an organism found dead", {
  popups <- build_popups(mock_data())
  expect_match(popups[5], "<div class='bio-popup__meta'>found dead</div>")
  expect_false(grepl("found dead", popups[2], fixed = TRUE))   # alive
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
  expect_match(popups[5], "Human observation &middot; found dead &middot; ±30 m")
})

test_that("build_popups omits the record line for older databases", {
  popups <- build_popups(mock_data()[, !"vitality"])  # nor coordinate_uncertainty
  expect_false(any(grepl("bio-popup__meta", popups)))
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
