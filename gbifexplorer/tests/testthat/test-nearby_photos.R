inat_photo <- function(id) {
  sprintf("https://inaturalist-open-data.s3.amazonaws.com/photos/%s/medium.jpg", id)
}

candidates <- function(lat, lng, ids = seq_along(lat)) {
  data.table::data.table(
    photo_id = as.character(ids),
    url = inat_photo(ids),
    creator = "A. Naturalist", license = "CC BY 4.0",
    record = sprintf("https://www.inaturalist.org/observations/%s", ids),
    longitude = lng, latitude = lat
  )
}

test_that("distance_km measures great-circle distances", {
  km <- gbifexplorer:::distance_km(c(0, 51.5), c(0, -0.13), c(0, 48.86), c(1, 2.35))
  expect_equal(dim(km), c(2, 2))
  expect_equal(km[1, 1], 111.2, tolerance = 0.01)   # one degree along the equator
  expect_equal(km[2, 2], 343.5, tolerance = 0.01)   # London to Paris
})

test_that("assign_nearby gives each record the nearest photo no closer record took", {
  records <- data.table::data.table(latitude = c(0, 0, 0), longitude = c(0, 1, 5))
  photos <- candidates(lat = c(0, 0, 0, 0), lng = c(0.9, 4, 0.1, 20))
  pick <- gbifexplorer:::assign_nearby(records, photos)
  expect_equal(pick$choice, c(3L, 1L, 2L))
  expect_true(all(pick$km < 112))

  # A closer record takes the photo first; the other gets the next nearest.
  pick <- gbifexplorer:::assign_nearby(
    data.table::data.table(latitude = c(0, 0), longitude = c(0, 0.5)),
    candidates(lat = c(0, 0), lng = c(0.45, 3))
  )
  expect_equal(pick$choice, c(2L, 1L))
})

test_that("assign_nearby spreads few photos evenly over many records", {
  records <- data.table::data.table(latitude = 0, longitude = seq(0, 0.5, by = 0.1))
  pick <- gbifexplorer:::assign_nearby(records, candidates(lat = c(0, 0), lng = c(0, 10)))
  expect_false(anyNA(pick$choice))
  expect_equal(as.vector(table(pick$choice)), c(3L, 3L))

  # The species photo takes its share, for the records furthest away.
  pick <- gbifexplorer:::assign_nearby(records, candidates(lat = 0, lng = 0), spare = 1)
  expect_equal(pick$choice, c(1L, 1L, 1L, NA, NA, NA))

  none <- gbifexplorer:::assign_nearby(records, gbifexplorer:::no_candidates())
  expect_true(all(is.na(none$choice)))
})

test_that("observation_photos takes each observation's first openly licensed photo", {
  obs <- function(id, photos, coords = list(10.5, -3.25),
                  user = list(name = "", login = "spotter")) {
    list(id = id, uri = paste0("https://www.inaturalist.org/observations/", id),
         geojson = list(coordinates = coords), user = user, photos = photos)
  }
  photo <- function(id, license) {
    list(id = id, license_code = license,
         url = sprintf("https://inaturalist-open-data.s3.amazonaws.com/photos/%d/square.jpg", id))
  }
  older <- obs(1, list(photo(11, NULL), photo(12, "cc-by-nc")))
  older$uri <- "http://conabio.inaturalist.org/observations/1"
  out <- gbifexplorer:::observation_photos(list(
    older,
    obs(2, list(photo(21, NULL))),
    obs(3, list(photo(31, "cc0")), coords = list()),
    obs(4, list(photo(41, "cc-by")), user = list(name = "Ana Ruiz", login = "ana"))
  ))
  expect_equal(out$photo_id, c("12", "41"))
  expect_equal(out$url[1], inat_photo(12))
  expect_equal(out$license, c("CC BY-NC 4.0", "CC BY 4.0"))
  expect_equal(out$creator, c("spotter", "Ana Ruiz"))
  expect_equal(out$record, paste0("https://www.inaturalist.org/observations/", c(1, 4)))
  expect_equal(out$latitude, c(-3.25, -3.25))
  expect_equal(out$longitude, c(10.5, 10.5))
  expect_equal(nrow(gbifexplorer:::observation_photos(list())), 0)
})

