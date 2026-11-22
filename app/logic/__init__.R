# Logic: application code independent from Shiny.
# https://go.appsilon.com/rhino-project-structure
#
# The reusable data engine lives in the {gbifexplorer} package; load_data.R
# re-exports it and adds the app-specific database-path helper.

box::use(
  ./load_data[
    load_biodiversity_data, filter_observations, summarise_selection,
    conservation_by_country, default_db_path
  ],
  ./constants[
    IUCN_STATUS, IUCN_COLORS, THREATENED_STATUS, COUNTRY_META, TAXON_COLORS, BRAND
  ],
)
