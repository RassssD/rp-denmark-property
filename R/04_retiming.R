#===============================================================================
# ID:   04_retiming
# Desc: How many intra-family transfers were moved forward ahead of the 2024
#       valuation reset? Counterfactual = linear trend + quarter dummies fitted
#       on the estimation window; excess (anticipation window) vs deficit
#       (post window). Quarterly, All Denmark, by category. Plus a sensitivity
#       grid and figure F8.
# Auth: Rasmus Duret
# Run:  Rscript R/04_retiming.R (from the repo root; needs 02)
# Out:  output/tables/retiming_main.csv, output/tables/retiming_sensitivity.csv,
#       data/clean/retiming_cf.{rds,csv}, output/figures/f8_retiming.png
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))

dt_q = readRDS(file.path(path_clean, "series_long.rds"))[
  freq == "Q" & region == region_all & transfer_type == "family" & measure == "n_est" &
    category %in% list_cats_main,
  .(category, period, year, quarter, n_est = value)]
dt_q[, tq := year * 4L + quarter - 1L]
q_last = max(dt_q$tq)

#===============================================================================
# 1. ESTIMATOR
#===============================================================================
# One specification, one category. Returns the summary row and the fitted
# counterfactual for every quarter. Windows (inclusive):
#   estimation   [est_start, est_end], minus COVID quarters if covid_excl
#   anticipation [antic_start, antic_end]  excess  = sum(actual - cf)
#   post         [post_start, + post_len]  deficit = sum(cf - actual)
# deficit / excess near 1 means pure retiming. Windows running past the data
# give NA; n_prelim_used counts preliminary quarters inside the windows.
fit_retiming = function(dt, est_start, est_end, covid_excl, antic_start, antic_end, post_start, post_len) {
  dt = copy(dt)
  q_est   = yq_index(c(est_start, est_end))
  q_covid = yq_index(list_covid)
  q_antic = yq_index(c(antic_start, antic_end))
  q_post  = yq_index(post_start) + c(0L, post_len - 1L)

  dt[, in_est := tq %between% q_est & !(covid_excl & tq %between% q_covid)]
  fit = lm(n_est ~ tq + factor(quarter), data=dt[(in_est)])
  dt[, cf := predict(fit, newdata=dt)]
  dt[, window := fcase(in_est, "estimation",
                       tq %between% q_antic, "anticipation",
                       tq %between% q_post, "post",
                       default = NA_character_)]

  excess  = dt[tq %between% q_antic, sum(n_est - cf)]
  deficit = if (q_post[2] > q_last) NA_real_ else dt[tq %between% q_post, sum(cf - n_est)]
  cf_antic = dt[tq %between% q_antic, sum(cf)]
  cf_post  = if (q_post[2] > q_last) NA_real_ else dt[tq %between% q_post, sum(cf)]

  dt_sum = data.table(
    est_start, est_end, covid_excl, antic_start, antic_end,
    post_start, post_end = yq_label(q_post[2]), post_len,
    n_obs_est = sum(dt$in_est), r2 = summary(fit)$r.squared,
    trend_per_year = 4 * unname(coef(fit)["tq"]),
    excess, cf_antic, excess_pct = 100 * excess / cf_antic,
    deficit, cf_post, deficit_pct = 100 * deficit / cf_post,
    ratio_deficit_excess = fifelse(excess > 0, deficit / excess, NA_real_),   # undefined without an excess
    n_prelim_used = sum(c(q_antic[1]:q_antic[2], q_post[1]:q_post[2]) > q_last - n_prelim))
  list(summary=dt_sum, cf=dt[, .(category, period, year, quarter, tq, n_est, cf, window)])
}

run_spec = function(...) {
  list_out = lapply(list_cats_main, function(cc) fit_retiming(dt_q[category == cc], ...))
  list(summary = rbindlist(lapply(seq_along(list_cats_main), function(i)
                   cbind(category = list_cats_main[i], list_out[[i]]$summary))),
       cf = rbindlist(lapply(list_out, `[[`, "cf")))
}

#===============================================================================
# 2. MAIN SPECIFICATION
#===============================================================================
list_main = run_spec(est_start, est_end, covid_excl, antic_start, antic_end, post_start, post_len)
dt_main = list_main$summary
fwrite(dt_main, file.path(path_tables, "retiming_main.csv"))

dt_cf = list_main$cf
dt_cf[tq > yq_index(pred_end), cf := NA_real_]          # counterfactual reported up to pred_end
dt_cf[, `:=`(time = yq_time(year, quarter), prelim = tq > q_last - n_prelim)]
save_clean(dt_cf, "retiming_cf")

cat("\nRetiming, main specification:\n")
print(dt_main[, .(category, excess = round(excess), excess_pct = round(excess_pct, 1),
                  deficit = round(deficit), deficit_pct = round(deficit_pct, 1),
                  ratio = round(ratio_deficit_excess, 2), r2 = round(r2, 2))])

#===============================================================================
# 3. SENSITIVITY
#===============================================================================
dt_grid = CJ(est_start = list_sens$est_start, covid_excl = list_sens$covid_excl,
             antic_start = list_sens$antic_start, post_len = list_sens$post_len, sorted=F)
dt_sens = rbindlist(lapply(seq_len(nrow(dt_grid)), function(i) with(dt_grid[i],
  run_spec(est_start, est_end, covid_excl, antic_start, antic_end, post_start, post_len)$summary)))
