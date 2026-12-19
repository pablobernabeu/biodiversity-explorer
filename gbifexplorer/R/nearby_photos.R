# Photos taken near records that have none of their own.
#
# Many records carry no photo: bird counts, camera-trap tallies and museum
# specimens among them. Each such record can instead show a photo of its
# species that someone took nearby, from a research-grade iNaturalist
# observation of a wild organism. iNaturalist's community has confirmed the
# species of such an observation. An animal's photo is used only when the
# observation is annotated as alive, so that no photo of a dead animal comes in
# without a screen.

# iNaturalist's 'Alive or Dead' annotation and its value 'Alive'.
inat_alive_filter <- function() "&term_id=17&term_value_id=18"

# The Creative Commons licences that iNaturalist offers.
inat_cc_licenses <- function() {
  "cc0,cc-by,cc-by-nc,cc-by-sa,cc-by-nd,cc-by-nc-sa,cc-by-nc-nd"
}

# Version 2 of the iNaturalist API returns only the fields asked for, which cuts
# a page of 200 observations from megabytes to about 100 kB.
inat_v2_base <- function() "https://api.inaturalist.org/v2"
inat_photo_fields <- function() {
  "id,geojson,user.login,user.name,photos.id,photos.url,photos.license_code"
}

# The id of the iNaturalist taxon named `name`, matched as for the species
# photos (see match_inat_taxon()), or NULL when there is none. `get` fetches a
# URL as parsed JSON.
inat_taxon_id <- function(name, get) {
  url <- sprintf("%s/taxa?q=%s&rank=species&is_active=true&per_page=20",
                 inat_base(), utils::URLencode(name, reserved = TRUE))
  taxon <- match_inat_taxon(get(url)$results, name)
  if (is.null(taxon)) NULL else first_chr(taxon$id)
}

# The iNaturalist photo id in a photo address, or NA for any other address.
inat_photo_id <- function(url) {
  id <- sub("^https?://inaturalist-open-data\\.s3\\.amazonaws\\.com/photos/([0-9]+)/.*$",
            "\\1", url)
  ifelse(is.na(url) | id == url, NA_character_, id)
}

# Photo candidates from a page of iNaturalist observations: the first photo of
# each under a Creative Commons licence, with the observation's place. Each
# links to the observation on the main site, because older observations give
# an address without HTTPS or on a partner site.
observation_photos <- function(results) {
  rows <- lapply(results, function(obs) {
    coords <- obs$geojson$coordinates
    if (length(coords) < 2) return(NULL)
    for (p in obs$photos) {
      # iNaturalist applies version 4.0 of each licence, as for taxon photos.
      code <- first_chr(p$license_code)
      url <- first_chr(p$url)
      if (is.na(code) || is.na(url)) next
      license <- cc_license_label(paste(code, "4.0"))
      if (is.na(license)) next
      creator <- trimws(first_chr(obs$user$name))
      if (is.na(creator) || !nzchar(creator)) creator <- first_chr(obs$user$login)
      return(data.table::data.table(
        photo_id = first_chr(p$id),
        url = sub("/square\\.", "/medium.", url),
        creator = creator,
        license = license,
        record = paste0("https://www.inaturalist.org/observations/", first_chr(obs$id)),
        longitude = as.numeric(coords[[1]]),
        latitude = as.numeric(coords[[2]])
      ))
    }
    NULL
  })
  data.table::rbindlist(c(list(no_candidates()), rows))
}

# What observation_photos() returns for no observations.
no_candidates <- function() {
  data.table::data.table(photo_id = character(), url = character(),
                         creator = character(), license = character(),
                         record = character(), longitude = numeric(),
                         latitude = numeric())
}

