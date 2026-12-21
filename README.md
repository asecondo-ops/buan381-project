# Selecting a Predictive Model

BUAN 381 interactive activity by Anthony Secondo, December 2026. One page teaches model selection on two problems:

- **Regression:** predict Scripps Pier sea-surface temperature (`sst_c`) from the preceding days' weather. 748 rows.
- **Classification:** predict whether a San Diego sunset has an afterglow (`has_afterglow`) from the weather known by noon. 1096 rows.

For each problem the page describes the data, compares candidate models by expected in-sample error and expected out-of-sample error (random partition, cross-validation), then tunes and regularizes each model (ridge and lasso, spline knots, tree depth) and tests whether that helped.

## Files

```
index.html        the interactive activity (open it by double-clicking)
README.md         this file
codebook.md       data sources and every cleaning step
prompt-log.md     the prompts that produced the final page
data/             cleaned .csv files, the two partition files, and data/raw/ (the downloaded source files)
scripts/          replication.R and replication.py (also build_data_regression.R and build_data_classification.R)
```

## Run the activity

Double-click `index.html`. It works offline in a current browser: one file, no server, no network requests, no external libraries. The data is embedded and every model is computed live. Every random step uses the visible seed in the page (default 2025, 70% training rows, K = 5 folds); the same seed always gives the same partition and the same tables.

## Run the replication scripts

Both scripts read the cleaned data and the partition files in `data/` (the partitions are what the page's "Download the row indices" buttons export at the default settings), rebuild every coefficient and error in both benchmark tables and both tuning tables, and print a table of the script's value, the page's value and the difference, flagging any difference beyond three significant digits. Expected result: `262 values compared, 0 flagged, 0 missing.`

- Python (needs numpy and pandas; takes a few minutes): `python3 scripts/replication.py`
- R (base R only): `Rscript scripts/replication.R`. In RStudio, set the working directory to this folder first with `setwd()`, then `source("scripts/replication.R")`.

Pass a different data folder as the first argument if you moved the files.

The copies of the scripts shown in Part 9 of the page expect all the CSV files next to the script; the copies in `scripts/` expect them in `data/`. The code is otherwise identical.

## Data

- Cleaned files: `data/scripps_sst_dataset.csv` and `data/classification_clean_sunset.csv`.
- Raw downloads are in `data/raw/`. `scripts/build_data_regression.R` and `scripts/build_data_classification.R` rebuild the cleaned files from the sources (they download from Open-Meteo on the first run).
- Sources: Scripps Pier temperature from the Shore Stations Program (https://doi.org/10.6075/J06T0K0M); weather from ERA5 reanalysis via the Open-Meteo APIs (https://open-meteo.com/en/docs/historical-weather-api and https://open-meteo.com/en/docs/air-quality-api). Details, variable definitions and every cleaning step are in `codebook.md`.

## Verification (at the default settings)

1. The page opens offline with no console errors.
2. The same seed gives the same partition and tables on every reload.
3. Every coefficient and error matches both scripts to at least three significant digits.
4. At λ = 0 each regularized model reproduces its unregularized coefficients.
5. The R and Python scripts agree with each other.
6. Every number quoted in the page text matches what the page computes.
