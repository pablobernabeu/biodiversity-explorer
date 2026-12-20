# main.R
#
# Application core. Loads the bundled data once, builds the themed shell (a
# full-bleed map under floating, frosted-glass panels) and wires the filter,
# country bar, map, summary, detail and timeline modules together.

box::use(
  bslib[bs_theme, font_collection, page_fillable],
  data.table[fwrite],
  shiny[
    HTML,
    NS,
    actionButton,
    actionLink,
    div,
    downloadButton,
    downloadHandler,
    icon,
    modalButton,
    modalDialog,
    moduleServer,
    observe,
    observeEvent,
    outputOptions,
    radioButtons,
    reactive,
    renderUI,
    showModal,
    span,
    tagList,
    tags,
    uiOutput,
    updateQueryString
  ],
)

box::use(
  app/logic/constants[
    BRAND,
    IUCN_COLORS,
    IUCN_STATUS,
    TAXON_COLORS,
    country_phrase,
    join_names,
    status_label
  ],
  app/logic/load_data[
    default_db_path,
    filter_observations,
    load_biodiversity_data,
    load_meta
  ],
  app/view/compare[compare_server, compare_ui],
  app/view/country_bar[country_bar_server, country_bar_ui, start_script],
  app/view/detail[detail_server, detail_ui],
  app/view/filters[filters_server, filters_ui],
  app/view/map[map_server, map_ui],
  app/view/summary[summary_server, summary_ui],
  app/view/table[table_server, table_ui],
  app/view/timeline[timeline_server, timeline_ui],
)

# ---- Data (loaded once, shared across sessions) ----------------------------

biodiversity_data <- load_biodiversity_data(default_db_path())

# Build-provenance manifest (NULL for a database built before it existed).
app_meta <- load_meta(default_db_path())

# ---- Theme -----------------------------------------------------------------

app_theme <- function() {
  bs_theme(
    version = 5,
    bg = BRAND$paper, fg = BRAND$ink,
    primary = BRAND$primary, secondary = BRAND$muted,
    base_font = font_collection("Inter", "system-ui", "sans-serif"),
    heading_font = font_collection("Fraunces", "Georgia", "serif"),
    "border-radius" = "0.6rem"
  )
}

# ---- Static UI pieces -------------------------------------------------------

font_links <- tags$head(
  tags$link(rel = "preconnect", href = "https://fonts.googleapis.com"),
  tags$link(rel = "preconnect", href = "https://fonts.gstatic.com",
            crossorigin = NA),
  tags$link(
    rel = "stylesheet",
    href = paste0(
      "https://fonts.googleapis.com/css2?",
      "family=Inter:wght@400;500;600;700&",
      "family=Fraunces:opsz,wght@9..144,500;9..144,600&display=swap"
    )
  )
)

brand <- function() {
  div(
    class = "brand",
    tags$img(src = "static/favicon.ico", class = "brand__logo", alt = ""),
    div(
      div(class = "brand__title", "Biodiversity Explorer"),
      div(class = "brand__subtitle", "The 17 megadiverse countries")
    )
  )
}

# A legend row list: one colour swatch + label per item, each item's colour from
# `colors` and its text from `labeller`. Shared by both legend modes (status and
# taxon) so a swatch is always paired with a readable label, never colour alone.
legend_rows <- function(items, colors, labeller) {
  tags$ul(
    class = "legend__list",
    lapply(items, function(it) {
      tags$li(
        class = "legend__row",
        span(class = "legend__dot", `aria-hidden` = "true",
             style = sprintf("background:%s;", unname(colors[it]))),
        labeller(it)
      )
    })
  )
}

