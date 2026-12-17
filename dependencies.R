# This file declares the application's runtime dependencies. renv infers the
# project library from it (see .renvignore), and renv.lock, which rsconnect
# deploys from, is a snapshot of that library. List only what the running app
# needs.
#
# The reusable data engine lives in the {gbifexplorer} package in this repo.
# renv.lock pins it as a GitHub package, so renv::restore() and the deploy both
# install it from GitHub. To install it by hand for local work:
#   install.packages("gbifexplorer", repos = NULL, type = "source")   # local
#   remotes::install_github(                                          # or remote
#     "pablobernabeu/biodiversity-explorer", subdir = "gbifexplorer")
# renv::snapshot() records the package from wherever it was installed, and a
# deploy cannot install a local copy. Install it from GitHub before taking a
# snapshot.
library(rhino)
library(shiny)
library(bslib)
library(leaflet)
library(data.table)
library(ggplot2)
library(DBI)
library(RSQLite)
library(jsonlite)
library(htmltools)
library(htmlwidgets)
library(gbifexplorer)
