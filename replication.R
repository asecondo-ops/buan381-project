#!/usr/bin/env Rscript
# Replication script (R) for "Selecting a Predictive Model".
#
# It reproduces, from the cleaned data and the partition file exported by the page, every number the page prints at its
# default settings (seed 2025, 70 % training rows, K = 5 folds, 3 spline knots, tree depth 4 with at least 10 rows per leaf):
#
#   1. the regression benchmark (Part 3):     every coefficient, the spline knots, and the 7 x 3 errors
#   2. the classification benchmark (Part 7): every coefficient, the logit/probit iteration counts, the LPM range counts,
#                                             the holdout confusion matrices and the 4 x 6 accuracy / AUC values
#   3. the regularization tables (Parts 4 and 8): tuned value, cross-validated error, and holdout error before and after,
#                                             for a ridge penalty and for a lasso penalty
#
# and prints a table that compares each value with the value the page printed and flags any difference beyond three
# significant digits.
#
# Files needed in ONE folder (or pass the folder as the first argument):
#   scripps_sst_dataset.csv, classification_clean_sunset.csv                     (the cleaned data)
#   partition_reg_seed2025_train70_K5.csv, partition_clf_seed2025_train70_K5.csv (the page's "Download the row indices" buttons)
#
# Base R only (no packages).  Run:   Rscript replicate_activity.R [folder]
# It takes a few minutes (every model is refit on every fold for every lambda).

# ------------------------------------------------------------------------------------------------------------------------
# 0. Settings.  These are the page's defaults; change them only together with the partition files.
# ------------------------------------------------------------------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
if (length(args) >= 1) {
  FOLDER <- args[1]
} else {
  file_arg <- sub("^--file=", "", commandArgs(FALSE)[grep("^--file=", commandArgs(FALSE))])
  # Project layout: scripts/replication.R reads the CSV files in ../data. When pasted into the console, it looks in
  # ./data, ../data and the working directory, in that order.
  if (length(file_arg) == 1) {
    FOLDER <- file.path(dirname(normalizePath(file_arg)), "..", "data")
  } else {
    cands <- c("data", file.path("..", "data"), ".")
    hit <- cands[file.exists(file.path(cands, "scripps_sst_dataset.csv"))]
    FOLDER <- if (length(hit)) hit[1] else getwd()
  }
}
# If you paste this script into RStudio or the console, set FOLDER yourself to the folder that holds the two data CSVs and the two
# partition CSVs, for example:  FOLDER <- "C:/Users/you/Documents/replication"   (or run setwd() there first).
for (f in c("scripps_sst_dataset.csv", "classification_clean_sunset.csv", "partition_reg_seed2025_train70_K5.csv", "partition_clf_seed2025_train70_K5.csv")) {
  if (!file.exists(file.path(FOLDER, f))) stop("Cannot find ", f, " in ", normalizePath(FOLDER, mustWork = FALSE),
    ". Put the four CSV files next to the script and set FOLDER (or setwd()) to that folder.", call. = FALSE)
}
SEED <- 2025                      # the page seed: used here ONLY for the order in which a tree tries its inputs (breaks exact ties)
KNOTS <- 3                        # interior knots of the benchmark spline (Part 3 control)
TREE_DEPTH <- 4; TREE_MIN_LEAF <- 10   # the benchmark trees
CONTROL_GRID <- 1:8               # spline knots 1..8 and tree depth 1..8 are tuned over these values
LAMBDA_LO <- c(reg = -4, clf = -5); LAMBDA_HI <- c(reg = 2, clf = 1)   # lambda grid: 0, then 40 values 10^seq(lo, hi)
CD_TOL <- 1e-10                   # coordinate descent / Newton stopping tolerance (the page uses 1e-12; the optimum is unique either way)

REG_INPUTS <- c("air_temp_1d", "air_temp_7d", "air_temp_14d", "air_temp_30d", "solar_7d", "solar_30d", "wind_7d", "humidity_7d", "doy_sin", "doy_cos")
REG_KEY <- "air_temp_14d"         # the single input of the polynomials and the spline
CLF_INPUTS <- c("doy_sin", "doy_cos", "temp_noon", "humidity_noon", "dew_spread_noon", "pressure_noon", "low_cloud_noon", "mid_cloud_noon",
                "high_cloud_noon", "wind_noon", "solar_noon", "d_low_cloud", "d_mid_cloud", "d_high_cloud", "d_pressure", "off_low_noon",
                "off_mid_noon", "off_high_noon", "aod_noon")