# The legend panel: a toggle that recolours the whole map (by conservation
# status or by taxonomic group) above the swatch list for the active mode. The
# swatch list itself is rendered reactively in the server (output "legend"). On
# phones the panel folds away under the 'Colour key' button, and has a button
# to close it again (see main.scss and app/js/panels.js).
legend_panel <- function(ns) {
  tags$section(
    class = "legend glass", `aria-label` = "Map colour legend",
    tags$button(
      class = "legend__toggle", type = "button", `aria-expanded` = "false",
      `aria-controls` = ns("legend_body"), "Colour key"
    ),
    tags$button(
      class = "legend__close", type = "button", `aria-label` = "Close the colour key",
      title = "Close", icon("xmark", `aria-hidden` = "true")
    ),
    div(
      id = ns("legend_body"), class = "legend__body",
      radioButtons(
        ns("color_by"), label = "Colour points by", inline = TRUE,
        choices = c("Conservation status" = "status", "Taxonomic group" = "taxon"),
        selected = "status"
      ),
      uiOutput(ns("legend"))
    )
  )
}

# "Data provenance" block for the About modal, rendered from the sample manifest.
provenance_block <- function(meta) {
  if (is.null(meta)) return(NULL)
  labels <- c(
    build_date = "Built", gbifexplorer_version = "Pipeline version",
    extraction_method = "Extraction method", year_range = "Years sampled",
    n_countries = "Countries", licenses = "Occurrence licences",
    max_per_country = "Max species per country", max_obs = "Max obs per species",
    min_obs = "Min obs per species", iucn_resolution = "IUCN status resolved by",
    photo_selection = "Photo selection", photos_refreshed = "Photos refreshed",
    gbif_download_doi = "GBIF download DOI"
  )
  keys <- intersect(names(labels), names(meta))
  tagList(
    tags$h5("Data provenance"),
    tags$p(
      "This build of the curated sample is self-describing: the caps below are ",
      "what shape it, so it is never mistaken for a census of national reality."
    ),
    tags$dl(
      class = "about__meta",
      lapply(keys, function(k) {
        tagList(tags$dt(labels[[k]]), tags$dd(unname(meta[[k]])))
      })
    )
  )
}

# ---- About & citation -------------------------------------------------------

REPO_URL <- "https://github.com/pablobernabeu/biodiversity-explorer"
# Zenodo's concept DOI, which resolves to the latest archived release, so the
# citation stays right in every version of the app. Each release also has a
# DOI of its own on Zenodo.
DOI <- "10.5281/zenodo.25460576"
DOI_URL <- paste0("https://doi.org/", DOI)
DEVELOPER_URL <- "https://pablobernabeu.github.io/"
BUTTERFLY_URL <- paste0(
  "https://pablobernabeu.github.io/applications-and-dashboards/",
  "butterfly-species-richness-in-la/"
)

# Plain-text BibTeX entry, shared by the copyable code block and the .bib
# download so the two can never drift apart.
citation_bib <- function() {
  title_line <- paste0(
    "  title     = {{Biodiversity Explorer: An interactive map of GBIF ",
    "occurrences across the megadiverse countries}},"
  )
  paste(
    "@software{bernabeu2026biodiversityexplorer,",
    "  author    = {Bernabeu, Pablo},",
    title_line,
    "  year      = {2026},",
    "  publisher = {Zenodo},",
    sprintf("  doi       = {%s},", DOI),
    sprintf("  url       = {%s}", DOI_URL),
    "}",
    sep = "\n"
  )
}

# Copies the <pre id="%s"> contents to the clipboard and flashes the button
# label; `this` is the clicked button, bound by the inline onclick handler.
COPY_BIB_JS <- paste0(
  "navigator.clipboard.writeText(document.getElementById('%s').innerText);",
  "var t=this.querySelector('.btn-label');var orig=t.textContent;",
  "t.textContent='Copied!';",
  "setTimeout(function(btn, label) { btn.textContent = label; }, 1500, t, orig);"
)

