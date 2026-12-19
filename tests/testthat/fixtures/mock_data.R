# Shared test fixture: a small occurrence data.table mirroring the real schema,
# using two of the megadiverse countries. Test files import it explicitly as a
# box module, so the dependency is visible to readers and to the box linters.

box::use(
  data.table[data.table],
)

#' @export
mock_data <- function() {
  data.table(
    gbif_id = 1:6,
    occurrence_url = paste0("https://www.gbif.org/occurrence/", 1:6),
    scientific_name = c(
      "Indri indri", "Lemur catta", "Ramphastos toco",
      "Sicalis flaveola", "Rhinella marina", "Furcifer pardalis"
    ),
    vernacular_name = c(
      "Indri", "Ring-tailed Lemur", "Toco Toucan",
      "Saffron Finch", "Cane Toad", "Panther Chameleon"
    ),
    display_name = c(
      "Indri (Indri indri)", "Ring-tailed Lemur (Lemur catta)",
      "Toco Toucan (Ramphastos toco)", "Saffron Finch (Sicalis flaveola)",
      "Cane Toad (Rhinella marina)", "Panther Chameleon (Furcifer pardalis)"
    ),
    taxon_group = c("Mammals", "Mammals", "Birds", "Birds", "Amphibians", "Reptiles"),
    taxon_class = c("Mammalia", "Mammalia", "Aves", "Aves", "Amphibia", "Squamata"),
    taxon_order = c("Primates", "Primates", "Piciformes", "Passeriformes",
                    "Anura", "Squamata"),
    taxon_family = c("Indriidae", "Lemuridae", "Ramphastidae", "Thraupidae",
                     "Bufonidae", "Chamaeleonidae"),
    country = c("Madagascar", "Madagascar", "Brazil", "Brazil", "Brazil", "Madagascar"),
    event_date = as.Date(c("2018-05-01", "2019-06-15", "2020-03-20",
                           "2021-07-10", "2017-04-30", "2016-09-12")),
    year = c(2018L, 2019L, 2020L, 2021L, 2017L, 2016L),
    latitude = c(-18.9, -22.5, -15.8, -23.5, -10.0, -18.0),
    longitude = c(48.4, 45.4, -47.9, -46.6, -55.0, 49.0),
    iucn_category = c("Critically Endangered", "Endangered", "Least Concern",
                      "Least Concern", "Least Concern", "Least Concern"),
    occurrence_license = c("CC BY 4.0", "CC0 1.0", "CC BY 4.0",
                           "CC BY 4.0", "CC0 1.0", "CC BY 4.0"),
    dataset_key = paste0("dataset-", 1:6),
    image_url = paste0("https://example.org/img/", 1:6, ".jpg"),
    image_creator = c("A. Photographer", "B. Naturalist", "C. Birder",
                      "D. Observer", "E. Field", "F. Ranger"),
    image_license = c("CC BY-NC 4.0", "CC BY-NC 4.0", "CC BY 4.0",
                      "CC BY-NC 4.0", "CC0 1.0", "CC BY-NC 4.0"),
    image_shows_dead = c(FALSE, FALSE, FALSE, TRUE, FALSE, FALSE),
    vitality = c(NA, "alive", NA, NA, "dead", "dead"),
    occurrence_image_url = c(NA, "https://example.org/own/2.jpg",
                             "https://example.org/own/3.jpg", NA, NA,
                             "https://example.org/own/6.jpg"),
    occurrence_image_creator = c(NA, "G. Spotter", "H. Watcher", NA, NA, "I. Walker"),
    occurrence_image_license = c(NA, "CC BY 4.0", "CC0 1.0", NA, NA, "CC BY 4.0"),
    occurrence_image_shows_dead = c(NA, FALSE, FALSE, NA, NA, TRUE),
    nearby_image_url = c(NA, NA, NA, NA, "https://example.org/near/5.jpg", NA),
    nearby_image_creator = c(NA, NA, NA, NA, "J. Hiker", NA),
    nearby_image_license = c(NA, NA, NA, NA, "CC BY-NC 4.0", NA),
    nearby_image_record = c(NA, NA, NA, NA, "https://www.inaturalist.org/observations/5", NA),
    nearby_image_km = c(NA, NA, NA, NA, 12.3, NA),
    nearby_image_shows_dead = c(NA, NA, NA, NA, FALSE, NA)
  )
}
