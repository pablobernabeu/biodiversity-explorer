# timeline.R
#
# Observations over time, shown in a modal. The original version drew
# unreadable white-on-bar labels over a single day-resolution series; this
# aggregates by year across the sampled period, fills gap years with zeros for a
# continuous axis, and colours the bars with the focused species' conservation
# colour so the chart speaks the same visual language as the map. Several
# countries get one panel each, on the same scales.

box::use(
  data.table[CJ],
  ggplot2[
    aes,
    element_blank,
    element_line,
    element_text,
    expansion,
    facet_wrap,
    geom_col,
    geom_text,
    ggplot,
    labs,
    margin,
    scale_x_continuous,
    scale_y_continuous,
    theme,
    theme_minimal,
    vars
  ],
  shiny[NS, moduleServer, plotOutput, renderPlot, req],
)

box::use(
  app/logic/constants[BRAND, IUCN_COLORS, country_phrase, join_names],
)

#' @export
timeline_ui <- function(id) {
  ns <- NS(id)
  plotOutput(ns("timeline"), height = "auto")
}

# Observations per country and year, with zeros for the years without any, so
# that the axis is continuous and a country without matches keeps its panel.
#' @export
yearly_counts <- function(data, countries) {
  counts <- data[, list(observations = .N), by = list(country, year)]
  grid <- CJ(country = countries, year = seq(min(data$year), max(data$year)))
  counts <- counts[grid, on = c("country", "year")]
  counts[is.na(observations), observations := 0L]
  counts[]
}

#' @export
timeline_server <- function(id, filtered, focused, countries) {
  moduleServer(id, function(input, output, session) {
    output$timeline <- renderPlot({
      data <- filtered()
      focus <- focused()
      has_focus <- nzchar(focus)
      if (has_focus) data <- data[display_name == focus]

      req(nrow(data) > 0)

      counts <- yearly_counts(data, countries())

      bar_color <- if (has_focus) {
        unname(IUCN_COLORS[data$iucn_category[1]])
      } else {
        BRAND$primary
      }
      subtitle <- if (has_focus) {
        focus
      } else if (length(countries()) > 1) {
        "Each country on the same scale"
      } else {
        sprintf("%s observations in the current selection",
                format(nrow(data), big.mark = ","))
      }

      chart <- ggplot(counts, aes(x = year, y = observations)) +
        geom_col(fill = bar_color, width = 0.68, alpha = 0.92) +
        geom_text(
          aes(label = ifelse(observations > 0, observations, "")),
          vjust = -0.6, size = 4, color = BRAND$ink, fontface = "bold"
        ) +
        scale_x_continuous(breaks = unique(counts$year)) +
        scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
        labs(
          title = paste0("Observations over time: ", join_names(countries())),
          subtitle = subtitle,
          x = NULL, y = "Observations"
        ) +
        theme_minimal(base_size = 14) +
        theme(
          plot.title = element_text(face = "bold", size = 19, color = BRAND$ink),
          plot.subtitle = element_text(size = 13, color = BRAND$muted,
                                       margin = margin(b = 14)),
          axis.title.y = element_text(size = 12, color = BRAND$muted),
          axis.text = element_text(color = BRAND$muted),
          panel.grid.major.x = element_blank(),
          panel.grid.minor = element_blank(),
          panel.grid.major.y = element_line(color = "#E7ECEA"),
          strip.text = element_text(face = "bold", hjust = 0, color = BRAND$ink),
          plot.margin = margin(10, 16, 6, 10)
        )
      if (length(countries()) > 1) chart + facet_wrap(vars(country), ncol = 1) else chart
    }, height = function() {
      if (length(countries()) > 1) 110 + 170 * length(countries()) else 380
    }, alt = function() {
      data <- filtered()
      focus <- focused()
      has_focus <- nzchar(focus)
      if (has_focus) data <- data[display_name == focus]
      if (nrow(data) == 0) {
        return("Observation timeline: no observations to chart for this selection.")
      }
      each <- vapply(countries(), function(name) {
        counts <- data[country == name, list(observations = .N), by = year]
        if (nrow(counts) == 0) return(sprintf("%s: none.", name))
        peak <- counts[which.max(observations)]
        sprintf("%s: peak of %d in %d, %s in total.", name, peak$observations, peak$year,
                format(sum(counts$observations), big.mark = ","))
      }, character(1))
      sprintf(
        "Bar chart of observations per year in %s from %d to %d%s. %s",
        join_names(country_phrase(countries())), min(data$year), max(data$year),
        if (has_focus) paste0(" for ", focus) else "", paste(each, collapse = " ")
      )
    })
  })
}
