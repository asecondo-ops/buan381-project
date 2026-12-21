 SUNSET AFTERGLOW (SAN DIEGO): STANDALONE DATA PIPELINE
# Runs from a fresh R session with no cached files. Needs an internet connection
# on the first run. Everything is written to the folder "sunset_project" inside
# your current working directory. Re-running reuses the downloaded raw files.
# ==============================================================================

# ==============================================================================
# 0. SETUP: PACKAGES, FOLDER, SETTINGS
# ==============================================================================
needed <- c("tidyverse", "suncalc")
to_install <- needed[!needed %in% rownames(installed.packages())]
if (length(to_install)) {
  install.packages(to_install, repos = "https://cloud.r-project.org")
}
suppressPackageStartupMessages({
  library(tidyverse)   # includes readr, dplyr, ggplot2, lubridate
  library(suncalc)
})

options(timeout = 300)

OUT_DIR <- "sunset_project"
dir.create(OUT_DIR, showWarnings = FALSE)
cat("Output folder:", normalizePath(OUT_DIR), "\n")

LAT <- 32.78;  LON <- -117.20          # coastal San Diego point
LAT_OFF <- 32.78; LON_OFF <- -118.20   # offshore point ~1 degree west (upwind sky)
TZ  <- "America/Los_Angeles"
YEARS <- 2023:2025

# Afterglow label: a "canvas" of mid/high cloud plus a mostly clear low-level
# horizon. canvas = max(mid cloud %, high cloud %), averaged over the sunset
# window. These cutoffs are YOUR stated assumptions (see the sensitivity table):
#   CANVAS_MIN: below this the sky is effectively clear, so nothing to light up
#   CANVAS_MAX: 100 = no cap (a thick but broken deck can still glow)
#   LOW_MAX:    above this, marine layer / low cloud blocks the horizon
CANVAS_MIN <- 10
CANVAS_MAX <- 100
LOW_MAX    <- 30

USE_AEROSOLS <- TRUE   # set FALSE to skip the air-quality download

# ==============================================================================
# 1. HELPERS: FETCH / CACHE OPEN-METEO CSVs
# ==============================================================================
# Read `time` as text so readr never applies a timezone to it. The API already
# returns local clock time because we request timezone=America/Los_Angeles.
time_spec <- cols(time = col_character())

