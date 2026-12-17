# create_country_shapes.R
#
# Build app/static/data/country-shapes.json, which lets the map tell which
# country a click falls in. The outlines come from Natural Earth (public domain,
# 1:50m, version 5.1.2) and are simplified, because the browser only tests
# points against them and never draws them.
#
# Run once, offline, with the source file's path or with none to download it:
#
#   Rscript app/logic/create_country_shapes.R [ne_50m_admin_0_countries.geojson]

box::use(
  jsonlite[fromJSON, write_json],
  stats[setNames],
  utils[download.file],
)

box::use(
  app/logic/constants[COUNTRY_META],
)

SOURCE_URL <- paste0(
  "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/",
  "geojson/ne_50m_admin_0_countries.geojson"
)
OUT_FILE <- "app/static/data/country-shapes.json"

# Largest distance (degrees) that simplification may move a line. At zoom 6,
# the closest a whole country is framed, this is about two pixels.
TOLERANCE <- 0.04
# Islands smaller than this (degrees) are dropped.
MIN_SIZE <- 0.04

# The app's names that Natural Earth spells differently.
SOURCE_NAMES <- c("DR Congo" = "Democratic Republic of the Congo",
                  "United States" = "United States of America")

# Distance from each point to the segment between `a` and `b`.
segment_distance <- function(points, a, b) {
  d <- b - a
  len2 <- sum(d^2)
  t <- if (len2 == 0) 0 else ((points[, 1] - a[1]) * d[1] + (points[, 2] - a[2]) * d[2]) / len2
  t <- pmin(1, pmax(0, t))
  sqrt((points[, 1] - a[1] - t * d[1])^2 + (points[, 2] - a[2] - t * d[2])^2)
}

# Douglas-Peucker line simplification.
simplify <- function(points) {
  n <- nrow(points)
  if (n < 3) return(points)
  dist <- segment_distance(points, points[1, ], points[n, ])
  far <- which.max(dist)
  if (dist[far] <= TOLERANCE) return(points[c(1, n), , drop = FALSE])
  left <- simplify(points[1:far, , drop = FALSE])
  rbind(left[-nrow(left), , drop = FALSE], simplify(points[far:n, , drop = FALSE]))
}

# One ring as c(lng, lat, lng, lat, ...), or NULL when it is too small to click.
# A ring starts and ends at one point, so it is simplified as two lines.
flatten_ring <- function(ring) {
  points <- do.call(rbind, lapply(ring, as.numeric))
  if (all(apply(points, 2, function(v) diff(range(v))) < MIN_SIZE)) return(NULL)
  half <- which.max(segment_distance(points, points[1, ], points[1, ]))
  first <- simplify(points[1:half, , drop = FALSE])
  points <- rbind(first[-nrow(first), , drop = FALSE],
                  simplify(points[half:nrow(points), , drop = FALSE]))
  points <- round(points, 2)
  points <- points[c(TRUE, rowSums(abs(diff(points))) > 0), , drop = FALSE]
  if (nrow(points) < 4) return(NULL)
  as.vector(t(points))
}

# All rings of a country. Holes need no mark, because a point inside a hole is
# inside an even number of rings.
country_rings <- function(feature) {
  polygons <- feature$geometry$coordinates
  if (feature$geometry$type == "Polygon") polygons <- list(polygons)
  rings <- lapply(unlist(polygons, recursive = FALSE), flatten_ring)
  rings[lengths(rings) > 0]
}

source_file <- commandArgs(trailingOnly = TRUE)[1]
if (is.na(source_file)) {
  source_file <- tempfile(fileext = ".geojson")
  download.file(SOURCE_URL, source_file, mode = "wb")
}
features <- fromJSON(source_file, simplifyVector = FALSE)$features
admin <- vapply(features, function(f) f$properties$ADMIN, character(1))

countries <- names(COUNTRY_META)
wanted <- ifelse(countries %in% names(SOURCE_NAMES), SOURCE_NAMES[countries], countries)
stopifnot(all(wanted %in% admin))

shapes <- setNames(lapply(features[match(wanted, admin)], country_rings), countries)
dir.create(dirname(OUT_FILE), showWarnings = FALSE)
write_json(shapes, OUT_FILE, digits = 2)
message(sprintf("%s: %d countries, %d rings, %.0f KB", OUT_FILE, length(shapes),
                sum(lengths(shapes)), file.size(OUT_FILE) / 1024))
