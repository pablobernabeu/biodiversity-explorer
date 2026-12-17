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
  image <- function(k, name) list(url = paste0("http://img/", k),
                                  creator = "A. Author", license = "CC BY-NC 4.0")
  # No authoritative per-species category, so resolution uses the per-occurrence
  # fallback (and "Not assessed" where GBIF annotated nothing).
  iucn  <- function(k) NA_character_

  curated <- curate(
    mock_raw(), vernacular_lookup = vern, image_lookup = image,
    media_lookup = mock_media,
    iucn_lookup = iucn, min_obs = 2L, max_obs = 10L, max_per_group = 5L,
    max_per_country = 10L, min_threatened = 2L, quiet = TRUE
  )

  expect_gt(nrow(curated), 0)
  expect_equal(names(curated), gbifexplorer:::sample_columns())
  # Vernacular name was applied to the display label.
  expect_true(all(grepl("^Common \\(", curated$display_name)))
  # Each species is resolved to a single, valid IUCN status.
  expect_true(all(curated$iucn_category %in% iucn_status_levels()))
  # The per-species observation cap is respected.
  per_species <- curated[, .N, by = scientific_name]
  expect_true(all(per_species$N <= 10))
  # Each record carries its own photo, where it has one.
  own <- curated$gbif_id %% 2 == 1
  expect_equal(curated$occurrence_image_url[own],
               paste0("http://own/", curated$gbif_id[own], ".jpg"))
  expect_true(all(is.na(curated$occurrence_image_url[!own])))
  expect_equal(curated[gbif_id == 1]$vitality, "dead")
  # Only the photo of the record found dead is flagged, and a record without a
  # photo has no flag.
  expect_true(curated[gbif_id == 1]$occurrence_image_shows_dead)
  expect_false(any(curated[own & gbif_id != 1]$occurrence_image_shows_dead))
  expect_true(all(is.na(curated[!own]$occurrence_image_shows_dead)))
  expect_false(any(curated$image_shows_dead))
})

test_that("curate trusts the authoritative per-species IUCN lookup over records", {
  curate <- gbifexplorer:::curate
  vern  <- function(k) "Common"
  image <- function(k, name) list(url = paste0("http://img/", k),
                                  creator = "A", license = "CC BY 4.0")
  # The species API says every species is Vulnerable; that must win regardless of
  # what the per-occurrence annotations in mock_raw say.
  curated <- curate(
    mock_raw(), vernacular_lookup = vern, image_lookup = image,
    media_lookup = mock_media,
    iucn_lookup = function(k) "VU", min_obs = 2L, max_obs = 10L,
    max_per_group = 5L, max_per_country = 10L, min_threatened = 2L, quiet = TRUE
  )
  expect_gt(nrow(curated), 0)
  expect_true(all(curated$iucn_category == "Vulnerable"))
})

test_that("curate never labels a species observed alive as Extinct", {
  curate <- gbifexplorer:::curate
  vern  <- function(k) "Common"
  image <- function(k, name) list(url = paste0("http://img/", k),
                                  creator = "A", license = "CC BY 4.0")
  raw <- mock_raw()
  # Species two is known only from museum specimens.
  raw[species_key == "200", basis_of_record := "PRESERVED_SPECIMEN"]
  status_with <- function(alive_since) {
    curated <- curate(
      data.table::copy(raw), vernacular_lookup = vern, image_lookup = image,
      media_lookup = mock_media,
      iucn_lookup = function(k) if (k %in% c("100", "200")) "EX" else "LC",
      min_obs = 2L, max_obs = 10L, max_per_group = 5L, max_per_country = 10L,
      min_threatened = 2L, quiet = TRUE, alive_since = alive_since
    )
    status <- unique(curated[, .(scientific_name, iucn_category)])
    stats::setNames(status$iucn_category, status$scientific_name)
  }

  recent <- status_with(2015L)
  expect_equal(recent[["Species one"]], "Not assessed")
  expect_equal(recent[["Species two"]], "Extinct")
  expect_equal(recent[["Species three"]], "Least Concern")
  # Observations from before the window leave the Red List category alone.
  expect_equal(status_with(2025L)[["Species one"]], "Extinct")
})

