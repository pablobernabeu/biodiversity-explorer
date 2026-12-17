# compare.R
#
# A cross-country comparison that counts species, where GBIF's Red List charts
# count records: for every country, how the species sampled for it split across
# IUCN Red List categories.
# Countries are grouped by region (a stable, non-arbitrary ordering) and the
# viewer can narrow to any subset. The framing is explicit that the shares
# describe this curated sample, not true national prevalence. Shown in a modal.

box::use(
  ggplot2[
    aes,
    element_blank,
    element_line,
    element_text,
    facet_grid,
    geom_col,
    ggplot,
    guide_legend,
    guides,
    labs,
    margin,
    scale_fill_manual,
    scale_x_continuous,
    scale_y_discrete,
    theme,
    theme_minimal,
    vars
  ],
  grid[unit],
  shiny[
    NS,
    div,
    moduleServer,
    plotOutput,
    radioButtons,
    reactive,
    renderPlot,
    req,
    selectizeInput,
    tagList
  ],
)

box::use(
  app/logic/constants[
    BRAND,
    CONTINENT_LEVELS,
    COUNTRY_CONTINENT,
    IUCN_COLORS,
    IUCN_STATUS,
    status_label
  ],
  app/logic/load_data[conservation_by_country],
)

# Country-picker choices, grouped into per-region optgroups, alphabetical within.
# Region order and country -> continent both come from the shared constants, so
# this view and the sidebar filter group countries identically.
COUNTRY_CHOICES <- lapply(CONTINENT_LEVELS, function(cont) {
  sort(names(COUNTRY_CONTINENT)[COUNTRY_CONTINENT == cont])
})
names(COUNTRY_CHOICES) <- CONTINENT_LEVELS

# Minimum plot width (px) for each legend column count. The status legend has
# ten entries, so a single fixed layout is clipped in narrower modals. These are
# measured legend widths plus headroom for wider server fonts and plot margins.
LEGEND_MIN_WIDTH <- c(`5` = 880, `4` = 715, `3` = 595, `2` = 460)

# Legend columns that fit a plot `width` (px); five when the width is unknown.
#' @export
legend_columns <- function(width) {
  if (!is.numeric(width) || length(width) != 1 || is.na(width)) return(5L)
  fits <- names(LEGEND_MIN_WIDTH)[width >= LEGEND_MIN_WIDTH]
  if (length(fits) > 0) as.integer(fits[1]) else 1L
}

# Wrap `text` to fit `width` px at about `char_px` px per character, so long
# titles break onto extra lines in narrow modals instead of being clipped.
# Explicit line breaks are kept; an unknown width leaves the text unchanged.
#' @export
wrap_to_width <- function(text, width, char_px) {
  if (!is.numeric(width) || length(width) != 1 || is.na(width)) return(text)
  chars <- max(20, floor(width / char_px))
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  wrapped <- vapply(lines, function(line) {
    paste(strwrap(line, width = chars), collapse = "\n")
  }, character(1))
  paste(wrapped, collapse = "\n")
}

#' @export
# `selected` gives the countries to start with; none means all of them.
compare_ui <- function(id, selected = NULL) {
  ns <- NS(id)
  tagList(
    div(class = "section-label", "Countries to compare"),
    selectizeInput(
      ns("countries"),
      label = NULL,
      choices = COUNTRY_CHOICES,
      selected = selected,
      multiple = TRUE,
      width = "100%",
      options = list(
        placeholder = sprintf("All %d megadiverse countries — type to narrow",
                              length(COUNTRY_CONTINENT)),
        plugins = list("remove_button")
      )
    ),
    div(
      class = "compare-basis",
      radioButtons(
        ns("share_basis"), label = NULL, inline = TRUE, selected = "species",
        choices = c("Share of species" = "species",
                    "Share of observations" = "observations")
      )
    ),
    plotOutput(ns("plot"), height = "auto")
  )
}

