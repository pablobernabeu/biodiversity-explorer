# summary.R
#
# Compact summary statistics for whatever the filters currently select. Pure
# presentation: it reacts to a single `filtered` data.table reactive.

box::use(
  shiny[NS, div, moduleServer, renderUI, tags, uiOutput],
)

box::use(
  app/logic/load_data[summarise_selection],
)

#' @export
summary_ui <- function(id) {
  ns <- NS(id)
  # A polite live region so screen-reader users hear the headline counts change
  # as they filter (the map itself is not perceivable to them).
  uiOutput(ns("stats"), role = "status", `aria-live` = "polite",
           `aria-label` = "Selection summary")
}

# One value box.
stat_box <- function(value, label, accent = FALSE) {
  tags$div(
    class = if (accent) "stat stat--accent" else "stat",
    tags$div(class = "stat__value", value),
    tags$div(class = "stat__label", label)
  )
}

#' @export
summary_server <- function(id, filtered) {
  moduleServer(id, function(input, output, session) {
    output$stats <- renderUI({
      s <- summarise_selection(filtered())

      if (s$observations == 0) {
        return(div(
          class = "empty-note",
          "No observations match the current filters. Try widening your selection."
        ))
      }

      year_span <- if (anyNA(s$years)) {
        "–"
      } else if (s$years[1] == s$years[2]) {
        as.character(s$years[1])
      } else {
        sprintf("%d–%d", s$years[1], s$years[2])
      }

      div(
        class = "stat-grid",
        stat_box(format(s$observations, big.mark = ","), "Observations"),
        stat_box(s$species, "Species"),
        stat_box(s$threatened, "Threatened", accent = TRUE),
        stat_box(year_span, "Years")
      )
    })
  })
}