# A lookup of photo candidates for a species within `margin` degrees of a box
# of records (taxa are cached). Photos from further away say little about a
# record, and looking for them would double the time the lookup takes.
# `alive_only` restricts it to observations annotated as alive. iNaturalist
# asks for no more than one request a second, so requests start at least
# `request_delay` seconds apart.
make_nearby_lookup <- function(request_delay = 1, margin = 5) {
  taxa <- new.env(parent = emptyenv())
  last <- 0
  get <- function(url) {
    wait <- request_delay - (as.numeric(Sys.time()) - last)
    if (wait > 0) Sys.sleep(wait)
    last <<- as.numeric(Sys.time())
    gbif_get(url, request_delay = 0)
  }
  function(name, box, alive_only) {
    if (is.null(taxa[[name]])) taxa[[name]] <- list(id = inat_taxon_id(name, get))
    taxon <- taxa[[name]]$id
    if (is.null(taxon)) return(no_candidates())
    url <- sprintf(
      paste0("%s/observations?taxon_id=%s&quality_grade=research&captive=false",
             "&photos=true&photo_license=%s&geo=true&per_page=200&fields=%s%s",
             "&swlat=%.4f&swlng=%.4f&nelat=%.4f&nelng=%.4f"),
      inat_v2_base(), taxon, inat_cc_licenses(), inat_photo_fields(),
      if (alive_only) inat_alive_filter() else "",
      max(box$south - margin, -90), max(box$west - margin, -180),
      min(box$north + margin, 90), min(box$east + margin, 180)
    )
    unique(observation_photos(get(url)$results), by = "photo_id")
  }
}

# Great-circle distances in kilometres between each of n records (rows) and k
# photos (columns).
distance_km <- function(lat1, lng1, lat2, lng2) {
  rad <- pi / 180
  a <- outer(lat1 * rad, lat2 * rad, function(x, y) sin((y - x) / 2)^2)
  b <- outer(lat1 * rad, lat2 * rad, function(x, y) cos(x) * cos(y))
  d <- outer(lng1 * rad, lng2 * rad, function(x, y) sin((y - x) / 2)^2)
  h <- sqrt(a + b * d)
  h[h > 1] <- 1 # rounding can carry it just past 1
  2 * 6371 * asin(h)
}

# Give each record (rows of `records`, with latitude and longitude) the nearest
# photo among `candidates` that no closer record has taken. When there are
# fewer photos than records, each photo serves as few records as it can, and
# `spare` other photos (the species photo) share the load: the records furthest
# from the candidates are left to them. Returns for each record the
# candidate's row and the distance, or NA when there is none.
assign_nearby <- function(records, candidates, spare = 0L) {
  n <- nrow(records)
  k <- nrow(candidates)
  out <- list(choice = rep(NA_integer_, n), km = rep(NA_real_, n))
  if (n == 0 || k == 0) return(out)
  km <- distance_km(records$latitude, records$longitude,
                    candidates$latitude, candidates$longitude)
  capacity <- ceiling(n / (k + spare))
  uses <- integer(k)
  pairs <- order(km)
  for (p in pairs) {
    r <- (p - 1L) %% n + 1L
    c <- (p - 1L) %/% n + 1L
    if (!is.na(out$choice[r]) || uses[c] >= capacity) next
    out$choice[r] <- c
    out$km[r] <- km[p]
    uses[c] <- uses[c] + 1L
    if (!anyNA(out$choice)) break
  }
  out
}

#' Add photos taken nearby to records that have none
#'
#' Gives each record of a sample database that has no photo of its own a photo
#' of its species taken nearby by someone else. The photos come from
#' research-grade iNaturalist observations of wild organisms under a Creative
#' Commons licence. For animals, only observations annotated as alive are used.
#' Each record takes the nearest photo that no closer record has taken, so
#' records of a species show different photos for as long as there are enough
#' of them. Only photos taken within about 500 km of a country's records of the
#' species are used. Photos that the sample already shows are left out. When
#' there are too few, the species photo serves the records furthest from them.
#'
#' The photo goes in the columns `nearby_image_url`, `nearby_image_creator`,
#' `nearby_image_license`, `nearby_image_record` (the iNaturalist observation),
#' `nearby_image_km` (its distance from the record) and
#' `nearby_image_shows_dead`. They are empty for records with a photo of their
#' own and for those of species with no suitable photo.
#'
#' Requires network access to iNaturalist, which asks for no more than one
#' request a second, so a database of a few hundred species takes about a
#' quarter of an hour.
#'
#' @param db_file Path to a database produced by [build_sample()]. It is
#'   rewritten in place, keeping every row.
#' @param request_delay Fewest seconds between the starts of two requests.
#' @param quiet Suppress progress messages.
#' @return Invisibly, the updated `data.table`.
#' @examples
#' \dontrun{
#' add_nearby_photos("biodiversity.db")
#' }
#' @export
add_nearby_photos <- function(db_file, request_delay = 1, quiet = FALSE) {
  add_nearby_photos_with(db_file, make_nearby_lookup(request_delay), quiet)
}

