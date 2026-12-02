#===============================================================================
# ID:   07_provinces
# Desc: Did family transfers bunch more where prices rose more? Compares the
#       11 provinces in the two episodes (2005 boom, 2024 valuation reset), and
#       shows how far market values ran ahead of official valuations by
#       municipality. Descriptive only (11 provinces).
# Auth: Rasmus Duret
# Run:  Rscript R/07_provinces.R (from the repo root; needs 06)
# Out:  output/tables/province_episodes.csv, province_episodes_summary.csv,
#       municipal_valuation_gap.csv; output/figures/f9a, f9b, f10, f11
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))
suppressWarnings(library(ggrepel))

dt_prov = readRDS(file.path(path_clean, "province_long.rds"))
dt_idx  = readRDS(file.path(path_clean, "price_index.rds"))
dt_mv   = readRDS(file.path(path_clean, "municipal_values.rds"))

lab_episodes = vapply(list_episodes, `[[`, "", "label")
set_cat = function(dt) dt[, category := factor(category, levels=names(lab_cats), labels=lab_cats)]

#===============================================================================
# 1. EPISODE MEASURES BY PROVINCE
#===============================================================================
# spike: family (or free-trade) sales in the spike quarter(s) / mean of the
#        same quarters in the base years
# post:  the same for the 4 quarters after the spike
# price_growth: EJ67 price index growth over price_years (%)
# gap_free_ratio: free-trade price as % of the official valuation in gap_year
#        (how far the market had run ahead of valuations)
dt_q = dt_prov[level == "province" & freq == "Q" & measure == "n_est" &
               transfer_type %in% c("family", "free") & category %in% list_cats_prov]
dt_q[, tq := year * 4L + quarter - 1L]

episode_measures = function(name, ep) {
  q_spike = yq_index(ep$spike)
  q_post  = max(q_spike) + 1:4
  dt_base = dt_q[year %in% ep$base, .(base = mean(value)), by=.(region, category, transfer_type, quarter)]
  dt = merge(dt_q[tq %in% c(q_spike, q_post)], dt_base, by=c("region", "category", "transfer_type", "quarter"))
  dt_out = dt[, .(spike   = sum(value[tq %in% q_spike]) / sum(base[tq %in% q_spike]),
                  post    = sum(value[tq %in% q_post]) / sum(base[tq %in% q_post]),
                  n_spike = sum(value[tq %in% q_spike]),
                  base_q  = mean(base[tq %in% q_spike])),
              by=.(region, category, transfer_type)]

  dt_pg = dt_idx[level == "province" & freq == "A" & category %in% list_cats_prov & year %in% ep$price_years,
                 .(price_growth = 100 * (value[year == ep$price_years[2]] / value[year == ep$price_years[1]] - 1)),
                 by=.(region, category)]

  dt_gap = dcast(dt_prov[level == "province" & freq == "A" & year == ep$gap_year & measure == "ratio_pct" &
                         transfer_type %in% c("family", "free") & category %in% list_cats_prov],
                 region + category ~ transfer_type, value.var="value")
  dt_gap = dt_gap[, .(region, category, gap_free_ratio = free, discount = 1 - family / free)]

  dt_out = merge(merge(dt_out, dt_pg, by=c("region", "category"), all.x=T), dt_gap, by=c("region", "category"), all.x=T)
  dt_out[, `:=`(episode = name, episode_label = ep$label, region_parent = unname(list_province_region[region]))]
  dt_out[]
}
dt_ep = rbindlist(lapply(names(list_episodes), function(e) episode_measures(e, list_episodes[[e]])))
# Province market size: family + free-trade sales per quarter in the base years
# (same for both transfer types; used for point size and fit weights)
dt_ep[, base_total := sum(base_q), by=.(episode, category, region)]
dt_ep[, base_share := base_total / sum(base_total[transfer_type == "family"]), by=.(episode, category)]
setcolorder(dt_ep, c("episode", "episode_label", "category", "region", "region_parent", "transfer_type"))
setorder(dt_ep, episode, category, transfer_type, region)
fwrite(dt_ep, file.path(path_tables, "province_episodes.csv"))

# Correlations across provinces (n = 11, or fewer where the price index is missing)
dt_sum = rbindlist(lapply(c("price_growth", "gap_free_ratio"), function(xv)
  dt_ep[!is.na(get(xv)), .(x_var = xv, n = .N,
                           cor_spike = cor(get(xv), spike), slope_spike = coef(lm(spike ~ get(xv)))[2],
                           cor_post = cor(get(xv), post),
                           cor_spike_w = cov.wt(cbind(get(xv), spike), wt=base_total, cor=T)$cor[1, 2],
                           cor_post_w  = cov.wt(cbind(get(xv), post),  wt=base_total, cor=T)$cor[1, 2]),
        by=.(episode, category, transfer_type)]))
