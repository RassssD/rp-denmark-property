#===============================================================================
# ID:   05_checks
# Desc: Consistency checks, printed and saved to one long table:
#       (1) quarterly sums (EJEN77) vs annual (EJEN88)
#       (2) NAs by series
#       (3) preliminary quarters
#       (4) family n_est and ratio_permille, 1992-1994
#       (5) extra: regions vs All Denmark (EJEN88), which tests the weighting
#           used for Rest of Denmark in 02
# Auth: Rasmus Duret
# Run:  Rscript R/05_checks.R (from the repo root; needs 01)
# Out:  output/tables/checks.csv
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))

dt_q = readRDS(file.path(path_clean, "ejen77_long.rds"))
dt_a = readRDS(file.path(path_clean, "ejen88_long.rds"))

col_out = c("check", "freq", "transfer_type", "region", "category", "measure", "period",
            "value", "reference", "pct_diff", "note")
fmt_check = function(dt) {
  for (col in setdiff(col_out, names(dt))) set(dt, j=col, value=NA)
  dt[, ..col_out]
}

#===============================================================================
# 1. QUARTERLY SUMS VS ANNUAL
#===============================================================================
# Complete years only. n_price_calc is added as a second count.
dt_qsum = dt_q[measure %in% c("n_est", "n_price_calc"),
               .(value = sum(value), n_q = .N), by=.(transfer_type, region, category, measure, year)][n_q == 4]
dt_qa = merge(dt_qsum, dt_a[, .(transfer_type, region, category, measure, year, reference = value)],
              by=c("transfer_type", "region", "category", "measure", "year"))
dt_qa[, `:=`(check = "quarterly_sum_vs_annual", freq = "Q/A", period = as.character(year),
             pct_diff = 100 * (value / reference - 1))]

cat("\n(1) Sum of quarters (EJEN77) vs annual (EJEN88): % difference\n")
print(dt_qa[, .(n = .N, mean_abs_pct = round(mean(abs(pct_diff)), 2), max_abs_pct = round(max(abs(pct_diff)), 2),
                worst_year = year[which.max(abs(pct_diff))]), by=.(measure, transfer_type)])
cat("   Years with |diff| > 1% (n_est):\n")
print(dt_qa[measure == "n_est" & abs(pct_diff) > 1, .N, by=year][order(year)])

#===============================================================================
# 2. NAs BY SERIES
#===============================================================================
dt_na = rbind(dt_q, dt_a)[, .(value = sum(is.na(value)),
                              note = paste(period[is.na(value)], collapse=" ")),
                          by=.(freq, transfer_type, region, category, measure)]
cat(sprintf("\n(2) NAs: %d of %d series have any NA\n", dt_na[value > 0, .N], nrow(dt_na)))
dt_na_out = if (dt_na[value > 0, .N] > 0) dt_na[value > 0] else
  data.table(freq = "Q/A", value = 0, note = "no NAs in any series")
dt_na_out[, check := "na_count"]

#===============================================================================
# 3. PRELIMINARY QUARTERS
#===============================================================================
list_q = sort(unique(dt_q$period))
dt_prelim = data.table(check = "preliminary_quarter", freq = "Q", period = tail(list_q, n_prelim),
                       note = "last quarters; flagged as preliminary in all quarterly figures (DST revises them)")
cat("\n(3) Preliminary quarters:", paste(dt_prelim$period, collapse=", "), "\n")

#===============================================================================
# 4. EARLY YEARS, 1992-1994
#===============================================================================
dt_early = rbind(dt_a, dt_q)[transfer_type == "family" & region == region_all & year %in% 1992:1994 &
                             measure %in% c("n_est", "ratio_permille") & category %in% list_cats_main]
dt_early[, `:=`(check = "early_years_family", note = "1992 looks like an outlier; to be checked")]
cat("\n(4) Family transfers, All Denmark, 1992-1994 (annual):\n")
print(dcast(dt_early[freq == "A"], category + measure ~ period, value.var="value"))
cat("   For comparison, 1995-1997 (annual):\n")
print(dcast(dt_a[transfer_type == "family" & region == region_all & year %in% 1995:1997 &
                 measure %in% c("n_est", "ratio_permille") & category %in% list_cats_main],
            category + measure ~ period, value.var="value"))

#===============================================================================
# 5. EXTRA: REGIONS VS ALL DENMARK (EJEN88)
#===============================================================================
# Counts: sum of the five regions vs All Denmark.
# Ratio: n_price_calc-weighted mean of the regions' ratios vs All Denmark's.
# If the weighted mean reproduces All Denmark, the Rest-of-Denmark ratio in 02
# is (close to) exact; if not, DST's ratio is not a count-weighted mean.
dt_reg = dcast(dt_a[measure %in% c("n_est", "n_price_calc", "ratio_permille", "avg_price_k")],
               transfer_type + category + period + region ~ measure, value.var="value")
dt_sub = dt_reg[region != region_all, .(
  n_est = sum(n_est), n_price_calc = sum(n_price_calc),
  ratio_permille = sum(ratio_permille * n_price_calc) / sum(n_price_calc),
  avg_price_k = sum(avg_price_k * n_price_calc) / sum(n_price_calc)),
  by=.(transfer_type, category, period)]
dt_reg_chk = melt(dt_sub, id.vars=c("transfer_type", "category", "period"), variable.name="measure",
                  variable.factor=F)
dt_reg_chk = merge(dt_reg_chk,
                   melt(dt_reg[region == region_all, .(transfer_type, category, period, n_est, n_price_calc,
                                                       ratio_permille, avg_price_k)],
                        id.vars=c("transfer_type", "category", "period"), variable.name="measure",
                        value.name="reference", variable.factor=F),
                   by=c("transfer_type", "category", "period", "measure"))
dt_reg_chk[, `:=`(check = "regions_vs_all_denmark", freq = "A", region = "sum/weighted mean of regions",
                  pct_diff = 100 * (value / reference - 1),
                  note = fifelse(measure %in% c("n_est", "n_price_calc"), "sum of regions",
                                 "n_price_calc-weighted mean of regions"))]
cat("\n(5) EJEN88 regions vs All Denmark: % difference\n")
print(dt_reg_chk[, .(n = .N, mean_abs_pct = round(mean(abs(pct_diff), na.rm=T), 2),
                     p90_abs_pct = round(quantile(abs(pct_diff), 0.9, na.rm=T), 2),
                     max_abs_pct = round(max(abs(pct_diff), na.rm=T), 2)), by=.(measure)])

#===============================================================================
# 6. SAVE
#===============================================================================
dt_checks = rbindlist(lapply(list(dt_qa, dt_na_out, dt_prelim, dt_early, dt_reg_chk), fmt_check))
dt_checks[, pct_diff := round(pct_diff, 3)]
fwrite(dt_checks, file.path(path_tables, "checks.csv"))
cat(paste0("\nSaved at: '", file.path(path_tables, "checks.csv"), "' (", nrow(dt_checks), " rows)\n"))
