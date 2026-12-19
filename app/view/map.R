# map.R
#
# The map canvas. A clean Esri gray-canvas basemap carries circle markers coloured by
# conservation status. The base map is rendered once, and markers are updated
# through a leafletProxy, so panning and zooming are never reset underneath the
# user. Selecting a species in the filters highlights its occurrences and gently
# dims the rest.
#
# The browser moves the map, because only it knows how much of the map the
# panels leave free (app/js/camera.js). It also draws the country names, tells
# which country a click falls in (app/js/land.js), and opens each popup at once,
# then asks for its contents (app/js/popups.js). Sending every popup with its
# marker would add about a megabyte to each change of country. A popup's buttons
# step to the records nearest the one first opened, and the browser takes those
# steps too.

box::use(
  htmltools[htmlEscape],
  htmlwidgets[onRender],
  leaflet[
    addCircleMarkers,
    addLayersControl,
    addMapPane,
    addProviderTiles,
    clearGroup,
    layersControlOptions,
    leaflet,
    leafletOptions,
    leafletOutput,
    leafletProxy,
    pathOptions,
    providerTileOptions,
    providers,
    renderLeaflet,
    setView
  ],
  shiny[NS, moduleServer, observe, observeEvent, reactive],
)

box::use(
  app/logic/constants[
    IUCN_COLORS,
    TAXON_COLORS,
    format_km,
    format_uncertainty,
    humanize_basis,
    status_label
  ],
  app/view/country_bar[extent],
  app/view/photo[has_photo, photo_html, safe_url],
)

# The markers are spread over this many layers, each fading in and out at its
# own time (see main.scss). The browser can fade a whole layer without
# repainting its markers. Animating every marker by itself slowed dragging to two
# to four frames a second on a laptop, against about 55 with the layers.
SHIMMER_LAYERS <- 4L

# leaflet's bundled provider list still credits Esri's former data partners, so
# each basemap carries the copyright text its tile service publishes today.
ESRI_LIGHT_ATTRIBUTION <- paste(
  "Tiles &copy; Esri &mdash; Esri, HERE, Garmin, &copy; OpenStreetMap",
  "contributors, and the GIS user community"
)
ESRI_SATELLITE_ATTRIBUTION <- paste(
  "Tiles &copy; Esri &mdash; Source: Esri, Vantor, Earthstar Geographics,",
  "and the GIS User Community"
)

#' @export
map_ui <- function(id) {
  ns <- NS(id)
  leafletOutput(ns("map"), width = "100%", height = "100%")
}

# Photo attribution line (CC requires crediting the creator and licence).
# `label` says whose photo it is, when the database records that. Creators
# choose the name they go by, so it is escaped like any other outside text.
photo_credit <- function(url, creator, license, label = "Photo") {
  who <- ifelse(is.na(creator) | !nzchar(creator), "unknown", htmlEscape(creator))
  lic <- ifelse(is.na(license) | !nzchar(license), "see source", htmlEscape(license))
  ifelse(has_photo(url), sprintf("%s &copy; %s &middot; %s", label, who, lic),
         "No photo available")
}

# The photo for each popup: the record's own photo where it has one. Failing
# that, a photo of the species that someone took nearby, which links to its
# record and says how far away it was taken, and otherwise the species photo.
# Neither can be taken for a photo of this record. `shows_dead` says which
# photos need a screen. Databases built before records carried photos show the
# species photo with a plain credit.
popup_photos <- function(rows) {
  # A database without the flags cannot say which photos show a dead animal.
  flag <- function(name) if (name %in% names(rows)) rows[[name]] else rep(NA, nrow(rows))
  if (!"occurrence_image_url" %in% names(rows)) {
    return(list(url = rows$image_url, shows_dead = flag("image_shows_dead"),
                credit = photo_credit(rows$image_url, rows$image_creator,
                                      rows$image_license)))
  }
  own <- has_photo(rows$occurrence_image_url)
  nearby <- rep(FALSE, nrow(rows))
  nearby_credit <- rep("", nrow(rows))
  if ("nearby_image_url" %in% names(rows)) {
    nearby <- !own & has_photo(rows$nearby_image_url)
    nearby_credit <- photo_credit(
      rows$nearby_image_url, rows$nearby_image_creator, rows$nearby_image_license,
      sprintf(paste0("Photo of this species from <a class='bio-popup__source' href='%s' ",
                     "target='_blank' rel='noopener'>a record %s away</a> &middot;"),
              safe_url(rows$nearby_image_record), format_km(rows$nearby_image_km))
    )
  }
  pick <- function(own_value, nearby_value, species_value) {
    ifelse(own, own_value, ifelse(nearby, nearby_value, species_value))
  }
  list(
    url = pick(rows$occurrence_image_url, flag("nearby_image_url"), rows$image_url),
    shows_dead = pick(flag("occurrence_image_shows_dead"), flag("nearby_image_shows_dead"),
                      flag("image_shows_dead")),
    credit = pick(
      photo_credit(rows$occurrence_image_url, rows$occurrence_image_creator,
                   rows$occurrence_image_license, "Photo from this record &middot;"),
      nearby_credit,
      photo_credit(rows$image_url, rows$image_creator, rows$image_license,
                   "Species photo, not from this record &middot;")
    )
  )
}

