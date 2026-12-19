box::use(
  shiny[MockShinySession, reactive, reactiveVal, testServer],
  testthat[
    expect_equal,
    expect_false,
    expect_length,
    expect_match,
    test_that
  ],
)

box::use(
  app/logic/constants[IUCN_COLORS, TAXON_COLORS],
  app/view/map[
    build_popups,
    map_server,
    marker_colors,
    marker_opacity,
    popup_placeholder,
    record_id
  ],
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
  expect_match(popups[1], "observed 01 May 2018 &middot; Madagascar")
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
  # Without a photo of its own, a record shows a photo taken nearby, which
  # links to its record.
  expect_match(popups[5], " src='https://example.org/near/5.jpg'")
  expect_match(popups[5], paste0(
    "Photo of this species from <a class='bio-popup__source' ",
    "href='https://www.inaturalist.org/observations/5' target='_blank' ",
    "rel='noopener'>a record 12 km away</a> &middot; &copy; J. Hiker &middot; CC BY-NC 4.0"
  ), fixed = TRUE)
  # Failing that, the species photo, labelled.
  expect_match(popups[1], "Species photo, not from this record &middot; &copy; A. Photographer")
  # Databases built before nearby photos show the species photo instead.
  nearby <- grep("^nearby_image_", names(mock_data()), value = TRUE)
  older <- build_popups(mock_data()[, !nearby, with = FALSE])
  expect_match(older[5], "Species photo, not from this record &middot; &copy; E. Field")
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
  # A box under the screen shows every photo of a dead animal at once.
  expect_match(popups[6], "<input type='checkbox' class='photo-screen__allow'> ", fixed = TRUE)
  expect_match(popups[6], "Show all photos of dead animals</label>", fixed = TRUE)
  expect_false(grepl("photo-screen__allow", popups[2], fixed = TRUE))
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

test_that("marker_opacity fades records by the precision of their coordinates", {
  data <- mock_data()
  expect_equal(unique(marker_opacity(data)), 0.78)  # older databases lack the field
  data$coordinate_uncertainty <- c(50, 1000, 5000, 20000, NA, 10000)
  expect_equal(marker_opacity(data), c(0.85, 0.85, 0.62, 0.46, 0.42, 0.62))
})

test_that("record_id writes every GBIF number in full", {
  # as.character(4e9) is "4e+09".
  expect_equal(record_id(c(4e9, 5027841233, 1)), c("4000000000", "5027841233", "1"))
  expect_equal(popup_placeholder(4e9), "<p data-record=4000000000></p>")
})

# ---- map_server ------------------------------------------------------------

map_args <- function(filtered, focused = "", mode = "status") {
  list(data = mock_data(), filtered = filtered, focused = reactive(focused),
       color_by = reactive(mode))
}

test_that("map_server draws the base map whatever the selection", {
  no_records <- map_args(reactive(mock_data()[0]))
  one_country <- map_args(reactive(mock_data()[country == "Brazil"]))
  focused <- map_args(reactive(mock_data()), "Indri (Indri indri)", "taxon")
  for (args in list(no_records, one_country, focused)) {
    testServer(map_server, args = args, {
      expect_false(is.null(output$map))
    })
  }
})

# A session that keeps the calls the server sends to the map in the browser.
recording_session <- function() {
  session <- MockShinySession$new()
  session$userData$calls <- list()
  unlockBinding("sendCustomMessage", session)
  session$sendCustomMessage <- function(type, message) {
    if (type == "leaflet-calls") {
      session$userData$calls <- c(session$userData$calls, message$calls)
    }
  }
  session
}

# How many markers each call has drawn since the last look.
markers_drawn <- function(session) {
  calls <- Filter(function(call) call$method == "addCircleMarkers", session$userData$calls)
  session$userData$calls <- list()
  vapply(calls, function(call) length(call$args[[1]]), integer(1))
}

test_that("map_server draws a marker for every record, and once more for a focus", {
  selection <- reactiveVal(mock_data()[country == "Brazil"])
  focus <- reactiveVal("")
  args <- list(data = mock_data(), filtered = selection, focused = focus)
  testServer(map_server, args = args, {
    session$flushReact()
    expect_equal(markers_drawn(session), 3L)

    selection(mock_data())
    session$flushReact()
    expect_equal(markers_drawn(session), 6L)

    focus("Indri (Indri indri)")
    session$flushReact()
    # The other records, a ring around the species, and its dot.
    expect_equal(markers_drawn(session), c(5L, 1L, 1L))

    selection(mock_data()[0])
    session$flushReact()
    expect_equal(markers_drawn(session), integer(0))
  }, session = recording_session())
})