# "About & data sources" modal: provenance, licensing, citation and developer
# bio. Built from raw HTML strings rather than nested shiny tags, because
# htmltools puts sibling tag arguments on separate lines and browsers render
# that line break as a stray space -- which left punctuation like "use ." and
# "GBIF.org ," floating away from the text it belongs to.
about_modal <- function(ns) {
  bib_id <- ns("bib_entry")
  repo_link <- sprintf(
    "<a href='%s' target='_blank' rel='noopener'>repository</a>", REPO_URL
  )
  cite_link <- sprintf(
    "<a href='%s' target='_blank' rel='noopener'>%s</a>", DOI_URL, DOI_URL
  )
  developer_link <- sprintf(
    "<a href='%s' target='_blank' rel='noopener'>Dr Pablo Bernabeu</a>",
    DEVELOPER_URL
  )
  butterfly_link <- sprintf(
    "<a href='%s' target='_blank' rel='noopener'>%s</a>",
    BUTTERFLY_URL, "butterfly species richness in Los Angeles"
  )

  modalDialog(
    title = "About & data sources",
    easyClose = TRUE,
    size = "l",
    div(
      class = "about",
      tags$p(HTML(paste0(
        "<b>Biodiversity Explorer</b> maps species occurrences across the ",
        "world's 17 megadiverse countries, coloured by IUCN Red List ",
        "conservation status. Data are sampled from GBIF; see the ",
        repo_link, " for the reproducible pipeline."
      ))),
      tags$h5("Data sources & licensing"),
      tags$ul(
        tags$li(HTML(paste0(
          "<b>Occurrences —</b> ",
          "<a href='https://www.gbif.org/' target='_blank' rel='noopener'>",
          "GBIF.org</a>, restricted to openly licensed records (CC0 1.0 and ",
          "CC BY 4.0) so the bundled dataset can be shared with attribution. ",
          "<a href='https://www.gbif.org/citation-guidelines' target='_blank' ",
          "rel='noopener'>Citation guidelines</a>."
        ))),
        tags$li(HTML(paste0(
          "<b>Conservation status —</b> ",
          "<a href='https://www.iucnredlist.org/' target='_blank' ",
          "rel='noopener'>IUCN Red List</a>."
        ))),
        tags$li(HTML(paste0(
          "<b>Photographs —</b> from ",
          "<a href='https://www.inaturalist.org/' target='_blank' ",
          "rel='noopener'>iNaturalist</a> and GBIF, shown by linking to their ",
          "original source (never redistributed) and credited to their authors. ",
          "A record's popup shows its own photo where it has one, and otherwise ",
          "a photo of the species, labelled as such. Photos that show a dead ",
          "animal stay covered until you click to see them. Only photos under a ",
          "Creative Commons licence are shown, and many of them forbid ",
          "commercial use."
        ))),
        tags$li(HTML("<b>Basemaps —</b> © Esri and © OpenStreetMap contributors.")),
        tags$li(HTML(paste0(
          "<b>Country outlines —</b> ",
          "<a href='https://www.naturalearthdata.com/' target='_blank' ",
          "rel='noopener'>Natural Earth</a>. They only tell the map which ",
          "country you click, and are not drawn."
        )))
      ),
      tags$h5("Permitted use"),
      tags$p(HTML(paste0(
        "Because many photographs are licensed CC BY-NC, this application is ",
        "intended for <b>non-commercial, educational and research use</b>. ",
        "The occurrence data may be reused under their CC0 / CC BY terms with ",
        "attribution to GBIF and the source datasets."
      ))),
      provenance_block(app_meta),
      tags$h5("How to cite"),
      tags$p(class = "about__cite", HTML(paste0(
        "Bernabeu, P. (2026). <i>Biodiversity Explorer: An interactive map of ",
        "GBIF occurrences across the megadiverse countries</i> [Computer software]. ",
        "Zenodo. ",
        cite_link
      ))),
      div(
        class = "about__bib",
        div(class = "about__bib-label", "BibTeX"),
        tags$pre(id = bib_id, class = "about__bib-code", citation_bib()),
        div(
          class = "about__bib-actions",
          tags$button(
            type = "button", class = "btn-ghost",
            `aria-label` = "Copy BibTeX citation to clipboard",
            onclick = sprintf(COPY_BIB_JS, bib_id),
            icon("copy"), tags$span(class = "btn-label", `aria-live` = "polite", "Copy BibTeX")
          ),
          downloadButton(
            ns("download_bib"), "Download .bib",
            class = "btn-ghost", icon = icon("download")
          )
        )
      ),
      tags$h5("About the developer"),
      tags$p(HTML(paste0(
        "<b>", developer_link, "</b> is a researcher at the University of ",
        "Oxford (Department of Education), with a PhD in Psychology from ",
        "Lancaster University. His research spans cognitive science, ",
        "statistics and data science, and he builds reproducible, ",
        "interactive tools for exploring and communicating research data."
      ))),
      tags$p(HTML(paste0(
        "Biodiversity Explorer is one of several applications and ",
        "dashboards he has built, including a dashboard on ", butterfly_link,
        " that compares citizen-science (iNaturalist) and field-survey ",
        "(BioScan) records of urban butterfly diversity."
      )))
    ),
    footer = modalButton("Close")
  )
}

