#===============================================================================
# ID:   00_config
# Desc: Paths, parameters, label maps and shared helpers for the EJEN77/EJEN88
#       pipeline. Every other script sources this first; change parameters
#       (event date, windows, base periods) here only.
# Auth: Rasmus Duret
# Run:  sourced by R/01_import.R ... R/05_checks.R (from the repo root)
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
library(data.table)
library(ggplot2)
library(patchwork)
library(here)

source(here("utilities", "R", "helpers.R"))   # save_graph(), draw_acc(); sizes in mm
source(here("utilities", "R", "theme.R"))     # theme_plots()

#===============================================================================
# 1. PATHS
#===============================================================================
path_raw     = here("data", "raw")
path_clean   = here("data", "clean")
path_figures = here("output", "figures")
path_tables  = here("output", "tables")
for (path_dir in c(path_clean, path_figures, path_tables)) dir.create(path_dir, recursive=T, showWarnings=F)

path_ejen77 = file.path(path_raw, "data_ejen77.csv")   # quarterly
path_ejen88 = file.path(path_raw, "data_ejen88.csv")   # annual

#===============================================================================
# 2. LABELS (DST label -> short code)
#===============================================================================
# Unknown transfer types, measures or categories stop the import (see 01).
# Regions are not hard-coded: whatever DST supplies is kept as is.
list_types = c("Ordinary free trade" = "free",
               "Intra-family sales"  = "family",
               "Other sales"         = "other")

# NB: "Purchase sum in percent of taxable value" is in fact per mille
# (1000 = price equals valuation). 01 adds ratio_pct = ratio_permille / 10.
list_measures = c("Sales in the price calculation (number)"  = "n_price_calc",
                  "Average price per property (dkk 1000)"    = "avg_price_k",
                  "Purchase sum in percent of taxable value" = "ratio_permille",
                  "Estimated number of sales"                = "n_est")

list_categories = c("One-family houses"           = "houses",
                    "Owner-occupied flats, total" = "flats",
                    "Weekend cottages"            = "cottages",   # EJEN88 only
                    "Total sale"                  = "total")

list_na_markers = c("", "..", ".", "-")

region_all  = "All Denmark"
region_cap  = "Region Hovedstaden"
region_rest = "Rest of Denmark"        # constructed in 02: All Denmark - Hovedstaden

list_cats_main = c("houses", "flats", "total")   # default facets

#===============================================================================
# 3. PARAMETERS
#===============================================================================
# Time is plotted as a decimal year: 2024 = 2024Q1 = start of 2024
year_reform   = 2024             # new valuations apply from 2024
list_freeze   = c(2012, 2024)    # valuations frozen 2012-2023 (band: start 2012 to start 2024)
list_index_base = 2015:2019      # family_index / free_index = 100 over these years
list_dev_base   = 2017:2019      # dev_*: n_est / mean(same quarter, these years)
n_prelim      = 4                # last n quarters flagged preliminary (DST revises them)
event_start   = "2019Q1"         # start of the quarterly event-window figures (F5, F6)

# Retiming (04). Quarters as "YYYYQq"; ranges are inclusive.
est_start    = "2015Q1"
est_end      = "2022Q2"
covid_excl   = T
list_covid   = c("2020Q2", "2021Q4")
antic_start  = "2022Q3"
antic_end    = "2023Q4"
post_start   = "2024Q1"
post_len     = 4                 # quarters
pred_end     = "2025Q4"          # counterfactual reported up to here

list_sens = list(est_start   = c("2010Q1", "2015Q1"),
                 covid_excl  = c(T, F),
                 antic_start = c("2022Q3", "2023Q1", "2023Q3", "2023Q4"),   # 2023Q4 added: the spike quarter
                 post_len    = c(4L, 8L))

