# map.R
#
# The map canvas. A clean Esri gray-canvas basemap carries circle markers coloured by
# conservation status. The base map is rendered once (and recentres when the
# country changes); markers are updated through a leafletProxy so panning and
# zooming are never reset underneath the user. Selecting a species in the
# filters highlights its occurrences and gently dims the rest.

box::use(
  htmltools[htmlEscape],
  leaflet[
    addCircleMarkers,
    addLayersControl,
    addProviderTiles,
    clearGroup,
    fitBounds,
    flyToBounds,
    layersControlOptions,
    leaflet,
    leafletOutput,
    leafletProxy,
    pathOptions,
    providerTileOptions,
    providers,
    renderLeaflet,
    setView
  ],
  shiny[NS, moduleServer, observe, reactive, req],
)

box::use(
  app/logic/constants[
    COUNTRY_META,
    IUCN_COLORS,
    TAXON_COLORS,
    format_uncertainty,
    humanize_basis,
    status_label
  ],
  app/view/photo[has_photo, photo_html, safe_url],
)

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

# The photo for each popup: the record's own photo where it has one, and
# otherwise the species photo, labelled so that it is not taken for this
# record. `shows_dead` says which photos need a screen. Databases built before
# records carried photos show the species photo with a plain credit.
popup_photos <- function(rows) {
  # A database without the flags cannot say which photos show a dead animal.
  flag <- function(name) if (name %in% names(rows)) rows[[name]] else rep(NA, nrow(rows))
  if (!"occurrence_image_url" %in% names(rows)) {
    return(list(url = rows$image_url, shows_dead = flag("image_shows_dead"),
                credit = photo_credit(rows$image_url, rows$image_creator,
                                      rows$image_license)))
  }
  own <- has_photo(rows$occurrence_image_url)
  list(
    url = ifelse(own, rows$occurrence_image_url, rows$image_url),
    shows_dead = ifelse(own, flag("occurrence_image_shows_dead"),
                        flag("image_shows_dead")),
    credit = ifelse(
      own,
      photo_credit(rows$occurrence_image_url, rows$occurrence_image_creator,
                   rows$occurrence_image_license, "Photo from this record &middot;"),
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
      "<div>%s &middot; observed %s</div>",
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

#' @export
map_server <- function(id, filtered, focused, selected_country,
                       color_by = reactive("status"),
                       reduced_motion = reactive(FALSE)) {
  moduleServer(id, function(input, output, session) {

    # Base map: rendered once, recentres whenever the country changes.
    output$map <- renderLeaflet({
      meta <- COUNTRY_META[[req(selected_country())]]
      leaflet(options = list(zoomControl = TRUE, attributionControl = TRUE)) |>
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
        setView(lng = meta$lng, lat = meta$lat, zoom = meta$zoom)
    })

    # Markers: updated via proxy so the user's pan/zoom is preserved.
    observe({
      data    <- filtered()
      focus   <- focused()
      has_focus <- !is.null(focus) && nzchar(focus)
      mode    <- color_by()

      proxy <- leafletProxy("map", session) |>
        clearGroup("observations") |>
        clearGroup("focus")

      if (nrow(data) == 0) return()

      base <- if (has_focus) data[display_name != focus] else data
      if (nrow(base) > 0) {
        # In the exploration view the markers gently pulse (scale + alpha) so the
        # field reads like a radar sweep and thin clusters stay legible; while a
        # species is focused the rest hold still and dim so they don't distract.
        # When coordinate precision is available, less precise records fade so
        # "not all dots are equally precise" is visible; unknown precision is its
        # own (faint) class, never folded in with the precise ones.
        fill_opacity <- if (has_focus) {
          0.22
        } else if ("coordinate_uncertainty" %in% names(base)) {
          unc <- base$coordinate_uncertainty
          ifelse(is.na(unc), 0.42,
                 ifelse(unc <= 1000, 0.85,
                        ifelse(unc <= 10000, 0.62, 0.46)))
        } else {
          0.78
        }
        proxy <- proxy |> addCircleMarkers(
          data = base,
          lng = ~longitude, lat = ~latitude,
          group = "observations",
          radius = if (has_focus) 4 else 5,
          stroke = TRUE, color = "#ffffff", weight = 1,
          fillColor = marker_colors(base, mode),
          fillOpacity = fill_opacity,
          popup = build_popups(base),
          options = pathOptions(className = if (has_focus) "" else "bio-ping")
        )
      }

      if (has_focus) {
        spot <- data[display_name == focus]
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
            popup = build_popups(spot)
          )
        if (nrow(spot) >= 1) {
          b <- list(lng1 = min(spot$longitude), lat1 = min(spot$latitude),
                    lng2 = max(spot$longitude), lat2 = max(spot$latitude))
          # Honour prefers-reduced-motion: jump to the species instead of the
          # animated fly, which is a large, involuntary viewport motion.
          if (isTRUE(reduced_motion())) {
            proxy |> fitBounds(b$lng1, b$lat1, b$lng2, b$lat2)
          } else {
            proxy |> flyToBounds(b$lng1, b$lat1, b$lng2, b$lat2)
          }
        }
      }
    })
  })
}