dt_sens[, is_main := est_start == get("est_start", envir=globalenv()) &
                     covid_excl == get("covid_excl", envir=globalenv()) &
                     antic_start == get("antic_start", envir=globalenv()) &
                     post_len == get("post_len", envir=globalenv())]
setorder(dt_sens, category, est_start, -covid_excl, antic_start, post_len)
fwrite(dt_sens, file.path(path_tables, "retiming_sensitivity.csv"))

cat("\nSensitivity: range of deficit / excess by category:\n")
print(dt_sens[, .(n_specs = .N, ratio_min = round(min(ratio_deficit_excess, na.rm=T), 2),
                  ratio_max = round(max(ratio_deficit_excess, na.rm=T), 2),
                  excess_pct_min = round(min(excess_pct), 1), excess_pct_max = round(max(excess_pct), 1)),
              by=category])

#===============================================================================
# 4. F8: ACTUAL VS COUNTERFACTUAL
#===============================================================================
dt_f8 = dt_cf[year >= as.integer(substr(est_start, 1, 4))]
dt_f8[, category := factor(category, levels=names(lab_cats), labels=lab_cats)]

# Gap between actual and counterfactual inside the two windows, shaded by sign:
# above = contributes to excess (or reduces the deficit), below = the reverse
dt_rib = dt_f8[window %in% c("anticipation", "post")]
dt_rib = rbind(dt_rib[, .(category, window, time, ymin = cf, ymax = pmax(n_est, cf),
                          side = "Actual above counterfactual")],
               dt_rib[, .(category, window, time, ymin = pmin(n_est, cf), ymax = cf,
                          side = "Actual below counterfactual")])

t_covid  = yq_index(list_covid) / 4 + c(0, 0.25)
t_prelim = (q_last - n_prelim + 1) / 4 - 0.125
t_antic  = yq_index(c(antic_start, antic_end)) / 4 + c(-0.125, 0.125)
t_post   = (yq_index(post_start) + c(0L, post_len - 1L)) / 4 + c(-0.125, 0.125)

p_f8 = ggplot(dt_f8, aes(time)) +
  { if (covid_excl) annotate("rect", xmin=t_covid[1], xmax=t_covid[2], ymin=-Inf, ymax=Inf,
                             fill="grey50", alpha=0.10) } +
  annotate("rect", xmin=t_prelim, xmax=q_last / 4 + 0.125, ymin=-Inf, ymax=Inf, fill="grey50", alpha=0.18) +
  annotate("rect", xmin=t_antic[1], xmax=t_antic[2], ymin=-Inf, ymax=Inf, fill="#E69F00", alpha=0.10) +
  annotate("rect", xmin=t_post[1], xmax=t_post[2], ymin=-Inf, ymax=Inf, fill="#56B4E9", alpha=0.10) +
  geom_ribbon(data=dt_rib, aes(ymin=ymin, ymax=ymax, fill=side, group=interaction(side, window)),
              alpha=0.45) +
  geom_vline(xintercept=year_reform, linetype="dashed", colour="grey25", linewidth=0.4) +
  geom_line(aes(y=cf, linetype="Counterfactual (trend + quarter dummies)"), colour="grey20",
            linewidth=0.6, na.rm=T) +
  geom_line(aes(y=n_est, linetype="Actual"), colour=col_types["family"], linewidth=0.7) +
  geom_point(aes(y=n_est), colour=col_types["family"], size=1) +
  facet_wrap(~category, ncol=1, scales="free_y") +
  scale_fill_manual(values=c("Actual above counterfactual"="#D55E00", "Actual below counterfactual"="#0072B2"),
                    name=NULL) +
  scale_linetype_manual(values=c("Actual"="solid", "Counterfactual (trend + quarter dummies)"="22"), name=NULL) +
  scale_y_continuous(labels=scales::label_comma()) +
  scale_x_continuous(breaks=seq(2010, 2030, 2)) +
  labs(x=NULL, y="Intra-family transfers per quarter",
       title="Intra-family transfers: actual vs counterfactual around the 2024 valuation reset",
       caption=sprintf(paste0("Counterfactual (linear trend + quarter dummies) fitted on %s-%s%s.\n",
                              "Orange band: anticipation window %s-%s (excess = area above - area below).\n",
                              "Blue band: post window %s-%s (deficit = below - above).\n",
                              "Light grey: COVID quarters excluded from the fit. Darker grey: preliminary quarters. ",
                              "Source: Statistics Denmark, EJEN77."),
                       est_start, est_end, if (covid_excl) sprintf(" excl. %s-%s", list_covid[1], list_covid[2]) else "",
                       antic_start, antic_end, post_start, yq_label(yq_index(post_start) + post_len - 1L))) +
  theme_plots() +
  theme(legend.box="vertical")
save_fig(p_f8, "f8_retiming", width=220, height=250)

# Wide version (panels side by side), for slides (08)
p_f8b = p_f8 +
  facet_wrap(~category, nrow=1, scales="free_y") +
  scale_x_continuous(breaks=seq(2010, 2030, 2), minor_breaks=NULL) +
  labs(title="Intra-family transfers: actual vs counterfactual") +
  theme(legend.box="horizontal")
save_fig(p_f8b, "f8b_retiming_wide", width=320, height=150)
