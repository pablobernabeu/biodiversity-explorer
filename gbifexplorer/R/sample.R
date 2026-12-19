#' GBIF backbone keys for the default high-level taxa
#'
#' A named list mapping a friendly group name to one or more GBIF backbone taxon
#' keys. Reptiles are assembled from the separate Squamata / Testudines /
#' Crocodylia classes, and Fish from the ray-finned fishes (Actinopterygii) and
#' the sharks and rays (Elasmobranchii). Chimaeras (Holocephali) are not
#' included. Pass your own list to [build_sample()] to sample other taxa.
#'
#' @return A named list of integer taxon keys.
#' @examples
#' default_taxa()
#' @export
default_taxa <- function() {
  list(
    Birds      = 212L,
    Mammals    = 359L,
    Reptiles   = c(11592253L, 11418114L, 11493978L),
    Amphibians = 131L,
    Fish       = c(204L, 121L),
    Insects    = 216L,
    Plants     = 6L
  )
}

#' The 17 megadiverse countries
#'
#' The nations identified by Conservation International (Mittermeier, 1997) that
#' between them hold the majority of Earth's species. A convenient default
#' `countries` argument for [build_sample()].
#'
#' @return A `data.table` with columns `code` (ISO-3166 alpha-2), `name` and
#'   `continent`.
#' @examples
#' megadiverse_countries()
#' @export
megadiverse_countries <- function() {
  data.table::data.table(
    code = c("BR", "CO", "EC", "PE", "VE", "MX", "US", "CD", "ZA",
             "MG", "CN", "IN", "ID", "MY", "PH", "PG", "AU"),
    name = c("Brazil", "Colombia", "Ecuador", "Peru", "Venezuela", "Mexico",
             "United States", "DR Congo", "South Africa", "Madagascar", "China",
             "India", "Indonesia", "Malaysia", "Philippines", "Papua New Guinea",
             "Australia"),
    continent = c("South America", "South America", "South America",
                  "South America", "South America", "North America",
                  "North America", "Africa", "Africa", "Africa", "Asia", "Asia",
                  "Asia", "Asia", "Asia", "Oceania", "Oceania")
  )
}