test_that("a record's photo must be a still image under a CC licence", {
  record_photo <- gbifexplorer:::record_photo
  inat <- "https://inaturalist-open-data.s3.amazonaws.com/photos/42/"
  media <- list(
    list(type = "Sound", identifier = "https://example.org/call.mp3",
         license = "http://creativecommons.org/licenses/by/4.0/"),
    list(type = "StillImage", identifier = "https://example.org/a.jpg",
         license = "Copyright by the creator."),
    list(type = "StillImage", format = "image/jpeg",
         identifier = paste0(inat, "original.jpeg"),
         license = "http://creativecommons.org/licenses/by-nc/4.0/",
         rightsHolder = "Jane Doe")
  )
  ledger <- list(type = "StillImage", identifier = "https://example.org/ledger.jpg",
                 title = "Ledger Volume 134", license = "CC0_1_0")
  expect_equal(record_photo(list(media = media)),
               list(url = paste0(inat, "medium.jpeg"), creator = "Jane Doe",
                    license = "CC BY-NC 4.0"))
  blocked <- list(type = "StillImage", license = "CC_BY_4_0",
                  identifier = "https://mediaphoto.mnhn.fr/media/1")
  expect_null(record_photo(list(media = c(media[1:2], list(ledger, blocked)))))
  expect_null(record_photo(list()))
})

test_that("the iNaturalist photo comes from the exact taxon and is licensed", {
  results <- list(list(id = 1, name = "Ageratum conyzoides"),
                  list(id = 2, name = "Indri indri"))
  expect_equal(gbifexplorer:::match_inat_taxon(results, "indri Indri ")$id, 2)
  expect_null(gbifexplorer:::match_inat_taxon(results, "Indri"))
  # iNaturalist may file the species under another name, reported as the
  # matched term, but a name shared by two taxa may be a homonym.
  synonyms <- list(list(id = 3, name = "Ardea ibis", matched_term = "Bubulcus ibis ibis"),
                   list(id = 4, name = "Lutra perspicillata",
                        matched_term = "Lutrogale perspicillata"))
  expect_equal(gbifexplorer:::match_inat_taxon(synonyms, "Lutrogale perspicillata")$id, 4)
  expect_null(gbifexplorer:::match_inat_taxon(synonyms, "Bubulcus ibis"))
  homonyms <- list(list(id = 5, name = "Aus bus"), list(id = 6, name = "Aus bus"))
  expect_null(gbifexplorer:::match_inat_taxon(homonyms, "Aus bus"))

  photo <- gbifexplorer:::inat_photo(list(
    license_code = "cc-by-nc", medium_url = "https://x/medium.jpg",
    attribution_name = "Li Jianong\n"
  ))
  expect_equal(photo, list(url = "https://x/medium.jpg", creator = "Li Jianong",
                           license = "CC BY-NC 4.0"))
  expect_null(gbifexplorer:::inat_photo(list(license_code = NULL, medium_url = "u")))

  # An all-rights-reserved default photo gives way to a licensed taxon photo.
  results[[2]]$iconic_taxon_name <- "Mammalia"
  results[[2]]$default_photo <- list(license_code = NULL, medium_url = "https://x/arr.jpg")
  detail <- list(results = list(list(taxon_photos = list(
    list(photo = list(license_code = NULL, medium_url = "https://x/arr2.jpg")),
    list(photo = list(license_code = "cc-by", medium_url = "https://x/open.jpg",
                      attribution_name = "A. Lemur"))
  ))))
  local_mocked_bindings(gbif_get = function(url, ...) {
    if (grepl("/taxa/2$", url)) detail else list(results = results)
  }, .package = "gbifexplorer")
  photo <- gbifexplorer:::inat_taxon_photo("Indri indri", 0)
  expect_equal(photo$url, "https://x/open.jpg")
  expect_equal(photo$license, "CC BY 4.0")
  expect_equal(photo$iconic, "Mammalia")
})

