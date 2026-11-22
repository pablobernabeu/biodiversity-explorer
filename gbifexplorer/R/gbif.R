# Low-level GBIF REST API helpers (all internal). The public entry point is
# build_sample() in sample.R.

gbif_base <- function() "https://api.gbif.org/v1"

# Fetch a URL as parsed JSON, retrying with exponential back-off on transient
# errors / rate limits, and pausing politely after each success. A hard request
# timeout ensures a stalled connection (common when the API is throttling) fails
# and is retried rather than blocking the whole build indefinitely.
gbif_get <- function(url, request_delay = 0.2, attempts = 5L, timeout_s = 30L) {
  old_timeout <- options(timeout = timeout_s)
  on.exit(options(old_timeout), add = TRUE)
  for (i in seq_len(attempts)) {
    result <- tryCatch({
      con <- base::url(url, open = "rb")
      txt <- tryCatch(readLines(con, warn = FALSE), finally = close(con))
      jsonlite::fromJSON(paste(txt, collapse = ""), simplifyVector = FALSE)
    }, error = function(e) e)
    if (!inherits(result, "error")) {
      Sys.sleep(request_delay)
      return(result)
    }
    message(sprintf("  ! request failed (attempt %d/%d): %s", i, attempts,
                    conditionMessage(result)))
    Sys.sleep(2 * i)
  }
  stop("GBIF request failed after ", attempts, " attempts: ", url)
}

# Normalise a licence (GBIF enum like "CC_BY_4_0" or a Creative Commons URL) to
# a short, human-readable label for attribution.
normalize_license <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x) || !nzchar(x)) return(NA_character_)
  s <- tolower(x)
  # Patterns are checked in order; the first match wins.
  patterns <- c(
    "zero|publicdomain|cc0" = "CC0 1.0",
    "by[-_]nc[-_]sa"        = "CC BY-NC-SA 4.0",
    "by[-_]nc"              = "CC BY-NC 4.0",
    "by[-_]sa"              = "CC BY-SA 4.0",
    "by"                    = "CC BY 4.0"
  )
  hit <- which(vapply(names(patterns), grepl, logical(1), x = s))
  if (length(hit) == 0) return(x)
  unname(patterns[hit[1]])
}

# Map a taxonomic class (and kingdom) to a friendly, user-facing group.
taxon_group_of <- function(class_name, kingdom) {
  class_name <- if (is.null(class_name)) "" else as.character(class_name)[1]
  kingdom    <- if (is.null(kingdom)) "" else as.character(kingdom)[1]
  groups <- list(
    Birds      = c("Aves"),
    Mammals    = c("Mammalia"),
    Amphibians = c("Amphibia"),
    Reptiles   = c("Reptilia", "Squamata", "Testudines", "Crocodylia"),
    Fish       = c("Actinopterygii", "Chondrichthyes", "Elasmobranchii"),
    Insects    = c("Insecta"),
    Arachnids  = c("Arachnida"),
    Molluscs   = c("Gastropoda", "Bivalvia", "Cephalopoda")
  )
  for (grp in names(groups)) {
    if (class_name %in% groups[[grp]]) return(grp)
  }
  if (kingdom == "Plantae") return("Plants")
  if (kingdom == "Fungi")   return("Fungi")
  "Other"
}

# A clean English common name for a species key (cached). NA when none exists.
make_vernacular_lookup <- function(request_delay = 0.1) {
  cache <- new.env(parent = emptyenv())
  function(species_key) {
    if (is.null(species_key) || is.na(species_key)) return(NA_character_)
    key <- as.character(species_key)
    if (!is.null(cache[[key]])) return(cache[[key]])
    name <- tryCatch({
      usage <- gbif_get(sprintf("%s/species/%s", gbif_base(), key), request_delay)
      vern  <- usage$vernacularName
      if (is.null(vern) || !nzchar(vern)) {
        NA_character_
      } else {
        first <- trimws(strsplit(vern, ",")[[1]][1])
        tools::toTitleCase(tolower(first))
      }
    }, error = function(e) NA_character_)
    cache[[key]] <- name
    name
  }
}

