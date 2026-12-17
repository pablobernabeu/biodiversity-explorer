# detail.R
#
# The focused-species card. Hidden until the user picks a species, then it
# fades in (top-right) with a photo, conservation badge, taxonomy and the
# number of times the species was observed in the selected country.

box::use(
  shiny[HTML, NS, div, moduleServer, renderUI, span, tags, uiOutput],
)

box::use(
  app/logic/constants[IUCN_COLORS, format_uncertainty, humanize_basis, status_label],
  app/view/photo[has_photo, photo_html],
)

#' @export
detail_ui <- function(id) {
  ns <- NS(id)
  uiOutput(ns("card"))
}

# Prefer the common name, falling back to the scientific name.
common_name <- function(record) {
  if (is.na(record$vernacular_name) || !nzchar(record$vernacular_name)) {
    record$scientific_name
  } else {
    record$vernacular_name
  }
}

# Photo attribution line (creator + licence) with graceful fallbacks.
credit_line <- function(url, creator, license) {
  if (!has_photo(url)) return("No photo available")
  who <- if (is.na(creator) || !nzchar(creator)) "unknown" else creator
  lic <- if (is.na(license) || !nzchar(license)) "see source" else license
  sprintf("Photo © %s · %s", who, lic)
}

#' @export
detail_server <- function(id, data, focused, selected_country) {
  moduleServer(id, function(input, output, session) {
    output$card <- renderUI({
      focus <- focused()
      if (is.null(focus) || !nzchar(focus)) return(NULL)

      rows <- data[country == selected_country() & display_name == focus]
      if (nrow(rows) == 0) return(NULL)
      record <- rows[1]

      common <- common_name(record)
      status_color <- unname(IUCN_COLORS[record$iucn_category])
      credit <- credit_line(record$image_url, record$image_creator, record$image_license)

      div(
        class = "focus-card glass",
        # An older database has no flag, and the photo is then shown as it is.
        # An older gbifexplorer reads the flag as 0 or 1.
        HTML(photo_html(
          record$image_url, record$scientific_name, isTRUE(as.logical(record$image_shows_dead)),
          card = "focus-card", link_class = "focus-card__photolink",
          img_class = "focus-card__photo"
        )),
        div(
          class = "focus-card__body",
          div(class = "focus-card__credit", credit),
          div(class = "focus-card__common", common),
          div(class = "focus-card__sci", record$scientific_name),
          span(
            class = "status-badge",
            span(class = "status-badge__dot",
                 style = sprintf("background:%s;", status_color)),
            status_label(record$iucn_category)
          ),
          div(
            class = "focus-card__meta",
            span(tags$b(record$taxon_group), " group"),
            span(tags$b(record$taxon_family), " family"),
            span(tags$b(nrow(rows)), " observations here"),
            # Record type + coordinate precision, when the database carries them.
            if ("coordinate_uncertainty" %in% names(record)) {
              span(
                tags$b(humanize_basis(record$basis_of_record)), " · ",
                format_uncertainty(record$coordinate_uncertainty)
              )
            }
          )
        )
      )
    })
  })
}