test_that("photos of dead animals are recognised from the record or the list", {
  shows_dead <- gbifexplorer:::shows_dead_animal
  expect_equal(
    shows_dead(url = c("a.jpg", "b.jpg", "c.jpg", NA),
               taxon_group = "Birds",
               vitality = c("Dead", "alive", NA, "dead")),
    c(TRUE, FALSE, FALSE, NA)
  )
  # A collected animal is dead, but a herbarium sheet is no dead animal.
  expect_equal(shows_dead(c("a.jpg", "b.jpg"), c("Insects", "Plants"),
                          basis_of_record = "PRESERVED_SPECIMEN"), c(TRUE, FALSE))
  # The list of known photos fills in for records that do not say.
  listed <- gbifexplorer:::known_dead_photos()
  expect_equal(names(listed), c("photo_url", "scientific_name", "shows"))
  expect_gt(nrow(listed), 0)
  expect_false(anyDuplicated(listed$photo_url) > 0)
  expect_true(all(grepl("^https?://", listed$photo_url)))
  expect_true(all(shows_dead(listed$photo_url, "Reptiles")))
})

test_that("the GBIF fallback photo prefers a living organism", {
  rec <- function(id, basis = "HUMAN_OBSERVATION", vitality = NULL) {
    list(vitality = vitality, basisOfRecord = basis, class = "Aves",
         kingdom = "Animalia",
         media = list(list(type = "StillImage", identifier = id,
                           license = "CC_BY_4_0", creator = "C")))
  }
  dead <- rec("dead.jpg", vitality = "Dead")
  specimen <- rec("specimen.jpg", basis = "PRESERVED_SPECIMEN")
  results <- list(dead, specimen, rec("alive.jpg"))
  local_mocked_bindings(gbif_get = function(url, ...) list(results = results),
                        .package = "gbifexplorer")
  photo <- gbifexplorer:::gbif_species_photo("100", 0)
  expect_equal(photo$url, "alive.jpg")
  expect_false(photo$shows_dead)
  # A specimen is the last resort, and is flagged.
  results <- list(dead, specimen)
  photo <- gbifexplorer:::gbif_species_photo("100", 0)
  expect_equal(photo$url, "specimen.jpg")
  expect_true(photo$shows_dead)
  results <- list(dead)
  expect_null(gbifexplorer:::gbif_species_photo("100", 0))
})

test_that("a failed write leaves the existing database alone", {
  folder <- tempfile("samples-")
  dir.create(folder)
  on.exit(unlink(folder, recursive = TRUE), add = TRUE)
  db <- file.path(folder, "sample.db")
  write_db <- gbifexplorer:::write_sample_db
  good <- data.table::data.table(country = "Testland", scientific_name = "Species one",
                                 taxon_group = "Birds", event_date = "2020-05-01")
  write_db(good, db)
  # Without a taxon_group column, the index cannot be created.
  expect_error(write_db(good[, !"taxon_group"], db))
  expect_equal(nrow(load_occurrences(db)), 1)
  expect_equal(list.files(folder), "sample.db")
})

test_that("the species photo falls back to GBIF and stops asking a failing iNaturalist", {
  inat_calls <- 0L
  local_mocked_bindings(
    inat_taxon_photo = function(...) {
      inat_calls <<- inat_calls + 1L
      stop("iNaturalist is down")
    },
    gbif_species_photo = function(key, ...) {
      list(url = paste0("http://gbif/", key), creator = "C", license = "CC BY 4.0")
    },
    .package = "gbifexplorer"
  )
  lookup <- gbifexplorer:::make_image_lookup(0, 0)
  photo <- lookup("1", "Species one")
  expect_equal(photo$url, "http://gbif/1")
  expect_equal(photo$source, "GBIF")
  lookup("1", "Species one")
  expect_equal(inat_calls, 1L)
  for (k in 2:5) lookup(as.character(k), paste("Species", k))
  expect_equal(inat_calls, 3L)
})