# Authoritative IUCN Red List category for a species (cached).
#
# GBIF annotates only a fraction of individual occurrence records with
# `iucnRedListCategory`, so aggregating those per-record annotations silently
# misses assessed species (lions, for instance, came out unassessed). GBIF's
# dedicated species sub-resource `/species/{key}/iucnRedListCategory` instead
# returns one category per backbone species in its `code` field: a two-letter
# IUCN code such as "VU" or "EN", or "NE" for a species GBIF recognises but IUCN
# has not evaluated. This returns that code, or NA only when the species key
# does not resolve at all -- which the caller treats as "Not assessed", never as
# a real assessment. The parent `/species/{key}` record does not carry the
# category, which is why the sub-resource is queried.
make_iucn_lookup <- function(request_delay = 0.1) {
  cache <- new.env(parent = emptyenv())
  function(species_key) {
    if (is.null(species_key) || is.na(species_key)) return(NA_character_)
    key <- as.character(species_key)
    if (!is.null(cache[[key]])) return(cache[[key]])
    code <- tryCatch({
      resp <- gbif_get(sprintf("%s/species/%s/iucnRedListCategory", gbif_base(), key),
                       request_delay)
      cat <- resp$code
      if (is.null(cat) || length(cat) == 0 || !nzchar(cat)) {
        NA_character_
      } else {
        toupper(trimws(as.character(cat)[[1]]))
      }
    }, error = function(e) NA_character_)
    cache[[key]] <- code
    code
  }
}

# A representative photo for a species (cached), with its attribution.
make_image_lookup <- function(request_delay = 0.1) {
  cache <- new.env(parent = emptyenv())
  empty <- list(url = NA_character_, creator = NA_character_, license = NA_character_)
  scal <- function(z) if (is.null(z) || length(z) == 0) NA_character_ else as.character(z)[[1]]
  function(species_key) {
    if (is.null(species_key) || is.na(species_key)) return(empty)
    key <- as.character(species_key)
    if (!is.null(cache[[key]])) return(cache[[key]])
    info <- tryCatch({
      url <- sprintf("%s/occurrence/search?taxonKey=%s&mediaType=StillImage&limit=1",
                     gbif_base(), key)
      res <- gbif_get(url, request_delay)$results
      if (length(res) > 0 && length(res[[1]]$media) > 0) {
        m <- res[[1]]$media[[1]]
        list(url = scal(m$identifier), creator = scal(m$creator),
             license = normalize_license(scal(m$license)))
      } else {
        empty
      }
    }, error = function(e) empty)
    cache[[key]] <- info
    info
  }
}

# One page of georeferenced, permissively licensed occurrences.
fetch_page <- function(country_code, taxon_key, year, licenses, page_size, request_delay) {
  license_filter <- paste0("&license=", licenses, collapse = "")
  url <- sprintf(
    paste0("%s/occurrence/search?country=%s&taxonKey=%d&year=%d",
           "&hasCoordinate=true&hasGeospatialIssue=false%s&limit=%d&offset=0"),
    gbif_base(), country_code, taxon_key, year, license_filter, page_size
  )
  gbif_get(url, request_delay)$results
}

# Flatten a single GBIF occurrence record into a one-row data.table.
parse_record <- function(rec, country_name) {
  chr <- function(x) if (is.null(x) || length(x) == 0) NA_character_ else as.character(x)[[1]]
  num <- function(x) if (is.null(x) || length(x) == 0) NA_real_ else as.numeric(x)[[1]]
  data.table::data.table(
    gbif_id        = num(rec$key),
    occurrence_url = sprintf("https://www.gbif.org/occurrence/%s", chr(rec$key)),
    species_key    = chr(rec$speciesKey),
    scientific_name = chr(rec$species),
    taxon_class    = chr(rec$class),
    taxon_order    = chr(rec$order),
    taxon_family   = chr(rec$family),
    taxon_group    = taxon_group_of(rec$class, rec$kingdom),
    country        = country_name,
    event_date     = chr(rec$eventDate),
    latitude       = num(rec$decimalLatitude),
    longitude      = num(rec$decimalLongitude),
    iucn_category  = chr(rec$iucnRedListCategory),
    occurrence_license = normalize_license(chr(rec$license)),
    dataset_key    = chr(rec$datasetKey),
    coordinate_uncertainty = num(rec$coordinateUncertaintyInMeters),
    basis_of_record = chr(rec$basisOfRecord)
  )
}

# Pull and parse occurrences for one country: one page per taxon key per year.
fetch_country <- function(country_code, country_name, taxa, years, licenses,
                          page_size, request_delay, quiet) {
  if (!quiet) message(sprintf("- Fetching %s (%s) ...", country_name, country_code))
  pages <- list()
  for (group in names(taxa)) {
    group_total <- 0L
    for (key in taxa[[group]]) {
      for (year in years) {
        results <- fetch_page(country_code, key, year, licenses, page_size, request_delay)
        if (length(results) == 0) next
        pages[[length(pages) + 1L]] <- data.table::rbindlist(
          lapply(results, parse_record, country_name = country_name), fill = TRUE
        )
        group_total <- group_total + length(results)
      }
    }
    if (!quiet) message(sprintf("    %-11s %d records", group, group_total))
  }
  data.table::rbindlist(pages, fill = TRUE)
}
