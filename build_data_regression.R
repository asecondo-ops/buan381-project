# ==============================================================================
# SCRIPPS PIER SEA-SURFACE TEMPERATURE (REGRESSION TASK): BUILD THE DATASET
#
# Needs in your working directory: LaJolla_TEMP_1916-202606.csv
#   (Shore Stations Program, Scripps Pier; https://doi.org/10.6075/J06T0K0M)
# Needs internet on the first run (Open-Meteo weather download, then cached).
# Output folder: "scripps_project"
#
# Please cite the temperature record as the file's header asks, e.g.:
#   Carter, Flick, Terrill, Beckhaus, Martin, Fey, Walker, Largier & McGowan (2022).
#   Shore Stations Program - La Jolla, Scripps Pier (La Jolla Archive, 2026-09-30).
#   UC San Diego Library Digital Collections. https://doi.org/10.6075/J06T0K0M
#
# CHANGES IN THIS VERSION (all are about honest out-of-sample evaluation)
#   1. sst_change_1d / sst_change_7d are no longer in the modelling file. They are
#      built from the output (sst_c minus an earlier sst_c), so they are leakage if
#      used as inputs. They now go to a separate file, used only for the leakage demo.
#   2. Added `year`. Consecutive rows are strongly autocorrelated, so the activity
#      can offer a "hold out the latest year" option next to the course's random
#      70/30 partition. (No fixed train/test column: the page partitions by seed.)
#   3. Inputs are rounded (4 decimals; 6 for doy_sin/doy_cos) so the CSV, the HTML
#      page and the R/Python replication scripts all read identical numbers.
#   4. SCRIPPS_FILE is now a relative path (the old line held a personal Windows path
#      and assigned the variable twice).
#   5. The cleaning log records the spacing of the rows, and the script stops if a
#      leakage column ends up in the modelling file.
# ==============================================================================

# ==============================================================================
# 0. SETUP AND SETTINGS
# ==============================================================================
if (!"tidyverse" %in% rownames(installed.packages())) {
  install.packages("tidyverse", repos = "https://cloud.r-project.org")
}
suppressPackageStartupMessages(library(tidyverse))   # includes lubridate
options(timeout = 300)

SCRIPPS_FILE <- "LaJolla_TEMP_1916-202606.csv"   # keep this file in the working directory
if (!file.exists(SCRIPPS_FILE)) stop("Put ", SCRIPPS_FILE, " in the working directory: ", getwd())
OUT_DIR <- "scripps_project"
dir.create(OUT_DIR, showWarnings = FALSE)

START_DATE <- as.Date("2015-01-01")
END_DATE   <- as.Date("2025-12-31")   # the Scripps file runs through 2026-06-30
STRIDE     <- 5                       # keep every STRIDE-th calendar day (1 = every day)
LAT <- 32.87; LON <- -117.26          # Scripps Pier, La Jolla (approximate)

# The inputs: trailing averages of weather ENDING YESTERDAY, so nothing from the
# day being predicted (or later) is used. Yesterday's sea temperature is NOT an input.
inputs <- c("air_temp_1d", "air_temp_7d", "air_temp_14d", "air_temp_30d",
            "solar_7d", "solar_30d", "wind_7d", "humidity_7d",
            "doy_sin", "doy_cos")

# ==============================================================================
# 1. CLEANING LOG HELPER
# ==============================================================================
cleaning_log <- tibble(step = character(), rows = integer(), note = character())
log_step <- function(df, step, note = "") {
  cleaning_log <<- bind_rows(cleaning_log,
                             tibble(step = step, rows = nrow(df), note = note))
  cat(sprintf("%-55s %6d  %s\n", step, nrow(df), note))
  df
}

# ==============================================================================
# 2. SCRIPPS PIER SURFACE TEMPERATURE
# ==============================================================================
# The file starts with a long header block; find the real column-header row.
lines <- read_lines(SCRIPPS_FILE)
hdr <- which(str_starts(lines, "YEAR,"))[1]
if (is.na(hdr)) stop("Could not find the YEAR,MONTH,DAY header row in ", SCRIPPS_FILE)

scripps <- read_csv(I(paste(lines[hdr:length(lines)], collapse = "\n")),
                    na = c("", "NA", "NaN"), show_col_types = FALSE) %>%
  select(YEAR, MONTH, DAY, TIME_PST, SURF_TEMP_C, SURF_FLAG) %>%
  mutate(date = make_date(YEAR, MONTH, DAY),
         sample_hour_pst = TIME_PST %/% 100) %>%
  filter(date >= START_DATE - 7, date <= END_DATE) %>%
  log_step("0. Scripps rows in date range", "includes 7 warm-up days for changes")

