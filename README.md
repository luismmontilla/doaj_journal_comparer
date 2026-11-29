# DOAJ journal comparer

A small [Shiny](https://shiny.posit.co/) app for comparing a journal list (for example, a Subscribe to Open journal list) against the [Directory of Open Access Journals (DOAJ)](https://doaj.org/) catalogue.

The app loads the live DOAJ CSV export as **Table 1**, lets you upload your own CSV as **Table 2**, and shows which journals are unique to each list and which appear in both.

## What it does

- **Loads DOAJ data automatically** from <https://doaj.org/csv> once per session. The following fields are kept: journal title, print ISSN, online ISSN, country of publisher, country of organisation, journal licence, and the Open Journals Collective / Mirror Journal / Subscribe to Open flags.
- **Pre-filters the DOAJ side** before comparing:
  - multi-select filters for country of publisher, country of organisation, and journal licence;
  - yes/no/all filters for Open Journals Collective, Mirror Journal, and Subscribe to Open;
  - a **Load all DOAJ rows** button that clears every filter.
  - A counter shows how many DOAJ journals are shown after filtering versus in the full export.
- **Validates the uploaded CSV** and reports which required columns were found or are missing. Column names are matched case-insensitively after trimming whitespace.
- **Displays all three tables** as searchable/paginated DataTables: the filtered DOAJ table, the uploaded table, and the comparison results.
- **Compares the two lists** and produces three downloadable CSVs:
  - `only_in_doaj.csv` — rows present only in Table 1;
  - `only_in_user_file.csv` — rows present only in Table 2;
  - `common_journals.csv` — rows present in both.

## Upload format (Table 2)

Your CSV must contain these three columns (extra columns are allowed and ignored):

| Required column name | Used as |
| --- | --- |
| `Journal title` | Journal name |
| `Journal ISSN (print version)` | Print ISSN |
| `Journal EISSN (online version)` | Online ISSN |

Both bundled CSVs in this repository use these names and can be uploaded directly:

- `DeGruyter_S2O_journals_2026-2027.csv` — a De Gruyter S2O journal list for 2026–2027.
- `doaj_journal.csv` — a local snapshot of a DOAJ export.

These files are included as convenient examples/reference data; the app itself does not read them automatically. Table 1 always comes from the live DOAJ export.

## How matching works

A row is matched by an **exact composite key** made from the journal title, print ISSN, and online ISSN joined with `|`. In other words, a journal is considered "common" only when all three values are identical in both tables. Differences in case, spacing, or a missing ISSN on one side will prevent a match. Filters are applied to Table 1 before comparison, so changing a filter changes the comparison results.

## Running locally

Requirements:

- R (the dependency lockfile records R 4.6.0)
- Internet access, so the app can download <https://doaj.org/csv>

Dependencies are recorded in `renv.lock`. From the repository root:

```r
renv::restore()          # install the exact locked package versions
shiny::runApp("app.R")
```

Or from a terminal:

```sh
Rscript -e 'renv::restore(); shiny::runApp("app.R")'
```

Once the app starts, upload a CSV in the sidebar, adjust the DOAJ filters if needed, then inspect or download the three comparison tables.

## Technology

R, Shiny, bslib, dplyr, readr, and DT. All application logic lives in [`app.R`](app.R).

## LLM use

Development of this app was accelerated using [OpenCode](https://opencode.ai/), an AI coding assistant. The AI helped draft and refine code and documentation; the author reviewed and takes responsibility for the final result.

## License

MIT — see [LICENSE](LICENSE).