# Curate the raw pull into a balanced, presentable sample (internal).
# `media_lookup` maps GBIF ids to each record's own photo and vitality (see
# fetch_occurrence_media()). `alive_since` is the first year in which a record
# of a living organism counts against a category of Extinct (ten years before
# the build by default).
curate <- function(raw, vernacular_lookup, image_lookup, media_lookup, iucn_lookup,
                   min_obs, max_obs, max_per_group, max_per_country,
                   min_threatened, quiet,
                   alive_since = as.integer(format(Sys.Date(), "%Y")) - 10L) {
  raw <- raw[
    !is.na(scientific_name) & nzchar(scientific_name) &
      !is.na(latitude) & !is.na(longitude) &
      !is.na(event_date) & nzchar(event_date)
  ]
  raw[, event_date := substr(event_date, 1, 10)]
  raw <- raw[grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", event_date)]
  raw[, year := as.integer(substr(event_date, 1, 4))]
  raw <- unique(raw, by = "gbif_id")

  # One conservation status per species. The GBIF *species* API carries an
  # authoritative per-species IUCN category, so trust that first; only if GBIF
  # holds no category for the species do we fall back to its (sparsely
  # populated) per-occurrence annotations, breaking ties toward the more severe
  # category. A species GBIF does not assess at all becomes "Not assessed" --
  # never a false "Not Evaluated".
  if (!quiet) message("- Resolving IUCN status per species ...")
  levels <- iucn_label_map()
  severity <- rev(iucn_status_levels())
  resolve_iucn <- function(species_key, occ_codes) {
    authoritative <- iucn_lookup(species_key)
    if (!is.na(authoritative) && authoritative %in% names(levels)) {
      return(levels[[authoritative]])
    }
    real <- occ_codes[!is.na(occ_codes) & occ_codes %in% names(levels)]
    if (length(real) == 0) return("Not assessed")
    tab <- sort(table(real), decreasing = TRUE)
    top <- names(tab)[tab == max(tab)]
    chosen <- top[order(match(levels[top], severity))][1]
    levels[[chosen]]
  }
  raw[, iucn_category := resolve_iucn(species_key[1], iucn_category),
      by = scientific_name]

  # A source can use a name more broadly than the Red List does. iNaturalist
  # files all Galapagos giant tortoises under Chelonoidis niger, for example,
  # while the Red List reserves that name for the extinct Floreana tortoise, so
  # GBIF reports the iNaturalist sightings as Extinct. A species recorded alive
  # in recent years cannot be extinct, so it gets "Not assessed" instead.
  # Specimens are not counted as evidence, because museum material of extinct
  # species is common.
  alive_basis <- c("HUMAN_OBSERVATION", "MACHINE_OBSERVATION", "OBSERVATION",
                   "LIVING_SPECIMEN")
  seen_alive <- raw[iucn_category == "Extinct" &
                      basis_of_record %in% alive_basis & year >= alive_since,
                    unique(scientific_name)]
  raw[scientific_name %in% seen_alive, iucn_category := "Not assessed"]
  threatened <- threatened_statuses()

  # Per-country selection: per-group leaders (backbone) always make the cut;
  # threatened species fill the remaining slots up to the country cap.
  counts <- raw[, .(n = .N, taxon_group = taxon_group[1],
                    iucn_category = iucn_category[1]),
                by = .(country, scientific_name)]
  counts[, is_threatened := iucn_category %in% threatened]
  top_per_group <- counts[n >= min_obs][
    order(-n), utils::head(.SD, max_per_group), by = .(country, taxon_group)
  ]
  threatened_keep <- counts[is_threatened & n >= min_threatened]
  top_per_group[, priority := 0L]
  threatened_keep[, priority := 1L]
  keep <- rbind(top_per_group, threatened_keep)
  keep <- unique(keep, by = c("country", "scientific_name"))
  keep <- keep[order(country, priority, -n),
               utils::head(.SD, max_per_country), by = country]
  keep_key <- paste(keep$country, keep$scientific_name)

  curated <- raw[paste(country, scientific_name) %in% keep_key]
  curated <- curated[order(gbif_id), utils::head(.SD, max_obs),
                     by = .(country, scientific_name)]

  if (!quiet) message("- Resolving names and photos ...")
  species <- unique(curated[, .(species_key, scientific_name)], by = "species_key")
  images <- Map(image_lookup, species$species_key, species$scientific_name)
  enrich <- data.table::data.table(
    species_key     = species$species_key,
    vernacular_name = vapply(species$species_key, vernacular_lookup, character(1)),
    image_url       = vapply(images, `[[`, character(1), "url"),
    image_creator   = vapply(images, `[[`, character(1), "creator"),
    image_license   = vapply(images, `[[`, character(1), "license"),
    image_shows_dead = vapply(images, function(p) isTRUE(p$shows_dead), logical(1))
  )
  curated <- enrich[curated, on = "species_key"]
  curated <- curated[!is.na(image_url) & nzchar(image_url)]

  if (!quiet) message("- Fetching each record's own photo ...")
  media <- media_lookup(curated$gbif_id)[, .(
    gbif_id = as.numeric(gbif_id), vitality, occurrence_image_url,
    occurrence_image_creator, occurrence_image_license
  )]
  curated[, gbif_id := as.numeric(gbif_id)]
  curated <- media[curated, on = "gbif_id"]
  curated <- flag_record_photos(curated)

  curated[, display_name := data.table::fifelse(
    is.na(vernacular_name) | !nzchar(vernacular_name),
    scientific_name,
    sprintf("%s (%s)", vernacular_name, scientific_name)
  )]

  data.table::setcolorder(curated, intersect(sample_columns(), names(curated)))
  curated[, species_key := NULL]
  curated[]
}

# Column order of the occurrence table (internal). Older databases may lack
# some of these columns.
sample_columns <- function() {
  c("gbif_id", "occurrence_url", "scientific_name", "vernacular_name",
    "display_name", "taxon_group", "taxon_class", "taxon_order", "taxon_family",
    "country", "event_date", "year", "latitude", "longitude",
    "coordinate_uncertainty", "basis_of_record", "vitality",
    "iucn_category", "occurrence_license", "dataset_key",
    "image_url", "image_creator", "image_license", "image_shows_dead",
    "occurrence_image_url", "occurrence_image_creator", "occurrence_image_license",
    "occurrence_image_shows_dead")
}

# How photos are chosen, for the provenance manifest (internal).
photo_selection_note <- function() {
  paste("Species photos are the first Creative Commons photo among the",
        "iNaturalist taxon photos for the species, matched by its exact name or",
        "an unambiguous synonym. Failing that, they are a Creative Commons GBIF",
        "photo of the species, preferring human observations and skipping",
        "organisms recorded as dead. Record photos are each record's own GBIF",
        "image, kept only under a Creative Commons licence. A record without one",
        "takes the nearest Creative Commons photo of its species that no closer",
        "record has taken, from a research-grade iNaturalist observation of a",
        "wild organism, annotated as alive for animals. Photos that show a dead",
        "animal are flagged, from the record's vitality and type or from a",
        "visual check with an AI model.")
}

# Write the curated sample to an indexed, vacuumed SQLite database (internal).
# `meta` is an optional key/value data.frame written as a companion table so the
# database is self-describing (see [build_sample()]). The new file replaces the
# old one only once it is complete, so a failed write cannot lose a database
# that refresh_photos() is updating.
write_sample_db <- function(data, db_file, meta = NULL) {
  dir.create(dirname(db_file), showWarnings = FALSE, recursive = TRUE)
  draft <- tempfile("sample-", tmpdir = dirname(db_file), fileext = ".db")
  on.exit(unlink(draft), add = TRUE)
  with_db_connection(draft, function(con) {
    DBI::dbWriteTable(con, "occurrence", as.data.frame(data), overwrite = TRUE)
    if (!is.null(meta)) {
      DBI::dbWriteTable(con, "meta", as.data.frame(meta), overwrite = TRUE)
    }
    DBI::dbExecute(con, "CREATE INDEX idx_country_species
                         ON occurrence (country, scientific_name)")
    DBI::dbExecute(con, "CREATE INDEX idx_group ON occurrence (taxon_group)")
    DBI::dbExecute(con, "VACUUM")
  })
  if (!file.rename(draft, db_file)) {
    stop("Could not replace ", db_file, ". Is it open in another program?")
  }
  invisible(db_file)
}

# Assemble the build-provenance manifest from facts known at build time
# (internal). Only records honest values -- the DOI slot is populated solely
# when the download method actually returned one.
build_manifest <- function(method, years, licenses, min_obs, max_obs,
                           max_per_group, max_per_country, min_threatened,
                           n_countries, doi) {
  version <- tryCatch(as.character(utils::packageVersion("gbifexplorer")),
                      error = function(e) "unknown")
  data.frame(
    key = c(
      "build_date", "gbifexplorer_version", "extraction_method", "year_range",
      "licenses", "min_obs", "max_obs", "max_per_group", "max_per_country",
      "min_threatened", "n_countries", "iucn_resolution", "photo_selection",
      "gbif_download_doi"
    ),
    value = c(
      format(Sys.Date()), version, method,
      sprintf("%d-%d", min(years), max(years)),
      paste(licenses, collapse = ", "),
      as.character(min_obs), as.character(max_obs),
      as.character(max_per_group), as.character(max_per_country),
      as.character(min_threatened), as.character(n_countries),
      paste("GBIF species-API iucnRedListCategory per species;",
            "per-occurrence mode as fallback; otherwise 'Not assessed';",
            "Extinct also becomes 'Not assessed' for a species recorded alive",
            "in the ten years before the build"),
      photo_selection_note(),
      if (!is.null(doi) && !is.na(doi) && nzchar(doi)) doi else "n/a (search method)"
    ),
    stringsAsFactors = FALSE
  )
}

#' Build a curated GBIF occurrence sample
#'
#' Queries the GBIF occurrence API for each country, sampling one page per taxon
#' per year so the result stays diverse in both taxonomy and time; keeps only
#' openly licensed records; resolves one IUCN status per species; selects a
#' balanced species set per country (per-group leaders plus threatened species);
#' enriches each species with a common name and a representative, attributed
#' photo, and each record with its own photo; and writes an indexed SQLite
#' database.
#'
#' The species photo is the first photo under a Creative Commons licence among
#' those that the iNaturalist community chose for the taxon, matched by the
#' exact scientific name or an unambiguous synonym. When there is none, it is a
#' Creative Commons GBIF photo of the species, preferring human observations
#' and skipping organisms recorded as dead. Species without any such photo are
#' left out. The record photo (`occurrence_image_url`, with its creator and
#' licence) is the record's own GBIF image, kept only under a recognised
#' Creative Commons licence. A record without one takes a photo of its species
#' taken nearby, from an iNaturalist observation (see [add_nearby_photos()]).
#' The `vitality` column says whether the organism was found alive or dead,
#' where the record states it.
#'
#' Two further columns, `image_shows_dead` and `occurrence_image_shows_dead`,
#' flag the photos that show a dead animal, so that an application can warn
#' before it displays them. A photo is flagged when its record says that the
#' animal was dead or was collected as a specimen. Most records do not say
#' whether the animal was alive, so the package also lists photos of dead
#' animals that a visual check with an AI model found in the Biodiversity
#' Explorer sample. A sample of other records can therefore hold photos of dead
#' animals that are not flagged.
#'
#' A species that GBIF lists as Extinct but which was observed alive in the ten
#' years before the build is labelled `"Not assessed"`. Such a conflict means
#' that the records use the name for a broader group than the Red List does
#' (see [iucn_status_levels()]).
#'
#' Two extraction methods are available (see `method`): the default `"search"`
#' pages the public occurrence API (no account needed, but subject to rate
#' limiting), while `"download"` requests a single server-side GBIF download that
#' avoids rate limits and returns a **citable DOI** -- the recommended choice for
#' reproducible, publication-grade datasets, and the right one to run on a
#' capable machine (HPC/cloud) since the raw extract can be large.
#'
#' Requires network access to GBIF and iNaturalist. Runs for several minutes.
#'
#' @param db_file Output SQLite path.
#' @param countries A data.frame/`data.table` with `code` (ISO-3166 alpha-2) and
#'   `name` columns. Defaults to [megadiverse_countries()].
#' @param taxa Named list mapping group name to GBIF backbone key(s). Defaults to
#'   [default_taxa()].
#' @param years Integer vector of years to sample (one page each).
#' @param licenses GBIF licence enum values to include. Defaults to the openly
#'   redistributable `CC0_1_0` and `CC_BY_4_0`.
#' @param min_obs Minimum observations for a species to be eligible.
#' @param max_obs Maximum observations kept per species.
#' @param max_per_group Maximum species kept per country/taxon group.
#' @param max_per_country Maximum species kept per country.
#' @param min_threatened Minimum observations for a threatened species to be kept.
#' @param request_delay Seconds to pause between API calls (politeness; used by
#'   the `"search"` method).
#' @param page_size Records per API page for the `"search"` method (GBIF maximum
#'   is 300).
#' @param method Extraction method: `"search"` (default) pages the occurrence
#'   search API; `"download"` requests one server-side GBIF download. The
#'   `"download"` method needs the `rgbif` package and GBIF account credentials
#'   in the `GBIF_USER`, `GBIF_PWD` and `GBIF_EMAIL` environment variables, and
#'   writes the download DOI to `gbif_download_doi.txt` next to `db_file`.
#' @param quiet Suppress progress messages.
#' @return Invisibly, the curated `data.table`. Writes `db_file` as a side effect.
#' @examples
#' \dontrun{
#' build_sample("biodiversity.db",
#'              countries = megadiverse_countries()[1:2],
#'              years = 2020:2021)
#' }
#' @export
build_sample <- function(db_file,
                         countries = megadiverse_countries(),
                         taxa = default_taxa(),
                         years = 2019:2024,
                         licenses = c("CC0_1_0", "CC_BY_4_0"),
                         min_obs = 5L, max_obs = 40L,
                         max_per_group = 5L, max_per_country = 35L,
                         min_threatened = 3L,
                         request_delay = 0.2, page_size = 300L,
                         method = c("search", "download"),
                         quiet = FALSE) {
  method <- match.arg(method)
  vernacular_lookup <- make_vernacular_lookup(request_delay)
  image_lookup      <- make_image_lookup(request_delay)
  iucn_lookup       <- make_iucn_lookup(request_delay)
  # By this point the build has run for a long time, and refresh_photos() can add
  # the records' own photos later, so failing to fetch them is not fatal.
  media_lookup <- function(ids) {
    tryCatch(fetch_occurrence_media(ids, request_delay), error = function(e) {
      warning("The records' own photos could not be fetched, so the sample has ",
              "none. Run refresh_photos() on it to add them. ", conditionMessage(e),
              call. = FALSE)
      no_media()
    })
  }

  if (method == "download") {
    raw <- fetch_via_download(countries, taxa, years, licenses, quiet)
    doi <- attr(raw, "gbif_doi")
  } else {
    raw <- data.table::rbindlist(
      Map(function(code, name) {
        fetch_country(code, name, taxa, years, licenses, page_size, request_delay, quiet)
      }, countries$code, countries$name),
      fill = TRUE
    )
    doi <- NA_character_
  }

  if (!quiet) message(sprintf("- Pulled %d raw records; curating ...", nrow(raw)))
  curated <- curate(raw, vernacular_lookup, image_lookup, media_lookup, iucn_lookup,
                    min_obs, max_obs, max_per_group, max_per_country,
                    min_threatened, quiet)
  if (!quiet) {
    message(sprintf("- Curated to %d observations across %d species.",
                    nrow(curated), length(unique(curated$scientific_name))))
  }
  meta <- build_manifest(method, years, licenses, min_obs, max_obs,
                         max_per_group, max_per_country, min_threatened,
                         nrow(countries), doi)
  write_sample_db(curated, db_file, meta = meta)
  # Like the records' own photos, nearby photos can be added later, so failing
  # to fetch them is not fatal.
  tryCatch(curated <- add_nearby_photos(db_file, quiet = quiet), error = function(e) {
    warning("No nearby photos could be added. Run add_nearby_photos() on the ",
            "database to add them. ", conditionMessage(e), call. = FALSE)
  })
  if (!is.na(doi) && nzchar(doi)) {
    writeLines(doi, file.path(dirname(db_file), "gbif_download_doi.txt"))
    if (!quiet) message("- GBIF download DOI: ", doi, " (saved alongside the database)")
  }
  if (!quiet) message("Done. Database written to ", db_file)
  invisible(curated)
}

#' Refresh the photos of a sample database
#'
#' Chooses each species photo again and adds each record's own photo, following
#' the rules described in [build_sample()], without pulling the occurrences
#' again. This brings a database built with an earlier version of the package
#' up to date. Every row is kept. A species for which no photo is found keeps
#' its old one, unless that one has no Creative Commons licence or sits on a
#' server that refuses to display its images on other sites. The species is then
#' left without a photo. Records that GBIF no longer holds get no photo of their
#' own. Records without a photo of their own then take one taken nearby (see
#' [add_nearby_photos()]).
#'
#' Requires network access to GBIF and iNaturalist. iNaturalist asks for no more
#' than one request a second, so a database of a few hundred species takes
#' about half an hour.
#'
#' @param db_file Path to a database produced by [build_sample()]. It is
#'   rewritten in place.
#' @param request_delay Seconds to pause between GBIF requests.
#' @param quiet Suppress progress messages.
#' @return Invisibly, the refreshed `data.table`. Its attribute
#'   `species_photos` records where each species photo came from.
#' @examples
#' \dontrun{
#' refresh_photos("biodiversity.db")
#' }
#' @export
refresh_photos <- function(db_file, request_delay = 0.2, quiet = FALSE) {
  out <- refresh_photos_with(
    db_file,
    image_lookup = make_image_lookup(request_delay),
    media_lookup = function(ids) fetch_occurrence_media(ids, request_delay),
    quiet = quiet
  )
  photos <- attr(out, "species_photos")
  out <- add_nearby_photos(db_file, quiet = quiet)
  data.table::setattr(out, "species_photos", photos)
  invisible(out)
}

# refresh_photos() with injectable lookups, so that it can be tested offline
# (internal).
refresh_photos_with <- function(db_file, image_lookup, media_lookup, quiet = FALSE) {
  if (!file.exists(db_file)) stop("No database at ", db_file)
  tables <- with_db_connection(db_file, function(con) {
    list(data = data.table::as.data.table(DBI::dbReadTable(con, "occurrence")),
         meta = if (DBI::dbExistsTable(con, "meta")) DBI::dbReadTable(con, "meta"))
  })
  data <- tables$data
  # A photo that is kept also keeps its flag, which may come from the record
  # that it was taken from.
  if (!"image_shows_dead" %in% names(data)) data[, image_shows_dead := NA]
  data[, was_flagged := image_shows_dead %in% TRUE]
  # Nearby photos stand in for records' own, so they go too, and
  # refresh_photos() then chooses them again.
  stale <- intersect(c("vitality", "image_shows_dead", "occurrence_image_url",
                       "occurrence_image_creator", "occurrence_image_license",
                       "occurrence_image_shows_dead", nearby_columns()), names(data))
  if (length(stale) > 0) data[, (stale) := NULL]

  if (!quiet) message(sprintf("- Fetching the photos of %d records ...", nrow(data)))
  media <- unique(media_lookup(data$gbif_id)[, .(
    gbif_id = as.numeric(gbif_id), species_key, vitality, occurrence_image_url,
    occurrence_image_creator, occurrence_image_license
  )], by = "gbif_id")
  data[, gbif_id := as.numeric(gbif_id)]
  data <- media[data, on = "gbif_id"]
  data <- flag_record_photos(data)

  # The database stores no species key, so each species takes the key that most
  # of its records carry.
  keys <- data[!is.na(species_key), .N, by = .(scientific_name, species_key)]
  keys <- unique(keys[order(-N)], by = "scientific_name")
  species <- keys[, .(scientific_name, species_key)][
    unique(data[, .(scientific_name)]), on = "scientific_name"]

  if (!quiet) message(sprintf("- Choosing photos for %d species ...", nrow(species)))
  photos <- Map(image_lookup, species$species_key, species$scientific_name)
  field <- function(name) {
    vapply(photos, function(p) {
      v <- p[[name]]
      if (is.null(v) || length(v) == 0) NA_character_ else as.character(v[[1]])
    }, character(1))
  }
  species[, `:=`(new_url = field("url"), new_creator = field("creator"),
                 new_license = field("license"), source = field("source"),
                 iconic = field("iconic"),
                 image_shows_dead = vapply(photos, function(p) isTRUE(p$shows_dead),
                                           logical(1)))]
  # A species with no new photo keeps its old one, unless that cannot be shown
  # or has no Creative Commons licence.
  licenses <- unique(data$image_license)
  usable <- licenses[!is.na(vapply(licenses, cc_license_label, character(1)))]
  data[!image_license %in% usable | !can_embed(image_url), `:=`(
    image_url = NA_character_, image_creator = NA_character_,
    image_license = NA_character_, was_flagged = NA
  )]
  had_photo <- data[!is.na(image_url) & nzchar(image_url), unique(scientific_name)]
  species[is.na(new_url) | !nzchar(new_url),
          source := ifelse(scientific_name %in% had_photo, "kept", "none")]

  data <- species[, .(scientific_name, new_url, new_creator, new_license,
                      image_shows_dead)][data, on = "scientific_name"]
  data[is.na(new_url) | !nzchar(new_url),
       image_shows_dead := was_flagged | shows_dead_animal(image_url, taxon_group)]
  data[!is.na(new_url) & nzchar(new_url), `:=`(
    image_url = new_url, image_creator = new_creator, image_license = new_license
  )]
  licenses <- unique(data$image_license)
  labels <- vapply(licenses, normalize_license, character(1), USE.NAMES = FALSE)
  data[, image_license := labels[match(image_license, licenses)]]
  data[, c("new_url", "new_creator", "new_license", "species_key", "was_flagged") := NULL]
  data.table::setcolorder(data, c(intersect(sample_columns(), names(data)),
                                  setdiff(names(data), sample_columns())))

  version <- tryCatch(as.character(utils::packageVersion("gbifexplorer")),
                      error = function(e) "unknown")
  meta <- upsert_meta(tables$meta, c(
    photo_selection  = photo_selection_note(),
    photos_refreshed = sprintf("%s with gbifexplorer %s", format(Sys.Date()), version)
  ))
  write_sample_db(data, db_file, meta = meta)
  if (!quiet) {
    message(sprintf(paste("- Species photos: %d from iNaturalist, %d from GBIF,",
                          "%d kept, %d missing. Records with their own photo: %d of %d."),
                    sum(species$source == "iNaturalist", na.rm = TRUE),
                    sum(species$source == "GBIF", na.rm = TRUE),
                    sum(species$source == "kept"),
                    sum(species$source == "none"),
                    sum(!is.na(data$occurrence_image_url)), nrow(data)))
    message("Done. Database rewritten at ", db_file)
  }
  data.table::setattr(data, "species_photos", species[, .(
    scientific_name, species_key, source, iconic
  )])
  invisible(data)
}

# Set `values` (a named character vector) in a key/value meta table, adding the
# keys it lacks (internal).
upsert_meta <- function(meta, values) {
  if (is.null(meta)) meta <- data.frame(key = character(), value = character())
  meta <- data.frame(key = as.character(meta$key), value = as.character(meta$value),
                     stringsAsFactors = FALSE)
  for (k in names(values)) {
    if (k %in% meta$key) {
      meta$value[meta$key == k] <- values[[k]]
    } else {
      meta <- rbind(meta, data.frame(key = k, value = values[[k]],
                                     stringsAsFactors = FALSE))
    }
  }
  meta
}

#' Summarise a built sample database
#'
#' Prints per-country counts, conservation-status and licence breakdowns, the
#' number of source datasets and the file size.
#'
#' @param db_file Path to a database produced by [build_sample()].
#' @return Invisibly `NULL`; called for its printed output.
#' @export
validate_sample <- function(db_file) {
  with_db_connection(db_file, function(con) {
    cat("\n===== VALIDATION =====\n")
    print(DBI::dbGetQuery(con, "
      SELECT country, COUNT(*) AS observations,
             COUNT(DISTINCT scientific_name) AS species,
             COUNT(DISTINCT taxon_group) AS groups,
             MIN(year) || '-' || MAX(year) AS year_range
      FROM occurrence GROUP BY country"))
    cat("\nConservation status:\n")
    print(DBI::dbGetQuery(con, "
      SELECT iucn_category, COUNT(*) AS n
      FROM occurrence GROUP BY iucn_category ORDER BY n DESC"))
    cat("\nOccurrence licences (redistributable):\n")
    print(DBI::dbGetQuery(con, "
      SELECT occurrence_license, COUNT(*) AS n
      FROM occurrence GROUP BY occurrence_license ORDER BY n DESC"))
    datasets <- DBI::dbGetQuery(con, "SELECT COUNT(DISTINCT dataset_key) n FROM occurrence")$n
    cat(sprintf("\nSource datasets: %d\n", datasets))
    cat(sprintf("Database size: %.2f MB\n", file.info(db_file)$size / 1024^2))
    cat("===== END =====\n")
  })
  invisible(NULL)
}