stopifnot(!anyDuplicated(scripps$date))

sst <- scripps %>%
  filter(!is.na(SURF_TEMP_C)) %>%
  log_step("1. Drop days with no surface temperature") %>%
  filter(SURF_FLAG == 0) %>%
  log_step("2. Keep flag 0 only", "drops illegible / uncertain / conflicting entries") %>%
  transmute(date, sst_c = SURF_TEMP_C, sample_hour_pst)

# ==============================================================================
# 3. WEATHER FROM OPEN-METEO (HOURLY, CACHED) -> DAILY -> TRAILING FEATURES
# ==============================================================================
time_spec <- cols(time = col_character())

read_open_meteo <- function(url, tries = 4, wait = 30) {
  for (i in seq_len(tries)) {
    txt <- tryCatch(read_lines(url), error = function(e) NULL)
    if (!is.null(txt)) {
      start <- which(str_starts(txt, "time"))[1]
      if (!is.na(start)) {
        return(read_csv(I(paste(txt[start:length(txt)], collapse = "\n")),
                        col_types = time_spec))
      }
    }
    if (i < tries) {
      cat("  attempt", i, "failed; waiting", wait * i, "seconds...\n")
      Sys.sleep(wait * i)
    }
  }
  stop("Could not download after ", tries, " attempts: ", url)
}

wx_file <- file.path(OUT_DIR, "raw_scripps_weather_hourly.csv")   # untouched raw download
if (file.exists(wx_file)) {
  wx <- read_csv(wx_file, col_types = time_spec)
} else {
  wx <- map_dfr(year(START_DATE - 35):year(END_DATE), function(yr) {
    s <- max(as.Date(paste0(yr, "-01-01")), START_DATE - 35)
    e <- min(as.Date(paste0(yr, "-12-31")), END_DATE)
    cat("Downloading weather", as.character(s), "to", as.character(e), "...\n")
    Sys.sleep(2)  # respect API rate limits
    read_open_meteo(paste0(
      "https://archive-api.open-meteo.com/v1/archive?",
      "latitude=", LAT, "&longitude=", LON,
      "&start_date=", s, "&end_date=", e,
      "&hourly=temperature_2m,relative_humidity_2m,wind_speed_10m,shortwave_radiation",
      "&timezone=America%2FLos_Angeles&format=csv"))
  })
  write_csv(wx, wx_file)
}
names(wx) <- str_remove(names(wx), " \\(.*\\)$")

daily <- wx %>%
  mutate(date = as_date(substr(as.character(time), 1, 10))) %>%
  group_by(date) %>%
  summarise(temp = mean(temperature_2m), humidity = mean(relative_humidity_2m),
            wind = mean(wind_speed_10m), solar = mean(shortwave_radiation),
            n_hours = n(), .groups = "drop") %>%
  complete(date = seq(min(date), max(date), by = "day")) %>%
  arrange(date)
if (any(daily$n_hours != 24, na.rm = TRUE)) warning("Some days do not have 24 hourly rows.")
if (anyNA(daily$temp)) warning("Some calendar days have no weather data.")

# Mean of the k days BEFORE each day (t-k ... t-1): today is never included.
trailing_mean <- function(x, k) {
  out <- rep(NA_real_, length(x))
  for (i in (k + 1):length(x)) out[i] <- mean(x[(i - k):(i - 1)])
  out
}

features <- daily %>%
  mutate(
    air_temp_1d  = lag(temp, 1),
    air_temp_7d  = trailing_mean(temp, 7),
    air_temp_14d = trailing_mean(temp, 14),
    air_temp_30d = trailing_mean(temp, 30),
    solar_7d     = trailing_mean(solar, 7),
    solar_30d    = trailing_mean(solar, 30),
    wind_7d      = trailing_mean(wind, 7),
    humidity_7d  = trailing_mean(humidity, 7),
    doy_sin = sin(2 * pi * yday(date) / 365.25),
    doy_cos = cos(2 * pi * yday(date) / 365.25),
    season = case_when(month(date) %in% c(12, 1, 2) ~ "winter",
                       month(date) %in% 3:5          ~ "spring",
                       month(date) %in% 6:8          ~ "summer",
                       TRUE                          ~ "fall")
  ) %>%
  select(date, all_of(inputs), season)

