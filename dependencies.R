# This file declares the application's runtime dependencies. renv infers the
# project library from it (see .renvignore), and rsconnect uses it when
# deploying. List only what the running app needs.
#
# The reusable data engine lives in the {gbifexplorer} package in this repo.
# It is pinned in renv.lock as a GitHub package, so renv::restore() installs it
# and the deploy bundles it. To install it by hand for local work:
#   install.packages("gbifexplorer", repos = NULL, type = "source")   # local
#   remotes::install_github(                                          # or remote
#     "pablobernabeu/biodiversity-explorer", subdir = "gbifexplorer")
# Its CRAN dependencies (data.table, DBI, RSQLite, jsonlite) are listed below so
# they are captured by renv.
library(rhino)
library(shiny)
library(bslib)
library(leaflet)
library(data.table)
library(ggplot2)
library(DBI)
library(RSQLite)
library(jsonlite)
