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

# The first element of a parsed JSON field as a string, or NA when absent.
first_chr <- function(x) {
  if (is.null(x) || length(x) == 0) return(NA_character_)
  v <- x[[1]]
  if (is.null(v) || length(v) == 0 || is.na(v[1])) NA_character_ else as.character(v[1])
}

# Short label for the Creative Commons licence named in `x`, or NA when `x`
# names none. `x` may be a GBIF enum ("CC_BY_NC_4_0"), a licence URL, a code
# such as "cc-by-sa" (also inside other text, as in "Jane Doe (cc-by-sa)") or
# the spelled-out name. The version is kept only when `x` states one. A code
# with terms that cannot be read gives NA, so that a restriction such as
# NonCommercial is never dropped from the label.
cc_license_label <- function(x) {
  s <- tolower(trimws(first_chr(x)))
  if (is.na(s) || !nzchar(s)) return(NA_character_)
  s <- gsub("[\u2010-\u2015]", "-", s)   # typographic hyphens and dashes
  s <- gsub("\\s*([-_/])\\s*", "\\1", s)  # "by - nc" is "by-nc"
  match_of <- function(pattern) regmatches(s, regexec(pattern, s, perl = TRUE))[[1]]
  label <- function(terms, version) {
    terms <- intersect(c("nc", "nd", "sa"), terms)
    out <- paste0("CC ", paste(toupper(c("by", terms)), collapse = "-"))
    if (nzchar(version)) paste(out, version) else out
  }
  # Terms written out in words, as in "CC BY NonCommercial".
  words <- c(nc = "non-? ?commercial", nd = "non?-? ?deriv", sa = "share-? ?alike")
  spelled <- names(words)[vapply(words, grepl, logical(1), x = s)]
  # Whether `s` holds a restriction that is in neither `terms` nor `spelled`,
  # such as a stray "NC" or a licence named in another language.
  unread <- function(terms) {
    codes <- regmatches(s, gregexpr("(?<![a-z])(nc|nd|sa)(?![a-z])", s, perl = TRUE))[[1]]
    rest <- gsub(paste(words, collapse = "|"), "", s)
    length(setdiff(codes, c(terms, spelled))) > 0 ||
      grepl("[ck]ommer[cz]|d[e\u00e9]riv|modifi|bearbeit|partage|compart|condi|gleich", rest)
  }

  url <- match_of(paste0("creativecommons\\.org/(licenses|publicdomain)/([a-z-]+)(?![a-z_])",
                         "(?:/([0-9]\\.[0-9]))?"))
  if (length(url) > 0) {
    if (url[2] == "publicdomain") {
      return(switch(url[3], zero = "CC0 1.0", mark = "Public Domain Mark 1.0",
                    NA_character_))
    }
    terms <- strsplit(url[3], "-", fixed = TRUE)[[1]]
    known <- "by" %in% terms && all(terms %in% c("by", "nc", "nd", "sa"))
    return(if (known) label(terms, url[4]) else NA_character_)
  }
  if (grepl("(?<![a-z0-9])cc0(?![a-z0-9])", s, perl = TRUE)) return("CC0 1.0")
  if (grepl("public domain mark", s, fixed = TRUE)) return("Public Domain Mark 1.0")

  # A code needs its "cc" prefix inside other text, so that the "by" of a phrase
  # such as "Copyright by the creator" is never read as CC BY. The terms are
  # matched possessively (*+), so that "cc by-ncsa" fails instead of matching
  # as plain CC BY.
  code <- match_of(paste0("(?<![a-z])cc[-_ ]?by((?:[-_/ ](?:nc|nd|sa))*+)(?![a-z])",
                          "(?:[-_/ ]v?([0-9])[._]([0-9]))?"))
  if (length(code) == 0) code <- match_of("^by((?:[-_](?:nc|nd|sa))*)()()$")
  if (length(code) > 0) {
    terms <- strsplit(code[2], "[-_/ ]")[[1]]
    if (unread(terms)) return(NA_character_)
    version <- if (nzchar(code[3])) paste0(code[3], ".", code[4]) else ""
    return(label(c(terms, spelled), version))
  }

  if (grepl("creative ?commons", s) && grepl("attribution", s) && !unread(character())) {
    version <- match_of("(?<![0-9.])([1-4]\\.[0-9])(?![0-9])")
    return(label(spelled, if (length(version) > 0) version[2] else ""))
  }
  NA_character_
}

# Normalise a licence to the short label used for attribution, keeping text
# that names no Creative Commons licence as it is.
normalize_license <- function(x) {
  raw <- first_chr(x)
  if (is.na(raw) || !nzchar(raw)) return(NA_character_)
  label <- cc_license_label(raw)
  if (is.na(label)) raw else label
}

