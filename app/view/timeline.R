# timeline.R
#
# Observations over time, shown in a modal. The original version drew
# unreadable white-on-bar labels over a single day-resolution series; this
# aggregates by year across the sampled period, fills gap years with zeros for a
# continuous axis, and colours the bars with the focused species' conservation
# colour so the chart speaks the same visual language as the map.

box::use(
  data.table[data.table],
  ggplot2[
    aes,
    element_blank,
    element_line,
    element_text,
    expansion,
    geom_col,
    geom_text,
    ggplot,
    labs,
    margin,
    scale_x_continuous,
    scale_y_continuous,
    theme,
    theme_minimal
  ],
  shiny[NS, moduleServer, plotOutput, renderPlot, req],
)

box::use(
  app/logic/constants[BRAND, IUCN_COLORS],
)

#' @export
timeline_ui <- function(id) {
  ns <- NS(id)
  plotOutput(ns("timeline"), height = 380)
}

#' @export
timeline_server <- function(id, filtered, focused) {
  moduleServer(id, function(input, output, session) {
    output$timeline <- renderPlot({
      data <- filtered()
      focus <- focused()
      has_focus <- !is.null(focus) && nzchar(focus)
      if (has_focus) data <- data[display_name == focus]

      req(nrow(data) > 0)

      # Aggregate by year, filling missing years with zero for a clean axis.
      counts <- data[, list(observations = .N), by = year]
      span   <- seq(min(data$year), max(data$year))
      counts <- counts[data.table(year = span), on = "year"]
      counts[is.na(observations), observations := 0L]

      bar_color <- if (has_focus) {
        unname(IUCN_COLORS[data$iucn_category[1]])
      } else {
        BRAND$primary
      }
      subtitle <- if (has_focus) {
        focus
      } else {
        sprintf("%s observations across the current selection",
                format(nrow(data), big.mark = ","))
      }

      ggplot(counts, aes(x = year, y = observations)) +
        geom_col(fill = bar_color, width = 0.68, alpha = 0.92) +
        geom_text(
          aes(label = ifelse(observations > 0, observations, "")),
          vjust = -0.6, size = 4, color = BRAND$ink, fontface = "bold"
        ) +
        scale_x_continuous(breaks = span) +
        scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
        labs(
          title = "Observations over time",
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
          plot.margin = margin(10, 16, 6, 10)
        )
    }, alt = function() {
      data <- filtered()
      focus <- focused()
      has_focus <- !is.null(focus) && nzchar(focus)
      if (has_focus) data <- data[display_name == focus]
      if (nrow(data) == 0) {
        return("Observation timeline: no observations to chart for this selection.")
      }
      counts <- data[, list(observations = .N), by = year]
      peak <- counts[which.max(observations)]
      sprintf(
        "Bar chart of observations per year from %d to %d%s. Peak of %d in %d; %s in total.",
        min(data$year), max(data$year),
        if (has_focus) paste0(" for ", focus) else " for the current selection",
        peak$observations, peak$year, format(nrow(data), big.mark = ",")
      )
    })
  })
}
