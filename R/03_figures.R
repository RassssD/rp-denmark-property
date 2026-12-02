#===============================================================================
# ID:   03_figures
# Desc: Descriptive figures F1-F7 (F8 is drawn in 04). Default: annual,
#       All Denmark, faceted by category, colours fixed by transfer type.
# Auth: Rasmus Duret
# Run:  Rscript R/03_figures.R (from the repo root; needs 02)
# Out:  output/figures/f*.{png,pdf}
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))
suppressWarnings(library(ggrepel))

dt_series = readRDS(file.path(path_clean, "series_long.rds"))
dt_der    = readRDS(file.path(path_clean, "derived.rds"))
dt_series[, time := yq_time(year, quarter)]

# Category facets in a fixed order, with readable labels
set_cat = function(dt) dt[, category := factor(category, levels=names(lab_cats), labels=lab_cats)]
col_cats_lab = setNames(col_cats, lab_cats[names(col_cats)])

src_a = "Source: Statistics Denmark, EJEN88 (annual)."
src_q = "Source: Statistics Denmark, EJEN77 (quarterly)."

# Quarterly layers: reform line, default anticipation window, preliminary quarters
t_last     = dt_der[freq == "Q", max(time)]
t_prelim   = t_last - (n_prelim - 1) / 4
t_antic    = c(yq_index(antic_start), yq_index(antic_end) + 1L) / 4
layers_event = function() list(
  annotate("rect", xmin=t_antic[1], xmax=t_antic[2], ymin=-Inf, ymax=Inf, fill="#E69F00", alpha=0.10),
  annotate("rect", xmin=t_prelim - 0.125, xmax=t_last + 0.125, ymin=-Inf, ymax=Inf, fill="grey50", alpha=0.15),
  geom_vline(xintercept=year_reform, linetype="dashed", colour="grey25", linewidth=0.4)
)
cap_event = sprintf(paste0("Dashed line: 2024Q1 (new valuations). Orange band: anticipation window %s-%s.\n",
                           "Grey band: last %d quarters, preliminary (DST revises them)."),
                    antic_start, antic_end, n_prelim)

scale_x_years = function(breaks=seq(1990, 2030, 5), ...) scale_x_continuous(breaks=breaks, ...)
scale_x_quarters = scale_x_continuous(breaks=2019:2027, minor_breaks=NULL)

#===============================================================================
# 1. F1: PRICE RELATIVE TO VALUATION, BY TRANSFER TYPE
#===============================================================================
dt_f1 = dt_series[freq == "A" & region == region_all & measure == "ratio_pct" &
                  transfer_type %in% c("free", "family") & category %in% list_cats_main]
set_cat(dt_f1)