# ------------------------------------------------------------------------------------------------------------------------
# 1. The page's values (what its console prints at the default settings).  id -> value.
#    Ridge tuning values come from your console log; the lasso values come from the page's Print button with Lasso selected.
# ------------------------------------------------------------------------------------------------------------------------
PAGE_ID <- c(
  "reg.coef.poly1.b0",
  "reg.coef.poly1.b1",
  "reg.err.poly1.in",
  "reg.err.poly1.cv",
  "reg.err.poly1.hold",
  "reg.coef.poly2.b0",
  "reg.coef.poly2.b1",
  "reg.coef.poly2.b2",
  "reg.err.poly2.in",
  "reg.err.poly2.cv",
  "reg.err.poly2.hold",
  "reg.coef.poly3.b0",
  "reg.coef.poly3.b1",
  "reg.coef.poly3.b2",
  "reg.coef.poly3.b3",
  "reg.err.poly3.in",
  "reg.err.poly3.cv",
  "reg.err.poly3.hold",
  "reg.coef.poly4.b0",
  "reg.coef.poly4.b1",
  "reg.coef.poly4.b2",
  "reg.coef.poly4.b3",
  "reg.coef.poly4.b4",
  "reg.err.poly4.in",
  "reg.err.poly4.cv",
  "reg.err.poly4.hold",
  "reg.coef.spline.b0",
  "reg.coef.spline.b1",
  "reg.coef.spline.b2",
  "reg.coef.spline.b3",
  "reg.coef.spline.b4",
  "reg.err.spline.in",
  "reg.err.spline.cv",
  "reg.err.spline.hold",
  "reg.coef.linear.intercept",
  "reg.coef.linear.air_temp_1d",
  "reg.coef.linear.air_temp_7d",
  "reg.coef.linear.air_temp_14d",
  "reg.coef.linear.air_temp_30d",
  "reg.coef.linear.solar_7d",
  "reg.coef.linear.solar_30d",
  "reg.coef.linear.wind_7d",
  "reg.coef.linear.humidity_7d",
  "reg.coef.linear.doy_sin",
  "reg.coef.linear.doy_cos",
  "reg.err.linear.in",
  "reg.err.linear.cv",
  "reg.err.linear.hold",
  "reg.err.tree.in",
  "reg.err.tree.cv",
  "reg.err.tree.hold",
  "reg.knot.0",
  "reg.knot.1",
  "reg.knot.2",
  "reg.knot.3",
  "reg.knot.4",
  "reg.leaves.tree",
  "clf.coef.lpm.intercept",
  "clf.coef.lpm.doy_sin",
  "clf.coef.lpm.doy_cos",
  "clf.coef.lpm.temp_noon",
  "clf.coef.lpm.humidity_noon",
  "clf.coef.lpm.dew_spread_noon",
  "clf.coef.lpm.pressure_noon",
  "clf.coef.lpm.low_cloud_noon",
  "clf.coef.lpm.mid_cloud_noon",
  "clf.coef.lpm.high_cloud_noon",
  "clf.coef.lpm.wind_noon",
  "clf.coef.lpm.solar_noon",
  "clf.coef.lpm.d_low_cloud",
  "clf.coef.lpm.d_mid_cloud",
  "clf.coef.lpm.d_high_cloud",
  "clf.coef.lpm.d_pressure",
  "clf.coef.lpm.off_low_noon",
  "clf.coef.lpm.off_mid_noon",
  "clf.coef.lpm.off_high_noon",
  "clf.coef.lpm.aod_noon",
  "clf.bench.lpm.accIn",
  "clf.bench.lpm.accCv",
  "clf.bench.lpm.accHo",
  "clf.bench.lpm.aucIn",
  "clf.bench.lpm.aucCv",
  "clf.bench.lpm.aucHo",
  "clf.hold.lpm.tp",
  "clf.hold.lpm.fp",
  "clf.hold.lpm.fn",
  "clf.hold.lpm.tn",
  "clf.hold.lpm.sens",
  "clf.hold.lpm.spec",
  "clf.coef.logit.intercept",
  "clf.coef.logit.doy_sin",
  "clf.coef.logit.doy_cos",
  "clf.coef.logit.temp_noon",
  "clf.coef.logit.humidity_noon",
  "clf.coef.logit.dew_spread_noon",
  "clf.coef.logit.pressure_noon",
  "clf.coef.logit.low_cloud_noon",
  "clf.coef.logit.mid_cloud_noon",
  "clf.coef.logit.high_cloud_noon",
  "clf.coef.logit.wind_noon",
  "clf.coef.logit.solar_noon",
  "clf.coef.logit.d_low_cloud",
  "clf.coef.logit.d_mid_cloud",
  "clf.coef.logit.d_high_cloud",
  "clf.coef.logit.d_pressure",
  "clf.coef.logit.off_low_noon",
  "clf.coef.logit.off_mid_noon",
  "clf.coef.logit.off_high_noon",
  "clf.coef.logit.aod_noon",
  "clf.bench.logit.accIn",
  "clf.bench.logit.accCv",
  "clf.bench.logit.accHo",
  "clf.bench.logit.aucIn",
  "clf.bench.logit.aucCv",
  "clf.bench.logit.aucHo",
  "clf.hold.logit.tp",
  "clf.hold.logit.fp",
  "clf.hold.logit.fn",
  "clf.hold.logit.tn",
  "clf.hold.logit.sens",
  "clf.hold.logit.spec",
  "clf.coef.probit.intercept",
  "clf.coef.probit.doy_sin",
  "clf.coef.probit.doy_cos",
  "clf.coef.probit.temp_noon",
  "clf.coef.probit.humidity_noon",
  "clf.coef.probit.dew_spread_noon",
  "clf.coef.probit.pressure_noon",
  "clf.coef.probit.low_cloud_noon",
  "clf.coef.probit.mid_cloud_noon",
  "clf.coef.probit.high_cloud_noon",
  "clf.coef.probit.wind_noon",
  "clf.coef.probit.solar_noon",
  "clf.coef.probit.d_low_cloud",
  "clf.coef.probit.d_mid_cloud",
  "clf.coef.probit.d_high_cloud",
  "clf.coef.probit.d_pressure",
  "clf.coef.probit.off_low_noon",
  "clf.coef.probit.off_mid_noon",
  "clf.coef.probit.off_high_noon",
  "clf.coef.probit.aod_noon",
  "clf.bench.probit.accIn",
  "clf.bench.probit.accCv",
  "clf.bench.probit.accHo",
  "clf.bench.probit.aucIn",
  "clf.bench.probit.aucCv",
  "clf.bench.probit.aucHo",
  "clf.hold.probit.tp",
  "clf.hold.probit.fp",
  "clf.hold.probit.fn",
  "clf.hold.probit.tn",
  "clf.hold.probit.sens",
  "clf.hold.probit.spec",
  "clf.bench.tree.accIn",
  "clf.bench.tree.accCv",
  "clf.bench.tree.accHo",
  "clf.bench.tree.aucIn",
  "clf.bench.tree.aucCv",
  "clf.bench.tree.aucHo",
  "clf.hold.tree.tp",
  "clf.hold.tree.fp",
  "clf.hold.tree.fn",
  "clf.hold.tree.tn",
  "clf.hold.tree.sens",
  "clf.hold.tree.spec",
  "clf.iter.logit",
  "clf.dev.logit",
  "clf.iter.probit",
  "clf.dev.probit",
  "clf.range.train.below",
  "clf.range.train.above",
  "clf.range.hold.below",
  "clf.range.hold.above",
  "clf.leaves.tree",
  "tune.reg.ridge.poly1.value",
  "tune.reg.ridge.poly1.cv",
  "tune.reg.ridge.poly1.before",
  "tune.reg.ridge.poly1.after",
  "tune.reg.ridge.poly2.value",
  "tune.reg.ridge.poly2.cv",
  "tune.reg.ridge.poly2.before",
  "tune.reg.ridge.poly2.after",
  "tune.reg.ridge.poly3.value",
  "tune.reg.ridge.poly3.cv",
  "tune.reg.ridge.poly3.before",
  "tune.reg.ridge.poly3.after",
  "tune.reg.ridge.poly4.value",
  "tune.reg.ridge.poly4.cv",
  "tune.reg.ridge.poly4.before",
  "tune.reg.ridge.poly4.after",
  "tune.reg.ridge.spline.value",
  "tune.reg.ridge.spline.cv",
  "tune.reg.ridge.spline.before",
  "tune.reg.ridge.spline.after",
  "tune.reg.ridge.linear.value",
  "tune.reg.ridge.linear.cv",
  "tune.reg.ridge.linear.before",
  "tune.reg.ridge.linear.after",
  "tune.reg.ridge.tree.value",
  "tune.reg.ridge.tree.cv",
  "tune.reg.ridge.tree.before",
  "tune.reg.ridge.tree.after",
  "tune.reg.lasso.poly1.value",
  "tune.reg.lasso.poly1.cv",
  "tune.reg.lasso.poly1.before",
  "tune.reg.lasso.poly1.after",
  "tune.reg.lasso.poly2.value",
  "tune.reg.lasso.poly2.cv",
  "tune.reg.lasso.poly2.before",
  "tune.reg.lasso.poly2.after",
  "tune.reg.lasso.poly3.value",
  "tune.reg.lasso.poly3.cv",
  "tune.reg.lasso.poly3.before",
  "tune.reg.lasso.poly3.after",
  "tune.reg.lasso.poly4.value",
  "tune.reg.lasso.poly4.cv",
  "tune.reg.lasso.poly4.before",
  "tune.reg.lasso.poly4.after",
  "tune.reg.lasso.spline.value",
  "tune.reg.lasso.spline.cv",
  "tune.reg.lasso.spline.before",
  "tune.reg.lasso.spline.after",
  "tune.reg.lasso.linear.value",
  "tune.reg.lasso.linear.cv",
  "tune.reg.lasso.linear.before",
  "tune.reg.lasso.linear.after",
  "tune.reg.lasso.tree.value",
  "tune.reg.lasso.tree.cv",
  "tune.reg.lasso.tree.before",
  "tune.reg.lasso.tree.after",
  "tune.clf.ridge.lpm.value",
  "tune.clf.ridge.lpm.cv",
  "tune.clf.ridge.lpm.before",
  "tune.clf.ridge.lpm.after",
  "tune.clf.ridge.logit.value",
  "tune.clf.ridge.logit.cv",
  "tune.clf.ridge.logit.before",
  "tune.clf.ridge.logit.after",
  "tune.clf.ridge.probit.value",
  "tune.clf.ridge.probit.cv",
  "tune.clf.ridge.probit.before",
  "tune.clf.ridge.probit.after",
  "tune.clf.ridge.tree.value",
  "tune.clf.ridge.tree.cv",
  "tune.clf.ridge.tree.before",
  "tune.clf.ridge.tree.after",
  "tune.clf.lasso.lpm.value",
  "tune.clf.lasso.lpm.cv",
  "tune.clf.lasso.lpm.before",
  "tune.clf.lasso.lpm.after",
  "tune.clf.lasso.logit.value",
  "tune.clf.lasso.logit.cv",
  "tune.clf.lasso.logit.before",
  "tune.clf.lasso.logit.after",
  "tune.clf.lasso.probit.value",
  "tune.clf.lasso.probit.cv",
  "tune.clf.lasso.probit.before",
  "tune.clf.lasso.probit.after",
  "tune.clf.lasso.tree.value",
  "tune.clf.lasso.tree.cv",
  "tune.clf.lasso.tree.before",
  "tune.clf.lasso.tree.after"
)
PAGE_VAL <- c(
  18.38225191,
  2.57200697,
  1.57410256,
  1.59559242,
  2.03162307,
  18.17845685,
  2.5451044,
  0.20379506,
  1.5370577,
  1.57133654,
  1.96384846,
  18.1600439,
  2.89112764,
  0.24652084,
  -0.18417707,
  1.50471192,
  1.54570533,
  2.00870644,
  18.12061934,
  2.86668743,
  0.35558631,
  -0.16726663,
  -0.03764225,
  1.50311737,
  1.55896693,
  2.01285881,
  16.38875332,
  0.93173532,
  1.28149349,
  -1.95860543,
  0.33588895,
  1.51028457,
  1.56203136,
  1.99695732,
  18.38225191,
  0.57204194,
  0.31051857,
  0.85031871,
  0.26093634,
  0.36322018,
  -0.22535019,
  0.06743197,
  0.19978569,
  -0.49448941,
  -0.39407877,
  1.33057091,
  1.40171289,
  1.90064111,
  1.09406033,
  1.51326611,
  2.11540921,
  10.6289,
  14.3827,
  17.16115,
  20.6345,
  25.4643,
  15.0,
  0.25814863,
  0.04826193,
  0.11820452,
  0.00823366,
  0.01644302,
  0.0349565,
  -0.01279754,
  -0.03433663,
  0.07793761,
  0.0859002,
  -0.02179091,
  0.06164618,
  0.01986909,
  -0.03878874,
  -0.02075621,
  0.01400384,
  -0.00364571,
  -0.06854563,
  0.09690891,
  0.00438361,
  0.79791395,
  0.79791395,
  0.76899696,
  0.80059825,
  0.77499956,
  0.79049112,
  38.0,
  27.0,
  49.0,
  215.0,
  0.43678161,
  0.88842975,
  -1.33964462,
  0.30879191,
  0.8584302,
  0.05112966,
  0.12325917,
  0.19996837,
  -0.10205347,
  -0.26679832,
  0.53298946,
  0.43781201,
  -0.12904258,
  0.50572359,
  0.18377207,
  -0.247217,
  -0.12915784,
  0.06813916,
  -0.03287782,
  -0.42822692,
  0.52490578,
  0.0289623,
  0.80964798,
  0.80052151,
  0.76595745,
  0.79969289,
  0.7737214,
  0.78412653,
  37.0,
  27.0,
  50.0,
  215.0,
  0.42528736,
  0.88842975,
  -0.77867704,
  0.18176028,
  0.46809147,
  0.03642047,
  0.06430535,
  0.11417303,
  -0.0536793,
  -0.14374155,
  0.29138283,
  0.26609387,
  -0.06858454,
  0.25770856,
  0.10231184,
  -0.13543342,
  -0.07620099,
  0.0446467,
  -0.01212124,
  -0.2454742,
  0.3017797,
  0.01576374,
  0.80312907,
  0.79791395,
  0.76899696,
  0.8001722,
  0.77377465,
  0.78526646,
  38.0,
  27.0,
  49.0,
  215.0,
  0.43678161,
  0.88842975,
  0.83702738,
  0.74837027,
  0.79331307,
  0.85407236,
  0.73465765,
  0.74194927,
  43.0,
  24.0,
  44.0,
  218.0,
  0.49425287,
  0.90082645,
  5.0,
  686.3172057,
  5.0,
  687.87572487,
  42.0,
  1.0,
  28.0,
  0.0,
  15.0,
  0.003455,
  1.59552285,
  2.03162307,
  2.03063533,
  0.004924,
  1.57115562,
  1.96384846,
  1.962495,
  0.0,
  1.54570533,
  2.00870644,
  2.00870644,
  0.0,
  1.55896693,
  2.01285881,
  2.01285881,
  2.0,
  1.55361022,
  1.99695732,
  1.99454287,
  0.08377,
  1.38257183,
  1.90064111,
  1.89013723,
  4.0,
  1.51326611,
  2.11540921,
  2.11540921,
  0.01425,
  1.595551,
  2.03162307,
  2.03081724,
  0.01425,
  1.57123074,
  1.96384846,
  1.96448025,
  0.0,
  1.54570533,
  2.00870644,
  2.00870644,
  0.0,
  1.55896693,
  2.01285881,
  2.01285881,
  2.0,
  1.55361022,
  1.99695732,
  1.99454287,
  0.002424,
  1.40087224,
  1.90064111,
  1.89690169,
  4.0,
  1.51326611,
  2.11540921,
  2.11540921,
  0.002894,
  0.20208605,
  0.23100304,
  0.23100304,
  0.01194,
  0.19556714,
  0.23404255,
  0.21276596,
  0.04924,
  0.19947849,
  0.23100304,
  0.21276596,
  2.0,
  0.22294654,
  0.20668693,
  0.19756839,
  0.01701,
  0.20208605,
  0.23100304,
  0.21884498,
  0.002031,
  0.19947849,
  0.23404255,
  0.23100304,
  0.004125,
  0.20078227,
  0.23100304,
  0.23100304,
  2.0,
  0.22294654,
  0.20668693,
  0.19756839
)