# Record type, a note when the organism was found dead, and coordinate
# precision, for whichever of those fields the database holds (older databases
# lack them, and the line is then left out).
record_line <- function(rows) {
  parts <- list()
  if ("basis_of_record" %in% names(rows)) {
    parts$basis <- humanize_basis(rows$basis_of_record)
  }
  if ("vitality" %in% names(rows)) {
    parts$vitality <- ifelse(rows$vitality %in% "dead", "found dead", "")
  }
  if ("coordinate_uncertainty" %in% names(rows)) {
    parts$precision <- format_uncertainty(rows$coordinate_uncertainty)
  }
  if (length(parts) == 0) return(rep("", nrow(rows)))
  text <- Reduce(function(a, b) {
    ifelse(nzchar(a) & nzchar(b), paste(a, b, sep = " &middot; "), paste0(a, b))
  }, parts)
  ifelse(nzchar(text), sprintf("<div class='bio-popup__meta'>%s</div>", text), "")
}

# Build the HTML popup for a set of occurrence rows (vectorised).
#' @export
build_popups <- function(rows) {
  photos <- popup_photos(rows)
  scientific <- htmlEscape(rows$scientific_name)
  sprintf(
    paste0(
      "<div class='bio-popup'>",
      "<div class='bio-popup__name'>%s</div>",
      "<div class='bio-popup__sci'>%s</div>",
      "%s",
      "<div class='bio-popup__credit'>%s</div>",
      "<div>%s &middot; observed %s &middot; %s</div>",
      "%s",
      "<a class='bio-popup__link' href='%s' target='_blank' rel='noopener'>",
      "View record on GBIF &rarr;</a>",
      "</div>"
    ),
    ifelse(is.na(rows$vernacular_name) | rows$vernacular_name == "",
           scientific, htmlEscape(rows$vernacular_name)),
    scientific,
    photo_html(photos$url, rows$scientific_name, photos$shows_dead,
               card = "bio-popup", link_class = "bio-popup__imglink",
               img_class = "bio-popup__img"),
    photos$credit,
    status_label(rows$iucn_category),
    format(rows$event_date, "%d %b %Y"),
    htmlEscape(rows$country),
    record_line(rows),
    safe_url(rows$occurrence_url)
  )
}

# Fill colour for a set of occurrence rows under the active colour mode:
# "status" uses the IUCN Red List palette (by iucn_category); "taxon" uses the
# per-group palette (by taxon_group). Exported so the mapping is unit-testable.
#' @export
marker_colors <- function(rows, mode) {
  if (identical(mode, "taxon")) {
    unname(TAXON_COLORS[rows$taxon_group])
  } else {
    unname(IUCN_COLORS[rows$iucn_category])
  }
}

# GBIF's record numbers as text. as.character() would write some of them in
# scientific notation.
#' @export
record_id <- function(gbif_id) sprintf("%.0f", gbif_id)

# What a popup holds until its contents arrive. The style sheet gives it the
# size of a full popup, so the map makes room for it once.
#' @export
popup_placeholder <- function(gbif_id) sprintf("<p data-record=%s></p>", record_id(gbif_id))

# In the exploration view, less precise records fade so "not all dots are equally
# precise" is visible; unknown precision is its own (faint) class, never folded
# in with the precise ones.
#' @export
marker_opacity <- function(rows) {
  if (!"coordinate_uncertainty" %in% names(rows)) return(rep(0.78, nrow(rows)))
  unc <- rows$coordinate_uncertainty
  ifelse(is.na(unc), 0.42,
         ifelse(unc <= 1000, 0.85,
                ifelse(unc <= 10000, 0.62, 0.46)))
}