# ---- UI ---------------------------------------------------------------------

#' @export
ui <- function(id) {
  ns <- NS(id)
  page_fillable(
    padding = 0, gap = 0,
    theme = app_theme(),
    title = "Biodiversity Explorer — Megadiverse Countries",
    font_links,
    tags$a(href = "#controls", class = "skip-link", "Skip to controls"),
    div(class = "map-canvas", role = "region",
        `aria-label` = "Map of species occurrences",
        tags$p(
          class = "visually-hidden",
          paste("Interactive map of the selected occurrences. For a non-visual,",
                "sortable list of the same data, use the Browse observations",
                "button in the controls panel. To change country, use the",
                "Country list there.")
        ),
        map_ui(ns("map"))),
    div(
      class = "app-overlay",
      tags$button(
        class = "sidebar-toggle", type = "button",
        # It starts with the word that the button shows on phones.
        `aria-label` = "Filters: show or hide the controls panel",
        `aria-expanded` = "true", `aria-controls` = "controls",
        title = "Show / hide controls",
        icon("angles-left"),
        # Shown on phones, where the panel starts closed.
        span(class = "sidebar-toggle__label", "Filters")
      ),
      country_bar_ui(ns("countries")),
      tags$section(
        id = "controls", tabindex = "-1",
        `aria-label` = "Filters and summary",
        class = "sidebar glass",
        brand(),
        filters_ui(ns("filters"), biodiversity_data),
        div(class = "section-label", "At a glance"),
        summary_ui(ns("summary")),
        actionButton(
          ns("view_timeline"),
          tagList(icon("chart-column"), "View timeline"),
          class = "btn-bio"
        ),
        actionButton(
          ns("compare_countries"),
          tagList(icon("earth-americas"), "Compare countries"),
          class = "btn-bio btn-bio--alt"
        ),
        actionButton(
          ns("view_table"),
          tagList(icon("table-list"), "Browse observations"),
          class = "btn-bio btn-bio--data"
        ),
        div(
          class = "sidebar-actions",
          downloadButton(
            ns("download_data"), "Download data",
            class = "btn-ghost", icon = icon("download")
          ),
          tags$button(
            type = "button", class = "btn-ghost",
            `aria-label` = "Copy a shareable link to this view",
            onclick = paste0(
              "navigator.clipboard.writeText(window.location.href);",
              "var t=this.querySelector('.btn-label');var o=t.textContent;",
              "t.textContent='Copied!';",
              "setTimeout(function(el,lbl){el.textContent=lbl;},1400,t,o);"
            ),
            icon("link"), tags$span(class = "btn-label", `aria-live` = "polite", "Copy link")
          )
        ),
        div(
          class = "sidebar-about",
          actionLink(
            ns("about"),
            tagList(icon("circle-info"), "About & data sources"),
            class = "about-link"
          )
        )
      ),
      detail_ui(ns("detail")),
      legend_panel(ns)
    ),
    div(
      id = "welcome-card", class = "welcome-card glass",
      div(class = "welcome-card__title", "Welcome"),
      tags$p(
        paste(
          "Explore species records from the 17 megadiverse countries. To see a",
          "country, click it on the map or pick it from the list. You can then",
          "filter by taxonomic group, conservation status or years, or focus on",
          "one species. Click any dot for details. Dot colour shows IUCN Red",
          "List status (legend, lower right), where you can also recolour the",
          "map by taxonomic group."
        )
      ),
      div(
        class = "welcome-card__actions",
        tags$button(type = "button", class = "btn-bio welcome-card__world",
                    "Open the world map"),
        tags$button(type = "button", class = "btn-ghost welcome-card__dismiss",
                    "Got it")
      )
    ),
    start_script(biodiversity_data)
  )
}