# ------------------------------------------------------------------------------------------------------------------------
# 2. Seeded random numbers (only used for the tree's tie-breaking order; identical to the page's generator).
#    state0 = (seed + stream * 1000003) mod 2147483647; discard 10 draws; state = 16807 * state mod 2147483647; u = state / 2147483647.
# ------------------------------------------------------------------------------------------------------------------------
make_rng <- function(seed, stream) {
  state <- (seed + stream * 1000003) %% 2147483647
  if (state == 0) state <- 1
  nxt <- function() {
    state <<- (16807 * state) %% 2147483647      # exact in double precision (the product is below 2^53)
    state / 2147483647
  }
  for (i in 1:10) nxt()
  function(n) floor(nxt() * n)                    # integer in 0 .. n-1
}
shuffle <- function(a, rng) {                     # Fisher-Yates from the end (a is indexed from 1 here, from 0 on the page)
  for (i in seq(length(a) - 1, 1, by = -1)) {
    j <- rng(i + 1)
    tmp <- a[i + 1]; a[i + 1] <- a[j + 1]; a[j + 1] <- tmp
  }
  a
}
tree_order <- function(n_inputs) shuffle(0:(n_inputs - 1), make_rng(SEED, 3)) + 1   # stream 3 of the page seed, as column numbers

