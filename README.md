# Family transfers and the 2024 valuation reset (DST EJEN77/EJEN88)

> 📊 **[Slides (PDF)](output/slides/family_transfers_slides.pdf)**: the main figures with short explanations, plus backup. 16 pages. Rebuilt by [R/08_slides.R](R/08_slides.R).
>
> 🗂️ **[Data overview](docs/data_overview.md)**: what Danish property data we can get without contacting anyone (StatBank, Datafordeler, DinGeo/Boliga and others), and what would need register access.

Descriptive figures and one simple retiming estimate from Statistics Denmark's property-sales tables, to motivate two projects:

- **Pricing and volume of intra-family property transfers.** Family transfers may be priced up to 15% below the public valuation (20% from 2024).
- **The response to the 2024 property tax reform.** Valuations were frozen from about 2012 to 2023; new valuations apply from 2024.

**Status:** motivation-grade, not evidence-grade. Approximations are flagged in the outputs. The brief is in [docs/spec.md](docs/spec.md); provenance is in [manifest.md](manifest.md).

**Out of scope:** causal estimates, micro data, and the open questions listed at the end (they are for us, not the code).

## Structure

```
data/raw/          DST downloads, exactly as downloaded (never edited)
data/clean/        tidy and derived tables (.rds + .csv), rebuilt by the scripts
R/00_config.R      paths, parameters (event date, windows, base years), labels, colours, helpers
R/01_import.R      raw wide CSV -> tidy long, with assertions
R/02_construct.R   Rest of Denmark, family share, discount, indices, seasonal adjustment
R/03_figures.R     F1-F7
R/04_retiming.R    counterfactual, excess/deficit, sensitivity grid, F8
R/05_checks.R      consistency checks -> output/tables/checks.csv
R/06_provinces_import.R  DST API pull (switched off) + province sales, price indices, municipal valuations -> tidy
R/07_provinces.R   provinces in the 2005 and 2024 episodes; municipal valuation gap; F9-F11
R/08_slides.R      short PDF deck: main figures + brief explanations, then backup
run_all.R          runs 01-08 in order (about 20 seconds)
utilities/R/       save_graph(), draw_acc(), theme_plots() (copied from rp-property-taxation)
output/figures/    f1-f11, PNG, 300 dpi
output/slides/     family_transfers_slides.pdf (from 08)
output/tables/     retiming_*.csv, checks.csv, sales_by_category.csv, province_episodes*.csv, municipal_valuation_gap.csv
docs/spec.md       the original brief
docs/data_overview.md  scoping note: available Danish property data sources
```

## How to run

From the repo root, with R 4.5.2 and `R_LIBS_USER=H:/R/Win-Library/4.5.2` (see [CLAUDE.md](CLAUDE.md) for the path to Rscript on the LSE machine):

```sh
Rscript run_all.R
```

Packages: data.table, ggplot2, patchwork, ggrepel, scales, here. Change parameters only in [R/00_config.R](R/00_config.R).

## Outputs

**Tables in `data/clean/`:**
- `ejen77_long`, `ejen88_long`: one row per series and period, with columns `transfer_type` (free / family / other), `region`, `category` (houses / flats / cottages / total), `measure` (`n_price_calc`, `avg_price_k`, `ratio_permille`, `ratio_pct`, `n_est`), `period`, `year`, `quarter`, `freq`, `value`.
- `series_long`: both files stacked, plus `Rest of Denmark`. Its column `approx = T` marks the ratio and average-price rows built by weighted difference.
- `derived`: one row per freq × region × category × period. Columns: `share_family`, `share_family_all`, `price_rel` (family ratio / free-trade ratio), `discount` (= 1 − `price_rel`; higher = deeper discount), `price_rel_avgprice`, `discount_avgprice`, `family_index`, `free_index`, `yoy_*`, `dev_*`, and the flags `prelim` and `approx`.
- `retiming_cf`: actual and counterfactual by quarter, for F8.
- `province_long`: EJEN77 + EJEN88 from the API, for All Denmark, the regions and the 11 provinces. It has the same columns as above plus `level` (country / region / province) and `region_parent`.
- `price_index`: EJ56 (quarterly) and EJ67 (annual) price indices; houses, flats, cottages; same areas.
- `municipal_values`: EJDFOE1. Market value and official valuation by municipality, 2004–2025.

**Figures in `output/figures/`:**

