# load_data.R
#
# Data-access layer for the app. The reusable logic now lives in the
# {gbifexplorer} package; this module simply re-exports it under the names the
# view modules expect and adds the one app-specific helper (locating the
# bundled database).

# Re-export the pure data helpers from the package. {box.linters} does not
# recognise `#' @export` re-exports and would report these imports as unused.
# nolint start: box_unused_attached_pkg_fun_linter.
#' @export
box::use(
  gbifexplorer[
    conservation_by_country, filter_observations, load_meta, summarise_selection
  ],
)
# nolint end

box::use(
  gbifexplorer[load_occurrences],
)

#' Load the bundled occurrence sample (alias of gbifexplorer::load_occurrences).
#' @export
load_biodiversity_data <- load_occurrences

#' Resolve the bundled database path regardless of the working directory.
#'
#' The app launches from the project root, but `rhino::test_r()` runs tests from
#' `tests/testthat/`. This finds the database in either case.
#'
#' @return A path to the bundled SQLite database.
#' @export
default_db_path <- function() {
  rel <- file.path("app", "logic", "data", "biodiversity.db")
  if (file.exists(rel)) return(rel)
  up <- file.path("..", "..", rel) # from tests/testthat back to the root
  if (file.exists(up)) return(up)
  rel
}
