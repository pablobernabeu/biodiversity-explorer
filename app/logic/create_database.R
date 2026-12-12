# create_database.R
#
# Rebuild the bundled sample database. The data pipeline itself now lives in the
# {gbifexplorer} package; this script just runs it with the app's settings,
# which are the package defaults: the 17 megadiverse countries, seven taxonomic
# groups, 2019-2024, and only the openly redistributable CC0 / CC BY licences.
#
# Run once, offline (needs {gbifexplorer}, which uses {jsonlite} at build time):
#
#   Rscript app/logic/create_database.R

box::use(
  gbifexplorer[build_sample, validate_sample],
)

db_file <- "app/logic/data/biodiversity.db"

build_sample(db_file)
validate_sample(db_file)