# Provinces (06-07). DST API downloads; the province -> region map follows
# DST's own nesting of the region variable in EJEN77/EJEN88.
list_province_region = c("Byen København" = "Region Hovedstaden", "Københavns omegn" = "Region Hovedstaden",
                         "Nordsjælland" = "Region Hovedstaden", "Bornholm" = "Region Hovedstaden",
                         "Østsjælland" = "Region Sjælland", "Vest- og Sydsjælland" = "Region Sjælland",
                         "Fyn" = "Region Syddanmark", "Sydjylland" = "Region Syddanmark",
                         "Østjylland" = "Region Midtjylland", "Vestjylland" = "Region Midtjylland",
                         "Nordjylland" = "Region Nordjylland")

# Episodes for the province comparison (07). Spike = family transfers in the
# spike quarters relative to the same quarters' mean in the base years.
# Price change = growth of DST's price index (EJ67, annual) over price_years.
list_episodes = list(
  "2005" = list(spike = c("2005Q3", "2005Q4"), base = 2001:2003, price_years = c(2002, 2005),
                gap_year = 2005, label = "2005 boom (spike 2005Q3-Q4)"),
  "2023" = list(spike = c("2023Q4"), base = 2017:2019, price_years = c(2012, 2023),
                gap_year = 2023, label = "2024 reset (spike 2023Q4)"))
list_cats_prov = c("houses", "flats")   # the price indices cover houses, flats and cottages only
list_years_drop_panel = 1992            # outlier year (family counts), left out of the province panel (F10)

#===============================================================================
# 4. HELPERS
#===============================================================================
# Quarter label <-> integer index (year*4 + quarter - 1), and decimal time
yq_index = function(x) as.integer(substr(x, 1, 4)) * 4L + as.integer(substr(x, 6, 6)) - 1L
yq_label = function(i) paste0(i %/% 4L, "Q", i %% 4L + 1L)
yq_time  = function(year, quarter) year + fifelse(is.na(quarter), 0, (quarter - 1) / 4)

# Fill a character vector down (NA inherits the last non-NA value above)
fill_down = function(x) {
  idx = cummax(seq_along(x) * !is.na(x))
  idx[idx == 0] = NA
  x[idx]
}

# Colours (Okabe-Ito, colour-blind safe); fixed per entity across all figures
col_types   = c(free = "#0072B2", family = "#D55E00", other = "#7F7F7F")
lab_types   = c(free = "Ordinary free trade", family = "Intra-family", other = "Other sales")
col_cats    = c(houses = "#009E73", flats = "#CC79A7", cottages = "#E69F00", total = "#333333")
lab_cats    = c(houses = "One-family houses", flats = "Owner-occupied flats",
                cottages = "Weekend cottages", total = "All property")
col_regions = c("Region Hovedstaden" = "#E69F00", "Rest of Denmark" = "#56B4E9", "All Denmark" = "#333333")
col_regions5 = c("Region Hovedstaden" = "#E69F00", "Region Sjælland" = "#009E73", "Region Syddanmark" = "#CC79A7",
                 "Region Midtjylland" = "#0072B2", "Region Nordjylland" = "#555555")

# Regime layers: shaded freeze band + dashed reform line
layers_regime = function(band=T) list(
  if (band) annotate("rect", xmin=list_freeze[1], xmax=list_freeze[2], ymin=-Inf, ymax=Inf,
                     fill="grey50", alpha=0.10),
  geom_vline(xintercept=year_reform, linetype="dashed", colour="grey25", linewidth=0.4)
)
cap_regime = "Shaded: valuations frozen (2012-2023). Dashed line: new valuations apply from 2024."

# Saves PNG (300 dpi) via save_graph()
save_fig = function(p, name, width=260, height=130) {
  save_graph(p, name, path_output=path_figures, id_code=NULL,
             width=width, height=height, device="png", dpi=300)
}

# Writes a data.table to data/clean as .rds and .csv
save_clean = function(dt, name) {
  saveRDS(dt, file.path(path_clean, paste0(name, ".rds")))
  fwrite(dt, file.path(path_clean, paste0(name, ".csv")), encoding="UTF-8")
  cat(paste0("Saved at: '", file.path(path_clean, name), ".{rds,csv}'\n"))
}