fwrite(dt_sum, file.path(path_tables, "province_episodes_summary.csv"))

cat("\nCorrelation across provinces: price growth / valuation gap vs spike in sales\n")
print(dcast(dt_sum, episode + category + x_var ~ transfer_type, value.var="cor_spike")[, lapply(.SD, function(x)
  if (is.numeric(x)) round(x, 2) else x)])

#===============================================================================
# 2. F9: SPIKE VS PRICE GROWTH / VALUATION GAP, BY PROVINCE
#===============================================================================
plot_episode = function(xvar, xlab, title, yvar="spike",
                        ylab="Sales in spike quarter(s) / same quarter(s), base years") {
  dt = dt_ep[!is.na(get(xvar))]
  dt[, `:=`(x = get(xvar), y = get(yvar))]
  set_cat(dt)
  dt[, episode_label := factor(episode_label, levels=lab_episodes)]

  ggplot(dt, aes(x, y, colour=transfer_type)) +
    geom_hline(yintercept=1, colour="grey40", linewidth=0.4) +
    geom_smooth(aes(weight=base_share), method="lm", formula=y ~ x, se=F, linewidth=0.5) +
    geom_point(aes(shape=transfer_type, size=base_share), stroke=0.8, alpha=0.85) +
    geom_text_repel(data=dt[transfer_type == "family"], aes(label=region), size=2.5, colour="grey30",
                    seed=1, max.overlaps=Inf, min.segment.length=0.2, segment.colour="grey80") +
    facet_grid(category ~ episode_label, scales="free") +
    scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
    scale_shape_manual(values=c(family=16, free=1), labels=lab_types, name=NULL) +
    scale_size_area(max_size=8, labels=scales::label_percent(accuracy=1), breaks=c(0.02, 0.05, 0.10, 0.20, 0.35),
                    name="Share of national\nfamily + free-trade sales,\nbase years") +
    guides(colour=guide_legend(order=1, override.aes=list(size=3)), shape=guide_legend(order=1),
           size=guide_legend(order=2, override.aes=list(shape=16, colour="grey50"))) +
    labs(x=xlab, y=ylab, title=title,
         caption=paste0("Points: the 11 DST provinces (landsdele), sized by their share of national family + free-trade sales\n",
                        "in the base years: 2001-2003 (2005 episode), 2017-2019 (2024 episode). ",
                        "Lines: OLS fit across provinces, weighted by the same share.\n",
                        "Descriptive only: 11 points per panel; small provinces (e.g. Bornholm) have few family transfers per quarter.\n",
                        "Flats on Bornholm have no price index. Source: Statistics Denmark, EJEN77, EJ67, EJEN88.")) +
    theme_plots(grid="none") +
    theme(legend.box="vertical")
}

p_f9a = plot_episode("price_growth", "Price index growth over the run-up (%): 2002-2005 and 2012-2023",
                     "Family transfers spiked more where prices had risen more?")
save_fig(p_f9a, "f9a_provinces_spike_vs_price_growth", width=260, height=200)

p_f9b = plot_episode("gap_free_ratio", "Free-trade price as % of the official valuation, 2005 and 2023",
                     "Family transfers vs how far prices had run ahead of valuations")
save_fig(p_f9b, "f9b_provinces_spike_vs_valuation_gap", width=260, height=200)

p_f9c = plot_episode("price_growth", "Price index growth over the run-up (%): 2002-2005 and 2012-2023",
                     "After the spike: sales in the following 4 quarters (2006, 2024)", yvar="post",
                     ylab="Sales in the 4 quarters after the spike / same quarters, base years")
save_fig(p_f9c, "f9c_provinces_post_vs_price_growth", width=260, height=200)

#===============================================================================
# 3. F10: PROVINCE-YEAR PANEL, FAMILY SHARE VS VALUATION GAP
#===============================================================================
dt_pan = dcast(dt_prov[level == "province" & freq == "A" & category %in% list_cats_prov &
                       transfer_type %in% c("family", "free") & measure %in% c("n_est", "ratio_pct")],
               region + category + year ~ measure + transfer_type, value.var="value")
dt_pan[, share_family := n_est_family / (n_est_family + n_est_free)]
# Province's share of national family + free-trade sales that year (point size, fit weight)
dt_pan[, share_nat := (n_est_family + n_est_free) / sum(n_est_family + n_est_free), by=.(category, year)]
dt_pan[, regime := factor(fcase(year < list_freeze[1], "Before freeze (to 2011)",
                                year < list_freeze[2], "Valuations frozen (2012-2023)",
                                default = "New valuations (2024-)"),
                          levels=c("Before freeze (to 2011)", "Valuations frozen (2012-2023)", "New valuations (2024-)"))]