| Figure | Content |
|---|---|
| f1 | Price / valuation (%) by transfer type; lines at 100 and 85 |
| f2a, f2b, f2c | Family discount by category; flats, Hovedstaden vs rest; robustness using average prices |
| f3 | Family transfers per year, and family vs free-trade index (2015–19 = 100) |
| f4 | Family share of family + free-trade sales |
| f5a, f5b | Quarterly event window from 2019Q1: levels; deviation from the 2017–19 same-quarter mean, with free trade overlaid |
| f6 | f5b for flats, Hovedstaden vs rest of Denmark |
| f7 | Discount vs share, labelled by year |
| f8 | Retiming: actual vs counterfactual, with the gaps shaded |
| f8b | f8 with the panels side by side (used in the slides) |
| f9a, f9b | Provinces: family (and free-trade) sales in the spike quarters vs price growth over the run-up (a), or vs the valuation gap (b); 2005 and 2024 episodes. Points are sized by the province's share of national family + free-trade sales in the base years; fit lines are weighted by the same share |
| f9c | Same, for the 4 quarters after the spike (2006, 2024) |
| f10 | Province-year panel: family share vs free-trade price / valuation (points sized by share of national volume; 1992 dropped) |
| f10b | Same, within provinces: both variables net of province and year means |
| f11 | Estimated market value / official valuation by municipality, 2004–2025 |

**Tables in `output/tables/`:**
- `province_episodes.csv`: one row per episode × category × province × transfer type. Columns: spike, post, base level, price growth, valuation gap, discount.
- `province_episodes_summary.csv`: correlations and slopes across provinces.
- `municipal_valuation_gap.csv`: market / official valuation by municipality, 2012 and 2023.

## Data notes and departures from the spec

- **Layout differs from the spec.** In these exports each label sits on its own short line, not on the first data row. EJEN88 also orders the dimensions differently (type > key figure > category > region) and is latin1. `01_import.R` handles both layouts: it fills the label columns down, keeps the rows that carry a fourth-level label, and matches each column to its dimension by an anchor value.
- **More in EJEN88 than the spec lists.** EJEN88 has all five regions and a `cottages` category. Both are kept; the default figures use houses, flats and total.
- **Missing values:**
  - The national CSV exports have no missing-value markers. The code still maps `..`, `.`, `-` and empty to NA, and stops on any other non-numeric value.
  - Cells with no sales in the price calculation report 0 for average price and price/valuation. Both 01 and 06 set these to NA. This matters mostly for small provinces.
- **Data break 2022Q1/2022Q2** (DST footnote, both tables) in *estimated number of sales*. The default estimation window ends at 2022Q2, so it contains exactly one post-break quarter.
- **Code style** follows the project style guide: data.table, `#===` banners, numbered sections. The spec asked for tidyverse.
- **Figures are PNG only.** The spec asked for PNG and PDF.
- **Additions to the spec:**
  - `05_checks.R` and `run_all.R`.
  - `f2c`, which plots `discount_avgprice` as a figure.
  - The event figures (f5, f6) shade the anticipation window and the preliminary quarters, rather than the freeze band.
  - A fourth anticipation start (`2023Q4`) in the sensitivity grid.
  - `ratio_deficit_excess` is set to NA when the excess is ≤ 0, where it is meaningless.
  - Check (5) in `05_checks.R`, described under "Checks" below.
  - The province and municipality extension (06, 07, F9–F11).

## What the first run shows (2026-12-02 pull)

All numbers below are All Denmark, from `run_all.R`.

- **The family discount widened while valuations were frozen, then narrowed.** The discount (1 − family price/valuation ÷ free-trade price/valuation) rose from 23–30% (2012) to 43–45% (2021). It was back to 26–32% by 2024–25 (f2a). Market prices drifted away from frozen valuations, while family prices stayed tied to the valuation.
- **Volume bunched in 2023Q4, then dropped.** Family transfers were about 6,750 in 2023Q4, against a counterfactual of about 4,050. They fell to about 1,800 in 2024Q1 (f5, f8). The annual family share peaked at 14.3% in 2023 and fell to 9.0% in 2024 (f4).
- **The default retiming window finds no excess.** Over 2022Q3–2023Q4, family transfers sat *below* trend in 2022Q3–2023Q3, alongside the free-trade slump. That outweighs the 2023Q4 spike, so the excess is negative and deficit/excess is undefined.
- **With the anticipation window set to 2023Q4 only:**
  - All property: excess ≈ +2,700 (+67% of the counterfactual), deficit over 2024 ≈ 4,500, so deficit/excess ≈ 1.6–2.1 across the grid.
  - Houses: deficit/excess ≈ 1.5–3.0.
  - Flats: deficit/excess ≈ 2.8–9.4.
  - A ratio above 1 means the 2024 shortfall is larger than the bunching. This could be retiming plus a lasting fall, or a poor counterfactual: for flats, the trend overpredicts from 2020 on.
- **Quarterly and annual data agree.** Quarterly `n_est` and `n_price_calc` sum to the annual figures within 0.2% in every year and series.
- **A similar episode in 2005.** Family transfers peaked in 2005Q3–Q4 (flats: 928 and 867 per quarter, against about 300–500 before). The family discount reached its pre-2012 high of 35–39% in 2005–06. The free-trade price/valuation ratio fell in 2006 although prices were still rising, which looks like new valuations taking effect. This is consistent with families moving transfers ahead of an update to stale valuations, as in 2023Q4. Still to check: the pre-2012 valuation cycle.
- **1992 is an outlier in counts, not prices.** Family `n_est` for houses was 9,457 in 1992, against 3,700–4,700 in 1993–1995. The family ratio in 1992 (1007‰) is not unusual.

