# Publishing Biodiversity Explorer: outlet and checklist

This folder holds a draft manuscript ([`paper.md`](paper.md)) and its
references ([`references.bib`](references.bib)) for presenting the application
in a peer-reviewed venue.

## Recommended outlet

The best fit is the [Biodiversity Data Journal](https://bdj.pensoft.net/)
(BDJ), as a *Software Description* or an *R Package* article.

BDJ is a biodiversity-informatics journal whose *Software Description* type
covers a tool or platform with openly accessible code, and whose *R Package*
type covers a package's purpose, installation and usage. It has published
tools built on GBIF before, such as *Taxonaut*, which compares taxonomies
through the GBIF Species API. The journal is open access under CC BY 4.0, is
peer-reviewed and sets no track-record or prior-impact requirement. It expects
what this project already provides: openly licensed data with persistent
identifiers, and code in a public repository archived with a DOI.

The engine is the installable [`gbifexplorer`](../gbifexplorer/) package, a
reproducible GBIF sampler and data layer with its own tests, and the app
depends on it. Because the project pairs a reusable library with a reference
application, the *R Package* type fits as well as *Software Description*, and
the JOSS route stays open for later.

The cross-country comparison (`conservation_by_country()`) also sets the app
apart, because it counts species. GBIF's Red List charts count records, and in
December 2026 the code of GBIF's website gained a heatmap of record counts by
country and Red List category
([gbif/gbif-web#2208](https://github.com/gbif/gbif-web/pull/2208)). The paper
therefore contrasts species with records and does not claim that GBIF lacks a
cross-country view.

## Alternatives considered

| Venue | Fit | Notes |
|---|---|---|
| Biodiversity Data Journal, *Software Description* or *R Package* | Best | Biodiversity-specific, with GBIF tooling precedent, open access and no maturity gate. |
| Journal of Open Source Software (JOSS) | Later | Requires more than six months of public development history, evidence of research use and an AI-usage disclosure. The public repository dates from November 2026, so JOSS becomes possible from mid-2027 if the app is in use by then. |
| SoftwareX (Elsevier) | Good alternative | General software-paper journal. Accepts tools without a biodiversity focus or maturity gate. |
| Ecological Informatics | Possible | Methods and tools for ecological data. Expects a clearer methodological contribution. |
| Methods in Ecology and Evolution, *Applications* | Weaker | High-impact, but expects methodological novelty, so a visualisation tool is a harder sell. |

## Journal requirements

BDJ articles are written and submitted in the
[ARPHA Writing Tool](https://arpha.pensoft.net/), Pensoft's online authoring
platform, and BDJ publishes the final ARPHA version without PDF proofs. The
manuscript in [`paper.md`](paper.md) therefore has to be moved into ARPHA's
*Software Description* (or *R Package*) template. The *Software Description*
template, as used by Biologer (BDJ 8: e53014), takes the draft's sections as
follows.

| Template section | Content from `paper.md` and the repository |
|---|---|
| Abstract (Background, New information) | Summary |
| Introduction | Statement of need, and Comparison with existing tools |
| Project description (Title, Design description, Funding) | The title, Functionality as the design description, and no funding |
| Web location (URIs) | Homepage: the deployed app, <https://pablobernabeu.github.io/biodiversity>. Download page: the GitHub repository, <https://github.com/pablobernabeu/biodiversity-explorer>. |
| Technical specification | Platform: Shiny on the Rhino framework. Programming language: R. Operational system: any that runs R. Interface language: English. |
| Usage rights (Use license) | MIT for the code, and CC0 1.0 or CC BY 4.0 for each occurrence record |
| Implementation (Implements specification, Audience) | Implementation and reproducibility, Data sources and licensing, and the intended users from the Statement of need |
| Author contributions | Sole author |

Three of BDJ's policies need action before submission.

- [ ] Declare the use of AI tools at submission. BDJ publishes the declaration
      with the article's metadata and does not consider manuscripts created
      entirely by an AI agent.
- [ ] Budget for the article processing charge. For these article types it is
      €800 up to 40,000 characters, plus €15 for each further 1,000, and the
      draft runs to about 8,700 characters.
- [ ] Publish the underlying data with the article or in a repository, as BDJ
      requires for all data. The Zenodo archive of the tagged release includes
      the bundled database (see below).

## Pre-submission checklist

Ticked items are already in place.

### Author metadata

- [x] ORCID and affiliation in [`paper.md`](paper.md).

### Citable data

- [ ] Register the bundled sample with GBIF as a
      [derived dataset](https://www.gbif.org/derived-dataset/about), which
      mints a DOI that credits each of its 130 source datasets. GBIF offers
      this route for data taken from its search API, since searches receive no
      DOI. It needs a free GBIF login and a public copy of the data, such as
      the Zenodo archive of the release:

      ```r
      con <- DBI::dbConnect(RSQLite::SQLite(), "app/logic/data/biodiversity.db")
      citation_data <- DBI::dbGetQuery(con, "
        SELECT dataset_key AS datasetKey, COUNT(*) AS count
        FROM occurrence GROUP BY dataset_key")
      DBI::dbDisconnect(con)
      rgbif::derived_dataset_prep(  # check the details, then derived_dataset()
        citation_data = citation_data,
        title = "Biodiversity Explorer sample: GBIF occurrences in the 17 megadiverse countries, 2019-2024",
        description = paste(
          "17,466 CC0 1.0 and CC BY 4.0 occurrence records of 463 species,",
          "sampled from the GBIF occurrence search API with",
          "gbifexplorer::build_sample() for the Biodiversity Explorer app."
        ),
        source_url = "https://doi.org/<Zenodo DOI of the release>"
      )
      ```

      Cite the DOI in the paper and in the app's *About* panel.
- [ ] Alternatively, rebuild the dataset through the built-in downloads path,
      which yields a download DOI and is fully reproducible:
      `gbifexplorer::build_sample("biodiversity.db", method = "download")`.
      It needs the `rgbif` package and a GBIF login in `GBIF_USER`, `GBIF_PWD`
      and `GBIF_EMAIL`, and it writes the DOI to `gbif_download_doi.txt`. The
      raw extract can be large, so the method suits an HPC or cloud run. It
      also replaces the sample, so the app's figures and the paper's counts
      would need updating.
- [x] The per-record `dataset_key` column keeps individual datasets
      attributable.

### Archived software

- [x] Switch the repository on in [Zenodo](https://zenodo.org/)'s GitHub
      integration *before* publishing the release, since Zenodo archives only
      releases published after the switch is on.
- [x] Publish a tagged release (`v1.0.0`) on GitHub. Zenodo archived it on 20
      December 2026: the concept DOI, which resolves to the latest version, is
      <https://doi.org/10.5281/zenodo.25460576>, and version 1.0.0 has
      <https://doi.org/10.5281/zenodo.25460577>.
- [x] Add the software DOI to `CITATION.cff`, the README (as a badge) and the
      paper, and set the release date in `CITATION.cff` and the version
      heading in `CHANGELOG.md`.
- [x] Add a `Date` field to `gbifexplorer/DESCRIPTION`. Without it,
      `citation("gbifexplorer")` prints the year as "????".

### Live demo

- [x] The app runs publicly on Posit Connect Cloud, and its address serves as
      the homepage in ARPHA's *Web location* field.
- [ ] Make sure the demo stays up through review. The Free plan allows 20
      usage credits a month, and the app, set to 1 CPU and 2 GB of memory,
      spends 1.25 credits an hour, so the allowance covers about 16 hours of
      use a month. Posit did not enforce the limit in December 2026, but if it
      does, the app would pause until the next monthly period begins.
- [x] The app's content settings stretch the allowance. Memory is 2 GB, since
      one R worker used under 0.5 GB in a local test, and at most three worker
      processes start, which fit in that memory. A read timeout of 15 minutes,
      down from 60, stops idle browser tabs from spending credits.
- [x] The app has a custom name in the same settings, so that the article
      prints a readable address,
      `https://pablobernabeu-biodiversity-explorer.share.connect.posit.cloud`.
      The earlier address, built from the app's ID, redirects to it and keeps
      the view that a link carries.
- [x] A shorter address, `https://pablobernabeu.github.io/biodiversity`,
      forwards to the app from the author's website, with a shared view's
      query string. The article and the README give this address, which
      would stay the same if the app moved to another host.

### Repository hygiene

- [x] OSI-approved licence ([`LICENSE`](../LICENSE), MIT for code).
- [x] Public repository, browsable, issue tracker enabled.
- [x] Automated tests and continuous integration.
- [x] Documentation (README) and a reproducible data pipeline.
- [x] `CITATION.cff` for machine-readable citation.

### Rendering for JOSS

- [ ] ARPHA renders BDJ articles itself. For JOSS, use the Open Journals
      `inara`/`openjournals/paperdraft` GitHub Action, or the local Docker
      image, to render `paper.md` + `references.bib` to PDF and check the
      citations resolve.

## Sources

- Biodiversity Data Journal, focus and scope, article types, charges and
  policies: <https://bdj.pensoft.net/about>
- A *Software Description* article showing the template's sections, Biologer:
  <https://doi.org/10.3897/BDJ.8.e53014>
- GBIF derived datasets: <https://www.gbif.org/derived-dataset/about> and
  <https://docs.ropensci.org/rgbif/reference/derived_dataset.html>
- JOSS submission requirements and review criteria:
  <https://joss.readthedocs.io/en/latest/submitting.html>
- Posit Connect Cloud usage credits, plan limits and content settings:
  <https://docs.posit.co/connect-cloud/user/usage.html> and
  <https://docs.posit.co/connect-cloud/user/manage/content_settings.html>
