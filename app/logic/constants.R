# constants.R
#
# Shared, Shiny-independent domain constants and design tokens. Keeping these in
# one place means the map, the legend, the badges and the charts all speak the
# same visual language without duplicating colour codes.

box::use(
  gbifexplorer[iucn_status_levels, megadiverse_countries, threatened_statuses],
  stats[setNames],
)

# ---- Conservation status (IUCN Red List) -----------------------------------

# The status vocabulary is the single source of truth in {gbifexplorer}; the
# colours below are this app's presentation layer on top of it.
#' @export
IUCN_STATUS <- iucn_status_levels()

#' @export
# The official IUCN Red List category colours, so the encoding is one the
# conservation community already recognises. Colour is never the sole channel:
# every status is paired with its abbreviation (IUCN_ABBR) in the legend, badge,
# popups and comparison, satisfying WCAG 1.4.1 for colourblind users.
IUCN_COLORS <- setNames(
  c(
    "#60C659", # Least Concern         - IUCN LC green
    "#CCE226", # Near Threatened       - IUCN NT
    "#F9E814", # Vulnerable            - IUCN VU
    "#FC7F3F", # Endangered            - IUCN EN
    "#D81E05", # Critically Endangered - IUCN CR
    "#542344", # Extinct in the Wild   - IUCN EW
    "#000000", # Extinct               - IUCN EX
    "#D1D1C6", # Data Deficient        - IUCN DD
    "#C9CDD3", # Not Evaluated         - light grey (IUCN uses white)
    "#DCE0E5"  # Not assessed          - lighter grey (no IUCN category at all)
  ),
  IUCN_STATUS
)

#' @export
# Standard IUCN category abbreviations, used as a redundant (non-colour) channel
# everywhere status is shown. "Not assessed" is our own honest bucket (GBIF holds
# no IUCN category for the species) and has no official abbreviation.
IUCN_ABBR <- setNames(
  c("LC", "NT", "VU", "EN", "CR", "EW", "EX", "DD", "NE", ""),
  IUCN_STATUS
)

#' @export
# "Vulnerable (VU)": pair a status with its IUCN abbreviation (vectorised) so
# colour is never the only channel. Falls back to the bare label when there is
# no official abbreviation (e.g. "Not assessed").
status_label <- function(category) {
  abbr <- unname(IUCN_ABBR[category])
  ifelse(is.na(abbr) | !nzchar(abbr), category, sprintf("%s (%s)", category, abbr))
}

#' @export
# "HUMAN_OBSERVATION" -> "Human observation" (sentence case, vectorised).
humanize_basis <- function(x) {
  s <- tolower(gsub("_", " ", as.character(x)))
  s <- ifelse(is.na(x) | !nzchar(as.character(x)), "unknown record type",
              paste0(toupper(substr(s, 1, 1)), substr(s, 2, nchar(s))))
  s
}

#' @export
# Coordinate uncertainty in metres -> a human label ("±150 m", "±2.4 km").
# NA is a first-class "unknown precision", never folded into "precise".
format_uncertainty <- function(metres) {
  ifelse(
    is.na(metres), "precision unknown",
    ifelse(metres >= 1000,
           sprintf("±%.1f km", metres / 1000),
           sprintf("±%d m", as.integer(round(metres))))
  )
}

#' @export
# A distance in kilometres, rounded as far as the places allow: some
# iNaturalist observers blur where they were by up to about 20 km.
format_km <- function(km) {
  rounded <- ifelse(km < 100, round(km), round(km, -1))
  ifelse(is.na(km), "", ifelse(
    km < 1, "under 1 km",
    paste(formatC(rounded, format = "d", big.mark = ","), "km")
  ))
}

# Statuses that represent genuine extinction risk (used for the "threatened"
# summary metric), drawn from the package so the definition stays in one place.
#' @export
THREATENED_STATUS <- threatened_statuses()

# ---- Countries -------------------------------------------------------------

# Region ordering, west-to-east. Defined once here (the single source of truth);
# the sidebar filter and the cross-country comparison both import it, so their
# region groupings can never drift apart.
#' @export
CONTINENT_LEVELS <- c("South America", "North America", "Africa", "Asia", "Oceania")

# Country -> continent, taken straight from the package's authoritative country
# list (megadiverse_countries()), so the app never keeps a second, drift-prone
# copy of it.
#' @export
COUNTRY_CONTINENT <- local({
  m <- megadiverse_countries()
  setNames(m$continent, m$name)
})