# ==============================================================================
# 4. COMBINE, THIN, EXPORT
# ==============================================================================
# Day-to-day and 7-day changes in sea temperature are built FROM THE OUTPUT, so they
# are leakage as inputs. They are kept only for the signal check below and for the
# leakage demo in the activity, and are written to their own file.
sst_daily <- tibble(date = seq(START_DATE - 7, END_DATE, by = "day")) %>%
  left_join(sst, by = "date") %>%
  arrange(date) %>%
  mutate(sst_change_1d = sst_c - lag(sst_c, 1),
         sst_change_7d = sst_c - lag(sst_c, 7))

model_all <- features %>%
  inner_join(sst_daily, by = "date") %>%
  filter(date >= START_DATE, !is.na(sst_c)) %>%
  drop_na(all_of(inputs)) %>%
  log_step("3. Days with temperature AND full weather history")

dataset <- model_all %>%
  filter(as.integer(date - START_DATE) %% STRIDE == 0) %>%
  log_step(paste0("4. Keep every ", STRIDE, "th calendar day"),
           paste("start", START_DATE)) %>%
  mutate(year = year(date),
         # Round so the CSV, the HTML page and the R/Python replication scripts
         # all read identical numbers.
         across(all_of(setdiff(inputs, c("doy_sin", "doy_cos"))), ~ round(.x, 4)),
         doy_sin = round(doy_sin, 6),
         doy_cos = round(doy_cos, 6)) %>%
  select(date, year, sst_c, all_of(inputs), season, sample_hour_pst)

if (nrow(dataset) < 300) stop("Fewer than 300 usable rows; widen the dates or lower STRIDE.")
stopifnot(!anyNA(dataset),
          !any(grepl("sst_change", names(dataset))))   # no output-derived column in the model file

# Row spacing: rows are STRIDE days apart except where SST was missing or flagged.
gaps <- as.integer(diff(dataset$date))
cleaning_log <- bind_rows(cleaning_log, tibble(
  step = "5. Row spacing after thinning", rows = nrow(dataset),
  note = paste0(sum(gaps == STRIDE), " gaps of ", STRIDE, " days; ", sum(gaps > STRIDE),
                " longer gaps (max ", max(gaps), " days) where SST was missing or flagged")))
cat("\nRow spacing (days):\n"); print(table(gaps))
cat("\nRows by year:\n"); print(table(dataset$year))

write_csv(dataset, file.path(OUT_DIR, "scripps_sst_dataset.csv"))
write_csv(cleaning_log, file.path(OUT_DIR, "scripps_cleaning_log.csv"))

# Leakage-demo file: NEVER used as inputs. SST has 0.1 C resolution, so round to 1 decimal.
leak_demo <- dataset %>%
  select(date) %>%
  left_join(select(model_all, date, sst_change_1d, sst_change_7d), by = "date") %>%
  mutate(across(c(sst_change_1d, sst_change_7d), ~ round(.x, 1)))
write_csv(leak_demo, file.path(OUT_DIR, "scripps_sst_leakage_demo.csv"))

# ==============================================================================
# 5. SIGNAL CHECK (IN-SAMPLE, FOR ORIENTATION ONLY; NOT YOUR FINAL NUMBERS)
# ==============================================================================
cat("\nRows in final dataset:", nrow(dataset), "\n")
cat("Sea temperature (C): mean", round(mean(dataset$sst_c), 2),
    " sd", round(sd(dataset$sst_c), 2),
    " range", min(dataset$sst_c), "to", max(dataset$sst_c), "\n")

cors <- sapply(inputs, function(v) cor(dataset[[v]], dataset$sst_c))
cat("\n--- Correlation of each input with sst_c (sorted by |r|) ---\n")
print(round(cors[order(-abs(cors))], 3))
key_input <- names(which.max(abs(cors)))
cat("\nKey input (highest |r|):", key_input, "\n")
cat("Its quartiles (spline knots would sit here):\n")
print(quantile(dataset[[key_input]], c(.25, .5, .75)))

# Collinearity among the inputs (motivates ridge / lasso)
cat("\nLargest absolute correlations between inputs:\n")
cm <- abs(cor(dataset[inputs])); cm[lower.tri(cm, diag = TRUE)] <- NA
print(head(sort(cm, decreasing = TRUE), 6) %>% round(3))

r2_season <- summary(lm(sst_c ~ doy_sin + doy_cos, data = dataset))$r.squared
r2_full   <- summary(lm(reformulate(inputs, "sst_c"), data = dataset))$r.squared
cat("\nIn-sample R2, season only (doy_sin + doy_cos):", round(r2_season, 3), "\n")
cat("In-sample R2, all inputs:                     ", round(r2_full, 3), "\n")