# Whether each address is present (internal).
has_url <- function(url) !is.na(url) & nzchar(url)

# The columns that add_nearby_photos() writes (internal).
nearby_columns <- function() {
  c("nearby_image_url", "nearby_image_creator", "nearby_image_license",
    "nearby_image_record", "nearby_image_km", "nearby_image_shows_dead")
}

# add_nearby_photos() with an injectable lookup, so that it can be tested
# offline (internal). `lookup(name, box, alive_only)` returns photo candidates
# as observation_photos() does.
add_nearby_photos_with <- function(db_file, lookup, quiet = FALSE) {
  if (!file.exists(db_file)) stop("No database at ", db_file)
  tables <- with_db_connection(db_file, function(con) {
    list(data = data.table::as.data.table(DBI::dbReadTable(con, "occurrence")),
         meta = if (DBI::dbExistsTable(con, "meta")) DBI::dbReadTable(con, "meta"))
  })
  data <- tables$data
  if (!"occurrence_image_url" %in% names(data)) {
    stop("The database has no photos of the records. Run refresh_photos() first.")
  }
  stale <- intersect(nearby_columns(), names(data))
  if (length(stale) > 0) data[, (stale) := NULL]
  data[, `:=`(nearby_image_url = NA_character_, nearby_image_creator = NA_character_,
              nearby_image_license = NA_character_, nearby_image_record = NA_character_,
              nearby_image_km = NA_real_, nearby_image_shows_dead = NA)]

  # Photos that the sample shows already, as records' own or as species photos.
  shown <- inat_photo_id(c(data$occurrence_image_url, data$image_url))
  shown <- unique(shown[!is.na(shown)])
  data[, row := .I]
  missing <- data[!has_url(occurrence_image_url)]
  groups <- unique(missing[, .(scientific_name, country, taxon_group)])
  if (!quiet) {
    message(sprintf("- Looking for nearby photos for %d records in %d groups ...",
                    nrow(missing), nrow(groups)))
  }
  used <- new.env(parent = emptyenv())
  for (g in seq_len(nrow(groups))) {
    key <- groups[g]
    rows <- missing[scientific_name == key$scientific_name & country == key$country]
    box <- list(south = min(rows$latitude), north = max(rows$latitude),
                west = min(rows$longitude), east = max(rows$longitude))
    animal <- !key$taxon_group %in% c("Plants", "Fungi")
    found <- tryCatch(
      lookup(key$scientific_name, box, alive_only = animal),
      error = function(e) {
        warning("No nearby photos for ", key$scientific_name, " in ", key$country,
                ": ", conditionMessage(e), call. = FALSE)
        no_candidates()
      }
    )
    taken <- used[[key$scientific_name]]
    found <- found[!photo_id %in% shown]
    # A species seen in two countries shows different photos in each, unless
    # that leaves none.
    fresh <- found[!photo_id %in% taken]
    if (nrow(fresh) > 0) found <- fresh
    pick <- assign_nearby(rows, found, spare = as.integer(any(has_url(rows$image_url))))
    chosen <- !is.na(pick$choice)
    if (!any(chosen)) next
    photo <- found[pick$choice[chosen]]
    data[rows$row[chosen], `:=`(
      nearby_image_url = photo$url, nearby_image_creator = photo$creator,
      nearby_image_license = photo$license, nearby_image_record = photo$record,
      nearby_image_km = round(pick$km[chosen], 1),
      nearby_image_shows_dead = shows_dead_animal(
        photo$url, key$taxon_group, vitality = if (animal) "alive" else NA
      )
    )]
    used[[key$scientific_name]] <- unique(c(taken, photo$photo_id))
  }
  data[, row := NULL]

  version <- tryCatch(as.character(utils::packageVersion("gbifexplorer")),
                      error = function(e) "unknown")
  meta <- upsert_meta(tables$meta, c(
    photo_selection = photo_selection_note(),
    nearby_photos_added = sprintf("%s with gbifexplorer %s", format(Sys.Date()), version)
  ))
  write_sample_db(data, db_file, meta = meta)
  if (!quiet) {
    filled <- data[!is.na(nearby_image_url)]
    message(sprintf(paste("- Nearby photos: %d of %d records without their own photo,",
                          "%d different photos."),
                    nrow(filled), nrow(missing), length(unique(filled$nearby_image_url))))
    message("Done. Database rewritten at ", db_file)
  }
  invisible(data)
}
