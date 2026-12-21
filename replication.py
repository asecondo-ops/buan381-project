#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Replication script (Python) for "Selecting a Predictive Model".

It reproduces, from the cleaned data and the partition file exported by the page, every number the page prints at its
default settings (seed 2025, 70 % training rows, K = 5 folds, 3 spline knots, tree depth 4 with at least 10 rows per leaf):

  1. the regression benchmark (Part 3):   every coefficient, the spline knots, and the 7 x 3 errors
  2. the classification benchmark (Part 7): every coefficient, the logit/probit iteration counts, the LPM range counts,
                                            the holdout confusion matrices and the 4 x 6 accuracy / AUC values
  3. the regularization tables (Parts 4 and 8): tuned value, cross-validated error, and holdout error before and after,
                                            for a ridge penalty and for a lasso penalty

and prints a table that compares each value with the value the page printed and flags any difference beyond three
significant digits.

Files needed in ONE folder (default: ../data; or pass the folder as the first argument):
    scripps_sst_dataset.csv, classification_clean_sunset.csv                    (the cleaned data)
    partition_reg_seed2025_train70_K5.csv, partition_clf_seed2025_train70_K5.csv (the page's "Download the row indices" buttons)

Only numpy and pandas are used.  Run:   python3 replicate_activity.py [folder]
It takes a few minutes (every model is refit on every fold for every lambda).
"""
import math
import os
import sys

import numpy as np
import pandas as pd

# ----------------------------------------------------------------------------------------------------------------------
# 0. Settings.  These are the page's defaults; change them only together with the partition files.
# ----------------------------------------------------------------------------------------------------------------------
FOLDER = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")   # project layout: scripts/ next to data/
SEED = 2025                       # the page seed: used here ONLY for the order in which a tree tries its inputs (breaks exact ties)
KNOTS = 3                         # interior knots of the benchmark spline (Part 3 control)
TREE_DEPTH, TREE_MIN_LEAF = 4, 10 # the benchmark trees
CONTROL_GRID = list(range(1, 9))  # spline knots 1..8 and tree depth 1..8 are tuned over these values
LAMBDA_RANGE = {"reg": (-4.0, 2.0), "clf": (-5.0, 1.0)}   # lambda grid: 0, then 40 values 10^seq(lo, hi)
EPS = np.finfo(float).eps         # 2.220446e-16, as in R's glm.fit
CD_TOL = 1e-10                    # coordinate descent / Newton stopping tolerance (the page uses 1e-12; unique optimum either way)

REG_INPUTS = ["air_temp_1d", "air_temp_7d", "air_temp_14d", "air_temp_30d", "solar_7d", "solar_30d", "wind_7d", "humidity_7d", "doy_sin", "doy_cos"]
REG_KEY = "air_temp_14d"          # the single input of the polynomials and the spline
CLF_INPUTS = ["doy_sin", "doy_cos", "temp_noon", "humidity_noon", "dew_spread_noon", "pressure_noon", "low_cloud_noon", "mid_cloud_noon",
              "high_cloud_noon", "wind_noon", "solar_noon", "d_low_cloud", "d_mid_cloud", "d_high_cloud", "d_pressure", "off_low_noon",
              "off_mid_noon", "off_high_noon", "aod_noon"]

# ----------------------------------------------------------------------------------------------------------------------
# 1. The page's values (what its console prints at the default settings).  id -> value.
#    Ridge tuning values come from your console log; the lasso values come from the page's Print button with Lasso selected.
# ----------------------------------------------------------------------------------------------------------------------
PAGE = [
    ('reg.coef.poly1.b0', 18.38225191),
    ('reg.coef.poly1.b1', 2.57200697),
    ('reg.err.poly1.in', 1.57410256),
    ('reg.err.poly1.cv', 1.59559242),
    ('reg.err.poly1.hold', 2.03162307),
    ('reg.coef.poly2.b0', 18.17845685),
    ('reg.coef.poly2.b1', 2.5451044),
    ('reg.coef.poly2.b2', 0.20379506),
    ('reg.err.poly2.in', 1.5370577),
    ('reg.err.poly2.cv', 1.57133654),
    ('reg.err.poly2.hold', 1.96384846),
    ('reg.coef.poly3.b0', 18.1600439),
    ('reg.coef.poly3.b1', 2.89112764),
    ('reg.coef.poly3.b2', 0.24652084),
    ('reg.coef.poly3.b3', -0.18417707),
    ('reg.err.poly3.in', 1.50471192),
    ('reg.err.poly3.cv', 1.54570533),
    ('reg.err.poly3.hold', 2.00870644),
    ('reg.coef.poly4.b0', 18.12061934),
    ('reg.coef.poly4.b1', 2.86668743),
    ('reg.coef.poly4.b2', 0.35558631),
    ('reg.coef.poly4.b3', -0.16726663),
    ('reg.coef.poly4.b4', -0.03764225),
    ('reg.err.poly4.in', 1.50311737),
    ('reg.err.poly4.cv', 1.55896693),
    ('reg.err.poly4.hold', 2.01285881),
    ('reg.coef.spline.b0', 16.38875332),
    ('reg.coef.spline.b1', 0.93173532),
    ('reg.coef.spline.b2', 1.28149349),
    ('reg.coef.spline.b3', -1.95860543),
    ('reg.coef.spline.b4', 0.33588895),
    ('reg.err.spline.in', 1.51028457),
    ('reg.err.spline.cv', 1.56203136),
    ('reg.err.spline.hold', 1.99695732),
    ('reg.coef.linear.intercept', 18.38225191),
    ('reg.coef.linear.air_temp_1d', 0.57204194),
    ('reg.coef.linear.air_temp_7d', 0.31051857),
    ('reg.coef.linear.air_temp_14d', 0.85031871),
    ('reg.coef.linear.air_temp_30d', 0.26093634),
    ('reg.coef.linear.solar_7d', 0.36322018),
    ('reg.coef.linear.solar_30d', -0.22535019),
    ('reg.coef.linear.wind_7d', 0.06743197),
    ('reg.coef.linear.humidity_7d', 0.19978569),
    ('reg.coef.linear.doy_sin', -0.49448941),
    ('reg.coef.linear.doy_cos', -0.39407877),
    ('reg.err.linear.in', 1.33057091),
    ('reg.err.linear.cv', 1.40171289),
    ('reg.err.linear.hold', 1.90064111),
    ('reg.err.tree.in', 1.09406033),
    ('reg.err.tree.cv', 1.51326611),
    ('reg.err.tree.hold', 2.11540921),
    ('reg.knot.0', 10.6289),
    ('reg.knot.1', 14.3827),
    ('reg.knot.2', 17.16115),
    ('reg.knot.3', 20.6345),
    ('reg.knot.4', 25.4643),
    ('reg.leaves.tree', 15),
    ('clf.coef.lpm.intercept', 0.25814863),
    ('clf.coef.lpm.doy_sin', 0.04826193),
    ('clf.coef.lpm.doy_cos', 0.11820452),
    ('clf.coef.lpm.temp_noon', 0.00823366),
    ('clf.coef.lpm.humidity_noon', 0.01644302),
    ('clf.coef.lpm.dew_spread_noon', 0.0349565),
    ('clf.coef.lpm.pressure_noon', -0.01279754),
    ('clf.coef.lpm.low_cloud_noon', -0.03433663),
    ('clf.coef.lpm.mid_cloud_noon', 0.07793761),
    ('clf.coef.lpm.high_cloud_noon', 0.0859002),
    ('clf.coef.lpm.wind_noon', -0.02179091),
    ('clf.coef.lpm.solar_noon', 0.06164618),
    ('clf.coef.lpm.d_low_cloud', 0.01986909),
    ('clf.coef.lpm.d_mid_cloud', -0.03878874),
    ('clf.coef.lpm.d_high_cloud', -0.02075621),
    ('clf.coef.lpm.d_pressure', 0.01400384),
    ('clf.coef.lpm.off_low_noon', -0.00364571),
    ('clf.coef.lpm.off_mid_noon', -0.06854563),
    ('clf.coef.lpm.off_high_noon', 0.09690891),
    ('clf.coef.lpm.aod_noon', 0.00438361),
    ('clf.bench.lpm.accIn', 0.79791395),
    ('clf.bench.lpm.accCv', 0.79791395),
    ('clf.bench.lpm.accHo', 0.76899696),
    ('clf.bench.lpm.aucIn', 0.80059825),
    ('clf.bench.lpm.aucCv', 0.77499956),
    ('clf.bench.lpm.aucHo', 0.79049112),
    ('clf.hold.lpm.tp', 38),
    ('clf.hold.lpm.fp', 27),
    ('clf.hold.lpm.fn', 49),
    ('clf.hold.lpm.tn', 215),
    ('clf.hold.lpm.sens', 0.43678161),
    ('clf.hold.lpm.spec', 0.88842975),
    ('clf.coef.logit.intercept', -1.33964462),
    ('clf.coef.logit.doy_sin', 0.30879191),
    ('clf.coef.logit.doy_cos', 0.8584302),
    ('clf.coef.logit.temp_noon', 0.05112966),
    ('clf.coef.logit.humidity_noon', 0.12325917),
    ('clf.coef.logit.dew_spread_noon', 0.19996837),
    ('clf.coef.logit.pressure_noon', -0.10205347),
    ('clf.coef.logit.low_cloud_noon', -0.26679832),
    ('clf.coef.logit.mid_cloud_noon', 0.53298946),
    ('clf.coef.logit.high_cloud_noon', 0.43781201),
    ('clf.coef.logit.wind_noon', -0.12904258),
    ('clf.coef.logit.solar_noon', 0.50572359),
    ('clf.coef.logit.d_low_cloud', 0.18377207),
    ('clf.coef.logit.d_mid_cloud', -0.247217),
    ('clf.coef.logit.d_high_cloud', -0.12915784),
    ('clf.coef.logit.d_pressure', 0.06813916),
    ('clf.coef.logit.off_low_noon', -0.03287782),
    ('clf.coef.logit.off_mid_noon', -0.42822692),
    ('clf.coef.logit.off_high_noon', 0.52490578),
    ('clf.coef.logit.aod_noon', 0.0289623),
    ('clf.bench.logit.accIn', 0.80964798),
    ('clf.bench.logit.accCv', 0.80052151),
    ('clf.bench.logit.accHo', 0.76595745),
    ('clf.bench.logit.aucIn', 0.79969289),
    ('clf.bench.logit.aucCv', 0.7737214),
    ('clf.bench.logit.aucHo', 0.78412653),
    ('clf.hold.logit.tp', 37),
    ('clf.hold.logit.fp', 27),
    ('clf.hold.logit.fn', 50),
    ('clf.hold.logit.tn', 215),
    ('clf.hold.logit.sens', 0.42528736),
    ('clf.hold.logit.spec', 0.88842975),
    ('clf.coef.probit.intercept', -0.77867704),
    ('clf.coef.probit.doy_sin', 0.18176028),
    ('clf.coef.probit.doy_cos', 0.46809147),
    ('clf.coef.probit.temp_noon', 0.03642047),
    ('clf.coef.probit.humidity_noon', 0.06430535),
    ('clf.coef.probit.dew_spread_noon', 0.11417303),
    ('clf.coef.probit.pressure_noon', -0.0536793),
    ('clf.coef.probit.low_cloud_noon', -0.14374155),
    ('clf.coef.probit.mid_cloud_noon', 0.29138283),
    ('clf.coef.probit.high_cloud_noon', 0.26609387),
    ('clf.coef.probit.wind_noon', -0.06858454),
    ('clf.coef.probit.solar_noon', 0.25770856),
    ('clf.coef.probit.d_low_cloud', 0.10231184),
    ('clf.coef.probit.d_mid_cloud', -0.13543342),
    ('clf.coef.probit.d_high_cloud', -0.07620099),
    ('clf.coef.probit.d_pressure', 0.0446467),
    ('clf.coef.probit.off_low_noon', -0.01212124),
    ('clf.coef.probit.off_mid_noon', -0.2454742),
    ('clf.coef.probit.off_high_noon', 0.3017797),
    ('clf.coef.probit.aod_noon', 0.01576374),
    ('clf.bench.probit.accIn', 0.80312907),
    ('clf.bench.probit.accCv', 0.79791395),
    ('clf.bench.probit.accHo', 0.76899696),
    ('clf.bench.probit.aucIn', 0.8001722),
    ('clf.bench.probit.aucCv', 0.77377465),
    ('clf.bench.probit.aucHo', 0.78526646),
    ('clf.hold.probit.tp', 38),
    ('clf.hold.probit.fp', 27),
    ('clf.hold.probit.fn', 49),
    ('clf.hold.probit.tn', 215),
    ('clf.hold.probit.sens', 0.43678161),
    ('clf.hold.probit.spec', 0.88842975),
    ('clf.bench.tree.accIn', 0.83702738),
    ('clf.bench.tree.accCv', 0.74837027),
    ('clf.bench.tree.accHo', 0.79331307),
    ('clf.bench.tree.aucIn', 0.85407236),
    ('clf.bench.tree.aucCv', 0.73465765),
    ('clf.bench.tree.aucHo', 0.74194927),
    ('clf.hold.tree.tp', 43),
    ('clf.hold.tree.fp', 24),
    ('clf.hold.tree.fn', 44),
    ('clf.hold.tree.tn', 218),
    ('clf.hold.tree.sens', 0.49425287),
    ('clf.hold.tree.spec', 0.90082645),
    ('clf.iter.logit', 5),
    ('clf.dev.logit', 686.3172057),
    ('clf.iter.probit', 5),
    ('clf.dev.probit', 687.87572487),
    ('clf.range.train.below', 42),
    ('clf.range.train.above', 1),
    ('clf.range.hold.below', 28),
    ('clf.range.hold.above', 0),
    ('clf.leaves.tree', 15),
    ('tune.reg.ridge.poly1.value', 0.003455),
    ('tune.reg.ridge.poly1.cv', 1.59552285),
    ('tune.reg.ridge.poly1.before', 2.03162307),
    ('tune.reg.ridge.poly1.after', 2.03063533),
    ('tune.reg.ridge.poly2.value', 0.004924),
    ('tune.reg.ridge.poly2.cv', 1.57115562),
    ('tune.reg.ridge.poly2.before', 1.96384846),
    ('tune.reg.ridge.poly2.after', 1.962495),
    ('tune.reg.ridge.poly3.value', 0),
    ('tune.reg.ridge.poly3.cv', 1.54570533),
    ('tune.reg.ridge.poly3.before', 2.00870644),
    ('tune.reg.ridge.poly3.after', 2.00870644),
    ('tune.reg.ridge.poly4.value', 0),
    ('tune.reg.ridge.poly4.cv', 1.55896693),
    ('tune.reg.ridge.poly4.before', 2.01285881),
    ('tune.reg.ridge.poly4.after', 2.01285881),
    ('tune.reg.ridge.spline.value', 2),
    ('tune.reg.ridge.spline.cv', 1.55361022),
    ('tune.reg.ridge.spline.before', 1.99695732),
    ('tune.reg.ridge.spline.after', 1.99454287),
    ('tune.reg.ridge.linear.value', 0.08377),
    ('tune.reg.ridge.linear.cv', 1.38257183),
    ('tune.reg.ridge.linear.before', 1.90064111),
    ('tune.reg.ridge.linear.after', 1.89013723),
    ('tune.reg.ridge.tree.value', 4),
    ('tune.reg.ridge.tree.cv', 1.51326611),
    ('tune.reg.ridge.tree.before', 2.11540921),
    ('tune.reg.ridge.tree.after', 2.11540921),
    ('tune.reg.lasso.poly1.value', 0.01425),
    ('tune.reg.lasso.poly1.cv', 1.595551),
    ('tune.reg.lasso.poly1.before', 2.03162307),
    ('tune.reg.lasso.poly1.after', 2.03081724),
    ('tune.reg.lasso.poly2.value', 0.01425),
    ('tune.reg.lasso.poly2.cv', 1.57123074),
    ('tune.reg.lasso.poly2.before', 1.96384846),
    ('tune.reg.lasso.poly2.after', 1.96448025),
    ('tune.reg.lasso.poly3.value', 0),
    ('tune.reg.lasso.poly3.cv', 1.54570533),
    ('tune.reg.lasso.poly3.before', 2.00870644),
    ('tune.reg.lasso.poly3.after', 2.00870644),
    ('tune.reg.lasso.poly4.value', 0),
    ('tune.reg.lasso.poly4.cv', 1.55896693),
    ('tune.reg.lasso.poly4.before', 2.01285881),
    ('tune.reg.lasso.poly4.after', 2.01285881),
    ('tune.reg.lasso.spline.value', 2),
    ('tune.reg.lasso.spline.cv', 1.55361022),
    ('tune.reg.lasso.spline.before', 1.99695732),
    ('tune.reg.lasso.spline.after', 1.99454287),
    ('tune.reg.lasso.linear.value', 0.002424),
    ('tune.reg.lasso.linear.cv', 1.40087224),
    ('tune.reg.lasso.linear.before', 1.90064111),
    ('tune.reg.lasso.linear.after', 1.89690169),
    ('tune.reg.lasso.tree.value', 4),
    ('tune.reg.lasso.tree.cv', 1.51326611),
    ('tune.reg.lasso.tree.before', 2.11540921),
    ('tune.reg.lasso.tree.after', 2.11540921),
    ('tune.clf.ridge.lpm.value', 0.002894),
    ('tune.clf.ridge.lpm.cv', 0.20208605),
    ('tune.clf.ridge.lpm.before', 0.23100304),
    ('tune.clf.ridge.lpm.after', 0.23100304),
    ('tune.clf.ridge.logit.value', 0.01194),
    ('tune.clf.ridge.logit.cv', 0.19556714),
    ('tune.clf.ridge.logit.before', 0.23404255),
    ('tune.clf.ridge.logit.after', 0.21276596),
    ('tune.clf.ridge.probit.value', 0.04924),
    ('tune.clf.ridge.probit.cv', 0.19947849),
    ('tune.clf.ridge.probit.before', 0.23100304),
    ('tune.clf.ridge.probit.after', 0.21276596),
    ('tune.clf.ridge.tree.value', 2),
    ('tune.clf.ridge.tree.cv', 0.22294654),
    ('tune.clf.ridge.tree.before', 0.20668693),
    ('tune.clf.ridge.tree.after', 0.19756839),
    ('tune.clf.lasso.lpm.value', 0.01701),
    ('tune.clf.lasso.lpm.cv', 0.20208605),
    ('tune.clf.lasso.lpm.before', 0.23100304),
    ('tune.clf.lasso.lpm.after', 0.21884498),
    ('tune.clf.lasso.logit.value', 0.002031),
    ('tune.clf.lasso.logit.cv', 0.19947849),
    ('tune.clf.lasso.logit.before', 0.23404255),
    ('tune.clf.lasso.logit.after', 0.23100304),
    ('tune.clf.lasso.probit.value', 0.004125),
    ('tune.clf.lasso.probit.cv', 0.20078227),
    ('tune.clf.lasso.probit.before', 0.23100304),
    ('tune.clf.lasso.probit.after', 0.23100304),
    ('tune.clf.lasso.tree.value', 2),
    ('tune.clf.lasso.tree.cv', 0.22294654),
    ('tune.clf.lasso.tree.before', 0.20668693),
    ('tune.clf.lasso.tree.after', 0.19756839),
]

# ----------------------------------------------------------------------------------------------------------------------
# 2. Seeded random numbers (only used for the tree's tie-breaking order; identical to the page's generator).
#    state0 = (seed + stream * 1000003) mod 2147483647; discard 10 draws; state = 16807 * state mod 2147483647; u = state / 2147483647.
# ----------------------------------------------------------------------------------------------------------------------
MOD = 2147483647


def make_rng(seed, stream):
    state = [(int(seed) + stream * 1000003) % MOD or 1]

    def nxt():
        state[0] = (16807 * state[0]) % MOD
        return state[0] / MOD
    for _ in range(10):
        nxt()
    return lambda n: math.floor(nxt() * n)          # integer in 0 .. n-1


def shuffle(a, rng):                                # Fisher-Yates from the end
    for i in range(len(a) - 1, 0, -1):
        j = rng(i + 1)
        a[i], a[j] = a[j], a[i]


def tree_order(n_inputs):                           # stream 3 of the page seed
    order = list(range(n_inputs))
    shuffle(order, make_rng(SEED, 3))
    return order


# ----------------------------------------------------------------------------------------------------------------------
# 3. Load the data and the page's partition (which rows are training rows, and each training row's fold).
# ----------------------------------------------------------------------------------------------------------------------
class Task:
    """One task: its data, its training / holdout rows and its folds, all taken from the exported partition file."""

    def __init__(self, key, csv_name, y_name, inputs):
        self.key, self.y_name, self.inputs = key, y_name, inputs
        self.df = pd.read_csv(os.path.join(FOLDER, csv_name))
        part = pd.read_csv(os.path.join(FOLDER, "partition_%s_seed%d_train70_K5.csv" % (key, SEED)))
        assert len(part) == len(self.df), "partition file and data file have different numbers of rows"
        assert (part["date"].astype(str).values == self.df["date"].astype(str).values).all(), "partition dates do not match the data"
        self.n = len(self.df)
        self.y = self.df[y_name].to_numpy(dtype=float)
        self.X = self.df[inputs].to_numpy(dtype=float)
        part_idx = part["index_0based"].to_numpy()
        self.train = np.sort(part_idx[part["set"].to_numpy() == "train"])
        self.hold = np.sort(part_idx[part["set"].to_numpy() == "holdout"])
        fold_of = part["fold"].to_numpy()
        K = int(np.nanmax(fold_of))
        # fold k holds the training rows the page assigned to fold k + 1; the other training rows are used to fit
        self.folds = []
        for k in range(K):
            val = np.sort(part_idx[(part["set"].to_numpy() == "train") & (fold_of == k + 1)])
            fit = np.setdiff1d(self.train, val)
            self.folds.append((fit, val))
        print("[%s] %d rows: %d training, %d holdout, %d folds of sizes %s" % (key, self.n, len(self.train), len(self.hold), K, [len(v) for _, v in self.folds]))


REG = Task("reg", "scripps_sst_dataset.csv", "sst_c", REG_INPUTS)
CLF = Task("clf", "classification_clean_sunset.csv", "has_afterglow", CLF_INPUTS)
# the regression polynomial / spline input is one of the 10 inputs
REG_KEY_COL = REG.df[REG_KEY].to_numpy(dtype=float)


# ----------------------------------------------------------------------------------------------------------------------
# 4. Designs.  A "design" is built from the fitting rows only (means, sds, knots come from them) and then turns any
#    rows into the matrix of slope columns (no intercept column).  Standardizing: z = (x - mean) / sd, sd with divisor n.
# ----------------------------------------------------------------------------------------------------------------------
def scaler(x, rows):
    m, s = x[rows].mean(), x[rows].std(ddof=0)
    return m, (s if s > 1e-12 else 1.0)


def poly_design(x, degree):
    """Polynomial terms z, z^2, ..., z^degree of the standardized input."""
    def build(fit):
        m, s = scaler(x, fit)
        return lambda rows: np.column_stack([((x[rows] - m) / s) ** j for j in range(1, degree + 1)])
    return build


def inputs_design(X):
    """One standardized column per input."""
    def build(fit):
        m, s = X[fit].mean(0), X[fit].std(0, ddof=0)
        s = np.where(s > 1e-12, s, 1.0)
        return lambda rows: (X[rows] - m) / s
    return build


def spline_design(x, interior):
    """Natural cubic regression spline basis (Hastie, Tibshirani, Friedman, section 5.2.1): z and K-2 terms N_k.
    Interior knots at the type-7 quantiles j/(m+1) of the fitting rows' x; boundary knots at their minimum and maximum."""
    def build(fit):
        m, s = scaler(x, fit)
        xs = np.sort(x[fit])
        raw = np.concatenate([[xs[0]], np.quantile(xs, [j / (interior + 1) for j in range(1, interior + 1)]), [xs[-1]]])
        xi = (raw - m) / s
        K = len(xi)

        def basis(rows):
            z = (x[rows] - m) / s
            pos3 = lambda v: np.where(v > 0, v, 0.0) ** 3
            d = lambda k: (pos3(z - xi[k]) - pos3(z - xi[K - 1])) / (xi[K - 1] - xi[k])
            return np.column_stack([z] + [d(k) - d(K - 2) for k in range(K - 2)])
        basis.knots = raw
        return basis
    return build


# ----------------------------------------------------------------------------------------------------------------------
# 5. Fitting routines.  Every fitter takes (task, design builder, fitting rows) and returns (coefficients b0..bp, scoring function).
# ----------------------------------------------------------------------------------------------------------------------
def fit_ols(task, build, fit):
    """Least squares with an intercept (QR / SVD based lstsq, exact)."""
    D = build(fit)
    A = np.column_stack([np.ones(len(fit)), D(fit)])
    b = np.linalg.lstsq(A, task.y[fit], rcond=None)[0]
    return b, (lambda rows: b[0] + D(rows) @ b[1:]), D


def pnorm(e):
    """Standard normal cdf (vectorized math.erfc)."""
    return 0.5 * np.vectorize(math.erfc)(-np.asarray(e, dtype=float) / math.sqrt(2.0))


def qnorm_scalar(p):
    """Inverse normal cdf by bisection (only used for the two starting values 0.25 and 0.75)."""
    lo, hi = -10.0, 10.0
    for _ in range(100):
        mid = (lo + hi) / 2
        if 0.5 * math.erfc(-mid / math.sqrt(2)) < p:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def link_funs(name):
    """(linkfun, linkinv, mu.eta) for logit and probit, as in R's binomial family (including its machine-epsilon clamps)."""
    if name == "logit":
        inv = lambda e: np.clip(1 / (1 + np.exp(-e)), EPS, 1 - EPS)
        mue = lambda e: np.maximum(np.exp(-np.abs(e)) / (1 + np.exp(-np.abs(e))) ** 2, EPS)
        fun = lambda m: np.log(np.atleast_1d(m) / (1 - np.atleast_1d(m)))
    else:
        inv = lambda e: np.clip(pnorm(e), EPS, 1 - EPS)
        mue = lambda e: np.maximum(np.exp(-0.5 * np.asarray(e) ** 2) / math.sqrt(2 * math.pi), EPS)
        fun = lambda m: np.array([qnorm_scalar(v) for v in np.atleast_1d(m)])
    return fun, inv, mue


def glm_irls(A, y, link):
    """Logit or probit by iteratively reweighted least squares, exactly as R's glm.fit does it.
    Returns coefficients, iteration count, deviance."""
    fun, inv, mue = link_funs(link)
    # glm.fit's mustart is (y + 0.5) / 2, i.e. 0.75 for y = 1 and 0.25 for y = 0; eta = link(mustart)
    eta = np.where(y == 1, fun(0.75)[0], fun(0.25)[0])         # link(mustart)
    mu = inv(eta)
    dev = lambda m: -2.0 * np.sum(np.where(y == 1, np.log(m), np.log(1 - m)))
    devold, b, it, d = dev(mu), None, 0, None
    for it in range(1, 26):
        z = eta + (y - mu) / mue(eta)
        w = np.sqrt(mue(eta) ** 2 / (mu * (1 - mu)))
        b = np.linalg.lstsq(A * w[:, None], z * w, rcond=None)[0]   # weighted least squares
        eta = A @ b
        mu = inv(eta)
        d = dev(mu)
        if abs(d - devold) / (abs(d) + 0.1) < 1e-8:
            return b, it, d
        devold = d
    return b, 25, d


def fit_glm(task, build, fit, link):
    D = build(fit)
    A = np.column_stack([np.ones(len(fit)), D(fit)])
    b, it, dev = glm_irls(A, task.y[fit], link)
    _, inv, _ = link_funs(link)
    return b, (lambda rows: inv(b[0] + D(rows) @ b[1:])), (it, dev)


# ---- CART (squared error on the 0/1 label is the Gini criterion; squared error for regression) ----
def cart(X, y, rows, order, depth=0, max_depth=4, min_leaf=10):
    """Regression / classification tree.  Inputs are tried in the seeded `order`, every threshold midway between neighbouring
    distinct sorted values is tried, a split must leave at least min_leaf rows on each side, the largest drop in the sum of squared
    errors wins, an exact tie keeps the earlier input then the smaller threshold.  Rows with x <= threshold go left.
    Returns nested tuples: ("leaf", mean, n) or ("split", feature, threshold, left, right)."""
    n = len(rows)
    ys = y[rows]
    total = ys.sum()
    leaf = ("leaf", total / n, n)
    if depth >= max_depth or n < 2 * min_leaf:
        return leaf
    sse = lambda s, q, m: q - s * s / m
    parent = sse(total, (ys * ys).sum(), n)
    best, best_gain = None, 0.0
    for f in order:
        x = X[rows, f]
        o = np.argsort(x, kind="stable")
        xs, yo = x[o], ys[o]
        cs, cq = np.cumsum(yo), np.cumsum(yo * yo)
        nl = np.arange(1, n)                                     # rows on the left after splitting between i and i + 1
        valid = (xs[:-1] != xs[1:]) & (nl >= min_leaf) & (n - nl >= min_leaf)
        gain = parent - sse(cs[:-1], cq[:-1], nl) - sse(total - cs[:-1], cq[-1] - cq[:-1], n - nl)
        for i in np.flatnonzero(valid & (gain > best_gain * (1 + 1e-12) + 1e-12)):    # candidates that can still win, in order
            if gain[i] > best_gain * (1 + 1e-12) + 1e-12:
                best_gain, best = gain[i], (f, (xs[i] + xs[i + 1]) / 2)
    if best is None:
        return leaf
    f, thr = best
    go = X[rows, f] <= thr
    return ("split", f, thr, cart(X, y, rows[go], order, depth + 1, max_depth, min_leaf), cart(X, y, rows[~go], order, depth + 1, max_depth, min_leaf))


def tree_predict(tree, X, rows):
    out = np.zeros(len(rows))
    for k, r in enumerate(rows):
        t = tree
        while t[0] == "split":
            t = t[3] if X[r, t[1]] <= t[2] else t[4]
        out[k] = t[1]
    return out


def tree_leaves(t):
    return 1 if t[0] == "leaf" else tree_leaves(t[3]) + tree_leaves(t[4])


def fit_tree(task, rows, depth, min_leaf=TREE_MIN_LEAF):
    t = cart(task.X, task.y, np.asarray(rows), tree_order(len(task.inputs)), 0, depth, min_leaf)
    return t, (lambda r: tree_predict(t, task.X, np.asarray(r)))


# ----------------------------------------------------------------------------------------------------------------------
# 6. Errors.  regression: mean squared error.  classification: accuracy / AUC at the 0.5 threshold and misclassification rate.
# ----------------------------------------------------------------------------------------------------------------------
def mse(y, p):
    return float(np.mean((y - p) ** 2))


def auc(score, label):
    """P(score of a random positive > score of a random negative) + half the ties (Mann-Whitney with mid-ranks)."""
    r = pd.Series(score).rank(method="average").to_numpy()
    n1 = int((label == 1).sum())
    n0 = len(label) - n1
    return float((r[label == 1].sum() - n1 * (n1 + 1) / 2) / (n1 * n0))


def confusion(score, label, thr=0.5):
    pred = score >= thr
    tp, fp = int(((label == 1) & pred).sum()), int(((label == 0) & pred).sum())
    fn, tn = int(((label == 1) & ~pred).sum()), int(((label == 0) & ~pred).sum())
    return tp, fp, fn, tn


def cv_pooled(task, fitter):
    """Pooled out-of-fold scores (aligned with task.train) for a fitter(fit_rows) -> scoring function."""
    pos = {r: i for i, r in enumerate(task.train)}
    oof = np.zeros(len(task.train))
    for fit, val in task.folds:
        pr = fitter(fit)(val)
        for r, v in zip(val, pr):
            oof[pos[r]] = v
    return oof


OUT = {}       # id -> the value computed by this script


def put(key, value):
    OUT[key] = float(value)


# ----------------------------------------------------------------------------------------------------------------------
# 7. Regression benchmark (Part 3)
# ----------------------------------------------------------------------------------------------------------------------
def regression_benchmark():
    t = REG
    cands = {}
    for d in (1, 2, 3, 4):
        cands["poly%d" % d] = ("ols", poly_design(REG_KEY_COL, d))
    cands["spline"] = ("ols", spline_design(REG_KEY_COL, KNOTS))
    cands["linear"] = ("ols", inputs_design(t.X))
    cands["tree"] = ("tree", None)
    for cid, (kind, build) in cands.items():
        if kind == "ols":
            fitter = lambda fit, build=build: fit_ols(t, build, fit)[1]
            b, pred_fn, D = fit_ols(t, build, t.train)
            names = {"linear": ["intercept"] + REG_INPUTS}.get(cid)
            for j, v in enumerate(b):
                put("reg.coef.%s.%s" % (cid, names[j] if names else "b%d" % j), v)
            if cid == "spline":
                for j, k in enumerate(D.knots):                 # boundary, interior and boundary knots in the input's own units
                    put("reg.knot.%d" % j, k)
        else:
            tree, pred_fn = fit_tree(t, t.train, TREE_DEPTH)
            fitter = lambda fit: fit_tree(t, fit, TREE_DEPTH)[1]
            put("reg.leaves.tree", tree_leaves(tree))
        put("reg.err.%s.in" % cid, mse(t.y[t.train], pred_fn(t.train)))
        oof = cv_pooled(t, fitter)
        put("reg.err.%s.cv" % cid, np.sum((t.y[t.train] - oof) ** 2) / len(t.train))       # pooled squared out-of-fold errors / n_train
        put("reg.err.%s.hold" % cid, mse(t.y[t.hold], pred_fn(t.hold)))


# ----------------------------------------------------------------------------------------------------------------------
# 8. Classification benchmark (Part 7)
# ----------------------------------------------------------------------------------------------------------------------
def classification_benchmark():
    t = CLF
    build = inputs_design(t.X)
    ytr, yho = t.y[t.train], t.y[t.hold]
    models = {}
    for cid in ("lpm", "logit", "probit", "tree"):
        if cid == "lpm":
            b, pred_fn, _ = fit_ols(t, build, t.train)
            fitter = lambda fit: fit_ols(t, build, fit)[1]
        elif cid in ("logit", "probit"):
            b, pred_fn, (it, dev) = fit_glm(t, build, t.train, cid)
            fitter = lambda fit, cid=cid: fit_glm(t, build, fit, cid)[1]
            put("clf.iter." + cid, it)
            put("clf.dev." + cid, dev)
        else:
            tree, pred_fn = fit_tree(t, t.train, TREE_DEPTH)
            fitter = lambda fit: fit_tree(t, fit, TREE_DEPTH)[1]
            put("clf.leaves.tree", tree_leaves(tree))
            b = None
        if b is not None:
            for j, v in enumerate(b):
                put("clf.coef.%s.%s" % (cid, "intercept" if j == 0 else CLF_INPUTS[j - 1]), v)
        s_tr, s_ho = pred_fn(t.train), pred_fn(t.hold)
        oof = cv_pooled(t, fitter)
        for tag, s, lab in (("In", s_tr, ytr), ("Cv", oof, ytr), ("Ho", s_ho, yho)):
            tp, fp, fn, tn = confusion(s, lab)
            put("clf.bench.%s.acc%s" % (cid, tag), (tp + tn) / (tp + fp + fn + tn))
            put("clf.bench.%s.auc%s" % (cid, tag), auc(s, lab))
        tp, fp, fn, tn = confusion(s_ho, yho)
        for nm, v in (("tp", tp), ("fp", fp), ("fn", fn), ("tn", tn), ("sens", tp / (tp + fn)), ("spec", tn / (tn + fp))):
            put("clf.hold.%s.%s" % (cid, nm), v)
        if cid == "lpm":                                  # how many LPM fitted values leave [0, 1]
            put("clf.range.train.below", (s_tr < 0).sum()); put("clf.range.train.above", (s_tr > 1).sum())
            put("clf.range.hold.below", (s_ho < 0).sum()); put("clf.range.hold.above", (s_ho > 1).sum())
        models[cid] = pred_fn
    return models


# ----------------------------------------------------------------------------------------------------------------------
# 9. Regularization (Parts 4 and 8).
#    Cost:  C(b) = mean((y - b0 - x'b)^2) + lambda * P(b)           (regression, LPM)
#           C(b) = -mean(y log p + (1 - y) log(1 - p)) + lambda * P(b)   (logit, probit)
#    P = sum(b_j^2) (ridge) or sum(|b_j|) (lasso) over the slopes; the intercept b0 is never penalized.
#    Each model is refit for every lambda of the grid (0, then 40 log-spaced values) on the training rows and on each fold's fitting rows.
# ----------------------------------------------------------------------------------------------------------------------
def lambda_grid(task_key):
    lo, hi = LAMBDA_RANGE[task_key]
    return np.concatenate([[0.0], 10.0 ** np.linspace(lo, hi, 40)])


def soft(v, t):
    return v - t if v > t else (v + t if v < -t else 0.0)


def moments(X, z, w=None):
    """Weighted centred moments divided by n: G = Xc'W Xc / n, c = Xc'W (z - zbar) / n, plus the weighted means."""
    n = len(z)
    w = np.ones(n) if w is None else w
    xbar = (w[:, None] * X).sum(0) / w.sum()
    zbar = (w * z).sum() / w.sum()
    Xc = X - xbar
    return (Xc * w[:, None]).T @ Xc / n, (Xc * w[:, None]).T @ (z - zbar) / n, xbar, zbar


def cd_lasso(G, c, tau, beta):
    """Coordinate descent for (1/2) b'Gb - c'b + tau * sum|b|, sweeping the columns in order; starts from (and updates) beta."""
    p = len(c)
    for _ in range(100000):
        maxd = 0.0
        for j in range(p):
            if G[j, j] <= 1e-14:
                beta[j] = 0.0
                continue
            r = c[j] - G[j] @ beta + G[j, j] * beta[j]          # c_j minus the other coordinates' contribution
            nb = soft(r, tau) / G[j, j]
            maxd = max(maxd, abs(nb - beta[j]))
            beta[j] = nb
        if maxd < CD_TOL:
            break
    return beta


def gauss_path(X, y, penalty, lambdas):
    """Ridge or lasso path for squared error.  Returns a list of (b0, beta) per lambda (lambda = 0 is least squares)."""
    n, p = X.shape
    G, c, xbar, ybar = moments(X, y)
    out = [None] * len(lambdas)
    b = np.linalg.lstsq(np.column_stack([np.ones(n), X]), y, rcond=None)[0]
    out[0] = (b[0], b[1:])
    beta = np.zeros(p)
    for k in range(len(lambdas) - 1, 0, -1):                     # from the largest lambda down (warm starts for the lasso)
        lam = lambdas[k]
        if penalty == "ridge":
            beta = np.linalg.solve(G + lam * np.eye(p), c)       # (G + lambda I) beta = c
        else:
            beta = cd_lasso(G, c, lam / 2, beta)                 # squared error is 2 x the (1/2) b'Gb - c'b form, so tau = lambda / 2
        out[k] = (ybar - xbar @ beta, beta.copy())
    return out


def glm_path(X, y, link, penalty, lambdas):
    """Penalized logit / probit by proximal Newton: at each step solve the penalized weighted least squares problem
    (1/(2n)) sum w (zr - b0 - x'b)^2 + lambda P(b), halve the step while the cost rises, stop when no coefficient moves by 1e-10."""
    n, p = X.shape
    fun, inv, mue = link_funs(link)
    out = [None] * len(lambdas)
    b0_, it0, _ = glm_irls(np.column_stack([np.ones(n), X]), y, link)       # lambda = 0: the unpenalized fit (R's glm.fit)
    out[0] = (b0_[0], b0_[1:])

    def state(b0, beta, lam):
        eta = b0 + X @ beta
        mu = inv(eta)
        nll = -np.mean(np.where(y == 1, np.log(mu), np.log(1 - mu)))
        pen = np.sum(beta ** 2) if penalty == "ridge" else np.sum(np.abs(beta))
        return dict(b0=b0, beta=beta, eta=eta, mu=mu, cost=nll + lam * pen)
    cur = dict(b0=float(fun(np.array([y.mean()]))[0]), beta=np.zeros(p))     # start from the null model
    for k in range(len(lambdas) - 1, 0, -1):
        lam = lambdas[k]
        cur = state(cur["b0"], cur["beta"], lam)
        for _ in range(200):
            me = mue(cur["eta"])
            w = me ** 2 / (cur["mu"] * (1 - cur["mu"]))                      # Fisher weights
            zr = cur["eta"] + (y - cur["mu"]) / me                           # working response
            G, c, xbar, zbar = moments(X, zr, w)
            if penalty == "ridge":
                nb = np.linalg.solve(G + 2 * lam * np.eye(p), c)
            else:
                nb = cd_lasso(G, c, lam, cur["beta"].copy())
            nb0 = zbar - xbar @ nb
            t = 1.0
            cand = state(nb0, nb, lam)
            while cand["cost"] > cur["cost"] + 1e-12 * (1 + abs(cur["cost"])) and t > 1e-3:      # step halving
                t /= 2
                cand = state(cur["b0"] + t * (nb0 - cur["b0"]), cur["beta"] + t * (nb - cur["beta"]), lam)
            change = max(abs(cand["b0"] - cur["b0"]), np.max(np.abs(cand["beta"] - cur["beta"])))
            cur = cand
            if change < 1e-10:
                break
        out[k] = (cur["b0"], cur["beta"].copy())
    return out


def lambda_model(task, build, family, penalty):
    """Tune lambda by cross-validation for one model.  Returns the tuned lambda, its cross-validated error and the holdout error."""
    lambdas = lambda_grid(task.key)
    K = len(lambdas)
    reg = task.key == "reg"

    def path_for(fit):
        D = build(fit)
        X, y = D(fit), task.y[fit]
        path = gauss_path(X, y, penalty, lambdas) if family == "gauss" else glm_path(X, y, family, penalty, lambdas)
        return D, path

    def score(D, b0, beta, rows):
        e = b0 + D(rows) @ beta
        if family == "gauss":
            return e
        return link_funs(family)[1](e)

    def err_sum(rows, s):                                       # summed error over rows
        return float(np.sum((task.y[rows] - s) ** 2)) if reg else float(np.sum((s >= 0.5) != (task.y[rows] == 1)))
    D, path = path_for(task.train)
    hold_err = [err_sum(task.hold, score(D, b0, beta, task.hold)) / len(task.hold) for b0, beta in path]
    cv = np.zeros(K)
    for fit, val in task.folds:
        Df, pf = path_for(fit)
        for k, (b0, beta) in enumerate(pf):
            cv[k] += err_sum(val, score(Df, b0, beta, val))
    cv /= len(task.train)
    best = max(k for k in range(K) if cv[k] <= cv.min() + 1e-12)   # lowest cross-validated error; exact ties go to the LARGEST lambda
    return lambdas[best], cv[best], hold_err[best]


def control_model(task, make_fit):
    """Tune a control (spline knots, tree depth) by cross-validation.  make_fit(value) -> fitter(rows) -> scoring function."""
    reg = task.key == "reg"
    cv, hold = [], []
    for v in CONTROL_GRID:
        fitter = make_fit(v)
        h = fitter(task.train)(task.hold)
        hold.append(float(np.mean((task.y[task.hold] - h) ** 2)) if reg else float(np.mean((h >= 0.5) != (task.y[task.hold] == 1))))
        s = 0.0
        for fit, val in task.folds:
            p = fitter(fit)(val)
            s += float(np.sum((task.y[val] - p) ** 2)) if reg else float(np.sum((p >= 0.5) != (task.y[val] == 1)))
        cv.append(s / len(task.train))
    best = min(k for k in range(len(CONTROL_GRID)) if cv[k] <= min(cv) + 1e-12)      # exact ties go to the SMALLEST value
    return CONTROL_GRID[best], cv[best], hold[best]


def regularization_tables():
    for penalty in ("ridge", "lasso"):
        print("... regularization with a %s penalty" % penalty)
        # --- regression (Part 4) ---
        t = REG
        specs = [("poly%d" % d, poly_design(REG_KEY_COL, d), "gauss") for d in (1, 2, 3, 4)] + [("linear", inputs_design(t.X), "gauss")]
        for mid, build, fam in specs:
            lam, cvv, ho = lambda_model(t, build, fam, penalty)
            before = OUT["reg.err.%s.hold" % mid]
            for nm, v in (("value", lam), ("cv", cvv), ("before", before), ("after", ho)):
                put("tune.reg.%s.%s.%s" % (penalty, mid, nm), v)
        val, cvv, ho = control_model(t, lambda m: (lambda fit: fit_ols(t, spline_design(REG_KEY_COL, m), fit)[1]))
        # "before" for the spline is the Part 3 spline with 3 interior knots; for the tree, depth 4
        for nm, v in (("value", val), ("cv", cvv), ("before", OUT["reg.err.spline.hold"]), ("after", ho)):
            put("tune.reg.%s.spline.%s" % (penalty, nm), v)
        val, cvv, ho = control_model(t, lambda dpt: (lambda fit: fit_tree(t, fit, dpt)[1]))
        for nm, v in (("value", val), ("cv", cvv), ("before", OUT["reg.err.tree.hold"]), ("after", ho)):
            put("tune.reg.%s.tree.%s" % (penalty, nm), v)
        # --- classification (Part 8): the error is the misclassification rate at 0.5 = 1 - accuracy ---
        t = CLF
        for mid, fam in (("lpm", "gauss"), ("logit", "logit"), ("probit", "probit")):
            lam, cvv, ho = lambda_model(t, inputs_design(t.X), fam, penalty)
            for nm, v in (("value", lam), ("cv", cvv), ("before", 1 - OUT["clf.bench.%s.accHo" % mid]), ("after", ho)):
                put("tune.clf.%s.%s.%s" % (penalty, mid, nm), v)
        val, cvv, ho = control_model(t, lambda dpt: (lambda fit: fit_tree(t, fit, dpt)[1]))
        for nm, v in (("value", val), ("cv", cvv), ("before", 1 - OUT["clf.bench.tree.accHo"]), ("after", ho)):
            put("tune.clf.%s.tree.%s" % (penalty, nm), v)


# ----------------------------------------------------------------------------------------------------------------------
# 10. Compare with the page.  A difference is flagged when it is larger than half a unit in the third significant digit of the
#     page's value (a zero on the page is compared with an absolute tolerance of 1e-6).
# ----------------------------------------------------------------------------------------------------------------------
def tolerance(page_value):
    if page_value == 0:
        return 1e-6
    return 0.5 * 10.0 ** (math.floor(math.log10(abs(page_value))) - 2)


def compare():
    rows, flagged, missing = [], 0, 0
    for key, page_value in PAGE:
        if key not in OUT:
            rows.append((key, float("nan"), page_value, float("nan"), "MISSING"))
            missing += 1
            continue
        mine = OUT[key]
        diff = mine - page_value
        flag = "FLAG" if abs(diff) > tolerance(page_value) else ""
        flagged += flag == "FLAG"
        rows.append((key, mine, page_value, diff, flag))
    width = max(len(r[0]) for r in rows)
    print()
    print("%-*s  %16s  %16s  %12s  %s" % (width, "quantity", "this script", "page", "difference", "flag"))
    print("-" * (width + 58))
    for key, mine, page_value, diff, flag in rows:
        print("%-*s  %16.8f  %16.8f  %12.3e  %s" % (width, key, mine, page_value, diff, flag))
    print("-" * (width + 58))
    print("%d values compared, %d flagged (difference beyond three significant digits), %d missing." % (len(rows), flagged, missing))
    return flagged + missing


if __name__ == "__main__":
    print("... regression benchmark")
    regression_benchmark()
    print("... classification benchmark")
    classification_benchmark()
    regularization_tables()
    sys.exit(1 if compare() else 0)