# iNaturalist serves each open photo in several sizes from one bucket. The
# 500-pixel "medium" copy suits a popup or card and loads far faster than the
# "original" that GBIF records link to.
inat_photo_size <- function(url, size = "medium") {
  sub("^(https?://inaturalist-open-data\\.s3\\.amazonaws\\.com/photos/[0-9]+/)original(\\.[A-Za-z]+)$",
      paste0("\\1", size, "\\2"), url)
}

# Whether a record's Darwin Core vitality says the organism was dead.
is_dead <- function(vitality) {
  v <- first_chr(vitality)
  !is.na(v) && tolower(trimws(v)) == "dead"
}

# Whether another website can display an image. These servers refuse to send
# theirs to other sites, so they would appear broken in the explorer (checked in
# a browser in December 2026).
can_embed <- function(url) {
  !grepl(paste0("^https?://(caos\\.boldsystems\\.org|mediaphoto\\.mnhn\\.fr|",
                "oxalis\\.br\\.fgov\\.be)/"), url)
}

# The first photo of a GBIF occurrence record that the explorer can display
# under a Creative Commons licence, as list(url, creator, license), or NULL when
# it has none. Images whose licence is missing or unrecognised are skipped,
# because showing them needs permission.
record_photo <- function(rec) {
  for (m in rec$media) {
    url <- first_chr(m$identifier)
    format <- tolower(first_chr(m$format))
    if (!identical(m$type, "StillImage") || is.na(url) || !nzchar(url)) next
    if (!can_embed(url)) next
    # Some publishers write the format as "jpeg" instead of "image/jpeg".
    if (grepl("/", format, fixed = TRUE) && !startsWith(format, "image/")) next
    # Museums also file scans of their ledgers and specimen tags as images.
    caption <- paste(first_chr(m$title), first_chr(m$description))
    if (grepl("\\b(ledger|tags?)\\b", caption, ignore.case = TRUE)) next
    license <- cc_license_label(m$license)
    if (is.na(license)) next
    creator <- trimws(first_chr(m$creator))
    if (is.na(creator) || !nzchar(creator)) creator <- trimws(first_chr(m$rightsHolder))
    return(list(url = inat_photo_size(url), creator = creator, license = license))
  }
  NULL
}

# Each record's own photo and vitality, fetched from the occurrence search API
# by GBIF id. The API rejects requests for much over 200 ids, so they go in
# batches. Ids that GBIF no longer holds are absent from the result.
fetch_occurrence_media <- function(gbif_ids, request_delay = 0.2, batch_size = 100L) {
  ids <- unique(as.numeric(gbif_ids))
  ids <- ids[!is.na(ids)]
  batches <- split(ids, ceiling(seq_along(ids) / batch_size))
  rows <- lapply(batches, function(batch) {
    url <- sprintf("%s/occurrence/search?limit=%d&%s", gbif_base(), length(batch),
                   paste0("gbifId=", sprintf("%.0f", batch), collapse = "&"))
    lapply(gbif_get(url, request_delay)$results, media_row)
  })
  out <- data.table::rbindlist(c(list(no_media()), unlist(rows, recursive = FALSE)))
  unique(out, by = "gbif_id")
}

# What fetch_occurrence_media() returns for no records.
no_media <- function() {
  data.table::data.table(
    gbif_id = numeric(), species_key = character(), vitality = character(),
    occurrence_image_url = character(), occurrence_image_creator = character(),
    occurrence_image_license = character()
  )
}