set_cat(dt_pan)

# Sample: province-years with a ratio and at least 50 sales; outlier year(s) dropped
dt_pan = dt_pan[!is.na(ratio_pct_free) & n_est_family + n_est_free >= 50 & !year %in% list_years_drop_panel]
str_drop = paste(list_years_drop_panel, collapse=", ")

p_f10 = ggplot(dt_pan, aes(ratio_pct_free, share_family, colour=regime)) +
  geom_point(aes(size=share_nat), alpha=0.45) +
  geom_smooth(aes(weight=share_nat), method="lm", formula=y ~ x, se=F, linewidth=0.7) +
  facet_wrap(~category, nrow=1, scales="free") +
  scale_colour_manual(values=c("grey50", "#0072B2", "#D55E00"), name=NULL) +
  scale_size_area(max_size=6, labels=scales::label_percent(accuracy=1), breaks=c(0.02, 0.05, 0.10, 0.20, 0.35),
                  name="Share of national family +\nfree-trade sales that year") +
  scale_y_continuous(labels=scales::label_percent()) +
  guides(colour=guide_legend(order=1, override.aes=list(size=3, alpha=1)),
         size=guide_legend(order=2, override.aes=list(colour="grey50", alpha=0.6))) +
  labs(x="Free-trade price as % of the official valuation", y="Family share of family + free-trade sales",
       title="Family share vs the valuation gap, 11 provinces x 1993-2025",
       caption=paste("One point per province and year, sized by its share of national family + free-trade sales that year;",
                     paste0("province-years with fewer than 50 such sales, and ", str_drop,
                            " (outlier), dropped. Lines: OLS fit per period, weighted by the same share."),
                     "Descriptive only. Source: Statistics Denmark, EJEN88 (provinces).", sep="\n")) +
  theme_plots(grid="none") +
  theme(legend.box="vertical")
save_fig(p_f10, "f10_provinces_share_vs_gap", width=240, height=150)

#===============================================================================
# 3b. F10b: WITHIN PROVINCE, NET OF NATIONAL YEAR EFFECTS
#===============================================================================
# Both variables net of province means and year means (weighted two-way
# fixed effects, per category). Question: in years when a province's gap is
# unusually large (vs its own average and vs other provinces that year), is its
# family share unusually high? Removing only province means would keep the
# national trend (gaps and family shares both rose over the freeze).
resid_2fe = function(y, region, year, w) resid(lm(y ~ factor(region) + factor(year), weights=w))
dt_pan[, `:=`(gap_w  = resid_2fe(ratio_pct_free, region, year, share_nat),
              share_w = 100 * resid_2fe(share_family, region, year, share_nat)), by=category]

p_f10b = ggplot(dt_pan, aes(gap_w, share_w, colour=regime)) +
  geom_hline(yintercept=0, colour="grey40", linewidth=0.4) +
  geom_vline(xintercept=0, colour="grey40", linewidth=0.4) +
  geom_point(aes(size=share_nat), alpha=0.45) +
  geom_smooth(aes(weight=share_nat), method="lm", formula=y ~ x, se=F, linewidth=0.7) +
  facet_wrap(~category, nrow=1, scales="free") +
  scale_colour_manual(values=c("grey50", "#0072B2", "#D55E00"), name=NULL) +
  scale_size_area(max_size=6, labels=scales::label_percent(accuracy=1), breaks=c(0.02, 0.05, 0.10, 0.20, 0.35),
                  name="Share of national family +\nfree-trade sales that year") +
  guides(colour=guide_legend(order=1, override.aes=list(size=3, alpha=1)),
         size=guide_legend(order=2, override.aes=list(colour="grey50", alpha=0.6))) +
  labs(x="Valuation gap vs usual (pp of valuation)",
       y="Family share vs usual (pp)",
       title="Within provinces: family share vs the valuation gap, net of national year effects",
       caption=paste("Both variables are residuals from a regression on province and year dummies (weighted, per category).",
                     "'Usual' = the province's own average, adjusted for the national level that year. Lines: OLS fit per period, weighted.",
                     paste0("Same sample as f10 (", str_drop, " dropped). Descriptive only. Source: Statistics Denmark, EJEN88 (provinces).",
                            sep=""), sep="\n")) +
  theme_plots(grid="none") +
  theme(legend.box="vertical")
save_fig(p_f10b, "f10b_provinces_share_vs_gap_within", width=240, height=150)