test_that("inat_photo_id reads iNaturalist photo addresses only", {
  expect_equal(
    gbifexplorer:::inat_photo_id(c(
      "https://inaturalist-open-data.s3.amazonaws.com/photos/123/medium.jpg",
      "https://example.org/photos/123/medium.jpg", NA
    )),
    c("123", NA, NA)
  )
})

test_that("add_nearby_photos_with fills records that have no photo of their own", {
  db <- tempfile(fileext = ".db")
  on.exit(unlink(db), add = TRUE)
  shown <- inat_photo(7)
  gbifexplorer:::write_sample_db(
    data.table::data.table(
      gbif_id = 1:6,
      scientific_name = c("Bird one", "Bird one", "Bird one", "Bird one", "Fern one", "Bird two"),
      taxon_group = c("Birds", "Birds", "Birds", "Birds", "Plants", "Birds"),
      country = c("Testland", "Testland", "Testland", "Otherland", "Testland", "Testland"),
      event_date = "2020-05-01",
      latitude = c(0, 0, 0, 30, 0, 0), longitude = c(0, 1, 2, 30, 0, 0),
      image_url = "http://species/photo.jpg",
      occurrence_image_url = c(shown, NA, NA, NA, NA, NA)
    ),
    db, meta = data.frame(key = "build_date", value = "2020-01-01")
  )
  calls <- list()
  lookup <- function(name, box, alive_only) {
    calls[[length(calls) + 1]] <<- list(name = name, box = box, alive_only = alive_only)
    switch(name,
      # Photo 7 is a record's own already. Otherland then has no photo left
      # that Testland did not take, so it shares the nearer one.
      "Bird one" = candidates(lat = c(0, 0, 0), lng = c(0.9, 1.9, 1), ids = c(7, 8, 9)),
      "Fern one" = candidates(lat = 0, lng = 0.2, ids = 50),
      "Bird two" = stop("offline")
    )
  }
  expect_warning(
    out <- gbifexplorer:::add_nearby_photos_with(db, lookup, quiet = TRUE),
    "No nearby photos for Bird two"
  )
  occ <- load_occurrences(db)[order(gbif_id)]

  expect_equal(nrow(occ), 6)
  expect_equal(occ$nearby_image_url,
               c(NA, inat_photo(9), inat_photo(8), inat_photo(8), inat_photo(50), NA))
  expect_equal(occ$nearby_image_record[2], "https://www.inaturalist.org/observations/9")
  expect_equal(occ$nearby_image_km[1:3], c(NA, 0, 11.1), tolerance = 0.01)
  expect_identical(as.logical(occ$nearby_image_shows_dead),
                   c(NA, FALSE, FALSE, FALSE, FALSE, NA))
  # Animals take only photos of living organisms; plants any.
  alive <- vapply(calls, function(x) x$alive_only, logical(1))
  names(alive) <- vapply(calls, function(x) x$name, character(1))
  expect_equal(alive[["Fern one"]], FALSE)
  expect_true(all(alive[names(alive) != "Fern one"]))
  expect_equal(calls[[1]]$box, list(south = 0, north = 0, west = 1, east = 2))

  meta <- load_meta(db)
  expect_equal(meta[["build_date"]], "2020-01-01")
  expect_match(meta[["nearby_photos_added"]], "^\\d{4}-\\d{2}-\\d{2} with gbifexplorer ")

  # A second run replaces the columns instead of adding them again.
  suppressWarnings(gbifexplorer:::add_nearby_photos_with(db, lookup, quiet = TRUE))
  expect_equal(sum(grepl("^nearby_image_url", names(load_occurrences(db)))), 1)
})

test_that("add_nearby_photos_with needs the records' own photos first", {
  db <- tempfile(fileext = ".db")
  on.exit(unlink(db), add = TRUE)
  gbifexplorer:::write_sample_db(data.table::data.table(
    gbif_id = 1, scientific_name = "Bird one", country = "Testland", taxon_group = "Birds",
    event_date = "2020-05-01", image_url = "x"
  ), db)
  expect_error(gbifexplorer:::add_nearby_photos_with(db, function(...) NULL, quiet = TRUE),
               "refresh_photos")
})
