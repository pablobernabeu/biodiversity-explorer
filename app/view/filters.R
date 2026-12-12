# filters.R
#
# The control panel. Exposes four composable filters -- country, taxon group,
# conservation status and a species focus -- and returns them as reactives for
# the rest of the app to consume. Group/status/species choices update reactively
# so the user is only ever offered options that exist for the current selection.

box::use(
  shiny[
    NS,
    div,
    isolate,
    moduleServer,
    observe,
    observeEvent,
    parseQueryString,
    reactive,
    reactiveVal,
    req,
    selectInput,
    selectizeInput,
    sliderInput,
    tagList,
    updateSelectInput,
    updateSelectizeInput,
    updateSliderInput
  ],
)

box::use(
  app/logic/constants[CONTINENT_LEVELS, COUNTRY_CONTINENT, IUCN_STATUS],
  app/logic/load_data[filter_observations],
)

# Group the countries into regions (an objective, geographic ordering), each
# region alphabetised. Region order and country -> continent come from the shared
# constants so this dropdown and the comparison group countries identically.
country_choices_by_region <- function(countries) {
  choices <- lapply(CONTINENT_LEVELS, function(region) {
    sort(intersect(countries, names(COUNTRY_CONTINENT)[COUNTRY_CONTINENT == region]))
  })
  names(choices) <- CONTINENT_LEVELS
  choices[lengths(choices) > 0]
}

#' @export
filters_ui <- function(id, data) {
  ns <- NS(id)
  countries <- sort(unique(data$country))
  # Default to Madagascar: a compact island with a vivid conservation story.
  default_country <- if ("Madagascar" %in% countries) "Madagascar" else countries[1]
  year_range <- range(data$year)

  # Real <label>s (not decorative divs) so every control has a programmatic name
  # for screen readers; styled to read like the old section labels.
  tagList(
    selectInput(
      ns("country"),
      label = "Country",
      choices = country_choices_by_region(countries),
      selected = default_country,
      width = "100%"
    ),
    selectizeInput(
      ns("groups"),
      label = "Taxonomic group",
      choices = NULL,
      multiple = TRUE,
      width = "100%",
      options = list(placeholder = "All groups")
    ),
    selectizeInput(
      ns("status"),
      label = "Conservation status",
      choices = NULL,
      multiple = TRUE,
      width = "100%",
      options = list(placeholder = "All statuses")
    ),
    sliderInput(
      ns("years"),
      label = "Years",
      min = year_range[1], max = year_range[2],
      value = year_range, step = 1, sep = "",
      width = "100%"
    ),
    selectizeInput(
      ns("species"),
      label = "Focus on a species",
      choices = NULL,
      multiple = FALSE,
      width = "100%",
      options = list(placeholder = "Search a species…")
    ),
    div(
      class = "hint",
      paste(
        "Focus a species to highlight it on the map and narrow the timeline to",
        "it. Dot colour shows IUCN Red List status (see the legend, lower right)."
      )
    )
  )
}

#' @export
filters_server <- function(id, data) {
  moduleServer(id, function(input, output, session) {
    # ---- Restore state from the URL (?country=&groups=&status=&species=) -----
    # `restore` holds the saved values until they have all been applied at the
    # target country; the choice-pruning observer below consults it so the
    # asynchronous selectize updates don't drop the saved sub-filters.
    saved <- parseQueryString(isolate(session$clientData$url_search))
    restore <- reactiveVal(if (length(saved)) saved else NULL)
    split_csv <- function(x) {
      if (is.null(x) || !nzchar(x)) character(0) else strsplit(x, ",", fixed = TRUE)[[1]]
    }
    default_country <- isolate(input$country)
    target_country <- if (!is.null(saved$country) && saved$country %in% data$country) {
      saved$country
    } else {
      default_country
    }
    if (!identical(default_country, target_country)) {
      updateSelectInput(session, "country", selected = target_country)
    }

    # Restore a saved year range (?years=from,to) when it is well-formed and
    # within the data's bounds; the slider otherwise keeps its full-range
    # default. Years are independent of the country, so they restore directly
    # here rather than through the choice-pruning observer below.
    if (!is.null(saved$years)) {
      yrs <- suppressWarnings(as.integer(split_csv(saved$years)))
      year_bounds <- range(data$year)
      years_valid <- length(yrs) == 2 && all(!is.na(yrs)) && yrs[1] <= yrs[2] &&
        yrs[1] >= year_bounds[1] && yrs[2] <= year_bounds[2]
      if (years_valid) {
        updateSliderInput(session, "years", value = yrs)
      }
    }

    selected_country <- reactive(req(input$country))
    selected_groups  <- reactive(input$groups)
    selected_status  <- reactive(input$status)
    selected_years   <- reactive(input$years)
    selected_species <- reactive(input$species)

    # When the country changes, offer only the groups and statuses that occur
    # there, preserving the current selection (or, once, the URL-saved values
    # when the target country is reached). Restoration is completed here — groups,
    # statuses and the focused species are all seeded before `restore` is cleared.
    observeEvent(selected_country(), {
      country_data <- data[country == selected_country()]
      s <- isolate(restore())
      restoring <- !is.null(s) && identical(selected_country(), target_country)

      groups <- sort(unique(country_data$taxon_group))
      sel_groups <- if (restoring) {
        intersect(split_csv(s$groups), groups)
      } else {
        intersect(isolate(input$groups), groups)
      }
      updateSelectizeInput(session, "groups", choices = groups, selected = sel_groups)

      # Order statuses by Red List severity, not alphabetically.
      statuses <- intersect(IUCN_STATUS, unique(country_data$iucn_category))
      sel_status <- if (restoring) {
        intersect(split_csv(s$status), statuses)
      } else {
        intersect(isolate(input$status), statuses)
      }
      updateSelectizeInput(session, "status", choices = statuses, selected = sel_status)

      if (restoring) {
        sub <- filter_observations(country_data, groups = sel_groups, status = sel_status)
        sp <- s$species
        if (!is.null(sp) && sp %in% sub$display_name) {
          updateSelectizeInput(
            session, "species",
            choices = c("All species" = "", sort(unique(sub$display_name))),
            selected = sp
          )
        }
        restore(NULL)
      }
    })

    # Narrow the species list to what matches the active country/group/status,
    # preserving any still-valid focused species.
    observe({
      subset <- filter_observations(
        data, selected_country(), selected_groups(), selected_status()
      )
      species <- sort(unique(subset$display_name))
      current <- isolate(input$species)
      updateSelectizeInput(
        session, "species",
        choices = c("All species" = "", species),
        selected = if (!is.null(current) && current %in% species) current else ""
      )
    })

    list(
      country = selected_country,
      groups  = selected_groups,
      status  = selected_status,
      years   = selected_years,
      species = selected_species
    )
  })
}
