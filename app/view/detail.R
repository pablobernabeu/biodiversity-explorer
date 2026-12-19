# detail.R
#
# The focused-species card. Hidden until the user picks a species, then it
# fades in (top-right) with a photo, conservation badge, taxonomy and the
# number of times the species was observed in each country shown. Buttons at
# its top step to the species before and after it in the 'Focus on a species'
# list. The browser takes those steps (app/js/card.js), as a pick in the list.

box::use(
  shiny[HTML, NS, div, icon, moduleServer, reactive, renderUI, span, tags, uiOutput],
)

box::use(
  app/logic/constants[
    IUCN_COLORS,
    country_phrase,
    format_uncertainty,
    humanize_basis,
    status_label
  ],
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

# '12 observations in Peru', or '12 observations in Peru, 47 in Brazil'.
# Counts come from `shown`, so they agree with the map.
#' @export
count_line <- function(shown, countries) {
  n <- vapply(countries, function(name) sum(shown$country == name), integer(1))
  each <- sprintf("%s in %s", format(n, big.mark = ",", trim = TRUE), country_phrase(countries))
  each[1] <- sub(" in ", if (n[1] == 1) " observation in " else " observations in ", each[1])
  paste(each, collapse = ", ")
}

# The buttons that step to the species before and after `focus` in `choices`,
# the list's order, with its place in that list. A species alone in the list has
# none. A button at either end of the list is disabled, so that the other stays
# where it is.
#' @export
species_pager <- function(focus, choices) {
  at <- match(focus, choices)
  if (is.na(at) || length(choices) < 2) return(NULL)
  step <- function(direction, target, label, arrow) {
    tags$button(
      type = "button", class = "card-pager__step", `data-step` = direction,
      `aria-label` = if (is.null(target)) label else paste0(label, ": ", target),
      title = target, disabled = if (is.null(target)) NA,
      icon(arrow, `aria-hidden` = "true")
    )
  }
  div(
    class = "card-pager", role = "group", `aria-label` = "Species in the list",
    step("prev", if (at > 1) choices[at - 1], "Previous species", "chevron-left"),
    span(class = "card-pager__count",
         sprintf("%d of %d species", at, length(choices))),
    step("next", if (at < length(choices)) choices[at + 1], "Next species", "chevron-right")
  )
}

# `choices` gives the species in the order of the 'Focus on a species' list.
#' @export
detail_server <- function(id, data, filtered, focused, countries,
                          choices = reactive(character(0))) {
  moduleServer(id, function(input, output, session) {
    output$card <- renderUI({
      focus <- focused()
      if (!nzchar(focus)) return(NULL)

      rows <- data[country %in% countries() & display_name == focus]
      if (nrow(rows) == 0) return(NULL)
      record <- rows[1]
      shown <- filtered()[display_name == focus]

      common <- common_name(record)
      status_color <- unname(IUCN_COLORS[record$iucn_category])
      credit <- credit_line(record$image_url, record$image_creator, record$image_license)

      div(
        # It takes the keyboard focus when clicked, so that the arrow keys then
        # step through the species.
        class = "focus-card glass", tabindex = "-1",
        species_pager(focus, choices()),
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
            span(count_line(shown, sort(unique(rows$country)))),
            # Record type + coordinate precision describe one record, so they
            # show only when the species has just one, and when the database
            # carries them.
            if (nrow(shown) == 1 && "coordinate_uncertainty" %in% names(shown)) {
              span(
                tags$b(humanize_basis(shown$basis_of_record)), " · ",
                format_uncertainty(shown$coordinate_uncertainty)
              )
            }
          )
        )
      )
    })
  })
}