# ------------------------------------------------------------------------------------------------------------------------
# 3. Load the data and the page's partition (which rows are training rows, and each training row's fold).
# ------------------------------------------------------------------------------------------------------------------------
load_task <- function(key, csv_name, y_name, inputs) {
  df <- read.csv(file.path(FOLDER, csv_name), stringsAsFactors = FALSE)
  part <- read.csv(file.path(FOLDER, sprintf("partition_%s_seed%d_train70_K5.csv", key, SEED)), stringsAsFactors = FALSE)
  stopifnot(nrow(part) == nrow(df))                                   # same rows ...
  stopifnot(all(as.character(part$date) == as.character(df$date)))    # ... in the same order
  idx <- part$index_0based + 1                                        # R counts rows from 1
  train <- sort(idx[part$set == "train"])
  hold <- sort(idx[part$set == "holdout"])
  K <- max(part$fold, na.rm = TRUE)
  # fold k holds the training rows the page assigned to fold k; the other training rows are used to fit
  folds <- lapply(1:K, function(k) {
    val <- sort(idx[part$set == "train" & !is.na(part$fold) & part$fold == k])
    list(fit = setdiff(train, val), val = val)
  })
  cat(sprintf("[%s] %d rows: %d training, %d holdout, %d folds of sizes %s\n", key, nrow(df), length(train), length(hold), K,
              paste(sapply(folds, function(f) length(f$val)), collapse = ", ")))
  list(key = key, df = df, y = as.numeric(df[[y_name]]), X = as.matrix(df[, inputs]), inputs = inputs,
       train = train, hold = hold, folds = folds)
}
REG <- load_task("reg", "scripps_sst_dataset.csv", "sst_c", REG_INPUTS)
CLF <- load_task("clf", "classification_clean_sunset.csv", "has_afterglow", CLF_INPUTS)
REG_KEY_COL <- as.numeric(REG$df[[REG_KEY]])      # the polynomial / spline input is one of the 10 inputs

