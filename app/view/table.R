# table.R
#
# The accessible, non-visual path through the data. The full-bleed Leaflet map
# is unreachable for screen-reader, keyboard-only and low-bandwidth users, so
# this renders the current selection as a plain, semantic, sortable and
# paginated HTML table (no heavy JS widget), announced through a polite live
# region. Shown in a modal.

box::use(
  shiny[
    NS,
    actionButton,
    checkboxInput,
    div,
    moduleServer,
    observeEvent,
    reactive,
    reactiveVal,
    renderUI,
    req,
    selectInput,
    tagList,
    tags,
    uiOutput
  ],
  stats[setNames],
)

box::use(
  app/logic/constants[status_label],
)

# Column key -> header label, in display order. `filtered` is already narrowed to
# one country, so country is omitted.
COLUMNS <- c(
  display_name  = "Species",
  iucn_category = "IUCN status",
  taxon_group   = "Group",
  year          = "Year",
  latitude      = "Latitude",
  longitude     = "Longitude"
)
PAGE_SIZE <- 25L

#' @export
table_ui <- function(id) {
  ns <- NS(id)
  tagList(
    div(
      class = "data-table-controls",
      selectInput(
        ns("sort_col"), "Sort by",
        choices = setNames(names(COLUMNS), unname(COLUMNS)),
        selected = "display_name", width = "12rem"
      ),
      checkboxInput(ns("sort_desc"), "Descending order", value = FALSE)
    ),
    uiOutput(ns("summary"), class = "data-table-summary", role = "status",
             `aria-live` = "polite"),
    div(class = "data-table-scroll", uiOutput(ns("table"))),
    div(
      class = "data-table-pager",
      actionButton(ns("prev_page"), "Previous", class = "btn-ghost"),
      uiOutput(ns("page_info"), inline = TRUE),
      actionButton(ns("next_page"), "Next", class = "btn-ghost")
    )
  )
}

#' @export
table_server <- function(id, filtered) {
  moduleServer(id, function(input, output, session) {
    page <- reactiveVal(1L)

    # The current selection, sorted by the chosen column/direction.
    view <- reactive({
      d <- filtered()
      col <- if (is.null(input$sort_col)) "display_name" else input$sort_col
      d[order(d[[col]], decreasing = isTRUE(input$sort_desc))]
    })
    total_pages <- reactive(max(1L, ceiling(nrow(view()) / PAGE_SIZE)))
    current_page <- reactive(min(page(), total_pages()))

    # Any change to the data or sort returns to the first page.
    observeEvent(list(input$sort_col, input$sort_desc, filtered()),
                 page(1L), ignoreInit = TRUE)
    observeEvent(input$prev_page, page(max(1L, current_page() - 1L)))
    observeEvent(input$next_page, page(min(total_pages(), current_page() + 1L)))

    # Concise live-region summary (announced on settle, not per keystroke).
    output$summary <- renderUI({
      n <- nrow(view())
      if (n == 0) return("No observations match the current filters.")
      p <- current_page()
      from <- (p - 1L) * PAGE_SIZE + 1L
      to <- min(p * PAGE_SIZE, n)
      sprintf("%s observations in this selection. Showing %d–%d.",
              format(n, big.mark = ","), from, to)
    })

    output$page_info <- renderUI(sprintf("Page %d of %d", current_page(),
                                         total_pages()))

    output$table <- renderUI({
      d <- view()
      req(nrow(d) > 0)
      p <- current_page()
      idx <- ((p - 1L) * PAGE_SIZE + 1L):min(p * PAGE_SIZE, nrow(d))
      rows <- d[idx]
      sort_col <- if (is.null(input$sort_col)) "display_name" else input$sort_col

      header <- tags$tr(lapply(names(COLUMNS), function(cn) {
        attrs <- list(scope = "col")
        if (identical(cn, sort_col)) {
          attrs[["aria-sort"]] <- if (isTRUE(input$sort_desc)) "descending" else "ascending"
        }
        do.call(tags$th, c(attrs, list(COLUMNS[[cn]])))
      }))

      body <- lapply(seq_len(nrow(rows)), function(i) {
        tags$tr(
          tags$th(scope = "row", rows$display_name[i]),
          tags$td(status_label(rows$iucn_category[i])),
          tags$td(rows$taxon_group[i]),
          tags$td(rows$year[i]),
          tags$td(sprintf("%.3f", rows$latitude[i])),
          tags$td(sprintf("%.3f", rows$longitude[i]))
        )
      })

      tags$table(
        class = "data-table",
        tags$caption(
          class = "visually-hidden",
          "Observations in the current selection; sortable via the control above."
        ),
        tags$thead(header),
        tags$tbody(body)
      )
    })
  })
}
