# Spec: family transfers and the 2024 valuation reset (DST EJEN77/EJEN88)

> The original brief, kept as written. Where the code departs from it (data layout, code style, PDF output, an extra sensitivity case), see [README.md](../README.md#departures-from-the-spec).

## Goal
Descriptive figures and one simple estimate from DST's property-sales tables, to motivate two projects: (1) pricing and volume of intra-family property transfers, (2) the response to the 2024 property tax reform. Family transfers can be priced up to 15% below the public valuation. Valuations were frozen from about 2012 to 2023, and new valuations apply from 2024.

## Inputs
- `EJEN77`: quarterly, 1992Q1 to latest. `EJEN88`: annual, 1992 to latest. Both are DST "wide" CSV exports with the same layout.
- Layout (see screenshot):
  - Lines 1–2: title. Line 3: blank. Line 4: header; the first 4 cells are blank, then one column per period (`"1992Q1"` or `"1992"`).
  - Then hierarchical row labels in columns 1–4: transfer type → region → property category → key figure. **A label appears only on the first row of its block; blank cells (`" "`) inherit the label from above.** Values follow in columns 5+.
  - Transfer types: `Ordinary free trade`, `Intra-family sales`, `Other sales`.
  - Regions: `All Denmark`, `Region Hovedstaden` (plus any others present; do not hardcode).
  - Categories: `One-family houses`, `Owner-occupied flats, total`, `Total sale`.
  - Key figures: `Sales in the price calculation (number)`, `Average price per property (dkk 1000)`, `Purchase sum in percent of taxable value`, `Estimated number of sales`.
- Possible missing-value markers: `..`, `.`, `-`, empty. Treat all as NA.

## R conventions
- Native pipe `|>`, `=` for argument assignment, section dividers as `# ==== Section ====`.
- Tidyverse (readr, dplyr, tidyr, ggplot2). Read raw files with `col_names = FALSE`; check the encoding (try UTF-8, fall back to latin1). Never edit the raw files.
- Scripts: `01_import.R` (raw → tidy), `02_construct.R` (derived series), `03_figures.R`, `04_retiming.R`. Paths and parameters (event date, windows) set in one `00_config.R`.
- Outputs: `data/clean/*.rds` and `*.csv`; figures in `output/figures/` as PNG (300 dpi) and PDF; tables in `output/tables/` as CSV.

## Step 1: import to tidy long format
For each file, produce one long table with columns:
`transfer_type, region, category, measure, period, year, quarter (NA for annual), freq ("Q"/"A"), value (numeric)`.
- Fill the four label columns down within the file, then pivot the period columns to long.
- Short measure names: `n_price_calc`, `avg_price_k`, `ratio_permille`, `n_est`.
- **The "percent of taxable value" measure is actually per mille** (1000 = price equals valuation). Keep `ratio_permille` and add `ratio_pct = ratio_permille / 10`.
- Assert: no duplicate keys; the set of label combinations is the same for all periods; all values non-negative.

## Step 2: derived series (per region × category × period)
1. `share_family = n_est[family] / (n_est[family] + n_est[free])`. Also `share_family_all` with `other` added to the denominator.
2. `discount = ratio[family] / ratio[free]` (family price relative to market price at a given valuation). Also `discount_avgprice = avg_price[family] / avg_price[free]` as a robustness check (composition-sensitive; label it as such).
3. `family_index`: family `n_est` indexed to its 2015–2019 mean = 100 (same for free trade, for comparison).
4. Rest of Denmark (All Denmark minus Hovedstaden):
   - counts by subtraction;
   - ratios as the `n_price_calc`-weighted difference: `(r_all * n_all − r_H * n_H) / (n_all − n_H)`, using `n_price_calc` as weights. Flag in the output that this is an approximation (it is exact only if DST's ratio is a sales-weighted mean).
5. Quarterly seasonal adjustment for event plots: `yoy_family = n_est[q] / n_est[same quarter, previous year]`, and `dev_family = n_est[q] / mean(n_est[same quarter, 2017–2019])`.

## Step 3: figures
Default: annual data, `All Denmark`, faceted by category (houses / flats / total), consistent colours by transfer type, years on x. Add a vertical dashed line at 2024 (the reform) and a shaded band for 2012–2023 (frozen valuations) where relevant.

- **F1. Price relative to valuation by transfer type.** `ratio_pct` for free trade and family, faceted by category. Horizontal reference lines at 100 and 85.
- **F2. Family discount.** `discount`, one line per category on one panel. Second version: Hovedstaden vs rest of Denmark, flats only.
- **F3. Family transfer volume.** `n_est` for family transfers by category (levels); second panel `family_index` vs the free-trade index.
- **F4. Family share.** `share_family` by category. Note on the figure that the share also moves with free-trade volume.
- **F5. Quarterly event window.** Quarterly `n_est` for family transfers, 2019Q1 to latest, by category; second version using `dev_family`. Vertical line at 2024Q1. Overlay free-trade `dev` as a comparison series.
- **F6. Regional contrast.** F5 (dev version) for Hovedstaden vs rest of Denmark, flats.
- **F7. Discount vs share scatter.** Annual `discount` (x) vs `share_family` (y), points labelled by year, by category. Descriptive only.

## Step 4: retiming estimate (quarterly, by category, All Denmark)
Estimate how many family transfers were moved forward before the 2024 valuation reset.
- Counterfactual: regress family `n_est` on a linear trend plus quarter-of-year dummies over the **estimation window** (default 2015Q1–2022Q2, excluding 2020Q2–2021Q4 as COVID quarters, parameterised); predict for 2022Q3–2025Q4.
- **Anticipation window** (default 2022Q3–2023Q4) and **post window** (default 2024Q1–2024Q4).
- Report: excess = Σ(actual − counterfactual) over the anticipation window; deficit = Σ(counterfactual − actual) over the post window; ratio deficit/excess (≈1 means pure retiming); excess as % of counterfactual.
- Sensitivity table across: start of the estimation window (2010Q1 / 2015Q1), COVID exclusion on/off, anticipation start (2022Q3 / 2023Q1 / 2023Q3), post window length (4 / 8 quarters).
- Figure F8: actual vs counterfactual, with excess and deficit shaded.

## Step 5: consistency checks (print and save to `output/tables/checks.csv`)
- Sum of quarterly `n_est` within each year vs annual `n_est` from EJEN88 (report the % difference).
- List any NAs by series.
- Flag the last 4 quarters as preliminary in all quarterly figures (DST revises them).
- Report family `n_est` and `ratio_permille` for 1992–1994 separately (1992 is an outlier; to be checked).

## Not for the agent (open questions for us)
- Which valuation year DST uses as the denominator for 2022–2025 sales (determines whether the 2021–25 rise in the family ratio is mechanical). See the DST documentation for Ejendomssalg.
- The exact date and form of the 15% rule under the new valuations.
- Whether 1992 reflects a rule change.