# One row of fetch_occurrence_media() from a GBIF occurrence record.
media_row <- function(rec) {
  photo <- record_photo(rec)
  vitality <- tolower(trimws(first_chr(rec$vitality)))
  data.table::data.table(
    gbif_id = as.numeric(rec$key),
    species_key = first_chr(rec$speciesKey),
    vitality = if (!is.na(vitality) && nzchar(vitality)) vitality else NA_character_,
    occurrence_image_url = if (is.null(photo)) NA_character_ else photo$url,
    occurrence_image_creator = if (is.null(photo)) NA_character_ else photo$creator,
    occurrence_image_license = if (is.null(photo)) NA_character_ else photo$license
  )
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

# A representative photo for a species (cached), as list(url, creator,
# license, source, shows_dead), plus the iNaturalist iconic taxon when the photo
# comes from there. The iNaturalist community picks a set of photos for each taxon, so the
# first of those under a Creative Commons licence comes first. Failing that, a
# GBIF photo of an organism not recorded as dead is used. Earlier versions took
# the first GBIF photo of any kind, which could show a road-killed animal.
make_image_lookup <- function(request_delay = 0.1, inat_delay = 1) {
  cache <- new.env(parent = emptyenv())
  empty <- list(url = NA_character_, creator = NA_character_,
                license = NA_character_, source = NA_character_, shows_dead = NA)
  # After three failed iNaturalist requests in a row, assume the service is
  # down and use GBIF alone, so an outage cannot stall the whole build.
  inat_failures <- 0L
  function(species_key, scientific_name) {
    id <- paste(species_key, scientific_name)
    if (!is.null(cache[[id]])) return(cache[[id]])
    photo <- NULL
    if (inat_failures < 3L) {
      photo <- tryCatch({
        found <- inat_taxon_photo(scientific_name, inat_delay)
        inat_failures <<- 0L
        found
      }, error = function(e) {
        inat_failures <<- inat_failures + 1L
        NULL
      })
    }
    if (!is.null(photo)) {
      photo$source <- "iNaturalist"
      # The taxon photos are chosen as portraits and come with no record, so
      # only the list of known photos can flag one.
      photo$shows_dead <- shows_dead_animal(photo$url, first_chr(photo$iconic))
    } else {
      photo <- tryCatch(gbif_species_photo(species_key, request_delay),
                        error = function(e) NULL)
      if (!is.null(photo)) photo$source <- "GBIF"
    }
    info <- if (is.null(photo)) empty else photo
    cache[[id]] <- info
    info
  }
}

inat_base <- function() "https://api.inaturalist.org/v1"

# The iNaturalist taxon named `name`. Search results are ranked by relevance,
# so a query for "Indri indri" can list another taxon first. When iNaturalist
# files a species under another name, the search reports the name it matched
# as `matched_term`, and that match is used instead. A name that matches more
# than one taxon may be a homonym, so it matches none.
match_inat_taxon <- function(results, name) {
  target <- tolower(trimws(name))
  for (field in c("name", "matched_term")) {
    hits <- Filter(function(t) identical(tolower(trimws(first_chr(t[[field]]))), target),
                   results)
    if (length(hits) > 0) return(if (length(hits) == 1) hits[[1]] else NULL)
  }
  NULL
}

# An iNaturalist photo object as list(url, creator, license), or NULL when it is
# all rights reserved. iNaturalist applies version 4.0 of each licence.
inat_photo <- function(p) {
  code <- first_chr(p$license_code)
  url <- first_chr(p$medium_url)
  if (is.na(code) || is.na(url) || !nzchar(url)) return(NULL)
  license <- cc_license_label(paste(code, "4.0"))
  if (is.na(license)) return(NULL)
  list(url = url, creator = trimws(first_chr(p$attribution_name)), license = license)
}

# The first Creative Commons photo of the iNaturalist taxon named `name`: its
# default photo, else the next of its curated taxon photos. NULL when there is
# none.
inat_taxon_photo <- function(name, request_delay = 1) {
  if (is.null(name) || is.na(name) || !nzchar(name)) return(NULL)
  url <- sprintf("%s/taxa?q=%s&rank=species&is_active=true&per_page=20",
                 inat_base(), utils::URLencode(name, reserved = TRUE))
  taxon <- match_inat_taxon(gbif_get(url, request_delay)$results, name)
  if (is.null(taxon)) return(NULL)
  photo <- inat_photo(taxon$default_photo)
  iconic <- first_chr(taxon$iconic_taxon_name)
  if (!is.null(photo)) return(c(photo, iconic = iconic))
  detail <- gbif_get(sprintf("%s/taxa/%s", inat_base(), taxon$id), request_delay)$results
  if (length(detail) == 0) return(NULL)
  for (tp in detail[[1]]$taxon_photos) {
    photo <- inat_photo(tp$photo)
    if (!is.null(photo)) return(c(photo, iconic = iconic))
  }
  NULL
}

# A Creative Commons GBIF photo of the species, preferring human observations
# to specimens. Records of organisms found dead are skipped, and a photo that
# shows a dead animal, such as a museum specimen, is used only when there is no
# other.
gbif_species_photo <- function(species_key, request_delay = 0.1) {
  if (is.null(species_key) || is.na(species_key) || !nzchar(species_key)) return(NULL)
  last_resort <- NULL
  for (basis in c("&basisOfRecord=HUMAN_OBSERVATION", "")) {
    url <- sprintf("%s/occurrence/search?taxonKey=%s&mediaType=StillImage%s&limit=50",
                   gbif_base(), species_key, basis)
    for (rec in gbif_get(url, request_delay)$results) {
      if (is_dead(rec$vitality)) next
      photo <- record_photo(rec)
      if (is.null(photo)) next
      photo$shows_dead <- shows_dead_animal(
        photo$url, taxon_group_of(rec$class, rec$kingdom),
        basis_of_record = first_chr(rec$basisOfRecord)
      )
      if (!photo$shows_dead) return(photo)
      if (is.null(last_resort)) last_resort <- photo
    }
  }
  last_resort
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
