#===============================================================================
# ID:   02_construct
# Desc: Derived series per region x category x period, both frequencies:
#       Rest of Denmark, family share, family discount, volume indices and
#       (quarterly) seasonally adjusted counts.
# Auth: Rasmus Duret
# Run:  Rscript R/02_construct.R (from the repo root; needs 01)
# Out:  data/clean/series_long.{rds,csv}  tidy long incl. Rest of Denmark
#       data/clean/derived.{rds,csv}      one row per freq x region x category x period
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))

dt_long = rbind(readRDS(file.path(path_clean, "ejen77_long.rds")),
                readRDS(file.path(path_clean, "ejen88_long.rds")))
dt_long[, approx := F]

#===============================================================================
# 1. REST OF DENMARK (All Denmark - Hovedstaden)
#===============================================================================
# Counts by subtraction. Ratio and average price as the n_price_calc-weighted
# difference: (r_all * n_all - r_H * n_H) / (n_all - n_H). For the average
# price this is exact up to DST's rounding. For the price/valuation ratio it is
# exact only if DST's ratio is a sales-weighted mean of property ratios; if it
# is sum(price) / sum(valuation) the right weights are valuation sums. Rows
# built this way carry approx = T. (05 tests the weighting on EJEN88's regions.)
dt_ac = dcast(dt_long[region %in% c(region_all, region_cap) & measure != "ratio_pct"],
              freq + period + year + quarter + transfer_type + category ~ measure +
                fifelse(region == region_all, "all", "cap"),
              value.var="value")

wdiff = function(r_all, n_all, r_cap, n_cap) (r_all * n_all - r_cap * n_cap) / (n_all - n_cap)

dt_rest = dt_ac[, .(freq, period, year, quarter, transfer_type, category,
  n_est          = n_est_all - n_est_cap,
  n_price_calc   = n_price_calc_all - n_price_calc_cap,
  avg_price_k    = wdiff(avg_price_k_all, n_price_calc_all, avg_price_k_cap, n_price_calc_cap),
  ratio_permille = wdiff(ratio_permille_all, n_price_calc_all, ratio_permille_cap, n_price_calc_cap))]
dt_rest[, ratio_pct := ratio_permille / 10]

dt_rest = melt(dt_rest, id.vars=c("freq", "period", "year", "quarter", "transfer_type", "category"),
               variable.name="measure", value.name="value", variable.factor=F)
dt_rest[, `:=`(region = region_rest, approx = measure %in% c("avg_price_k", "ratio_permille", "ratio_pct"))]

dt_series = rbind(dt_long, dt_rest, use.names=T)
stopifnot(dt_series[region == region_rest & measure %in% c("n_est", "n_price_calc") & !is.na(value), all(value >= 0)])
setorder(dt_series, freq, transfer_type, region, category, measure, period)
save_clean(dt_series, "series_long")

#===============================================================================
# 2. DERIVED SERIES
#===============================================================================
dt_der = dcast(dt_series[measure %in% c("n_est", "n_price_calc", "ratio_pct", "avg_price_k")],
               freq + region + category + period + year + quarter ~ measure + transfer_type,
               value.var="value")

# 2.1 Family share of transfers (free + family; and incl. other sales)
dt_der[, share_family     := n_est_family / (n_est_family + n_est_free)]
dt_der[, share_family_all := n_est_family / (n_est_family + n_est_free + n_est_other)]

# 2.2 Family price relative to market price at a given valuation (price_rel),
#     and the family discount = 1 - price_rel (0 = priced like the market,
#     higher = deeper discount). The *_avgprice versions use average prices and
#     are composition-sensitive (robustness only).
dt_der[, price_rel          := ratio_pct_family / ratio_pct_free]
dt_der[, discount           := 1 - price_rel]
dt_der[, price_rel_avgprice := avg_price_k_family / avg_price_k_free]
dt_der[, discount_avgprice  := 1 - price_rel_avgprice]

# 2.3 Volume indices, base-period mean = 100 (per freq x region x category)
dt_der[, family_index := 100 * n_est_family / mean(n_est_family[year %in% list_index_base]),
       by=.(freq, region, category)]
dt_der[, free_index   := 100 * n_est_free / mean(n_est_free[year %in% list_index_base]),
       by=.(freq, region, category)]

# 2.4 Quarterly seasonal adjustment: year-on-year ratio, and deviation from the
#     same quarter's base-period mean
setorder(dt_der, freq, region, category, year, quarter)
dt_q_idx = dt_der[freq == "Q", .(ok = all(diff(year * 4L + quarter) == 1L)), by=.(region, category)]
stopifnot("quarterly series have gaps" = all(dt_q_idx$ok))

dt_der[freq == "Q", `:=`(yoy_family = n_est_family / shift(n_est_family, 4L),
                         yoy_free   = n_est_free   / shift(n_est_free, 4L)),
       by=.(region, category)]
dt_der[freq == "Q", `:=`(dev_family = n_est_family / mean(n_est_family[year %in% list_dev_base]),
                         dev_free   = n_est_free   / mean(n_est_free[year %in% list_dev_base])),
       by=.(region, category, quarter)]

# 2.5 Flags and plotting time
dt_der[, approx := region == region_rest]   # ratio-based columns approximate (see section 1)
dt_der[, time := yq_time(year, quarter)]
q_last = dt_der[freq == "Q", max(year * 4L + quarter - 1L)]
dt_der[, prelim := freq == "Q" & (year * 4L + quarter - 1L) > q_last - n_prelim]

setcolorder(dt_der, c("freq", "region", "category", "period", "year", "quarter", "time", "prelim", "approx"))
save_clean(dt_der, "derived")

cat("\nFamily discount and share, All Denmark, annual, last 6 years:\n")
print(dcast(dt_der[freq == "A" & region == region_all & category %in% list_cats_main & year >= max(year) - 5],
            year ~ category, value.var=c("discount", "share_family"))[, lapply(.SD, round, 3)])