# Serial dependence: why random folds are optimistic and year-blocked folds are not
res_season <- resid(lm(sst_c ~ doy_sin + doy_cos, data = dataset))
cat("Lag-1 autocorrelation of sst_c:                ",
    round(cor(dataset$sst_c[-1], dataset$sst_c[-nrow(dataset)]), 3), "\n")
cat("Lag-1 autocorrelation after removing season:    ",
    round(cor(res_season[-1], res_season[-length(res_season)]), 3), "\n")

cat("\n--- Would a CHANGE in temperature be a better output? ---\n")
for (out in c("sst_change_1d", "sst_change_7d")) {
  d  <- model_all %>% drop_na(all_of(out))
  cc <- sapply(inputs, function(v) cor(d[[v]], d[[out]]))
  top <- names(sort(abs(cc), decreasing = TRUE))[1:3]
  cat(out, "(n =", nrow(d), ", sd =", round(sd(d[[out]]), 2), "C)\n",
      "  strongest inputs:", paste0(top, " (r = ", round(cc[top], 3), ")", collapse = "; "), "\n",
      "  in-sample R2, all inputs:",
      round(summary(lm(reformulate(inputs, out), data = d))$r.squared, 3), "\n")
}

p <- ggplot(dataset, aes(.data[[key_input]], sst_c, color = season)) +
  geom_point(alpha = 0.6) +
  labs(title = paste("Sea-surface temperature vs.", key_input),
       x = key_input, y = "Scripps Pier surface temperature (C)") +
  theme_minimal()
print(p)
ggsave(file.path(OUT_DIR, "plot_key_input.png"), p, width = 7, height = 4.5, dpi = 150)

# ==============================================================================
# 6. DATA DICTIONARY (STARTING POINT FOR YOUR CODEBOOK; VERIFY SOURCES AND UNITS)
# ==============================================================================
src_sio <- "Shore Stations Program, Scripps Pier, https://doi.org/10.6075/J06T0K0M"
src_era <- "ERA5 reanalysis via Open-Meteo historical API, https://open-meteo.com/en/docs/historical-weather-api"
dictionary <- tribble(
  ~variable, ~role, ~type, ~units, ~description, ~source,
  "date", "id", "date", "", "Calendar date (Pacific time)", "",
  "year", "helper, not an input", "integer", "", "Calendar year; used only for the optional hold-out-latest-year partition", "derived",
  "sst_c", "OUTPUT", "numeric", "deg C", "Daily surface (~0.5 m) water temperature at Scripps Pier, flag 0 only; 0.1 C resolution", src_sio,
  "air_temp_1d", "input", "numeric", "deg C", "Mean air temperature yesterday", src_era,
  "air_temp_7d", "input", "numeric", "deg C", "Mean air temperature over the 7 days ending yesterday", src_era,
  "air_temp_14d", "input", "numeric", "deg C", "Mean air temperature over the 14 days ending yesterday", src_era,
  "air_temp_30d", "input", "numeric", "deg C", "Mean air temperature over the 30 days ending yesterday", src_era,
  "solar_7d", "input", "numeric", "W/m2", "Mean shortwave radiation, 7 days ending yesterday", src_era,
  "solar_30d", "input", "numeric", "W/m2", "Mean shortwave radiation, 30 days ending yesterday", src_era,
  "wind_7d", "input", "numeric", "km/h", "Mean 10 m wind speed, 7 days ending yesterday", src_era,
  "humidity_7d", "input", "numeric", "%", "Mean relative humidity, 7 days ending yesterday", src_era,
  "doy_sin", "input", "numeric", "", "Sine of day of year (season, cyclical)", "derived",
  "doy_cos", "input", "numeric", "", "Cosine of day of year (season, cyclical)", "derived",
  "season", "NOT an input", "categorical", "", "winter (Dec-Feb), spring, summer, fall; for coloring plots; redundant with doy_sin/doy_cos", "derived",
  "sample_hour_pst", "NOT an input", "integer", "hour", "Hour of day the water sample was taken (nuisance information)", src_sio,
  "sst_change_1d", "LEAKAGE (separate file)", "numeric", "deg C", "sst_c minus the previous day's sst_c; built from the output; scripps_sst_leakage_demo.csv only", "derived",
  "sst_change_7d", "LEAKAGE (separate file)", "numeric", "deg C", "sst_c minus sst_c seven days earlier; built from the output; scripps_sst_leakage_demo.csv only", "derived"
)
write_csv(dictionary, file.path(OUT_DIR, "scripps_data_dictionary.csv"))

cat("\nDone. Files are in:", normalizePath(OUT_DIR), "\n")
