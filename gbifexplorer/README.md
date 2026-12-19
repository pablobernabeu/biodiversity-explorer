# gbifexplorer

> Build and explore small, balanced, openly licensed samples of GBIF
> biodiversity data, annotated with IUCN Red List conservation status.

`gbifexplorer` is the reusable engine behind the
[Biodiversity Explorer](../) Shiny application. The GBIF portal is the
authoritative interface to billions of occurrence records, and this package
complements it. It turns that mass of records into a **small, reproducible,
conservation-annotated subset** for teaching, outreach and quick analysis. It
keeps only permissively licensed records, so the result can be shared.

## Install

```r
# install.packages("remotes")
remotes::install_github(
  "pablobernabeu/biodiversity-explorer",
  subdir = "gbifexplorer"
)
```

## Build a sample

`build_sample()` queries the GBIF occurrence API one page **per taxon per
year**, so the result stays diverse in taxonomy and time. It keeps only openly
licensed records, resolves one IUCN status per species and gives each species
a common name and an attributed photo. The species photo comes from those that
the iNaturalist community chose for the species, or else from a GBIF record of
an organism not recorded as dead. Each record also keeps its own photo, where
GBIF holds one under a Creative Commons licence. A record without one takes a
photo of its species taken nearby, from an iNaturalist observation of a wild
organism.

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
Countries, taxa, years, licences and the per-species and per-country caps are
all parameters.

### Reproducible & citable: the downloads method

For a publication-grade dataset, use `method = "download"`. It requests **one
server-side download**, which GBIF does not rate-limit, and the download comes
with a **citable DOI**:

```r
build_sample("biodiversity.db", method = "download")
```

It needs the `rgbif` package and a free GBIF account. `rgbif` reads the
credentials from the `GBIF_USER`, `GBIF_PWD` and `GBIF_EMAIL` environment
variables. **Do not put your password in a committed (or any persistent)
file**, especially on a shared machine such as an HPC cluster. Two safer
options follow.

```r
# Interactive, with nothing stored on disk (best for a one-off on a trusted machine):
Sys.setenv(GBIF_USER = "me", GBIF_EMAIL = "me@example.com",
           GBIF_PWD = getPass::getPass("GBIF password"))  # masked prompt
build_sample("biodiversity.db", method = "download")
```

```bash
# Session-only environment variable, best for HPC batch jobs. Inject it from the
# cluster's secret manager, so it lasts only as long as the job and never
# reaches your home directory:
read -s GBIF_PWD; export GBIF_USER=me GBIF_EMAIL=me@example.com GBIF_PWD
Rscript -e 'gbifexplorer::build_sample("biodiversity.db", method = "download")'
```

The DOI is written to `gbif_download_doi.txt`. The raw extract can be large, so
this method is best run on a capable machine, such as an HPC cluster or a cloud
instance. On a laptop, narrow the scope (for example, `years = 2023:2024`).

### Refresh the photos

`refresh_photos()` updates the photos of an existing database in place, without
rebuilding it. It chooses each species photo again and adds each record's own
photo, keeping every row. It also flags the photos that show a dead animal, in
the columns `image_shows_dead` and `occurrence_image_shows_dead`, so that an app
can warn before showing them. Most GBIF records do not say whether the animal
was alive, so check the photos of a new sample before relying on the flags.

```r
refresh_photos("biodiversity.db")
```

It ends by giving each record without a photo of its own a photo of its species
taken nearby by someone else, which `add_nearby_photos()` can also do on its
own. These come from research-grade iNaturalist observations of wild organisms,
annotated as alive for animals. Each record takes the nearest photo that no
closer record has taken, so that the records of a species show different
photos. iNaturalist asks for no more than one request a second, so this step
takes about a quarter of an hour for a few hundred species.

```r
add_nearby_photos("biodiversity.db")
```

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
with their creator and licence, and never copied. Only photos under a Creative
Commons licence are used, and many of them forbid commercial use. See the
parent project's `LICENSE` and `paper/` for citation guidance.