p_f1 = ggplot(dt_f1, aes(time, value, colour=transfer_type)) +
  layers_regime() +
  geom_hline(yintercept=100, colour="grey40", linewidth=0.4) +
  geom_hline(yintercept=85, linetype="dotted", colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  facet_wrap(~category, nrow=1) +
  scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
  scale_x_years() +
  labs(x=NULL, y="Purchase price, % of public valuation",
       title="Price relative to the public valuation, by type of transfer",
       caption=paste("Lines at 100 (price = valuation) and 85 (the 15% family rule).",
                     "DST's 'percent of taxable value' is per mille; shown here / 10.",
                     cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f1, "f1_ratio_by_type")

#===============================================================================
# 2. F2: FAMILY DISCOUNT
#===============================================================================
# 2a. By category, All Denmark
dt_f2 = dt_der[freq == "A" & region == region_all & category %in% list_cats_main]
set_cat(dt_f2)

cap_discount = paste("Discount = 1 - (price / valuation, family) / (price / valuation, ordinary free trade).",
                     "0 = family transfers priced like the market; higher = deeper discount.", sep="\n")
scale_y_discount = scale_y_continuous(labels=scales::label_percent())

p_f2a = ggplot(dt_f2, aes(time, discount, colour=category)) +
  layers_regime() +
  geom_hline(yintercept=0, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  scale_colour_manual(values=col_cats_lab, name=NULL) +
  scale_y_discount +
  scale_x_years() +
  labs(x=NULL, y="Family discount vs market price",
       title="Family discount: family vs market price, at a given valuation",
       caption=paste(cap_discount, cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f2a, "f2a_discount_by_category", width=200)

# 2b. Hovedstaden vs rest of Denmark, flats
dt_f2b = dt_der[freq == "A" & region %in% c(region_cap, region_rest) & category == "flats"]
p_f2b = ggplot(dt_f2b, aes(time, discount, colour=region)) +
  layers_regime() +
  geom_hline(yintercept=0, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  scale_colour_manual(values=col_regions, name=NULL) +
  scale_y_discount +
  scale_x_years() +
  labs(x=NULL, y="Family discount vs market price",
       title="Family discount, flats: Hovedstaden vs rest of Denmark",
       caption=paste(cap_discount,
                     "Rest of Denmark = All Denmark - Hovedstaden; its ratios are an approximation",
                     "(difference weighted by sales in the price calculation).",
                     cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f2b, "f2b_discount_flats_regions", width=200)

# 2c. Robustness: ratio of average prices (composition-sensitive)
p_f2c = ggplot(dt_f2, aes(time, discount_avgprice, colour=category)) +
  layers_regime() +
  geom_hline(yintercept=0, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  scale_colour_manual(values=col_cats_lab, name=NULL) +
  scale_y_discount +
  scale_x_years() +
  labs(x=NULL, y="1 - family avg price / free-trade avg price",
       title="Robustness: family vs free-trade average price (composition-sensitive)",
       caption=paste("Not a like-for-like price comparison: it moves with the mix of properties",
                     "transferred within families. Higher = family average price further below free trade.",
                     cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f2c, "f2c_discount_avgprice", width=200)

#===============================================================================
# 3. F3: FAMILY TRANSFER VOLUME
#===============================================================================
dt_f3a = copy(dt_f2)
p_f3a = ggplot(dt_f3a, aes(time, n_est_family)) +
  layers_regime() +
  geom_line(colour=col_types["family"], linewidth=0.7) +
  facet_wrap(~category, nrow=1, scales="free_y") +
  scale_y_continuous(labels=scales::label_comma(), limits=c(0, NA)) +
  scale_x_years(breaks=seq(1990, 2030, 10)) +
  labs(x=NULL, y="Estimated number of sales", title="(a) Intra-family transfers, number per year") +
  theme_plots()

dt_f3b = melt(dt_f2[, .(category, time, family = family_index, free = free_index)],
              id.vars=c("category", "time"), variable.name="transfer_type", variable.factor=F)
p_f3b = ggplot(dt_f3b, aes(time, value, colour=transfer_type)) +
  layers_regime() +
  geom_hline(yintercept=100, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  facet_wrap(~category, nrow=1) +
  scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
  scale_x_years(breaks=seq(1990, 2030, 10)) +
  labs(x=NULL, y=sprintf("Index, %d-%d = 100", min(list_index_base), max(list_index_base)),
       title="(b) Family vs free-trade volume, indexed",
       caption=paste(cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f3a / p_f3b, "f3_family_volume", height=230)

# 3c. Raw counts: estimated number of sales by transfer type and category
dt_f3c = dt_series[freq == "A" & region == region_all & measure == "n_est"]
fwrite(dcast(dt_f3c, year ~ category + transfer_type, value.var="value"),
       file.path(path_tables, "sales_by_category.csv"))
set_cat(dt_f3c)
dt_f3c[, transfer_type := factor(transfer_type, levels=names(lab_types))]

p_f3c = ggplot(dt_f3c, aes(time, value, colour=transfer_type)) +
  layers_regime() +
  geom_line(linewidth=0.7) +
  facet_wrap(~category, nrow=2, scales="free_y") +
  scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
  scale_y_continuous(labels=scales::label_comma(), limits=c(0, NA)) +
  scale_x_years(breaks=seq(1990, 2030, 10)) +
  labs(x=NULL, y="Estimated number of sales per year",
       title="Number of sales by type of transfer and category, All Denmark",
       caption=paste("Data break 2022Q1/Q2 in the estimated number of sales (change of DST data source).",
                     cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f3c, "f3c_sales_by_category", width=220, height=170)

#===============================================================================
# 4. F4: FAMILY SHARE
#===============================================================================
p_f4 = ggplot(dt_f2, aes(time, share_family, colour=category)) +
  layers_regime() +
  geom_line(linewidth=0.7) +
  scale_colour_manual(values=col_cats_lab, name=NULL) +
  scale_y_continuous(labels=scales::label_percent(), limits=c(0, NA)) +
  scale_x_years() +
  labs(x=NULL, y="Family / (family + free trade)",
       title="Intra-family transfers as a share of family + free-trade sales",
       caption=paste("The share also moves with free-trade volume (the denominator), not only with family transfers.",
                     cap_regime, src_a, sep="\n")) +
  theme_plots()
save_fig(p_f4, "f4_family_share", width=200)

#===============================================================================
# 5. F5: QUARTERLY EVENT WINDOW, ALL DENMARK
#===============================================================================
t_event = yq_index(event_start) / 4
dt_f5 = dt_der[freq == "Q" & region == region_all & category %in% list_cats_main & time >= t_event]
set_cat(dt_f5)

# 5a. Levels
p_f5a = ggplot(dt_f5, aes(time, n_est_family)) +
  layers_event() +
  geom_line(colour=col_types["family"], linewidth=0.7) +
  geom_point(colour=col_types["family"], size=1.2) +
  facet_wrap(~category, nrow=1, scales="free_y") +
  scale_y_continuous(labels=scales::label_comma(), limits=c(0, NA)) +
  scale_x_quarters +
  labs(x=NULL, y="Estimated number of sales per quarter",
       title="Intra-family transfers per quarter, around the 2024 valuation reset",
       caption=paste(cap_event, src_q, sep="\n")) +
  theme_plots()
save_fig(p_f5a, "f5a_event_family_levels")

# 5b. Deviation from the same quarter's base mean, family vs free trade
dev_lab = sprintf("Sales / mean of same quarter %d-%d", min(list_dev_base), max(list_dev_base))
melt_dev = function(dt) melt(dt[, .(region, category, time, family = dev_family, free = dev_free)],
                             id.vars=c("region", "category", "time"),
                             variable.name="transfer_type", variable.factor=F)
dt_f5b = melt_dev(dt_f5)
p_f5b = ggplot(dt_f5b, aes(time, value, colour=transfer_type)) +
  layers_event() +
  geom_hline(yintercept=1, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  geom_point(size=1.2) +
  facet_wrap(~category, nrow=1) +
  scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
  scale_x_quarters +
  labs(x=NULL, y=dev_lab,
       title="Family vs free-trade sales per quarter, seasonally adjusted",
       caption=paste(cap_event, src_q, sep="\n")) +
  theme_plots()
save_fig(p_f5b, "f5b_event_dev")

#===============================================================================
# 6. F6: REGIONAL CONTRAST, FLATS
#===============================================================================
dt_f6 = melt_dev(dt_der[freq == "Q" & region %in% c(region_cap, region_rest) & category == "flats" &
                        time >= t_event])
p_f6 = ggplot(dt_f6, aes(time, value, colour=transfer_type)) +
  layers_event() +
  geom_hline(yintercept=1, colour="grey40", linewidth=0.4) +
  geom_line(linewidth=0.7) +
  geom_point(size=1.2) +
  facet_wrap(~region, nrow=1) +
  scale_colour_manual(values=col_types, labels=lab_types, name=NULL) +
  scale_x_quarters +
  labs(x=NULL, y=dev_lab,
       title="Owner-occupied flats: Hovedstaden vs rest of Denmark, seasonally adjusted",
       caption=paste("Rest of Denmark = All Denmark - Hovedstaden (counts, exact).", cap_event, src_q, sep="\n")) +
  theme_plots()
save_fig(p_f6, "f6_event_dev_flats_regions", width=220)

#===============================================================================
# 7. F7: DISCOUNT VS SHARE (descriptive)
#===============================================================================
dt_f7 = copy(dt_f2)
dt_f7[, regime := fcase(year < list_freeze[1], "Before freeze",
                        year < list_freeze[2], "Valuations frozen",
                        default = "New valuations")]
dt_f7[, regime := factor(regime, levels=c("Before freeze", "Valuations frozen", "New valuations"))]
setorder(dt_f7, category, year)

p_f7 = ggplot(dt_f7, aes(discount, share_family)) +
  geom_path(colour="grey75", linewidth=0.4) +
  geom_point(aes(colour=regime), size=2) +
  geom_text_repel(aes(label=year), size=2.6, colour="grey30", max.overlaps=Inf,
                  min.segment.length=0.2, segment.colour="grey80", seed=1) +
  facet_wrap(~category, nrow=1, scales="free") +
  scale_colour_manual(values=c("Before freeze"="grey55", "Valuations frozen"="#0072B2",
                               "New valuations"="#D55E00"), name=NULL) +
  scale_x_continuous(labels=scales::label_percent()) +
  scale_y_continuous(labels=scales::label_percent()) +
  labs(x="Family discount vs market price (higher = deeper discount)", y="Family share of family + free-trade sales",
       title="Family discount and family share, by year (descriptive only)",
       caption=paste("Points joined in year order.", src_a)) +
  theme_plots(grid="none")
save_fig(p_f7, "f7_discount_vs_share", height=150)