#' @export
compare_server <- function(id, data) {
  moduleServer(id, function(input, output, session) {

    # The occurrences in scope: the explicit country picks, or all when empty.
    # The sidebar's taxon-group and year-range filters are already applied
    # upstream in `data`.
    selected_observations <- reactive({
      observations <- data()
      picks <- input$countries
      if (length(picks) > 0) observations <- observations[country %in% picks]
      observations
    })

    # The plot's current rendered width (px), and the legend columns that fit it.
    plot_width <- function() {
      session$clientData[[paste0("output_", session$ns("plot"), "_width")]]
    }
    legend_cols <- function() legend_columns(plot_width())

    output$plot <- renderPlot(
      {
        observations <- selected_observations()
        req(nrow(observations) > 0)

        by_obs <- identical(input$share_basis, "observations")
        # Usable text width inside the plot margins.
        text_width <- plot_width() - 24

        shares <- as.data.frame(conservation_by_country(observations))
        shares$continent <- factor(COUNTRY_CONTINENT[shares$country],
                                   levels = CONTINENT_LEVELS)
        shares$share <- if (by_obs) shares$observation_share else shares$species_share

        # Honest denominators: label each country with the sample size behind its
        # bar, so a share read off a single species is not mistaken for a
        # well-sampled one.
        denom <- if (by_obs) shares$observations_total else shares$species_total
        count_by_country <- tapply(denom, shares$country, function(v) v[1])
        unit_word <- if (by_obs) "obs" else "spp"
        y_label <- function(cty) {
          sprintf("%s  (%s %s)", cty, count_by_country[cty], unit_word)
        }

        # Countries run alphabetically within each region (an objective order, and
        # one that avoids implying any cross-country ranking of threat). `rev` so
        # that A reads at the top of each facet, since ggplot draws the first
        # factor level at the bottom.
        shares$country <- factor(shares$country,
                                 levels = rev(sort(unique(shares$country))))
        shares$iucn_category <- factor(shares$iucn_category, levels = rev(IUCN_STATUS))

        ggplot(shares, aes(x = share, y = country, fill = iucn_category)) +
          # `show.legend = TRUE` keeps the key glyphs of statuses absent from the
          # selection, which `drop = FALSE` lists but ggplot2 would leave blank.
          geom_col(width = 0.74, show.legend = TRUE) +
          facet_grid(rows = vars(continent), scales = "free_y", space = "free_y",
                     switch = "y") +
          scale_fill_manual(values = IUCN_COLORS, breaks = IUCN_STATUS,
                            labels = status_label, drop = FALSE) +
          guides(fill = guide_legend(ncol = legend_cols(), byrow = TRUE)) +
          scale_x_continuous(
            labels = function(x) paste0(round(x * 100), "%"),
            expand = c(0, 0)
          ) +
          scale_y_discrete(labels = y_label) +
          labs(
            title = wrap_to_width(
              "Conservation status of sampled species, by country", text_width, 11
            ),
            subtitle = wrap_to_width(
              sprintf(
                paste("Share of each country's sampled %s across IUCN Red List",
                      "categories, by region"),
                if (by_obs) "observations" else "species"
              ),
              text_width, 7
            ),
            caption = wrap_to_width(
              paste0(
                "Curated GBIF sample with per-country quotas; each country is ",
                "labelled with its sample size (n).\n",
                "Shares describe this sample, not true national prevalence ",
                "(a thin segment may be a single species)."
              ),
              text_width, 5.5
            ),
            x = NULL, y = NULL, fill = NULL
          ) +
          theme_minimal(base_size = 13) +
          theme(
            plot.title = element_text(face = "bold", size = 18, color = BRAND$ink),
            plot.subtitle = element_text(size = 12, color = BRAND$muted,
                                         margin = margin(b = 10)),
            plot.caption = element_text(size = 9.5, color = BRAND$muted, hjust = 0,
                                        margin = margin(t = 10)),
            axis.text.y = element_text(color = BRAND$ink, size = 10.5),
            axis.text.x = element_text(color = BRAND$muted),
            strip.placement = "outside",
            strip.text.y.left = element_text(angle = 0, hjust = 1, face = "bold",
                                             size = 10, color = BRAND$primary_d),
            panel.spacing.y = unit(6, "pt"),
            panel.grid.major.y = element_blank(),
            panel.grid.minor = element_blank(),
            panel.grid.major.x = element_line(color = "#E7ECEA"),
            # Align the titles, caption and legend to the whole plot rather than
            # the panel, which the long country labels push to the right.
            plot.title.position = "plot",
            plot.caption.position = "plot",
            legend.location = "plot",
            legend.position = "bottom",
            legend.text = element_text(size = 10),
            legend.box.margin = margin(t = 2),
            plot.margin = margin(10, 16, 4, 8)
          )
      },
      # Keep bar thickness steady as the country set shrinks or grows, and add
      # room for each legend row beyond the two of the widest layout.
      height = function() {
        n <- length(unique(selected_observations()$country))
        legend_rows <- ceiling(length(IUCN_STATUS) / legend_cols())
        max(240L, as.integer(130 + 24 * max(n, 1L) + 24 * (legend_rows - 2)))
      },
      alt = function() {
        observations <- selected_observations()
        if (nrow(observations) == 0) {
          return("Cross-country conservation comparison: no data for this selection.")
        }
        n <- length(unique(observations$country))
        by_obs <- identical(input$share_basis, "observations")
        sprintf(
          paste(
            "Stacked bar chart comparing %d megadiverse countries by the share of",
            "each country's sampled %s across IUCN Red List categories, grouped by",
            "region. The Browse observations table lists the underlying records."
          ),
          n, if (by_obs) "observations" else "species"
        )
      }
    )
  })
}