# Slopes: pp of family share per 10 pp of valuation gap, three specifications,
# all years and each period. SEs clustered by province (11 clusters: rough).
fit_slope = function(dt, fe) {
  fml = switch(fe, none = share_family ~ ratio_pct_free,
                   province = share_family ~ ratio_pct_free | region,
                   province_year = share_family ~ ratio_pct_free | region + year)
  m = fixest::feols(fml, data=dt, weights=~share_nat, cluster=~region, notes=F, warn=F)
  data.table(fe = fe, n = nobs(m), slope_pp_per_10pp = 1000 * coef(m)[["ratio_pct_free"]],
             se_cluster = 1000 * fixest::se(m)[["ratio_pct_free"]])
}
dt_slopes = rbindlist(lapply(c("All years", levels(dt_pan$regime)), function(rg) {
  dt_rg = if (rg == "All years") dt_pan else dt_pan[regime == rg]
  rbindlist(lapply(levels(droplevels(dt_rg$category)), function(cc)
    rbindlist(lapply(c("none", "province", "province_year"), function(fe)
      cbind(period = rg, category = cc, fit_slope(dt_rg[category == cc], fe))))))
}))
fwrite(dt_slopes, file.path(path_tables, "province_panel_slopes.csv"))
cat("\nFamily share vs valuation gap: pp of share per 10 pp of gap (SE clustered by province)\n")
print(dcast(dt_slopes[, .(period, category, fe, est = sprintf("%.2f (%.2f)", slope_pp_per_10pp, se_cluster))],
            period + category ~ fe, value.var="est"))

#===============================================================================
# 4. F11: MARKET VALUE VS OFFICIAL VALUATION BY MUNICIPALITY (EJDFOE1)
#===============================================================================
# Ratio of DST's estimated market value to the official valuation, total over
# properties of the type in the municipality. Municipalities with fewer than
# 100 properties of the type are dropped (flats in rural municipalities).
dt_gap = dcast(dt_mv[unit %in% c("total_mdkk", "n") & type %in% c("houses", "flats")],
               level + municipality + region_parent + type + year ~ valuation + unit, value.var="value")
dt_gap[, gap := market_total_mdkk / official_total_mdkk]
dt_gap[, n_props := official_n]
dt_gap = dt_gap[n_props >= 100 & is.finite(gap)]
dt_gap[, category := fcase(type == "houses", "houses", type == "flats", "flats")]

dt_gap_out = dcast(dt_gap[level == "municipality" & year %in% c(2012, 2023)],
                   municipality + region_parent + category ~ year, value.var="gap")
setnames(dt_gap_out, c("2012", "2023"), c("gap_2012", "gap_2023"))
dt_gap_out[, change_pp := 100 * (gap_2023 - gap_2012)]
setorder(dt_gap_out, category, -gap_2023)
fwrite(dt_gap_out, file.path(path_tables, "municipal_valuation_gap.csv"))
cat("\nMarket value / official valuation across municipalities (2012 -> 2023):\n")
print(dt_gap_out[, .(n = .N, p10_2012 = round(quantile(gap_2012, 0.1, na.rm=T), 2), median_2012 = round(median(gap_2012, na.rm=T), 2),
                     p10_2023 = round(quantile(gap_2023, 0.1, na.rm=T), 2), median_2023 = round(median(gap_2023, na.rm=T), 2),
                     p90_2023 = round(quantile(gap_2023, 0.9, na.rm=T), 2)), by=category])

dt_f11 = dt_gap[level %in% c("municipality", "country")]
set_cat(dt_f11)
p_f11 = ggplot(dt_f11[level == "municipality"], aes(year, gap, group=municipality, colour=region_parent)) +
  layers_regime() +
  geom_hline(yintercept=1, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.3, alpha=0.6) +
  geom_line(data=dt_f11[level == "country"], colour="black", linewidth=1) +
  facet_wrap(~category, nrow=1) +
  coord_cartesian(ylim=c(0.6, 2.2)) +
  scale_colour_manual(values=col_regions5, name=NULL) +
  scale_x_continuous(breaks=seq(2004, 2024, 4)) +
  guides(colour=guide_legend(nrow=2, override.aes=list(linewidth=1, alpha=1))) +
  labs(x=NULL, y="Estimated market value / official valuation",
       title="How far market values ran ahead of official valuations, by municipality",
       caption=paste0("Thin lines: municipalities (where the property is), coloured by region; black: All Denmark. ",
                      "Municipalities with < 100 properties of the type dropped.\n",
                      "Y-axis capped at 2.2 (one flats outlier in 2010 is off the scale). ",
                      "DST notes a possible break between 2023 and 2024 (new data sources).\n",
                      cap_regime, " 2025 is preliminary. Source: Statistics Denmark, EJDFOE1.")) +
  theme_plots()
save_fig(p_f11, "f11_municipal_valuation_gap", width=260, height=150)
