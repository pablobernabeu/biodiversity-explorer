# summary.R
#
# Compact summary statistics for whatever the filters currently select: value
# boxes for one country, or a small table with a row for each of several. The
# sample is capped in every country, so a total over countries would mean little
# and none is given.

box::use(
  shiny[NS, div, moduleServer, outputOptions, renderUI, tagList, tags, uiOutput],
)

box::use(
  app/logic/load_data[summarise_selection],
)

#' @export
summary_ui <- function(id) {
  ns <- NS(id)
  # The country bar announces the headline counts as they change, because this
  # panel can be closed. One live region keeps them from being read out twice.
  uiOutput(ns("stats"), role = "group", `aria-label` = "Selection summary")
}

# One value box.
stat_box <- function(value, label, accent = FALSE) {
  tags$div(
    class = if (accent) "stat stat--accent" else "stat",
    tags$div(class = "stat__value", value),
    tags$div(class = "stat__label", label)
  )
}

# One row per country, zeros included, so that a country the filters leave empty
# is not mistaken for one that is missing.
summary_table <- function(data, countries) {
  rows <- lapply(countries, function(name) {
    s <- summarise_selection(data[country == name])
    tags$tr(
      tags$th(scope = "row", name),
      tags$td(format(s$observations, big.mark = ",")),
      tags$td(s$species),
      tags$td(s$threatened)
    )
  })
  tagList(
    tags$table(
      class = "stat-table",
      tags$thead(tags$tr(lapply(
        c("Country", "Observations", "Species", "Threatened"),
        function(label) tags$th(scope = "col", label)
      ))),
      tags$tbody(rows)
    ),
    div(class = "hint", paste(
      "Each country's sample is capped, so more dots do not mean more",
      "biodiversity."
    ))
  )
}

#' @export
summary_server <- function(id, filtered, countries) {
  moduleServer(id, function(input, output, session) {
    output$stats <- renderUI({
      data <- filtered()
      s <- summarise_selection(data)

      if (s$observations == 0) {
        return(div(
          class = "empty-note",
          "No observations match the current filters. Try widening your selection."
        ))
      }
      if (length(countries()) > 1) return(summary_table(data, countries()))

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
    # The panel starts closed on phones, and the figures should be ready when it
    # opens.
    outputOptions(output, "stats", suspendWhenHidden = FALSE)
  })
}
