# Data manifest

Every file in `data/raw/`, where it came from, and when. Raw files are kept exactly as downloaded (`.gitattributes` turns off line-ending normalisation for `data/raw/`).

| File | Source | Table / variables | Retrieved | Notes |
|---|---|---|---|---|
| `data_ejen77.csv` | Statistics Denmark, StatBank, table **EJEN77** ([statbank.dk/EJEN77](https://www.statbank.dk/EJEN77)) | Sales of real property by type of transfer, region, category of real property, key figures and time. Quarterly, 1992Q1–2026Q2. Transfer types: ordinary free trade, intra-family, other. Regions: All Denmark, Region Hovedstaden. Categories: one-family houses, owner-occupied flats (total), total sale. Key figures: sales in the price calculation (number), average price per property (DKK 1000), purchase sum in percent of taxable value, estimated number of sales. | 2026-12-02 (file date) | English CSV export, "wide" layout (one column per quarter). ASCII/UTF-8, CRLF. Label order: type > region > category > key figure. Each label sits on its own short line. No missing-value markers in this pull. Footnote: data break between 2022Q1 and 2022Q2 (change of data source), affecting *estimated number of sales*, particularly agricultural properties. |
| `data_ejen88.csv` | Statistics Denmark, StatBank, table **EJEN88** ([statbank.dk/EJEN88](https://www.statbank.dk/EJEN88)) | Sales of real property by type of transfer, key figures, category of real property, region and time. Annual, 1992–2025. Same transfer types and key figures. All five regions plus All Denmark. Categories also include weekend cottages. | 2026-12-02 (file date) | Same export format, but **latin1**, and the label order is type > key figure > category > region (01_import.R detects both). Same 2022Q1/Q2 data-break footnote. |
| `api_EJEN77.csv` | DST StatBank API, table **EJEN77** | Query: `https://api.statbank.dk/v1/data/EJEN77/CSV?lang=en&OMRÅDE=*&EJENDOMSKATE=0111,2103,0801,9999&BNØGLE=1,2,3,5&OVERDRAG=*&Tid=*`. All Denmark, 5 regions, **11 provinces** (landsdele); houses, flats (total), weekend cottages, total sale; 4 key figures; 3 transfer types; 1992Q1–2026Q2. | 2026-12-02 | Long CSV, semicolon, UTF-8 with BOM, English labels. Cells with no sales in the price calculation report 0 for price and ratio (06 sets them to NA). Same 2022Q1/Q2 break. Provinces sum exactly to regions. |
| `api_EJEN88.csv` | DST StatBank API, table **EJEN88** | Same query as above; annual 1992–2025. | 2026-12-02 | As above. Matches `data_ejen88.csv` exactly, once zero-sale cells are NA in both. |
| `api_EJ56.csv` | DST StatBank API, table **EJ56** | Price index for sales of property, quarterly, 1992Q1–2026Q2. Query: `OMRÅDE=*&EJENDOMSKATE=*&TAL=100&Tid=*` (index level). Houses, weekend cottages, owner-occupied flats; All Denmark, regions, provinces. | 2026-12-02 | `..` where not published (e.g. flats on Bornholm). |
| `api_EJ67.csv` | DST StatBank API, table **EJ67** | Same as EJ56, annual, 1992–2025. | 2026-12-02 | As above. |
| `api_EJDFOE1.csv` | DST StatBank API, table **EJDFOE1** | Real estate market value vs official valuation. Query: `VAERDI=*&BOPKOM=*&ENHED=*&EJENTYP=T,A,B,H&Tid=*`. Market value and official valuation; All Denmark, 5 regions, 98 municipalities; number, total (DKK m), average (DKK); total, one-family houses, flats, holiday cottages; 2004–2025. | 2026-12-02 | DST footnote: the municipality is where the property is located; possible break between 2023 and 2024 (new data sources); 2025 preliminary; includes foreign-owned property. "Market value" is DST's estimate. |
| `api_*_tableinfo.json` | DST StatBank API, `tableinfo` endpoint | Metadata for each table above: every variable and code. | 2026-12-02 | 06 uses the EJDFOE1 listing order to nest municipalities in regions. |

To re-download, switch on section 1 of [R/06_provinces_import.R](R/06_provinces_import.R) (`if (F)` → `if (T)`). That overwrites the `api_*` files, so log the new retrieval date here.

## Known gaps and caveats

- **"Purchase sum in percent of taxable value" is per mille** (1000 = price equals valuation).
- **Data break 2022Q1/2022Q2** in *estimated number of sales* (DST footnote). It falls inside the default retiming estimation window (which ends 2022Q2). See the README.
- **Latest quarters are preliminary**; DST revises them. The last 4 quarters are flagged in all quarterly figures.
- **Which valuation is the denominator** of the price/valuation ratio for 2022–2025 sales is not yet checked (open question; see the README).
