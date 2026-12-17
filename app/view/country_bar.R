# country_bar.R
#
# The bar above the map: which countries are on the map, and the buttons that
# keep, remove or bring back a country. app/js/bar.js draws the buttons, because
# the browser holds the choice of countries (see app/js/selection.js). This
# module gives it what it needs to know about each country, and adds a line of
# text that says what is shown. Screen readers announce that line.

box::use(
  htmltools[HTML],
  jsonlite[toJSON],
  shiny[
    NS,
    actionButton,
    debounce,
    div,
    moduleServer,
    observeEvent,
    reactive,
    renderUI,
    span,
    tagList,
    tags,
    uiOutput
  ],
)

box::use(
  app/logic/constants[COUNTRY_META, country_phrase, join_names],
)

#' @export
# The box (south, west, north, east) that holds a set of records.
extent <- function(rows) {
  c(min(rows$latitude), min(rows$longitude), max(rows$latitude), max(rows$longitude))
}

# What the browser needs to know about each country in the data.
country_details <- function(data) {
  lapply(sort(unique(data$country)), function(name) {
    meta <- COUNTRY_META[[name]]
    list(
      name = name, phrase = country_phrase(name),
      lat = meta$lat, lng = meta$lng, side = meta$side, dy = meta$dy,
      bounds = if (is.null(meta$frame)) extent(data[country == name]) else meta$frame
    )
  })
}

#' @export
country_bar_ui <- function(id) {
  ns <- NS(id)
  tags$section(
    class = "country-bar", `aria-label` = "Countries on the map",
    div(class = "country-bar__buttons"),
    div(class = "country-bar__note", role = "status", `aria-live` = "polite"),
    uiOutput(ns("status"), class = "country-bar__status", role = "status",
             `aria-live` = "polite")
  )
}

#' @export
# Starts the browser side of the app. It goes at the end of the page, because it
# needs the bar, the panels and the country list in place.
start_script <- function(data) {
  config <- list(countries = country_details(data),
                 shapes = "static/data/country-shapes.json")
  tags$script(HTML(sprintf("App.start(%s);", toJSON(config, auto_unbox = TRUE, digits = 4))))
}

#' @export
# 'Showing Peru: 1,004 observations of 35 species.', or each country's count.
describe_shown <- function(data, countries) {
  count <- function(name) format(sum(data$country == name), big.mark = ",")
  if (length(countries) == 1) {
    return(sprintf("Showing %s: %s observations of %d species.", country_phrase(countries),
                   count(countries), length(unique(data$display_name))))
  }
  each <- vapply(countries, function(name) {
    sprintf("%s (%s observations)", country_phrase(name), count(name))
  }, character(1))
  sprintf("Showing %s.", join_names(each))
}

#' @export
country_bar_server <- function(id, filtered, countries, lost_focus, clear_filters) {
  moduleServer(id, function(input, output, session) {
    # One change of country reaches the server in steps (the country, then the
    # lists that depend on it). Waiting for them gives one announcement.
    shown <- debounce(reactive(list(
      data = filtered(), countries = countries(), lost = lost_focus()
    )), 300)

    output$status <- renderUI({
      data <- shown()$data
      names <- shown()$countries
      lost <- shown()$lost
      empty <- setdiff(names, data$country)
      tagList(
        if (nrow(data) > 0) span(class = "visually-hidden", describe_shown(data, names)),
        if (length(empty) > 0) {
          div(
            class = "country-bar__message glass",
            sprintf("No records in %s match your filters.",
                    join_names(country_phrase(empty))),
            actionButton(session$ns("clear"), "Clear filters", class = "btn-link")
          )
        },
        if (!is.null(lost)) {
          div(
            class = "country-bar__message glass",
            sprintf("%s has no records in %s, so the focus was cleared.",
                    lost, join_names(country_phrase(names))),
            actionButton(session$ns("dismiss"), "Dismiss", class = "btn-link")
          )
        }
      )
    })

    observeEvent(input$clear, clear_filters())
    observeEvent(input$dismiss, lost_focus(NULL))
  })
}