# Where each of the 17 megadiverse countries carries its name on the map: a point
# (Leaflet lat/lng), the side of that point the name sits on, and a shift down
# in pixels. The sides and shifts keep the names apart on the world map.
# Continent lives in COUNTRY_CONTINENT, not here. Keys must match the `name`
# column of gbifexplorer::megadiverse_countries(); the stopifnot below fails
# loudly at startup if they ever drift, rather than silently dropping a country
# from the map or the comparison.
#
# `frame` (south, west, north, east) replaces the extent of the records where
# that extent would frame the country badly. The records from Alaska and Hawaii
# would otherwise shrink the mainland United States, which holds the rest.
#' @export
COUNTRY_META <- list(
  "Brazil"           = list(lat = -10.8, lng = -52.9,  side = "right",  dy = 14),
  "Colombia"         = list(lat = 4.6,   lng = -73.5,  side = "left",   dy = -16),
  "Ecuador"          = list(lat = -1.5,  lng = -78.4,  side = "left",   dy = 10),
  "Peru"             = list(lat = -9.2,  lng = -74.4,  side = "left",   dy = 36),
  "Venezuela"        = list(lat = 6.9,   lng = -66.3,  side = "right",  dy = -16),
  "Mexico"           = list(lat = 23.6,  lng = -102.5, side = "left",   dy = -6),
  "United States"    = list(lat = 39.5,  lng = -98.0,  side = "centre", dy = 0,
                            frame = c(24.5, -125, 49.5, -66.5)),
  "DR Congo"         = list(lat = -2.9,  lng = 23.6,   side = "centre", dy = 0),
  "South Africa"     = list(lat = -29.0, lng = 24.7,   side = "left",   dy = 6),
  "Madagascar"       = list(lat = -18.8, lng = 46.9,   side = "right",  dy = 0),
  "China"            = list(lat = 35.8,  lng = 104.2,  side = "centre", dy = 0),
  "India"            = list(lat = 22.4,  lng = 79.0,   side = "centre", dy = 0),
  "Indonesia"        = list(lat = -2.5,  lng = 118.0,  side = "left",   dy = 28),
  "Malaysia"         = list(lat = 4.2,   lng = 109.5,  side = "left",   dy = -4),
  "Philippines"      = list(lat = 12.5,  lng = 122.0,  side = "right",  dy = -10),
  "Papua New Guinea" = list(lat = -6.5,  lng = 145.5,  side = "right",  dy = 6),
  "Australia"        = list(lat = -25.0, lng = 134.0,  side = "centre", dy = 8)
)

# Guard against the app's map metadata and the package's country list drifting.
stopifnot(setequal(names(COUNTRY_META), names(COUNTRY_CONTINENT)))

# The most countries shown at once. Three keep the map quick to drag and the
# figures readable; 1 would switch off 'Keep' and leave one country at a time.
#' @export
MAX_COUNTRIES <- 3L

#' @export
# A country's name as it reads inside a sentence: 'in the Philippines'.
country_phrase <- function(country) {
  article <- country %in% c("DR Congo", "Philippines", "United States")
  ifelse(article, paste("the", country), country)
}

#' @export
# 'Brazil, Madagascar and Peru': names joined for a sentence.
join_names <- function(x) {
  if (length(x) < 2) return(paste(x, collapse = ""))
  paste(paste(x[-length(x)], collapse = ", "), "and", x[length(x)])
}

# ---- Taxonomic groups ------------------------------------------------------

# A distinct, legible colour per high-level group, used when colouring the map
# by taxon rather than by conservation status. Groups are separated in lightness
# as well as hue (e.g. dark Reptiles vs light Plants, bright Birds vs navy Fish)
# so adjacent dots stay distinguishable for colour-blind viewers; the legend
# always pairs each colour with its group name.
#' @export
TAXON_COLORS <- c(
  "Birds"      = "#3B7DD8",
  "Mammals"    = "#B5651D",
  "Reptiles"   = "#2E7D32",
  "Amphibians" = "#16A0A0",
  "Fish"       = "#1E4E79",
  "Insects"    = "#D98C2B",
  "Arachnids"  = "#8A6D3B",
  "Molluscs"   = "#9C6FB0",
  "Plants"     = "#9CCC65",
  "Fungi"      = "#C0556B",
  "Other"      = "#8895A0"
)

# ---- Brand palette ---------------------------------------------------------

# The core brand colours, mirrored in the SCSS theme. Exposed here so R-side
# graphics (ggplot timeline) match the CSS exactly.
#' @export
BRAND <- list(
  primary   = "#0E7C66", # deep emerald
  primary_d = "#0A5C4C",
  accent    = "#E8A33D", # warm amber
  ink       = "#1F2A37", # slate text
  muted     = "#5C6B77",
  paper     = "#F7F9F8",
  panel     = "#FFFFFF"
)
