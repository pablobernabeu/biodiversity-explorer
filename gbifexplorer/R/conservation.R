#' IUCN Red List status levels
#'
#' Conservation-status labels ordered from least to most at risk, followed by
#' the "no assessment" categories. The last two are deliberately distinct:
#' `"Not Evaluated"` is IUCN's formal NE category (a species GBIF explicitly
#' reports as not yet assessed), whereas `"Not assessed"` means GBIF carries no
#' IUCN category for the species at all -- an honest "we don't know" rather than
#' a claimed assessment. `"Not assessed"` also replaces a category of Extinct
#' for a species observed alive in the decade before the build, since the
#' records then use the name more broadly than the Red List does. iNaturalist,
#' for example, files all Galapagos giant tortoises under *Chelonoidis niger*,
#' which the Red List reserves for the extinct Floreana tortoise. See
#' [build_sample()]'s per-species resolution.
#'
#' @return A character vector of status labels, in order of increasing risk.
#' @examples
#' iucn_status_levels()
#' @export
iucn_status_levels <- function() {
  c("Least Concern", "Near Threatened", "Vulnerable", "Endangered",
    "Critically Endangered", "Extinct in the Wild", "Extinct",
    "Data Deficient", "Not Evaluated", "Not assessed")
}

#' Threatened IUCN statuses
#'
#' The categories that represent genuine extinction risk (Vulnerable or worse).
#' Used to count "threatened" species in [summarise_selection()].
#'
#' @return A character vector of status labels.
#' @examples
#' threatened_statuses()
#' @export
threatened_statuses <- function() {
  c("Vulnerable", "Endangered", "Critically Endangered",
    "Extinct in the Wild", "Extinct")
}

# Map GBIF's IUCN enum codes to the labels above (internal). Includes NE so that
# an explicit "Not Evaluated" from GBIF is distinguished, upstream, from a
# species GBIF simply does not annotate at all (which curate() labels
# "Not assessed").
iucn_label_map <- function() {
  c(LC = "Least Concern", NT = "Near Threatened", VU = "Vulnerable",
    EN = "Endangered", CR = "Critically Endangered", EW = "Extinct in the Wild",
    EX = "Extinct", DD = "Data Deficient", NE = "Not Evaluated")
}
