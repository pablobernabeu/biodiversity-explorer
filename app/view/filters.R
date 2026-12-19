# filters.R
#
# The control panel. Exposes the filters -- countries, taxon group, conservation
# status, years and a species focus -- as reactives for the rest of the app to
# consume. Group, status and species choices update reactively, so the user is
# only ever offered options that exist for the current selection.
#
# The countries reach the server as two ordinary inputs, `country` (the
# drop-down) and `also` (any other countries kept on the map). Only the browser
# changes them, whether the choice is made on the map or in the list, so the two
# can never chase each other. See app/js/selection.js.

box::use(
  htmltools[HTML],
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
    tags,
    updateSelectizeInput,
    updateSliderInput
  ],
)

box::use(
  app/logic/constants[CONTINENT_LEVELS, COUNTRY_CONTINENT, IUCN_STATUS, MAX_COUNTRIES],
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
    div(
      hidden = NA,
      selectInput(ns("also"), label = NULL, choices = countries,
                  multiple = TRUE, selectize = FALSE)
    ),
    # Runs before Shiny starts, so a shared link opens on its own countries.
    tags$script(HTML(sprintf(
      "App.setUpCountries({country: '%s', also: '%s', species: '%s', refocus: '%s', max: %d});",
      ns("country"), ns("also"), ns("species"), ns("refocus"), MAX_COUNTRIES
    ))),
    div(class = "hint hint--optional country-hint", "You can also click a country on the map."),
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
      class = "hint hint--optional",
      paste(
        "Focus a species to highlight it on the map and narrow the timeline to",
        "it. Dot colour shows IUCN Red List status (see the legend, lower right)."
      )
    )
  )
}

split_csv <- function(x) {
  if (is.null(x) || !nzchar(x)) character(0) else strsplit(x, ",", fixed = TRUE)[[1]]
}

# A saved year range (?years=from,to) when it is well formed and within the
# data's bounds, and otherwise NULL.
saved_years <- function(x, bounds) {
  years <- suppressWarnings(as.integer(split_csv(x)))
  valid <- length(years) == 2 && !anyNA(years) && years[1] <= years[2] &&
    years[1] >= bounds[1] && years[2] <= bounds[2]
  if (valid) years
}

#' @export
filters_server <- function(id, data) {
  moduleServer(id, function(input, output, session) {
    year_bounds <- range(data$year)

    # ---- State saved in the link (?groups=&status=&species=&years=) ----------
    # The browser has already set the countries (App.setUpCountries above).
    saved <- parseQueryString(isolate(session$clientData$url_search))
    years <- saved_years(saved$years, year_bounds)
    if (!is.null(years)) updateSliderInput(session, "years", value = years)

    # ---- Countries -----------------------------------------------------------
    # Never empty: without a country, every record would count as selected.
    countries <- reactive({
      chosen <- intersect(c(req(input$country), input$also), data$country)
      sort(chosen[seq_len(min(length(chosen), MAX_COUNTRIES))])
    })
    country_data <- reactive(data[country %in% countries()])

    # Offer the groups and statuses that occur in the countries shown, plus any
    # already chosen. A choice therefore outlives a change of country, even to
    # one where it matches nothing, and the country bar then says so.
    restored <- FALSE
    observeEvent(countries(), {
      groups <- if (restored) input$groups else intersect(split_csv(saved$groups), data$taxon_group)
      status <- if (restored) input$status else intersect(split_csv(saved$status), IUCN_STATUS)
      restored <<- TRUE
      updateSelectizeInput(
        session, "groups", selected = groups,
        choices = sort(union(country_data()$taxon_group, groups))
      )
      # Order statuses by Red List severity, not alphabetically.
      updateSelectizeInput(
        session, "status", selected = status,
        choices = intersect(IUCN_STATUS, c(country_data()$iucn_category, status))
      )
    })

    # ---- Species focus -------------------------------------------------------
    available_species <- reactive({
      subset <- filter_observations(country_data(), groups = input$groups, status = input$status)
      sort(unique(subset$display_name))
    })

    # A species to focus once the list offers it: the one saved in the link, or
    # the one that 'Back' or 'Keep' brings back. The lists reach the browser in
    # steps, so it is kept until the browser confirms it.
    pending <- reactiveVal(saved$species)
    # The species whose focus ended because the new country has no records of it.
    lost_focus <- reactiveVal(NULL)
    observeEvent(countries(), {
      pending(NULL)
      lost_focus(NULL)
    }, ignoreInit = TRUE, priority = 20)
    # A species that never lost its focus has nothing to wait for.
    observeEvent(input$refocus, {
      if (!identical(input$refocus$species, input$species)) pending(input$refocus$species)
    }, priority = 10)
    observeEvent(input$species, {
      if (nzchar(input$species)) {
        pending(NULL)
        lost_focus(NULL)
      }
    })

    # Narrow the species list to what matches, keeping a focus that still fits.
    observe({
      species <- available_species()
      current <- isolate(input$species)
      wanted <- intersect(c(isolate(pending()), current), species)
      # One that the filters rule out now must not come back by itself later.
      if (!isTRUE(isolate(pending()) %in% species)) pending(NULL)
      if (length(wanted) == 0 && !is.null(current) && nzchar(current) &&
            !current %in% country_data()$display_name) {
        lost_focus(current)
      }
      updateSelectizeInput(
        session, "species",
        choices = c("All species" = "", species),
        selected = if (length(wanted) > 0) wanted[1] else ""
      )
    })

    # The focus counts only while the list offers the species, so the map never
    # dims everything for a species that has just left the selection. It is kept
    # as a value, which changes once when a focus ends. As a reactive it would
    # change again, and redraw the markers, when the browser empties its list.
    focused <- reactiveVal("")
    observe({
      species <- input$species
      focused(if (isTRUE(species %in% available_species())) species else "")
    }, priority = 100)

    list(
      countries = countries,
      groups  = reactive(input$groups),
      status  = reactive(input$status),
      years   = reactive(input$years),
      species = focused,
      species_list = available_species,
      lost_focus = lost_focus,
      clear = function() {
        updateSelectizeInput(session, "groups", selected = character(0))
        updateSelectizeInput(session, "status", selected = character(0))
        updateSliderInput(session, "years", value = year_bounds)
      }
    )
  })
}