# ------------------------------------------------------------------------------------------------------------------------
# 4. Designs.  A "design" is built from the fitting rows only (means, sds, knots come from them) and then turns any rows
#    into the matrix of slope columns (no intercept column).  Standardizing: z = (x - mean) / sd, sd with divisor n.
# ------------------------------------------------------------------------------------------------------------------------
scaler <- function(x, rows) {
  m <- mean(x[rows]); s <- sqrt(mean((x[rows] - m)^2))
  if (s <= 1e-12) s <- 1
  c(m, s)
}
poly_design <- function(x, degree) {              # polynomial terms z, z^2, ..., z^degree of the standardized input
  force(x); force(degree)
  function(fit) {
    sc <- scaler(x, fit)
    function(rows) outer((x[rows] - sc[1]) / sc[2], 1:degree, "^")
  }
}
inputs_design <- function(X) {                    # one standardized column per input
  force(X)
  function(fit) {
    m <- colMeans(X[fit, , drop = FALSE])
    s <- sqrt(colMeans(sweep(X[fit, , drop = FALSE], 2, m)^2))
    s[s <= 1e-12] <- 1
    function(rows) sweep(sweep(X[rows, , drop = FALSE], 2, m), 2, s, "/")
  }
}
spline_design <- function(x, interior) {
  # Natural cubic regression spline basis (Hastie, Tibshirani, Friedman, section 5.2.1): z and K-2 terms N_k.
  # Interior knots at the type-7 quantiles j/(m+1) of the fitting rows' x (R's default quantile()); boundary knots at their min and max.
  force(x); force(interior)
  function(fit) {
    sc <- scaler(x, fit)
    xs <- sort(x[fit])
    raw <- c(xs[1], quantile(xs, probs = (1:interior) / (interior + 1), type = 7, names = FALSE), xs[length(xs)])
    xi <- (raw - sc[1]) / sc[2]
    K <- length(xi)
    basis <- function(rows) {
      z <- (x[rows] - sc[1]) / sc[2]
      pos3 <- function(v) pmax(v, 0)^3
      d <- function(k) (pos3(z - xi[k]) - pos3(z - xi[K])) / (xi[K] - xi[k])
      cbind(z, do.call(cbind, lapply(1:(K - 2), function(k) d(k) - d(K - 1))))
    }
    attr(basis, "knots") <- raw
    basis
  }
}

# ------------------------------------------------------------------------------------------------------------------------
# 5. Fitting routines.  Every fitter returns the coefficients b0..bp and a scoring function of rows.
# ------------------------------------------------------------------------------------------------------------------------
fit_ols <- function(task, build, fit) {           # least squares with an intercept (QR)
  D <- build(fit)
  b <- as.numeric(lm.fit(cbind(1, D(fit)), task$y[fit])$coefficients)
  list(b = b, pred = function(rows) as.numeric(b[1] + D(rows) %*% b[-1]), D = D)
}
fit_glm <- function(task, build, fit, link) {     # logit / probit with R's own glm.fit (IRLS, epsilon 1e-8, at most 25 iterations)
  D <- build(fit)
  fam <- binomial(link = link)
  g <- suppressWarnings(glm.fit(cbind(1, D(fit)), task$y[fit], family = fam, control = glm.control(epsilon = 1e-8, maxit = 25)))
  b <- as.numeric(g$coefficients)
  list(b = b, iter = g$iter, dev = g$deviance, pred = function(rows) fam$linkinv(as.numeric(b[1] + D(rows) %*% b[-1])))
}

# ---- CART (squared error on the 0/1 label is the Gini criterion; squared error for regression) ----
# Inputs are tried in the seeded order feat_order, every threshold midway between neighbouring distinct sorted values is tried,
# a split must leave at least min_leaf rows on each side, the largest drop in the sum of squared errors wins, an exact tie keeps
# the earlier input then the smaller threshold.  Rows with x <= threshold go left.
cart <- function(X, y, rows, feat_order, depth = 0, max_depth = 4, min_leaf = 10) {
  n <- length(rows); ys <- y[rows]; total <- sum(ys)
  leaf <- list(leaf = TRUE, value = total / n, n = n)
  if (depth >= max_depth || n < 2 * min_leaf) return(leaf)
  sse <- function(s, q, m) q - s * s / m
  parent <- sse(total, sum(ys * ys), n)
  best <- NULL; best_gain <- 0
  for (f in feat_order) {
    x <- X[rows, f]
    o <- base::order(x)                           # stable for ties
    xs <- x[o]; yo <- ys[o]
    cs <- cumsum(yo); cq <- cumsum(yo * yo)
    nl <- 1:(n - 1)                               # rows on the left after splitting between i and i + 1
    valid <- (xs[-n] != xs[-1]) & (nl >= min_leaf) & ((n - nl) >= min_leaf)
    gain <- parent - sse(cs[-n], cq[-n], nl) - sse(total - cs[-n], cq[n] - cq[-n], n - nl)
    for (i in which(valid & gain > best_gain * (1 + 1e-12) + 1e-12)) {      # candidates that can still win, in order
      if (gain[i] > best_gain * (1 + 1e-12) + 1e-12) { best_gain <- gain[i]; best <- list(f = f, thr = (xs[i] + xs[i + 1]) / 2) }
    }
  }
  if (is.null(best)) return(leaf)
  go <- X[rows, best$f] <= best$thr
  list(leaf = FALSE, f = best$f, thr = best$thr,
       left = cart(X, y, rows[go], feat_order, depth + 1, max_depth, min_leaf),
       right = cart(X, y, rows[!go], feat_order, depth + 1, max_depth, min_leaf))
}
tree_predict <- function(tree, X, rows) {
  vapply(rows, function(r) {
    t <- tree
    while (!t$leaf) t <- if (X[r, t$f] <= t$thr) t$left else t$right
    t$value
  }, numeric(1))
}
tree_leaves <- function(t) if (t$leaf) 1 else tree_leaves(t$left) + tree_leaves(t$right)
fit_tree <- function(task, rows, depth, min_leaf = TREE_MIN_LEAF) {
  t <- cart(task$X, task$y, rows, tree_order(ncol(task$X)), 0, depth, min_leaf)
  list(tree = t, pred = function(r) tree_predict(t, task$X, r))
}