read_open_meteo <- function(url, tries = 4, wait = 30) {
  for (i in seq_len(tries)) {
    txt <- tryCatch(read_lines(url), error = function(e) NULL)
    if (!is.null(txt)) {
      start <- which(str_starts(txt, "time"))[1]   # header row (after metadata)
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

load_or_fetch <- function(file, url_for_year, tries = 4, wait = 30) {
  path <- file.path(OUT_DIR, file)
  if (file.exists(path)) return(read_csv(path, col_types = time_spec))
  out <- map_dfr(YEARS, function(yr) {
    cat("Downloading", file, "- year", yr, "...\n")
    Sys.sleep(2)  # respect API rate limits
    read_open_meteo(url_for_year(yr), tries = tries, wait = wait)
  })
  write_csv(out, path)
  out
}

archive_url <- function(lat, lon, vars) {
  function(yr) paste0(
    "https://archive-api.open-meteo.com/v1/archive?",
    "latitude=", lat, "&longitude=", lon,
    "&start_date=", yr, "-01-01&end_date=", yr, "-12-31",
    "&hourly=", vars, "&timezone=America%2FLos_Angeles&format=csv"
  )
}

aerosol_url <- function(yr) paste0(
  "https://air-quality-api.open-meteo.com/v1/air-quality?",
  "latitude=", LAT, "&longitude=", LON,
  "&start_date=", yr, "-01-01&end_date=", yr, "-12-31",
  "&hourly=aerosol_optical_depth&timezone=America%2FLos_Angeles&format=csv"
)

# Strip units from column names and parse local date / hour from the text
# timestamp (no timezone conversion, so no DST or UTC-shift problems).
prep_hourly <- function(df) {
  names(df) <- str_remove(names(df), " \\(.*\\)$")
  df %>% mutate(
    time = as.character(time),
    date = as_date(substr(time, 1, 10)),
    hour = as.integer(substr(time, 12, 13))
  )
}

# ==============================================================================
# 2. LOAD THE THREE SOURCES
# ==============================================================================
coast <- load_or_fetch(
  "raw_sd_weather_hourly.csv",
  archive_url(LAT, LON,
              "temperature_2m,relative_humidity_2m,dew_point_2m,surface_pressure,cloud_cover_low,cloud_cover_mid,cloud_cover_high,wind_speed_10m,shortwave_radiation")
) %>% prep_hourly()

offshore <- load_or_fetch(
  "raw_offshore_weather_hourly.csv",
  archive_url(LAT_OFF, LON_OFF, "cloud_cover_low,cloud_cover_mid,cloud_cover_high")
) %>% prep_hourly()

aerosol <- NULL
if (USE_AEROSOLS) {
  aerosol <- tryCatch(
    load_or_fetch("raw_sd_aerosol_hourly.csv", aerosol_url, tries = 2, wait = 5) %>%
      prep_hourly(),
    error = function(e) {
      warning("Aerosol download failed, continuing without it: ", conditionMessage(e))
      NULL
    }
  )
}

# Sanity check: all 24 hours should appear, ~1,095 rows each (3 years)
print(table(coast$hour))

# ==============================================================================
# 3. PREDICTORS (ALL KNOWN BY NOON, NO TARGET LEAKAGE)
# ==============================================================================
noon_coast <- coast %>%
  filter(hour == 12) %>%
  transmute(
    date,
    year = year(date),
    doy_sin = sin(2 * pi * yday(date) / 365.25),   # season, cyclical
    doy_cos = cos(2 * pi * yday(date) / 365.25),
    temp_noon       = temperature_2m,
    humidity_noon   = relative_humidity_2m,
    dew_spread_noon = temperature_2m - dew_point_2m,
    pressure_noon   = surface_pressure,
    low_cloud_noon  = cloud_cover_low,
    mid_cloud_noon  = cloud_cover_mid,
    high_cloud_noon = cloud_cover_high,
    wind_noon       = wind_speed_10m,
    solar_noon      = shortwave_radiation
  )

# Tendency: how conditions changed from 9 AM to noon (thickening vs. burning off)
am9_coast <- coast %>%
  filter(hour == 9) %>%
  transmute(date,
            low9 = cloud_cover_low, mid9 = cloud_cover_mid,
            high9 = cloud_cover_high, pressure9 = surface_pressure)

# Upwind sky: noon cloud cover at the offshore point
noon_offshore <- offshore %>%
  filter(hour == 12) %>%
  transmute(date,
            off_low_noon  = cloud_cover_low,
            off_mid_noon  = cloud_cover_mid,
            off_high_noon = cloud_cover_high)

predictors_df <- noon_coast %>%
  inner_join(am9_coast, by = "date") %>%
  mutate(
    d_low_cloud  = low_cloud_noon  - low9,
    d_mid_cloud  = mid_cloud_noon  - mid9,
    d_high_cloud = high_cloud_noon - high9,
    d_pressure   = pressure_noon   - pressure9
  ) %>%
  select(-low9, -mid9, -high9, -pressure9) %>%
  inner_join(noon_offshore, by = "date")

if (!is.null(aerosol)) {
  noon_aerosol <- aerosol %>%
    filter(hour == 12) %>%
    transmute(date, aod_noon = aerosol_optical_depth)
  predictors_df <- predictors_df %>% left_join(noon_aerosol, by = "date")
  # If aerosol coverage has big gaps, drop the column rather than lose rows
  na_share <- mean(is.na(predictors_df$aod_noon))
  if (na_share > 0.05) {
    warning("aod_noon is ", round(na_share * 100, 1),
            "% missing; dropping it instead of dropping rows.")
    predictors_df <- select(predictors_df, -aod_noon)
  }
}

# ==============================================================================
# 4. OUTCOME: SUNSET-AWARE WINDOW + BAND LABEL
# ==============================================================================
# Actual sunset time per date as a local clock hour (19.5 = 7:30 PM)
sunset_times <- getSunlightTimes(
  date = sort(unique(coast$date)),
  lat = LAT, lon = LON, keep = "sunset", tz = TZ
) %>%
  transmute(date = as_date(date),
            sunset_hr = hour(sunset) + minute(sunset) / 60)

make_label <- function(canvas, low,
                       canvas_min = CANVAS_MIN, canvas_max = CANVAS_MAX,
                       low_max = LOW_MAX) {
  as.integer(canvas >= canvas_min & canvas <= canvas_max & low <= low_max)
}

# Window = hour containing sunset, plus one hour either side
sunset_outcome <- coast %>%
  inner_join(sunset_times, by = "date") %>%
  filter(hour >= floor(sunset_hr) - 1, hour <= floor(sunset_hr) + 1) %>%
  group_by(date) %>%
  summarise(
    high_cloud_sunset = mean(cloud_cover_high, na.rm = TRUE),
    mid_cloud_sunset  = mean(cloud_cover_mid,  na.rm = TRUE),
    low_cloud_sunset  = mean(cloud_cover_low,  na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(
    canvas_sunset = pmax(high_cloud_sunset, mid_cloud_sunset),
    has_afterglow = make_label(canvas_sunset, low_cloud_sunset)
  )

# Describe: where do San Diego sunset skies actually fall? (share of days)
cat("\n--- Sunset sky distribution (share of days) ---\n")
print(sunset_outcome %>% summarise(
  canvas_lt_5  = round(mean(canvas_sunset < 5), 3),
  canvas_lt_10 = round(mean(canvas_sunset < 10), 3),
  canvas_gt_70 = round(mean(canvas_sunset > 70), 3),
  low_gt_50    = round(mean(low_cloud_sunset > 50), 3)
))

# How sensitive is class balance to the (subjective) cutoffs?
cat("\n--- Label sensitivity: % of days labeled afterglow ---\n")
sensitivity <- expand_grid(canvas_min = c(1, 5, 10, 20),
                           canvas_max = c(70, 90, 100),
                           low_max    = c(30, 50, 70)) %>%
  mutate(
    afterglow_share = pmap_dbl(list(canvas_min, canvas_max, low_max),
                               ~ mean(make_label(sunset_outcome$canvas_sunset,
                                                 sunset_outcome$low_cloud_sunset,
                                                 canvas_min = ..1, canvas_max = ..2, low_max = ..3))),
    minority_share = pmin(afterglow_share, 1 - afterglow_share)
  ) %>%
  mutate(across(c(afterglow_share, minority_share), ~ round(.x * 100, 1)),
         chosen = if_else(canvas_min == CANVAS_MIN & canvas_max == CANVAS_MAX &
                            low_max == LOW_MAX, "<== current", ""))
print(sensitivity, n = Inf)

# ==============================================================================
# 5. COMBINE, CHECK, TIME-BASED SPLIT & EXPORT
# ==============================================================================
n_before <- nrow(predictors_df)
clf_clean <- predictors_df %>%
  inner_join(sunset_outcome, by = "date") %>%
  drop_na() %>%
  mutate(split = if_else(year <= 2024, "train", "test")) %>%
  relocate(date, year, split)
cat("\nRows dropped for missing values:", n_before - nrow(clf_clean), "\n")

if (nrow(clf_clean) < 300) stop("Fewer than 300 usable rows; check the downloads.")

write_csv(clf_clean, file.path(OUT_DIR, "classification_clean_sunset.csv"))

minority <- min(prop.table(table(clf_clean$has_afterglow)))
cat("Total observations (N):", nrow(clf_clean), "\n")
cat("Minority class share (%):", round(minority * 100, 1), "%\n")
if (minority < 0.20) warning("Minority class is below 20%: adjust the cutoffs in section 0.")

cat("\nLabel counts by split:\n")
print(table(clf_clean$split, clf_clean$has_afterglow))
cat("\nLabel share (%) by split:\n")
split_share <- round(prop.table(table(clf_clean$split, clf_clean$has_afterglow), 1) * 100, 1)
print(split_share)
if (any(apply(split_share, 1, min) < 20)) {
  warning("Minority class is below 20% within the train or test split.")
}

# IMPORTANT: columns ending in "_sunset" (and canvas_sunset) are outcome-side:
# they exist so the label can be rebuilt with different cutoffs. Never use them
# as predictors. This vector is the leakage-safe predictor set:
predictors <- setdiff(names(clf_clean), c("date", "year", "split", "has_afterglow")) %>%
  discard(~ str_ends(.x, "_sunset"))
cat("\nPredictors:", paste(predictors, collapse = ", "), "\n")

# When modeling: train on split == "train", test on split == "test", and make
# the outcome a factor:
#   train <- clf_clean %>% filter(split == "train") %>%
#     select(all_of(c(predictors, "has_afterglow"))) %>%
#     mutate(has_afterglow = factor(has_afterglow))

# Data dictionary (starting point for your codebook; verify against Open-Meteo docs)
dictionary <- tribble(
  ~variable, ~description, ~units, ~source, ~role,
  "date", "Local calendar date", "", "Open-Meteo", "id, not a predictor",
  "year", "Calendar year, used for the train/test split", "", "derived", "split helper, not a predictor",
  "split", "train = 2023-2024, test = 2025", "", "derived", "split helper, not a predictor",
  "doy_sin", "Sine of day of year (season)", "", "derived", "predictor",
  "doy_cos", "Cosine of day of year (season)", "", "derived", "predictor",
  "temp_noon", "Air temperature at 2 m, 12:00", "deg C", "ERA5 via Open-Meteo", "predictor",
  "humidity_noon", "Relative humidity at 2 m, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "dew_spread_noon", "Temperature minus dew point, 12:00", "deg C", "derived", "predictor",
  "pressure_noon", "Surface pressure, 12:00", "hPa", "ERA5 via Open-Meteo", "predictor",
  "low_cloud_noon", "Low cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "mid_cloud_noon", "Mid cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "high_cloud_noon", "High cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "wind_noon", "Wind speed at 10 m, 12:00", "km/h", "ERA5 via Open-Meteo", "predictor",
  "solar_noon", "Shortwave radiation, 12:00", "W/m2", "ERA5 via Open-Meteo", "predictor",
  "d_low_cloud", "Low cloud change, 9:00 to 12:00", "percentage points", "derived", "predictor",
  "d_mid_cloud", "Mid cloud change, 9:00 to 12:00", "percentage points", "derived", "predictor",
  "d_high_cloud", "High cloud change, 9:00 to 12:00", "percentage points", "derived", "predictor",
  "d_pressure", "Surface pressure change, 9:00 to 12:00", "hPa", "derived", "predictor",
  "off_low_noon", "Offshore low cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "off_mid_noon", "Offshore mid cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "off_high_noon", "Offshore high cloud cover, 12:00", "%", "ERA5 via Open-Meteo", "predictor",
  "aod_noon", "Aerosol optical depth, 12:00", "unitless", "CAMS via Open-Meteo", "predictor",
  "high_cloud_sunset", "Mean high cloud in sunset window", "%", "ERA5 via Open-Meteo", "outcome-side, never a predictor",
  "mid_cloud_sunset", "Mean mid cloud in sunset window", "%", "ERA5 via Open-Meteo", "outcome-side, never a predictor",
  "low_cloud_sunset", "Mean low cloud in sunset window", "%", "ERA5 via Open-Meteo", "outcome-side, never a predictor",
  "canvas_sunset", "max(mid, high) cloud in sunset window", "%", "derived", "outcome-side, never a predictor",
  "has_afterglow", "1 if canvas in [CANVAS_MIN, CANVAS_MAX] and low cloud <= LOW_MAX (defaults 10, 100, 30)", "0/1", "derived", "OUTCOME"
) %>%
  filter(variable %in% names(clf_clean))
write_csv(dictionary, file.path(OUT_DIR, "sunset_data_dictionary.csv"))