### Provinces and municipalities (07; 11 provinces, descriptive only)

All comparisons are across the 11 provinces, against the same quarters in the base years.

- **2005: family transfers spiked more where prices had risen more; free trade did the opposite.** Correlation with 2002–05 price growth:
  - houses: 0.87 for family transfers, −0.85 for free trade;
  - flats: 0.79 for family, −0.40 for free trade.

  Byen København: family transfers of flats ran at 3.5× the base level, family transfers of houses at 1.9×. Vestjylland and Sydjylland: about 1.0–1.5×. Family transfers also stayed high through 2006 (f9a, f9c).
- **2023Q4: the spike was broad-based; the 2024 fall tracks prices.**
  - **Spike:** it barely varies with 2012–23 price growth (houses: 0.45; flats: about 0).
  - **Fall in 2024:** it was deepest where prices had risen most. For family transfers of flats the correlation is −0.57, with Byen København at 0.32× base against 0.77× in Sydjylland; free-trade flats show +0.59.
  - **Houses:** the 2024 fall correlates with price growth for free trade too (−0.87), so for houses it is not specific to family transfers (f9c).
- **Valuation gap vs family share (f10, points sized by share of national volume, weighted fit per period):**
  - Flats: a clear positive link during the freeze, from about 5% to about 13–14% as prices go from about 1× to 2–2.5× the valuation. After 2024 the slope is similar but the level is 4–5 points lower.
  - Houses: mildly negative in every period. The steep slope before the freeze comes from 1992.
  - The lines pool variation across provinces and over time, so they show co-movement, not a within-province response.
  - 1992 is left out (`list_years_drop_panel` in 00_config).
- **Within provinces, net of national year effects (f10b; `province_panel_slopes.csv`):** both variables are measured against the province's own average and that year's national level. Slopes are in pp of family share per 10 pp of valuation gap (province-clustered SE: 11 clusters, rough):

  | Period | Houses | Flats |
  |---|---|---|
  | Valuations frozen (2012–23) | +0.58 (0.09) | +0.53 (0.15) |
  | Before the freeze (1993–2011) | −0.33 (0.17) | −0.12 (0.15) |

  - During the freeze, a province whose market ran further ahead of its frozen valuations than usual had a higher family share. Before the freeze there was no such link.
  - Removing province and year averages flips the houses slope from negative (pooled, −0.25) to positive. The pooled negative slope came from comparing provinces with each other, not from changes within a province.
  - 2024–25 has only two years, which is too few to say anything.
- **Municipal valuation gap (EJDFOE1):** the median ratio of market value to official valuation rose from 1.07 (2012) to 1.36 (2023) for houses, and from 1.14 to 1.49 for flats. In 2023 it ranged from 1.20 to 1.58 across municipalities (10th–90th percentile, houses). There is no public split by type of transfer at municipality level, so this measures exposure only; linking it to family transfers would need micro data.
- **Caveats:**
  - With 11 points per panel, these are patterns, not estimates.
  - Small provinces (Bornholm, Vestjylland flats) have only a handful of family transfers per quarter.
  - Price growth and the valuation gap are closely correlated, so the data cannot separate them.

## Checks (`output/tables/checks.csv`)

The checks table is one long table with columns `check`, keys, `value`, `reference`, `pct_diff` and `note`. It holds:

1. Quarterly sums vs annual totals.
2. NA counts by series.
3. The preliminary quarters (currently 2025Q3–2026Q2).
4. Family `n_est` and `ratio_permille` for 1992–1994.
5. **Extra:** EJEN88 regions vs All Denmark. Counts add up exactly. A count-weighted mean of the regional ratios misses All Denmark's ratio by 0.9% on average:
   - up to 3–4% for free trade and family, houses and flats;
   - up to 18% for small "other sales" cells.
   So DST's ratio is not a count-weighted mean (probably Σprice / Σvaluation). The Rest-of-Denmark ratios (f2b) carry errors of about this size.

## Open questions (for us, not the code)

- **Which valuation is the denominator for 2022–2025 sales?** This decides whether the 2021–25 rise in the family ratio is mechanical. The free-trade ratio for flats jumps from 213% (2024) to 255% (2025) (f1), which suggests the denominator is still the old valuation; this needs checking. See DST's documentation for Ejendomssalg.
- **When the new valuations bound family transfers.** From 2024 the 15% rule became a 20% rule, but only for properties with a final valuation under the new Ejendomsvurderingslov. Preliminary 2024 valuations are not binding, and final ones only began arriving in 2025. So many 2024 family transfers may still have used the old valuation ±15%. This matters for reading 2024–25 in f1, f2 and f5.
- **Does 1992 reflect a rule change?** See the 1992 count above.
- **Pre-2012 valuation cycle:** were owner-occupied homes revalued every two years, and from which date did each new valuation apply to sales? This decides whether 2005Q3–Q4 is a second anticipation episode.
- **Does the 2022Q1/Q2 data break shift the level of `n_est`?** If so, ending the estimation window at 2022Q1 would be safer.