test_that("refresh_photos_with updates the photos in place and keeps every row", {
  db <- tempfile(fileext = ".db")
  on.exit(unlink(db), add = TRUE)
  gbifexplorer:::write_sample_db(
    data.table::data.table(
      country = "Testland", taxon_group = "Birds", event_date = "2020-05-01",
      scientific_name = c("Species one", "Species one", "Species two"),
      gbif_id = c(1, 2, 4), image_url = "http://old/img.jpg", image_creator = "Old",
      image_license = "Creative Commons Attribution NonCommercial ShareAlike (2024)"
    ),
    db, meta = data.frame(key = "build_date", value = "2020-01-01")
  )
  media <- function(ids) mock_media(ids)[gbif_id != 4][, species_key := "100"]
  asked <- character()
  image <- function(key, name) {
    asked <<- c(asked, paste(key, name))
    if (name == "Species one") {
      list(url = "http://new/one.jpg", creator = "New", license = "CC BY-NC 4.0",
           source = "iNaturalist", iconic = "Aves")
    } else {
      list(url = NA_character_, creator = NA_character_, license = NA_character_)
    }
  }

  out <- gbifexplorer:::refresh_photos_with(db, image, media, quiet = TRUE)
  # A second run must not duplicate the columns that the first one added.
  gbifexplorer:::refresh_photos_with(db, image, media, quiet = TRUE)
  occ <- load_occurrences(db)[order(gbif_id)]

  expect_equal(nrow(occ), 3)
  expect_equal(names(occ), c("gbif_id", "scientific_name", "taxon_group", "country",
                             "event_date", "vitality", "image_url", "image_creator",
                             "image_license", "image_shows_dead",
                             "occurrence_image_url", "occurrence_image_creator",
                             "occurrence_image_license", "occurrence_image_shows_dead"))
  expect_true("100 Species one" %in% asked)
  expect_equal(occ$image_url, c("http://new/one.jpg", "http://new/one.jpg",
                                "http://old/img.jpg"))
  expect_equal(occ$image_license, c("CC BY-NC 4.0", "CC BY-NC 4.0", "CC BY-NC-SA"))
  expect_equal(occ$occurrence_image_url, c("http://own/1.jpg", NA, NA))
  expect_equal(occ$vitality, c("dead", NA, NA))
  expect_identical(occ$occurrence_image_shows_dead, c(TRUE, NA, NA))
  expect_identical(occ$image_shows_dead, c(FALSE, FALSE, FALSE))
  expect_equal(attr(out, "species_photos")[order(scientific_name)]$source,
               c("iNaturalist", "kept"))
  meta <- load_meta(db)
  expect_equal(meta[["build_date"]], "2020-01-01")
  expect_equal(meta[["photo_selection"]], gbifexplorer:::photo_selection_note())
  expect_match(meta[["photos_refreshed"]], "^\\d{4}-\\d{2}-\\d{2} with gbifexplorer ")

  # A kept photo keeps its flag too, which may have come from its own record.
  refresh_two <- function(...) {
    changed <- data.table::copy(occ)
    changed[, event_date := as.character(event_date)]
    changed[scientific_name == "Species two", names(list(...)) := list(...)]
    gbifexplorer:::write_sample_db(changed, db)
    out <- gbifexplorer:::refresh_photos_with(db, image, media, quiet = TRUE)
    c(as.list(out[scientific_name == "Species two"]),
      source = attr(out, "species_photos")[scientific_name == "Species two"]$source)
  }
  kept <- refresh_two(image_shows_dead = TRUE)
  expect_equal(kept$source, "kept")
  expect_true(kept$image_shows_dead)

  # An old photo is dropped when its server refuses to show it on other sites or
  # when it has no Creative Commons licence.
  for (dropped in list(refresh_two(image_url = "https://mediaphoto.mnhn.fr/media/1",
                                   image_shows_dead = TRUE),
                       refresh_two(image_license = "All rights reserved"),
                       refresh_two(image_license = NA_character_))) {
    expect_equal(dropped$source, "none")
    expect_equal(dropped$image_url, NA_character_)
    expect_equal(dropped$image_license, NA_character_)
    expect_identical(dropped$image_shows_dead, NA)
  }
})
