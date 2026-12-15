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
# `alive_since` is the first year in which a record of a living organism counts
# against a category of Extinct (ten years before the build by default).
curate <- function(raw, vernacular_lookup, image_lookup, iucn_lookup,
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
  species_keys <- unique(curated$species_key)
  images <- lapply(species_keys, image_lookup)
  enrich <- data.table::data.table(
    species_key     = species_keys,
    vernacular_name = vapply(species_keys, vernacular_lookup, character(1)),
    image_url       = vapply(images, `[[`, character(1), "url"),
    image_creator   = vapply(images, `[[`, character(1), "creator"),
    image_license   = vapply(images, `[[`, character(1), "license")
  )
  curated <- enrich[curated, on = "species_key"]
  curated <- curated[!is.na(image_url) & nzchar(image_url)]

  curated[, display_name := data.table::fifelse(
    is.na(vernacular_name) | !nzchar(vernacular_name),
    scientific_name,
    sprintf("%s (%s)", vernacular_name, scientific_name)
  )]

  data.table::setcolorder(curated, c(
    "gbif_id", "occurrence_url", "scientific_name", "vernacular_name",
    "display_name", "taxon_group", "taxon_class", "taxon_order", "taxon_family",
    "country", "event_date", "year", "latitude", "longitude",
    "coordinate_uncertainty", "basis_of_record",
    "iucn_category", "occurrence_license", "dataset_key",
    "image_url", "image_creator", "image_license"
  ))
  curated[, species_key := NULL]
  curated[]
}

# Write the curated sample to an indexed, vacuumed SQLite database (internal).
# `meta` is an optional key/value data.frame written as a companion table so the
# database is self-describing (see [build_sample()]).
write_sample_db <- function(data, db_file, meta = NULL) {
  dir.create(dirname(db_file), showWarnings = FALSE, recursive = TRUE)
  if (file.exists(db_file)) file.remove(db_file)
  with_db_connection(db_file, function(con) {
    DBI::dbWriteTable(con, "occurrence", as.data.frame(data), overwrite = TRUE)
    if (!is.null(meta)) {
      DBI::dbWriteTable(con, "meta", as.data.frame(meta), overwrite = TRUE)
    }
    DBI::dbExecute(con, "CREATE INDEX idx_country_species
                         ON occurrence (country, scientific_name)")
    DBI::dbExecute(con, "CREATE INDEX idx_group ON occurrence (taxon_group)")
    DBI::dbExecute(con, "VACUUM")
  })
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
      "min_threatened", "n_countries", "iucn_resolution", "gbif_download_doi"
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
#' photo; and writes an indexed SQLite database.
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
#' Requires network access to GBIF. Runs for several minutes.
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
  curated <- curate(raw, vernacular_lookup, image_lookup, iucn_lookup,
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
  if (!is.na(doi) && nzchar(doi)) {
    writeLines(doi, file.path(dirname(db_file), "gbif_download_doi.txt"))
    if (!quiet) message("- GBIF download DOI: ", doi, " (saved alongside the database)")
  }
  if (!quiet) message("Done. Database written to ", db_file)
  invisible(curated)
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