# ------------------------------------------------------------------------------------------------------------------------
# 6. Errors.  regression: mean squared error.  classification: accuracy / AUC at the 0.5 threshold and misclassification rate.
# ------------------------------------------------------------------------------------------------------------------------
mse <- function(y, p) mean((y - p)^2)
auc <- function(score, label) {                   # P(score of a random positive > score of a random negative) + half the ties
  r <- rank(score)                                # mid-ranks for ties
  n1 <- sum(label == 1); n0 <- sum(label == 0)
  (sum(r[label == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
confusion <- function(score, label, thr = 0.5) {
  pred <- score >= thr
  c(tp = sum(label == 1 & pred), fp = sum(label == 0 & pred), fn = sum(label == 1 & !pred), tn = sum(label == 0 & !pred))
}
cv_pooled <- function(task, fitter) {             # pooled out-of-fold scores, aligned with task$train
  oof <- numeric(length(task$train))
  for (f in task$folds) oof[match(f$val, task$train)] <- fitter(f$fit)(f$val)
  oof
}

OUT <- new.env()                                  # id -> the value computed by this script
put <- function(key, value) assign(key, as.numeric(value), envir = OUT)

# ------------------------------------------------------------------------------------------------------------------------
# 7. Regression benchmark (Part 3)
# ------------------------------------------------------------------------------------------------------------------------
regression_benchmark <- function() {
  t <- REG
  cands <- list(
    poly1 = poly_design(REG_KEY_COL, 1), poly2 = poly_design(REG_KEY_COL, 2), poly3 = poly_design(REG_KEY_COL, 3), poly4 = poly_design(REG_KEY_COL, 4),
    spline = spline_design(REG_KEY_COL, KNOTS), linear = inputs_design(t$X), tree = NULL)
  for (cid in names(cands)) {
    if (cid != "tree") {
      build <- cands[[cid]]
      fit <- fit_ols(t, build, t$train)
      fitter <- local({ b <- build; function(rows) fit_ols(t, b, rows)$pred })
      nm <- if (cid == "linear") c("intercept", REG_INPUTS) else paste0("b", 0:(length(fit$b) - 1))
      for (j in seq_along(fit$b)) put(paste0("reg.coef.", cid, ".", nm[j]), fit$b[j])
      if (cid == "spline") for (j in seq_along(attr(fit$D, "knots"))) put(paste0("reg.knot.", j - 1), attr(fit$D, "knots")[j])
      pred_fn <- fit$pred
    } else {
      ft <- fit_tree(t, t$train, TREE_DEPTH)
      fitter <- function(rows) fit_tree(t, rows, TREE_DEPTH)$pred
      put("reg.leaves.tree", tree_leaves(ft$tree))
      pred_fn <- ft$pred
    }
    put(paste0("reg.err.", cid, ".in"), mse(t$y[t$train], pred_fn(t$train)))
    oof <- cv_pooled(t, fitter)
    put(paste0("reg.err.", cid, ".cv"), sum((t$y[t$train] - oof)^2) / length(t$train))   # pooled squared out-of-fold errors / n_train
    put(paste0("reg.err.", cid, ".hold"), mse(t$y[t$hold], pred_fn(t$hold)))
  }
}

# ------------------------------------------------------------------------------------------------------------------------
# 8. Classification benchmark (Part 7)
# ------------------------------------------------------------------------------------------------------------------------
classification_benchmark <- function() {
  t <- CLF
  build <- inputs_design(t$X)
  ytr <- t$y[t$train]; yho <- t$y[t$hold]
  for (cid in c("lpm", "logit", "probit", "tree")) {
    b <- NULL
    if (cid == "lpm") {
      fit <- fit_ols(t, build, t$train); b <- fit$b; pred_fn <- fit$pred
      fitter <- function(rows) fit_ols(t, build, rows)$pred
    } else if (cid %in% c("logit", "probit")) {
      fit <- fit_glm(t, build, t$train, cid); b <- fit$b; pred_fn <- fit$pred
      fitter <- local({ lk <- cid; function(rows) fit_glm(t, build, rows, lk)$pred })
      put(paste0("clf.iter.", cid), fit$iter)
      put(paste0("clf.dev.", cid), fit$dev)
    } else {
      ft <- fit_tree(t, t$train, TREE_DEPTH); pred_fn <- ft$pred
      fitter <- function(rows) fit_tree(t, rows, TREE_DEPTH)$pred
      put("clf.leaves.tree", tree_leaves(ft$tree))
    }
    if (!is.null(b)) for (j in seq_along(b)) put(paste0("clf.coef.", cid, ".", if (j == 1) "intercept" else CLF_INPUTS[j - 1]), b[j])
    s_tr <- pred_fn(t$train); s_ho <- pred_fn(t$hold); oof <- cv_pooled(t, fitter)
    for (set in list(list("In", s_tr, ytr), list("Cv", oof, ytr), list("Ho", s_ho, yho))) {
      cm <- confusion(set[[2]], set[[3]])
      put(paste0("clf.bench.", cid, ".acc", set[[1]]), (cm["tp"] + cm["tn"]) / sum(cm))
      put(paste0("clf.bench.", cid, ".auc", set[[1]]), auc(set[[2]], set[[3]]))
    }
    cm <- confusion(s_ho, yho)
    put(paste0("clf.hold.", cid, ".tp"), cm["tp"]); put(paste0("clf.hold.", cid, ".fp"), cm["fp"])
    put(paste0("clf.hold.", cid, ".fn"), cm["fn"]); put(paste0("clf.hold.", cid, ".tn"), cm["tn"])
    put(paste0("clf.hold.", cid, ".sens"), cm["tp"] / (cm["tp"] + cm["fn"]))
    put(paste0("clf.hold.", cid, ".spec"), cm["tn"] / (cm["tn"] + cm["fp"]))
    if (cid == "lpm") {                           # how many LPM fitted values leave [0, 1]
      put("clf.range.train.below", sum(s_tr < 0)); put("clf.range.train.above", sum(s_tr > 1))
      put("clf.range.hold.below", sum(s_ho < 0)); put("clf.range.hold.above", sum(s_ho > 1))
    }
  }
}

# ------------------------------------------------------------------------------------------------------------------------
# 9. Regularization (Parts 4 and 8).
#    Cost:  C(b) = mean((y - b0 - x'b)^2) + lambda * P(b)                  (regression, LPM)
#           C(b) = -mean(y log p + (1 - y) log(1 - p)) + lambda * P(b)     (logit, probit)
#    P = sum(b_j^2) (ridge) or sum(|b_j|) (lasso) over the slopes; the intercept b0 is never penalized.
#    Each model is refit for every lambda of the grid (0, then 40 log-spaced values) on the training rows and on each fold's fitting rows.
# ------------------------------------------------------------------------------------------------------------------------
lambda_grid <- function(task_key) c(0, 10^seq(LAMBDA_LO[[task_key]], LAMBDA_HI[[task_key]], length.out = 40))
soft <- function(v, t) if (v > t) v - t else if (v < -t) v + t else 0

moments <- function(X, z, w = NULL) {             # weighted centred moments divided by n: G = Xc'W Xc / n, c = Xc'W (z - zbar) / n
  n <- length(z)
  if (is.null(w)) w <- rep(1, n)
  xbar <- colSums(X * w) / sum(w)
  zbar <- sum(w * z) / sum(w)
  Xc <- sweep(X, 2, xbar)
  list(G = crossprod(Xc, Xc * w) / n, c = as.numeric(crossprod(Xc, w * (z - zbar))) / n, xbar = xbar, zbar = zbar)
}
cd_lasso <- function(G, cc, tau, beta) {          # coordinate descent for (1/2) b'Gb - c'b + tau * sum|b|, sweeping the columns in order
  p <- length(cc)
  for (sweep_no in 1:100000) {
    maxd <- 0
    for (j in 1:p) {
      if (G[j, j] <= 1e-14) { beta[j] <- 0; next }
      r <- cc[j] - sum(G[j, ] * beta) + G[j, j] * beta[j]      # c_j minus the other coordinates' contribution
      nb <- soft(r, tau) / G[j, j]
      maxd <- max(maxd, abs(nb - beta[j]))
      beta[j] <- nb
    }
    if (maxd < CD_TOL) break
  }
  beta
}

gauss_path <- function(X, y, penalty, lambdas) {  # ridge or lasso path for squared error; list of (b0, beta) per lambda (lambda = 0 is least squares)
  p <- ncol(X)
  mo <- moments(X, y)
  out <- vector("list", length(lambdas))
  b <- as.numeric(lm.fit(cbind(1, X), y)$coefficients)
  out[[1]] <- list(b0 = b[1], beta = b[-1])
  beta <- rep(0, p)
  for (k in length(lambdas):2) {                  # from the largest lambda down (warm starts for the lasso)
    lam <- lambdas[k]
    if (penalty == "ridge") {
      beta <- as.numeric(solve(mo$G + lam * diag(p), mo$c))    # (G + lambda I) beta = c
    } else {
      beta <- cd_lasso(mo$G, mo$c, lam / 2, beta)               # squared error is 2 x the (1/2) b'Gb - c'b form, so tau = lambda / 2
    }
    out[[k]] <- list(b0 = mo$zbar - sum(mo$xbar * beta), beta = beta)
  }
  out
}

glm_path <- function(X, y, link, penalty, lambdas) {
  # Penalized logit / probit by proximal Newton: at each step solve the penalized weighted least squares problem
  # (1/(2n)) sum w (zr - b0 - x'b)^2 + lambda P(b), halve the step while the cost rises, stop when no coefficient moves by 1e-10.
  n <- nrow(X); p <- ncol(X)
  fam <- binomial(link = link)
  out <- vector("list", length(lambdas))
  g0 <- suppressWarnings(glm.fit(cbind(1, X), y, family = fam, control = glm.control(epsilon = 1e-8, maxit = 25)))   # lambda = 0: R's glm.fit
  out[[1]] <- list(b0 = g0$coefficients[[1]], beta = as.numeric(g0$coefficients[-1]))
  state <- function(b0, beta, lam) {
    eta <- as.numeric(b0 + X %*% beta)
    mu <- fam$linkinv(eta)
    nll <- -mean(ifelse(y == 1, log(mu), log(1 - mu)))
    pen <- if (penalty == "ridge") sum(beta^2) else sum(abs(beta))
    list(b0 = b0, beta = beta, eta = eta, mu = mu, cost = nll + lam * pen)
  }
  cur <- list(b0 = fam$linkfun(mean(y)), beta = rep(0, p))      # start from the null model
  for (k in length(lambdas):2) {
    lam <- lambdas[k]
    cur <- state(cur$b0, cur$beta, lam)
    for (it in 1:200) {
      me <- fam$mu.eta(cur$eta)
      w <- me^2 / (cur$mu * (1 - cur$mu))                        # Fisher weights
      zr <- cur$eta + (y - cur$mu) / me                          # working response
      mo <- moments(X, zr, w)
      nb <- if (penalty == "ridge") as.numeric(solve(mo$G + 2 * lam * diag(p), mo$c)) else cd_lasso(mo$G, mo$c, lam, cur$beta)
      nb0 <- mo$zbar - sum(mo$xbar * nb)
      tt <- 1
      cand <- state(nb0, nb, lam)
      while (cand$cost > cur$cost + 1e-12 * (1 + abs(cur$cost)) && tt > 1e-3) {   # step halving
        tt <- tt / 2
        cand <- state(cur$b0 + tt * (nb0 - cur$b0), cur$beta + tt * (nb - cur$beta), lam)
      }
      change <- max(abs(cand$b0 - cur$b0), abs(cand$beta - cur$beta))
      cur <- cand
      if (change < 1e-10) break
    }
    out[[k]] <- list(b0 = cur$b0, beta = cur$beta)
  }
  out
}

lambda_model <- function(task, build, family, penalty) {
  # Tune lambda by cross-validation for one model.  Returns the tuned lambda, its cross-validated error and the holdout error.
  lambdas <- lambda_grid(task$key)
  K <- length(lambdas)
  reg <- task$key == "reg"
  fam <- if (family == "gauss") NULL else binomial(link = family)
  path_for <- function(fit) {
    D <- build(fit)
    X <- D(fit); y <- task$y[fit]
    list(D = D, path = if (family == "gauss") gauss_path(X, y, penalty, lambdas) else glm_path(X, y, family, penalty, lambdas))
  }
  score <- function(D, st, rows) {
    e <- as.numeric(st$b0 + D(rows) %*% st$beta)
    if (family == "gauss") e else fam$linkinv(e)
  }
  err_sum <- function(rows, s) if (reg) sum((task$y[rows] - s)^2) else sum((s >= 0.5) != (task$y[rows] == 1))
  full <- path_for(task$train)
  hold_err <- sapply(full$path, function(st) err_sum(task$hold, score(full$D, st, task$hold)) / length(task$hold))
  cv <- numeric(K)
  for (f in task$folds) {
    pf <- path_for(f$fit)
    for (k in 1:K) cv[k] <- cv[k] + err_sum(f$val, score(pf$D, pf$path[[k]], f$val))
  }
  cv <- cv / length(task$train)
  best <- max(which(cv <= min(cv) + 1e-12))       # lowest cross-validated error; exact ties go to the LARGEST lambda
  c(lambdas[best], cv[best], hold_err[best])
}

control_model <- function(task, make_fit) {
  # Tune a control (spline knots, tree depth) by cross-validation.  make_fit(value) -> fitter(rows) -> scoring function.
  reg <- task$key == "reg"
  cv <- numeric(length(CONTROL_GRID)); hold <- numeric(length(CONTROL_GRID))
  for (i in seq_along(CONTROL_GRID)) {
    fitter <- make_fit(CONTROL_GRID[i])
    h <- fitter(task$train)(task$hold)
    hold[i] <- if (reg) mean((task$y[task$hold] - h)^2) else mean((h >= 0.5) != (task$y[task$hold] == 1))
    s <- 0
    for (f in task$folds) {
      p <- fitter(f$fit)(f$val)
      s <- s + if (reg) sum((task$y[f$val] - p)^2) else sum((p >= 0.5) != (task$y[f$val] == 1))
    }
    cv[i] <- s / length(task$train)
  }
  best <- min(which(cv <= min(cv) + 1e-12))       # exact ties go to the SMALLEST value
  c(CONTROL_GRID[best], cv[best], hold[best])
}

regularization_tables <- function() {
  getv <- function(key) get(key, envir = OUT)
  for (penalty in c("ridge", "lasso")) {
    cat(sprintf("... regularization with a %s penalty\n", penalty))
    # --- regression (Part 4) ---
    t <- REG
    specs <- list(poly1 = poly_design(REG_KEY_COL, 1), poly2 = poly_design(REG_KEY_COL, 2), poly3 = poly_design(REG_KEY_COL, 3),
                  poly4 = poly_design(REG_KEY_COL, 4), linear = inputs_design(t$X))
    for (mid in names(specs)) {
      r <- lambda_model(t, specs[[mid]], "gauss", penalty)
      vals <- c(value = r[1], cv = r[2], before = getv(paste0("reg.err.", mid, ".hold")), after = r[3])
      for (nm in names(vals)) put(sprintf("tune.reg.%s.%s.%s", penalty, mid, nm), vals[[nm]])
    }
    r <- control_model(t, function(m) { force(m); function(fit) fit_ols(t, spline_design(REG_KEY_COL, m), fit)$pred })
    # "before" for the spline is the Part 3 spline with 3 interior knots; for the tree, depth 4
    vals <- c(value = r[1], cv = r[2], before = getv("reg.err.spline.hold"), after = r[3])
    for (nm in names(vals)) put(sprintf("tune.reg.%s.spline.%s", penalty, nm), vals[[nm]])
    r <- control_model(t, function(dpt) { force(dpt); function(fit) fit_tree(t, fit, dpt)$pred })
    vals <- c(value = r[1], cv = r[2], before = getv("reg.err.tree.hold"), after = r[3])
    for (nm in names(vals)) put(sprintf("tune.reg.%s.tree.%s", penalty, nm), vals[[nm]])
    # --- classification (Part 8): the error is the misclassification rate at 0.5 = 1 - accuracy ---
    t <- CLF
    for (mid in c("lpm", "logit", "probit")) {
      fam <- if (mid == "lpm") "gauss" else mid
      r <- lambda_model(t, inputs_design(t$X), fam, penalty)
      vals <- c(value = r[1], cv = r[2], before = 1 - getv(paste0("clf.bench.", mid, ".accHo")), after = r[3])
      for (nm in names(vals)) put(sprintf("tune.clf.%s.%s.%s", penalty, mid, nm), vals[[nm]])
    }
    r <- control_model(t, function(dpt) { force(dpt); function(fit) fit_tree(t, fit, dpt)$pred })
    vals <- c(value = r[1], cv = r[2], before = 1 - getv("clf.bench.tree.accHo"), after = r[3])
    for (nm in names(vals)) put(sprintf("tune.clf.%s.tree.%s", penalty, nm), vals[[nm]])
  }
}

# ------------------------------------------------------------------------------------------------------------------------
# 10. Compare with the page.  A difference is flagged when it is larger than half a unit in the third significant digit of the
#     page's value (a zero on the page is compared with an absolute tolerance of 1e-6).
# ------------------------------------------------------------------------------------------------------------------------
tolerance <- function(page_value) if (page_value == 0) 1e-6 else 0.5 * 10^(floor(log10(abs(page_value))) - 2)

compare <- function() {
  n <- length(PAGE_ID)
  mine <- rep(NA_real_, n)
  for (i in 1:n) if (exists(PAGE_ID[i], envir = OUT, inherits = FALSE)) mine[i] <- get(PAGE_ID[i], envir = OUT)
  diff <- mine - PAGE_VAL
  flag <- ifelse(is.na(mine), "MISSING", ifelse(abs(diff) > sapply(PAGE_VAL, tolerance), "FLAG", ""))
  width <- max(nchar(PAGE_ID))
  cat("\n")
  cat(sprintf("%s  %16s  %16s  %12s  %s\n", format("quantity", width = width), "this script", "page", "difference", "flag"))
  cat(strrep("-", width + 58), "\n", sep = "")
  for (i in 1:n) cat(sprintf("%s  %16.8f  %16.8f  %12.3e  %s\n", format(PAGE_ID[i], width = width), mine[i], PAGE_VAL[i], diff[i], flag[i]))
  cat(strrep("-", width + 58), "\n", sep = "")
  cat(sprintf("%d values compared, %d flagged (difference beyond three significant digits), %d missing.\n", n, sum(flag == "FLAG"), sum(flag == "MISSING")))
  sum(flag != "")
}

cat("... regression benchmark\n")
regression_benchmark()
cat("... classification benchmark\n")
classification_benchmark()
regularization_tables()
if (compare() > 0) quit(status = 1)
