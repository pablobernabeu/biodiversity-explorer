# GBIF "downloads" API path (internal). Unlike the search API, this asks GBIF to
# assemble the whole extract server-side, so there is no per-request rate
# limiting and the result carries a citable DOI -- the recommended method for
# reproducible, publication-grade datasets, and the right one to run on a
# capable machine (e.g. HPC or cloud) because the raw extract can be large.
#
# Requires the {rgbif} package and GBIF account credentials, supplied via the
# GBIF_USER, GBIF_PWD and GBIF_EMAIL environment variables (a free account).

fetch_via_download <- function(countries, taxa, years, licenses, quiet) {
  if (!requireNamespace("rgbif", quietly = TRUE)) {
    stop("method = \"download\" requires the 'rgbif' package.\n",
         "  install.packages(\"rgbif\")", call. = FALSE)
  }
  taxon_keys <- as.character(unlist(taxa, use.names = FALSE))

  if (!quiet) {
    message("- Requesting a GBIF download (assembled server-side; ",
            "this can take a few minutes) ...")
  }
  request <- rgbif::occ_download(
    rgbif::pred_in("country", countries$code),
    rgbif::pred_in("taxonKey", taxon_keys),
    rgbif::pred_gte("year", min(years)),
    rgbif::pred_lte("year", max(years)),
    rgbif::pred_in("license", licenses),
    rgbif::pred("hasCoordinate", TRUE),
    rgbif::pred("hasGeospatialIssue", FALSE),
    format = "DWCA"
  )
  rgbif::occ_download_wait(request, quiet = quiet)
  archive <- rgbif::occ_download_get(request, overwrite = TRUE)
  occ <- data.table::as.data.table(rgbif::occ_download_import(archive))
  doi <- tryCatch(rgbif::occ_download_meta(request)$doi,
                  error = function(e) NA_character_)
  if (!quiet) {
    message(sprintf("- Download ready: %s records. Citable DOI: %s",
                    format(nrow(occ), big.mark = ","), doi))
  }

  raw <- map_download(occ, countries)
  attr(raw, "gbif_doi") <- doi
  raw
}

# Map a GBIF interpreted occurrence download to the internal raw schema that
# curate() consumes (the same shape parse_record() produces for the search API).
map_download <- function(occ, countries) {
  col <- function(name) if (name %in% names(occ)) occ[[name]] else NA
  code_to_name <- stats::setNames(countries$name, countries$code)
  data.table::data.table(
    gbif_id         = as.numeric(col("gbifID")),
    occurrence_url  = paste0("https://www.gbif.org/occurrence/", col("gbifID")),
    species_key     = as.character(col("speciesKey")),
    scientific_name = as.character(col("species")),
    taxon_class     = as.character(col("class")),
    taxon_order     = as.character(col("order")),
    taxon_family    = as.character(col("family")),
    taxon_group     = mapply(taxon_group_of, col("class"), col("kingdom"),
                             USE.NAMES = FALSE),
    country         = unname(code_to_name[as.character(col("countryCode"))]),
    event_date      = as.character(col("eventDate")),
    latitude        = as.numeric(col("decimalLatitude")),
    longitude       = as.numeric(col("decimalLongitude")),
    iucn_category   = as.character(col("iucnRedListCategory")),
    occurrence_license = vapply(as.character(col("license")),
                                normalize_license, character(1), USE.NAMES = FALSE),
    dataset_key     = as.character(col("datasetKey")),
    coordinate_uncertainty = as.numeric(col("coordinateUncertaintyInMeters")),
    basis_of_record = as.character(col("basisOfRecord"))
  )
}