# ---- Server -----------------------------------------------------------------

#' @export
server <- function(id) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    filters <- filters_server("filters", biodiversity_data)

    # Narrow an occurrence table to the sidebar's year range. Group and year are
    # the two general scoping filters, so both flow through to every view; the
    # helper keeps the range check in one place. Call it inside a reactive so the
    # dependency on the slider is registered.
    apply_year_filter <- function(dt) {
      yr <- filters$years()
      if (!is.null(yr) && length(yr) == 2) dt[year >= yr[1] & year <= yr[2]] else dt
    }

    # The map and summary react to country + group + status + years (all matching
    # species); the species selector then focuses one of them.
    filtered <- reactive({
      out <- filter_observations(
        biodiversity_data[country %in% filters$countries()],
        groups  = filters$groups(),
        status  = filters$status()
      )
      apply_year_filter(out)
    })

    # The country comparison spans all countries, narrowed to the selected
    # taxonomic groups and year range (its own picker handles the country set;
    # conservation status is the axis being compared, so it is not applied here).
    compare_data <- reactive({
      apply_year_filter(filter_observations(biodiversity_data, groups = filters$groups()))
    })

    # Recolour the map by conservation status or taxonomic group, keeping the
    # legend in step with the active mode.
    color_by <- reactive(if (is.null(input$color_by)) "status" else input$color_by)

    output$legend <- renderUI({
      if (identical(color_by(), "taxon")) {
        present <- intersect(names(TAXON_COLORS), unique(biodiversity_data$taxon_group))
        legend_rows(present, TAXON_COLORS, identity)
      } else {
        present <- intersect(IUCN_STATUS, unique(biodiversity_data$iucn_category))
        legend_rows(present, IUCN_COLORS, status_label)
      }
    })
    # The legend starts folded on phones, and should be ready when it opens.
    outputOptions(output, "legend", suspendWhenHidden = FALSE)

    map_server("map", biodiversity_data, filtered, filters$species, color_by)
    country_bar_server("countries", filtered, filters$countries,
                       filters$lost_focus, filters$clear)
    summary_server("summary", filtered, filters$countries)
    detail_server("detail", biodiversity_data, filtered, filters$species,
                  filters$countries, filters$species_list)
    timeline_server("timeline", filtered, filters$species, filters$countries)
    compare_server("compare", compare_data)
    table_server("table", filtered, filters$countries)

    # Reflect the current selection in the URL so any view is shareable and
    # bookmarkable; the filters module restores this state on load.
    year_full <- range(biodiversity_data$year)
    view_query <- reactive({
      parts <- c(
        country = paste(filters$countries(), collapse = ","),
        groups  = paste(filters$groups(), collapse = ","),
        status  = paste(filters$status(), collapse = ","),
        species = filters$species()
      )
      # Only carry the year range in the link when it has actually been
      # narrowed, so a default view still produces a short, clean URL.
      yr <- filters$years()
      years_narrowed <- !is.null(yr) && length(yr) == 2 &&
        !(yr[1] == year_full[1] && yr[2] == year_full[2])
      if (years_narrowed) {
        parts <- c(parts, years = paste(yr, collapse = ","))
      }
      parts <- parts[!is.na(parts) & nzchar(parts)]
      if (length(parts)) {
        paste0("?", paste0(names(parts), "=",
                           vapply(parts, utils::URLencode, character(1), reserved = TRUE),
                           collapse = "&"))
      } else {
        "?"
      }
    })
    observe(updateQueryString(view_query(), mode = "replace"))

    observeEvent(input$view_timeline, {
      showModal(modalDialog(
        timeline_ui(ns("timeline")),
        size = "l",
        easyClose = TRUE,
        footer = modalButton("Close")
      ))
    })

    observeEvent(input$compare_countries, {
      showModal(modalDialog(
        # Several countries on the map are the natural ones to start with.
        compare_ui(ns("compare"), selected = if (length(filters$countries()) > 1) {
          filters$countries()
        }),
        size = "xl",
        easyClose = TRUE,
        footer = modalButton("Close")
      ))
    })

    observeEvent(input$view_table, {
      showModal(modalDialog(
        title = paste("Observations in", join_names(country_phrase(filters$countries()))),
        table_ui(ns("table"), filters$countries()),
        size = "l",
        easyClose = TRUE,
        footer = modalButton("Close")
      ))
    })

    observeEvent(input$about, showModal(about_modal(ns)))

    # The BibTeX entry shown (and made copyable) in the About modal.
    output$download_bib <- downloadHandler(
      filename = function() "biodiversity-explorer.bib",
      content = function(file) writeLines(citation_bib(), file)
    )

    # Export the current selection as CSV, with a provenance/citation header so
    # the data stays attributable wherever it travels.
    output$download_data <- downloadHandler(
      filename = function() {
        slugs <- gsub("[^a-z]+", "-", tolower(filters$countries()))
        sprintf("biodiversity-explorer_%s.csv", paste(slugs, collapse = "_"))
      },
      content = function(file) {
        selection <- filtered()
        groups <- if (length(filters$groups())) {
          paste(filters$groups(), collapse = "|")
        } else {
          "all"
        }
        status <- if (length(filters$status())) {
          paste(filters$status(), collapse = "|")
        } else {
          "all"
        }
        header <- c(
          "# Biodiversity Explorer - data export",
          paste("# Occurrences from GBIF.org, licensed CC0 1.0 or CC BY 4.0",
                "(see occurrence_license, dataset_key)."),
          "# Please cite GBIF: https://www.gbif.org/citation-guidelines",
          "# Conservation status: IUCN Red List (https://www.iucnredlist.org/).",
          paste("# Photos are referenced by URL only. image_url is a photo of the",
                "species, and occurrence_image_url is the record's own photo"),
          paste("# where it has one. nearby_image_url is a photo of the species",
                "taken nearby, nearby_image_km away,"),
          paste("# for a record without its own (nearby_image_record is where it",
                "comes from)."),
          paste("# The matching _creator and _license columns give the attribution,",
                "and the matching"),
          "# _shows_dead columns mark photos of dead animals.",
          sprintf("# Selection: country=%s; groups=%s; status=%s; years=%s; rows=%d",
                  paste(filters$countries(), collapse = "|"), groups, status,
                  paste(filters$years(), collapse = "-"), nrow(selection))
        )
        if (!is.null(app_meta)) {
          header <- c(
            header,
            "# --- Sample provenance (how this curated dataset was built) ---",
            sprintf("# %s: %s", names(app_meta), unname(app_meta))
          )
        }
        writeLines(header, file)
        fwrite(selection, file, append = TRUE, col.names = TRUE)
      }
    )
  })
}
