# rp-denmark-property

Descriptive figures and a retiming estimate from DST EJEN77/EJEN88: intra-family property transfers and the 2024 valuation reset. Scope, outputs and findings are in [README.md](README.md). The original brief is in [docs/spec.md](docs/spec.md). The data sources we can access are surveyed in [docs/data_overview.md](docs/data_overview.md).

## Running R (LSE machine)

- R is not on PATH. Use the App-V copy:
  `C:\ProgramData\App-V\756671BC-56B8-4EA3-A098-A929314C310A\11794D0E-B54F-446E-9E51-DC40E0D7C7A4\Root\R\R-4.5.2\bin\Rscript.exe`
  If the GUIDs change, search `C:\ProgramData\App-V` for `Rscript.exe`.
- Set `R_LIBS_USER=H:/R/Win-Library/4.5.2`.
- Run from the repo root. Scripts find files with `here::here(...)`. From Bash:
  `R_LIBS_USER=H:/R/Win-Library/4.5.2 "/c/ProgramData/App-V/.../bin/Rscript.exe" run_all.R`
- Git on the H: share needs `git -c safe.directory=* ...` (or a global `safe.directory` entry), because the share's owner differs.

## Conventions

- **Pipeline:** `R/00_config.R` holds every path and parameter. Scripts `01`–`05` run in order via `run_all.R`.
- **Figures:** use `save_fig()` (a wrapper around `save_graph()`, PNG only, sizes in mm) and `theme_plots()` from `utilities/R/`. Colours are fixed per entity in `00_config.R`.
- **Data:** `data/raw/` stays exactly as downloaded (`-text` in `.gitattributes`). Log provenance in `manifest.md`. Hand-compiled CSVs, if any, go in `data/manual/` with a source column.
- **Code style:**
  - A `#===` banner with ID, Desc and Auth, then `# 0. SETUP`, then numbered sections.
  - `=` for assignment, `T`/`F`, `|>`.
  - data.table first.
  - Prefixed names: `dt_`, `path_`, `col_`, `p_`, `list_`.
- **Writing:** British spelling. Flag approximations rather than hiding them. Say what a result could not show.
