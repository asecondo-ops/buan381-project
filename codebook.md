# Codebook

Data sources, every variable, and every cleaning step for the two datasets in `data/`. The same content is in Part 9 of `index.html`.

## Sources

- **Scripps Pier sea-surface temperature.** Carter, M. L., Flick, R. E., Terrill, E., Beckhaus, E. C., Martin, K., Fey, C. L., Walker, P. W., Largier, J. L., & McGowan, J. A. (2022). Shore Stations Program - La Jolla, Scripps Pier (La Jolla Archive, 2026-09-30). In Shore Stations Program Data Archive: Current and Historical Coastal Ocean Temperature and Salinity Measurements from California Stations. UC San Diego Library Digital Collections. <https://doi.org/10.6075/J06T0K0M> File LaJolla_TEMP_1916-202606.csv, downloaded 2026-12-19. Surface (about 0.5 m) temperature, one sample a day.
- **Hourly weather, Scripps Pier (regression inputs).** ERA5 reanalysis served by Open-Meteo, archive endpoint (https://archive-api.open-meteo.com/v1/archive). Point 32.87 N, 117.26 W. Hourly 2 m air temperature, 2 m relative humidity, 10 m wind speed, shortwave radiation. <https://open-meteo.com/en/docs/historical-weather-api> Downloaded 2026-12-12, 2014-11-27 to 2025-12-31, local Pacific time.
- **Hourly weather, coastal San Diego (classification inputs and outcome).** ERA5 reanalysis served by Open-Meteo, archive endpoint. Point 32.78 N, 117.20 W. Hourly 2 m temperature, relative humidity, dew point, surface pressure, low/mid/high cloud cover, 10 m wind speed, shortwave radiation. <https://open-meteo.com/en/docs/historical-weather-api> Downloaded 2026-12-12, 2023-01-01 to 2025-12-31, local Pacific time.
- **Hourly cloud cover, offshore point (classification inputs).** ERA5 reanalysis served by Open-Meteo, archive endpoint. Point 32.78 N, 118.20 W, about one degree of longitude west of the coastal point (the upwind sky). Hourly low/mid/high cloud cover. <https://open-meteo.com/en/docs/historical-weather-api> Downloaded 2026-12-12.
- **Hourly aerosol optical depth (classification input).** CAMS global atmospheric composition forecasts/reanalysis served by Open-Meteo, air-quality endpoint (https://air-quality-api.open-meteo.com/v1/air-quality). Point 32.78 N, 117.20 W. <https://open-meteo.com/en/docs/air-quality-api> Downloaded 2026-12-12.
- **Sunset time.** Computed for each date at 32.78 N, 117.20 W with the R package suncalc (getSunlightTimes), local Pacific time. Not downloaded. <https://cran.r-project.org/package=suncalc> 

## Regression: `data/scripps_sst_dataset.csv` (748 rows, 15 columns)

Built by `scripts/build_data_regression.R`.

### Variables

| Variable | Role | Type | Units | Definition | Source |
|---|---|---|---|---|---|
| date | identifier | date |  | Calendar date, Pacific time. The day of the sea-temperature reading. | Shore Stations Program, Scripps Pier (https://doi.org/10.6075/J06T0K0M) |
| year | helper, not an input | integer |  | Calendar year of date. | derived |
| sst_c | OUTPUT | numeric | deg C | Daily surface (about 0.5 m) water temperature at Scripps Pier. Only readings with quality flag 0 are kept. Resolution 0.1 deg C. | Shore Stations Program, Scripps Pier (https://doi.org/10.6075/J06T0K0M) |
| air_temp_1d | input | numeric | deg C | Mean 2 m air temperature of yesterday (the one day before the reading date). | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| air_temp_7d | input | numeric | deg C | Mean air temperature over the 7 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| air_temp_14d | input | numeric | deg C | Mean air temperature over the 14 days ending yesterday. The strongest single input (used alone by the polynomial and spline models). | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| air_temp_30d | input | numeric | deg C | Mean air temperature over the 30 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| solar_7d | input | numeric | W/m2 | Mean shortwave radiation over the 7 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| solar_30d | input | numeric | W/m2 | Mean shortwave radiation over the 30 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| wind_7d | input | numeric | km/h | Mean 10 m wind speed over the 7 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| humidity_7d | input | numeric | % | Mean 2 m relative humidity over the 7 days ending yesterday. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| doy_sin | input | numeric |  | sin(2 pi d / 365.25), d = day of the year. Position in the yearly cycle. | derived |
| doy_cos | input | numeric |  | cos(2 pi d / 365.25), d = day of the year. Together with doy_sin it places the date on a circle, so 31 December sits next to 1 January. | derived |
| season | not an input | categorical |  | winter (Dec-Feb), spring (Mar-May), summer (Jun-Aug), fall (Sep-Nov). For colouring plots only; redundant with doy_sin and doy_cos. | derived |
| sample_hour_pst | not an input | integer | hour | Hour of the day (Pacific Standard Time) at which the water sample was taken. | Shore Stations Program, Scripps Pier (https://doi.org/10.6075/J06T0K0M) |

### Cleaning steps

| Step | What was done | Rows left | Note |
|---|---|---|---|
| 0 | Scripps rows in the date range 2014-12-25 to 2025-12-31 | 4025 | Includes 7 warm-up days before 2015-01-01 so that changes can be built. Not used as inputs. |
| 1 | Drop days with no surface temperature | 3716 | 4025 to 3716 rows. |
| 2 | Keep quality flag 0 only | 3683 | Drops illegible, uncertain or conflicting entries. |
| 3 | Keep days from 2015-01-01 that have a temperature and a full weather history | 3676 | The 30-day input needs 30 earlier days of weather; the download starts 2014-11-27, so none are lost. |
| 4 | Keep every 5th calendar day | 748 | Starting 2015-01-01 (day 0, 5, 10, ...). Consecutive daily readings are strongly autocorrelated; thinning reduces that dependence. |
| 5 | Row spacing (recorded, nothing dropped) | 748 | 697 gaps of 5 days and 50 longer gaps (longest 20 days) where the reading was missing or flagged. |

### Notes

- Weather inputs are trailing means ending yesterday; the day being predicted is never included, and yesterday's sea temperature is not an input.
- Inputs are rounded to 4 decimals (6 for doy_sin and doy_cos) so the file, this page and both scripts read identical numbers.
- sst_change_1d and sst_change_7d (sst_c minus an earlier sst_c) are built from the output, so they would be leakage; they are kept out of this file.
- Units for wind, radiation and pressure follow the Open-Meteo defaults (km/h, W/m2, hPa).

## Classification: `data/classification_clean_sunset.csv` (1096 rows, 27 columns)

Built by `scripts/build_data_classification.R`.

### Variables

| Variable | Role | Type | Units | Definition | Source |
|---|---|---|---|---|---|
| date | identifier | date |  | Local calendar date (Pacific time). | Open-Meteo |
| year | helper, not an input | integer |  | Calendar year of date. | derived |
| split | helper, not an input | text |  | train = 2023-2024, test = 2025. Not used by this page, which makes its own seeded random partition. | derived |
| doy_sin | input | numeric |  | sin(2 pi d / 365.25), d = day of the year. | derived |
| doy_cos | input | numeric |  | cos(2 pi d / 365.25), d = day of the year. | derived |
| temp_noon | input | numeric | deg C | 2 m air temperature at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| humidity_noon | input | numeric | % | 2 m relative humidity at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| dew_spread_noon | input | numeric | deg C | Air temperature minus dew point at 12:00. A small spread means moist air. | derived |
| pressure_noon | input | numeric | hPa | Surface pressure at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| low_cloud_noon | input | numeric | % | Low-level cloud cover at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| mid_cloud_noon | input | numeric | % | Mid-level cloud cover at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| high_cloud_noon | input | numeric | % | High-level cloud cover at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| wind_noon | input | numeric | km/h | 10 m wind speed at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| solar_noon | input | numeric | W/m2 | Shortwave radiation at 12:00. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| d_low_cloud | input | numeric | percentage points | Low cloud at 12:00 minus low cloud at 9:00. | derived |
| d_mid_cloud | input | numeric | percentage points | Mid cloud at 12:00 minus mid cloud at 9:00. | derived |
| d_high_cloud | input | numeric | percentage points | High cloud at 12:00 minus high cloud at 9:00. | derived |
| d_pressure | input | numeric | hPa | Surface pressure at 12:00 minus pressure at 9:00. | derived |
| off_low_noon | input | numeric | % | Low cloud cover at 12:00 at the offshore point (upwind sky). | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| off_mid_noon | input | numeric | % | Mid cloud cover at 12:00 at the offshore point. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| off_high_noon | input | numeric | % | High cloud cover at 12:00 at the offshore point. The input most correlated with the outcome. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| aod_noon | input | numeric | unitless | Aerosol optical depth at 12:00. | CAMS via Open-Meteo air-quality API (https://open-meteo.com/en/docs/air-quality-api) |
| high_cloud_sunset | outcome side, never an input | numeric | % | Mean high cloud cover over the three hourly values around sunset (the hour containing sunset, one hour before, one hour after). | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| mid_cloud_sunset | outcome side, never an input | numeric | % | Same window, mid-level cloud cover. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| low_cloud_sunset | outcome side, never an input | numeric | % | Same window, low-level cloud cover. | ERA5 reanalysis via Open-Meteo historical weather API (https://open-meteo.com/en/docs/historical-weather-api) |
| canvas_sunset | outcome side, never an input | numeric | % | max(mid_cloud_sunset, high_cloud_sunset): the cloud "canvas" that can catch the light. | derived |
| has_afterglow | OUTPUT | binary 0/1 |  | 1 when canvas_sunset is at least 10 and low_cloud_sunset is at most 30; otherwise 0. The cutoffs are an assumption (a clear sky has nothing to light up; low cloud blocks the horizon). | derived |

### Cleaning steps

| Step | What was done | Rows left | Note |
|---|---|---|---|
| 0 | Download three years of hourly data, 2023-01-01 to 2025-12-31 |  | Coastal weather, offshore cloud cover and aerosol optical depth; timestamps kept as local clock time, so there is no time-zone or daylight-saving conversion. |
| 1 | Build the noon inputs (hour 12) and the 9:00 values, join on date |  | Changes d_* = noon minus 9:00. Offshore noon cloud and noon aerosol joined by date. |
| 2 | Compute sunset time and the sunset-window cloud means |  | Window = the hour containing sunset plus one hour either side. canvas_sunset = max(mid, high); has_afterglow from the cutoffs above. |
| 3 | Join inputs and outcome, drop rows with a missing value | 1096 | No row was dropped: 365 + 366 + 365 = 1096 days. Aerosol coverage was complete, so aod_noon was kept. |
| 4 | Add the helper columns year and split | 1096 | split = train for 2023-2024 and test for 2025. |

### Notes

- Every input is measured at or before noon. The four *_sunset columns and canvas_sunset define the label, so using them as inputs would be leakage.
- Of the 1096 days, 285 (26.0%) are labelled afterglow and 811 are not.
- The cutoffs (10, 30) are a stated assumption: changing them changes the class balance.

## Raw files (`data/raw/`)

- `LaJolla_TEMP_1916-202606.csv`: Scripps Pier temperature record (header block, then one row per day).
- `raw_scripps_weather_hourly.csv`: hourly weather at the Scripps point (regression inputs).
- `raw_sd_weather_hourly.csv`, `raw_offshore_weather_hourly.csv`, `raw_sd_aerosol_hourly.csv`: hourly coastal weather, offshore cloud cover and aerosol optical depth (classification).
