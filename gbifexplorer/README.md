# gbifexplorer

> Build and explore small, balanced, openly licensed samples of GBIF
> biodiversity data — annotated with IUCN Red List conservation status.

`gbifexplorer` is the reusable engine behind the
[Biodiversity Explorer](../) Shiny application. The GBIF portal is the
authoritative interface to billions of occurrence records; this package does
something different and complementary: it turns that firehose into a **small,
reproducible, conservation-annotated subset** suitable for teaching, outreach
and quick analysis — and it does so under permissive licences only, so the
result can be shared.

## Install

```r
# install.packages("remotes")
remotes::install_github(
  "pablobernabeu/biodiversity-explorer",
  subdir = "gbifexplorer"
)
```

## Build a sample

`build_sample()` queries the GBIF occurrence API, sampling one page **per taxon
per year** (so the result stays diverse in taxonomy and time), keeps only openly
licensed records, resolves one IUCN status per species, and enriches each
species with a common name and an attributed photo.

```r
library(gbifexplorer)

# A quick two-country, two-year sample (the full default run takes ~25 min)
build_sample(
  "biodiversity.db",
  countries = megadiverse_countries()[1:2],
  years     = 2020:2021
)
```

The defaults cover the
[17 megadiverse countries](https://en.wikipedia.org/wiki/Megadiverse_countries)
(`megadiverse_countries()`) across seven taxonomic groups (`default_taxa()`).
The app's committed database predates the Fish group, so it has six.
Every knob — countries, taxa, years, licences, per-species and per-country caps
— is a parameter.

### Reproducible & citable: the downloads method

For a publication-grade dataset, use `method = "download"`. Instead of paging the
search API (which GBIF rate-limits), it requests **one server-side download**,
which isn't rate-limited and yields a **citable DOI**:

```r
build_sample("biodiversity.db", method = "download")
```

It needs the `rgbif` package and a free GBIF account. `rgbif` reads the
credentials from the `GBIF_USER`, `GBIF_PWD` and `GBIF_EMAIL` environment
variables — but **do not put your password in a committed (or any persistent)
file**, especially on a shared machine such as an HPC. Safer options:

```r
# Interactive, nothing stored on disk (best for a one-off on a trusted machine):
Sys.setenv(GBIF_USER = "me", GBIF_EMAIL = "me@example.com",
           GBIF_PWD = getPass::getPass("GBIF password"))  # masked prompt
build_sample("biodiversity.db", method = "download")
```

```bash
# Session-only environment variable (best for HPC batch jobs — inject it from
# the cluster's secret manager; it lives only for the job, not in your home dir):
read -s GBIF_PWD; export GBIF_USER=me GBIF_EMAIL=me@example.com GBIF_PWD
Rscript -e 'gbifexplorer::build_sample("biodiversity.db", method = "download")'
```

The DOI is written to `gbif_download_doi.txt`. Because the raw extract can be
large, this is the method where a capable machine (HPC/cloud) helps; on a laptop,
constrain the scope (e.g. `years = 2023:2024`).

## Explore

```r
occ <- load_occurrences("biodiversity.db")

filter_observations(occ, country = "Brazil", groups = "Mammals")
summarise_selection(occ)        # observations, species, threatened, year range
conservation_by_country(occ)    # per-country share of species in each IUCN status
```

## Licensing

`build_sample()` pulls **only CC0 1.0 and CC BY 4.0** occurrences, so the
resulting database is redistributable with attribution to GBIF and the source
datasets (kept in the `dataset_key` column). Photographs are referenced by URL
with their creator and licence — never copied. See the parent project's
`LICENSE` and `paper/` for citation guidance.