# The base map. It reads nothing that changes, so it is drawn only once.
base_map <- function() {
  map <- leaflet(options = leafletOptions(zoomControl = TRUE, attributionControl = TRUE,
                                          minZoom = 2, worldCopyJump = TRUE)) |>
    addProviderTiles(
      providers$Esri.WorldGrayCanvas, group = "Light",
      options = providerTileOptions(attribution = ESRI_LIGHT_ATTRIBUTION)
    ) |>
    addProviderTiles(
      providers$Esri.WorldImagery, group = "Satellite",
      options = providerTileOptions(attribution = ESRI_SATELLITE_ATTRIBUTION)
    ) |>
    addLayersControl(
      baseGroups = c("Light", "Satellite"),
      options = layersControlOptions(collapsed = TRUE)
    ) |>
    # app/js/camera.js moves to the country as soon as the map exists.
    setView(lng = 20, lat = 10, zoom = 2) |>
    addMapPane("still", zIndex = 390)
  for (layer in seq_len(SHIMMER_LAYERS)) {
    map <- addMapPane(map, paste0("shimmer", layer), zIndex = 390 + layer)
  }
  onRender(map, "function() { App.attachMap(this.getMap ? this.getMap() : this); }")
}

#' @export
map_server <- function(id, data, filtered, focused, color_by = reactive("status")) {
  moduleServer(id, function(input, output, session) {

    output$map <- renderLeaflet(base_map())

    # Markers: updated via proxy so the user's pan/zoom is preserved.
    observe({
      data    <- filtered()
      focus   <- focused()
      has_focus <- nzchar(focus)
      mode    <- color_by()

      proxy <- leafletProxy("map", session) |>
        clearGroup("observations") |>
        clearGroup("focus")

      if (nrow(data) == 0) return()

      base <- if (has_focus) data[display_name != focus] else data
      if (nrow(base) > 0) {
        # In the exploration view the markers shimmer, so the field reads like a
        # radar sweep. While a species is focused the rest hold still and dim so
        # they don't distract.
        pane <- if (has_focus) {
          "still"
        } else {
          paste0("shimmer", rep_len(seq_len(SHIMMER_LAYERS), nrow(base)))
        }
        proxy <- proxy |> addCircleMarkers(
          data = base,
          lng = ~longitude, lat = ~latitude,
          group = "observations",
          radius = if (has_focus) 4 else 5,
          stroke = TRUE, color = "#ffffff", weight = 1,
          fillColor = marker_colors(base, mode),
          fillOpacity = if (has_focus) 0.22 else marker_opacity(base),
          popup = popup_placeholder(base$gbif_id),
          options = pathOptions(pane = pane)
        )
      }

      if (has_focus) {
        spot <- data[display_name == focus]
        if (nrow(spot) == 0) return()
        proxy |>
          addCircleMarkers(   # expanding radar ring emanating from the species
            data = spot,
            lng = ~longitude, lat = ~latitude,
            group = "focus",
            radius = 10, stroke = TRUE, weight = 2,
            color = marker_colors(spot, mode),
            fill = FALSE,
            options = pathOptions(className = "bio-radar")
          ) |>
          addCircleMarkers(   # the crisp focused dot, on top of the ring
            data = spot,
            lng = ~longitude, lat = ~latitude,
            group = "focus",
            radius = 8,
            stroke = TRUE, color = "#ffffff", weight = 2,
            fillColor = marker_colors(spot, mode),
            fillOpacity = 0.95,
            popup = popup_placeholder(spot$gbif_id),
            # The class tells the browser which dots are the species' own, so
            # that a popup steps through those alone (app/js/popups.js).
            options = pathOptions(className = "bio-focus-dot")
          )
      }
    })

    # Show a species when it is first focused. Later changes to the filters,
    # the colours or the countries leave the map where the user put it.
    observeEvent(focused(), {
      spot <- filtered()[display_name == focused()]
      if (nrow(spot) > 0) {
        session$sendCustomMessage("species-focused",
                                  list(species = focused(), bounds = extent(spot)))
      }
    })

    # The contents of a popup, once its marker has been clicked.
    observeEvent(input$map_record, {
      row <- data[record_id(gbif_id) == input$map_record]
      if (nrow(row) == 1) {
        session$sendCustomMessage("record-popup",
                                  list(id = input$map_record, html = build_popups(row)))
      }
    })
  })
}
