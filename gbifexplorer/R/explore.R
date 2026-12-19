# Scoped database connection that always closes itself (internal).
with_db_connection <- function(db_file, code_block) {
  con <- DBI::dbConnect(RSQLite::SQLite(), db_file)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  code_block(con)
}

#' Load a curated occurrence sample
#'
#' Reads the full occurrence table written by [build_sample()] into memory. The
#' sample is small by design, so all downstream filtering happens in memory.
#'
#' @param db_file Path to a SQLite database produced by [build_sample()].
#' @return A [data.table::data.table] of occurrences, with `event_date` parsed
#'   to `Date` and the photo flags (see [build_sample()]) to logical.
#' @examples
#' \dontrun{
#' occ <- load_occurrences("biodiversity.db")
#' }
#' @importFrom data.table as.data.table :=
#' @export
load_occurrences <- function(db_file) {
  raw <- with_db_connection(db_file, function(con) {
    DBI::dbGetQuery(con, "SELECT * FROM occurrence")
  })
  data <- data.table::as.data.table(raw)
  data[, event_date := as.Date(event_date)]
  # SQLite has no logical type, so the flags are stored as 0 and 1.
  flags <- intersect(c("image_shows_dead", "occurrence_image_shows_dead",
                       "nearby_image_shows_dead"), names(data))
  if (length(flags) > 0) data[, (flags) := lapply(.SD, as.logical), .SDcols = flags]
  data[]
}

#' Filter occurrences by the active selections
#'
#' Pure function (no side effects), so it is trivially testable. Any argument
#' left `NULL`, empty, or the empty string is treated as "no filter on this
#' dimension".
#'
#' @param data An occurrence `data.table`, e.g. from [load_occurrences()].
#' @param country Single country name, or `NULL`.
#' @param groups Character vector of taxon groups, or `NULL`/empty for all.
#' @param status Character vector of IUCN statuses, or `NULL`/empty for all.
#' @param species Single display name to keep, or `NULL` for all species.
#' @return A filtered `data.table`.
#' @examples
#' \dontrun{
#' filter_observations(occ, country = "Brazil", groups = "Mammals")
#' }
#' @export
filter_observations <- function(data, country = NULL, groups = NULL,
                                status = NULL, species = NULL) {
  active <- function(x) !is.null(x) && length(x) > 0L && all(nzchar(x))

  sel_country <- country
  sel_groups  <- groups
  sel_status  <- status
  sel_species <- species

  out <- data
  if (active(sel_country)) out <- out[country == sel_country]
  if (active(sel_groups))  out <- out[taxon_group %in% sel_groups]
  if (active(sel_status))  out <- out[iucn_category %in% sel_status]
  if (active(sel_species)) out <- out[display_name == sel_species]
  out
}

#' Headline metrics for a set of occurrences
#'
#' Pure function returning the counts shown in the explorer's value boxes.
#'
#' @param data An occurrence `data.table` (already filtered).
#' @return A list with elements `observations`, `species`, `threatened` and
#'   `years` (a length-2 numeric range, or `c(NA, NA)` when empty).
#' @examples
#' \dontrun{
#' summarise_selection(filter_observations(occ, country = "Brazil"))
#' }
#' @export
summarise_selection <- function(data) {
  n_obs <- nrow(data)
  list(
    observations = n_obs,
    species      = length(unique(data$scientific_name)),
    threatened   = length(unique(
      data[iucn_category %in% threatened_statuses()]$scientific_name
    )),
    years = if (n_obs > 0) range(data$year, na.rm = TRUE) else c(NA_integer_, NA_integer_)
  )
}

#' Conservation-status composition by country
#'
#' Cross-tabulates both species and observations by country and IUCN status,
#' returning each country's per-status counts, totals and shares. GBIF's own
#' Red List charts count records, so a few heavily recorded species can
#' dominate them. Counting each species once answers questions such as which
#' countries carry the highest proportion of threatened species, and the
#' sample sizes returned alongside show how far each share can be trusted (a
#' "4%" from one species is not a "4%" from thirty).
#'
#' @param data An occurrence `data.table`, e.g. from [load_occurrences()].
#' @return A `data.table` with one row per country/status, containing `species`
#'   and `observations` counts, the per-country `species_total` and
#'   `observations_total`, and the corresponding `species_share` and
#'   `observation_share`. `proportion` is retained as an alias of
#'   `species_share` for backward compatibility.
#' @examples
#' \dontrun{
#' conservation_by_country(occ)
#' }
#' @export
conservation_by_country <- function(data) {
  species_counts <- unique(data[, .(country, scientific_name, iucn_category)])[
    , .(species = .N), by = .(country, iucn_category)]
  obs_counts <- data[, .(observations = .N), by = .(country, iucn_category)]
  out <- merge(species_counts, obs_counts, by = c("country", "iucn_category"),
               all = TRUE)
  out[is.na(species), species := 0L]
  out[is.na(observations), observations := 0L]
  totals <- out[, .(species_total = sum(species),
                    observations_total = sum(observations)), by = country]
  out <- totals[out, on = "country"]
  out[, species_share := species / species_total]
  out[, observation_share := observations / observations_total]
  out[, proportion := species_share]
  out[]
}

#' Read a built sample's provenance manifest
#'
#' Returns the build-provenance key/value facts written by [build_sample()] into
#' the database's `meta` table (build date, package version, extraction method,
#' the curation caps, licences and how IUCN status was resolved), so a curated
#' sample is self-describing.
#'
#' @param db_file Path to a database produced by [build_sample()].
#' @return A named character vector of provenance facts, or `NULL` for a database
#'   built before the manifest existed (no `meta` table).
#' @examples
#' \dontrun{
#' load_meta("biodiversity.db")
#' }
#' @export
load_meta <- function(db_file) {
  with_db_connection(db_file, function(con) {
    if (!DBI::dbExistsTable(con, "meta")) return(NULL)
    m <- DBI::dbReadTable(con, "meta")
    stats::setNames(as.character(m$value), as.character(m$key))
  })
}
