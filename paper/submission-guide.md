# Publishing Biodiversity Explorer — outlet recommendation & checklist

This folder contains a manuscript draft ([`paper.md`](paper.md)) and references
([`references.bib`](references.bib)) for presenting the application in a
peer-reviewed venue.

## Recommended outlet

**[Biodiversity Data Journal](https://bdj.pensoft.net/) (BDJ), *Software
Description* article type.**

Why it is the best fit:

- BDJ is a biodiversity-informatics journal that explicitly publishes
  *Software Description* and *R Package* articles for tools built on data
  infrastructures such as GBIF (e.g. the GBIF-based *Taxonaut* tool).
- It is open access (CC BY 4.0), community peer-reviewed, and has **no
  six-month track-record or prior-impact requirement**.
- It expects exactly what this project already provides: openly licensed
  underlying data with persistent identifiers, and code in a public repository
  (archived with a DOI).

## Alternatives considered

| Venue | Fit | Notes |
|---|---|---|
| **Biodiversity Data Journal** — *Software Description* | **Best** | Biodiversity-specific; GBIF tooling precedent; open access; no maturity gate. |
| **Journal of Open Source Software (JOSS)** | Stretch | Excellent for research software, but gates on a **6-month public history, demonstrated research impact/adoption, and ideally a reusable library**. Viable *after* the app has been deployed and used, or once the data/logic layer is factored into an installable R package. |
| **SoftwareX** (Elsevier) | Good alternative | General software-paper journal; accepts tools without a biodiversity focus or maturity gate. |
| **Ecological Informatics** | Possible | Methods/tools for ecological data; expects a clearer methodological contribution. |
| **Methods in Ecology and Evolution** — *Applications* | Weaker | High-impact but expects methodological novelty; a visualisation tool is a harder sell. |

**This has already been done.** The engine is now the installable
[`gbifexplorer`](../gbifexplorer/) package (reproducible GBIF sampler + data
layer + its own test suite), and the app depends on it. The project is therefore
"a reusable library plus a reference app", which:

- makes **BDJ's *R Package* article type** an equally strong (arguably better)
  fit than *Software Description*; and
- keeps the **JOSS** route open once the repository has the required public
  track record — JOSS rewards exactly this library-plus-interface shape.

A further differentiator already in place is the cross-country conservation
comparison (`conservation_by_country()`), a view the GBIF portal does not offer.

## Pre-submission checklist

**Author metadata**
- [ ] Add your ORCID and affiliation in [`paper.md`](paper.md) (placeholders marked `TODO`).

**Citable data (important for any biodiversity venue)**
- [ ] Rebuild the dataset through the built-in downloads path to obtain a citable
      **DOI** (no rate limits, fully reproducible):
      `gbifexplorer::build_sample("biodiversity.db", method = "download")`.
      It needs the `rgbif` package and a free GBIF login in `GBIF_USER` /
      `GBIF_PWD` / `GBIF_EMAIL`, writes the DOI to `gbif_download_doi.txt`, and —
      since the raw extract can be large — is well suited to an HPC/cloud run.
      Cite that DOI in the paper and the app's *About* panel.
- [ ] The per-record `dataset_key` column (already present) keeps individual
      datasets attributable.

**Archived software (required for a DOI)**
- [ ] Make a tagged release on GitHub (e.g. `v1.0.0`).
- [ ] Connect the repository to **[Zenodo](https://zenodo.org/)** and archive the
      release to mint a software DOI; add the DOI badge to the README and the
      paper.

**Repository hygiene (already satisfied)**
- [x] OSI-approved licence ([`LICENSE`](../LICENSE), MIT for code).
- [x] Public repository, browsable, issue tracker enabled.
- [x] Automated tests and continuous integration.
- [x] Documentation (README) and a reproducible data pipeline.
- [x] `CITATION.cff` for machine-readable citation.

**Render the paper (JOSS-style preview)**
- [ ] Use the Open Journals `inara`/`openjournals/paperdraft` GitHub Action, or
      the local Docker image, to render `paper.md` + `references.bib` to PDF and
      check the citations resolve.

## Sources

- JOSS submission requirements and review criteria —
  <https://joss.readthedocs.io/en/latest/submitting.html>
- Biodiversity Data Journal, article types and author guidelines —
  <https://bdj.pensoft.net/about>
