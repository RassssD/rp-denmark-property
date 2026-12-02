#===============================================================================
# ID:   01_import
# Desc: Raw DST "wide" CSV exports (EJEN77 quarterly, EJEN88 annual) -> one
#       tidy long table per file:
#       transfer_type, region, category, measure, period, year, quarter, freq, value
# Auth: Rasmus Duret
# Run:  Rscript R/01_import.R (from the repo root)
# Out:  data/clean/ejen77_long.{rds,csv}, data/clean/ejen88_long.{rds,csv}
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))

#===============================================================================
# 1. READER
#===============================================================================
# Layout of a DST wide export:
#   lines 1-2 title, line 3 blank, line 4 header (4 blank cells, then periods),
#   then label rows and data rows; footnotes may follow after a blank line.
# Each of the 4 label columns holds one dimension. A label appears once, at the
# top of its block (on its own short line in these exports, or on the first
# data row in other DST layouts); blank cells inherit from above. Data rows are
# the rows with a 4th-level label.
# The order of dimensions differs between tables (EJEN77: type > region >
# category > measure; EJEN88: type > measure > category > region), so each
# label column is matched to its dimension by its contents, not its position.
read_dst_wide = function(path, freq) {
  # Encoding: UTF-8 if the bytes are valid UTF-8, else latin1
  txt = rawToChar(readBin(path, "raw", file.size(path)))
  enc = if (validUTF8(txt)) "UTF-8" else "Latin-1"
  cat(sprintf("Reading %s (%s)\n", basename(path), enc))

  dt_raw = fread(path, header=F, skip=3, sep=",", fill=T, colClasses="character",
                 encoding=enc, na.strings=NULL, blank.lines.skip=T)

  # Header row: periods
  list_periods = trimws(unlist(dt_raw[1, -(1:4)]))
  list_periods = list_periods[list_periods != ""]
  pattern = if (freq == "Q") "^[0-9]{4}Q[1-4]$" else "^[0-9]{4}$"
  stopifnot(all(grepl(pattern, list_periods)))
  dt_raw = dt_raw[-1, 1:(4 + length(list_periods))]
  setnames(dt_raw, c("l1", "l2", "l3", "l4", list_periods))

  # Labels: trim, blank -> NA, to UTF-8
  col_lab = c("l1", "l2", "l3", "l4")
  for (col in col_lab) {
    x = enc2utf8(trimws(dt_raw[[col]]))
    set(dt_raw, j=col, value=fifelse(x == "", NA_character_, x))
  }

  # Data rows have a 4th-level label; no other row may carry values
  dt_raw[, is_data := !is.na(l4)]
  n_stray = dt_raw[!(is_data), sum(trimws(unlist(.SD)) != "", na.rm=T), .SDcols=list_periods]
  if (n_stray > 0) stop(basename(path), ": ", n_stray, " values on rows without a 4th-level label")

  # Fill labels down, keep data rows
  for (col in col_lab) set(dt_raw, j=col, value=fill_down(dt_raw[[col]]))
  dt_raw = dt_raw[(is_data)][, is_data := NULL]

  # Match label columns to dimensions by an anchor value each
  list_anchor = c(transfer_type = "Intra-family sales",
                  measure       = "Estimated number of sales",
                  category      = "Total sale",
                  region        = region_all)
  col_dim = sapply(list_anchor, function(a) col_lab[sapply(col_lab, function(cc) a %in% dt_raw[[cc]])])
  if (!is.character(col_dim) || length(unique(col_dim)) != 4)
    stop(basename(path), ": could not match label columns to dimensions")
  setnames(dt_raw, col_dim, names(col_dim))
  cat("  label columns:", paste(names(sort(col_dim)), collapse=" > "), "\n")

  # Unknown labels stop the import (the derived series depend on them)
  check_known = function(x, list_known, what) {
    x_new = setdiff(unique(x), names(list_known))
    if (length(x_new)) stop(basename(path), ": unknown ", what, ": ", paste(x_new, collapse="; "))
  }
  check_known(dt_raw$transfer_type, list_types, "transfer type")
  check_known(dt_raw$measure, list_measures, "measure")
  check_known(dt_raw$category, list_categories, "category")

  # Wide -> long
  dt = melt(dt_raw, id.vars=names(list_anchor), measure.vars=list_periods,
            variable.name="period", value.name="value_chr", variable.factor=F)

  # Values: NA markers -> NA; anything else must be numeric
  dt[, value_chr := trimws(value_chr)]
  dt[value_chr %in% list_na_markers, value_chr := NA_character_]
  dt[, value := suppressWarnings(as.numeric(value_chr))]
  dt_bad = dt[!is.na(value_chr) & is.na(value)]
  if (nrow(dt_bad)) { print(dt_bad); stop(basename(path), ": non-numeric values") }

  dt[, `:=`(transfer_type = unname(list_types[transfer_type]),
            measure       = unname(list_measures[measure]),
            category      = unname(list_categories[category]),
            year          = as.integer(substr(period, 1, 4)),
            quarter       = if (freq == "Q") as.integer(substr(period, 6, 6)) else NA_integer_,
            freq          = freq)]

  # Cells with no sales in the price calculation report 0 for price and ratio: NA
  dt[, n_pc := value[measure == "n_price_calc"], by=.(transfer_type, region, category, period)]
  dt[measure %in% c("avg_price_k", "ratio_permille") & n_pc %in% 0, value := NA_real_]
  dt[, n_pc := NULL]

  # Price relative to valuation, in percent
  dt = rbind(dt, dt[measure == "ratio_permille"][, `:=`(measure = "ratio_pct", value = value / 10)])
  dt = dt[, .(transfer_type, region, category, measure, period, year, quarter, freq, value)]
  setorder(dt, transfer_type, region, category, measure, period)
  dt[]
}

#===============================================================================
# 2. ASSERTIONS
#===============================================================================
check_long = function(dt, name) {
  col_key = c("transfer_type", "region", "category", "measure", "period")
  stopifnot("duplicate keys" = anyDuplicated(dt, by=col_key) == 0)

  # Every label combination appears exactly once in every period
  n_periods = uniqueN(dt$period)
  dt_n = dt[, .N, by=.(transfer_type, region, category, measure)]
  stopifnot("label combinations differ across periods" = all(dt_n$N == n_periods))

  stopifnot("negative values" = dt[!is.na(value), all(value >= 0)])
  stopifnot("missing transfer types" = setequal(unique(dt$transfer_type), list_types))
  stopifnot("missing measures" = all(c(list_measures, "ratio_pct") %in% dt$measure))
  stopifnot("region 'All Denmark' missing" = region_all %in% dt$region)

  cat(sprintf("  %s: %d rows, %d series, %s-%s, %d NAs\n  regions: %s\n  categories: %s\n",
              name, nrow(dt), nrow(dt_n), min(dt$period), max(dt$period), dt[, sum(is.na(value))],
              paste(unique(dt$region), collapse=", "), paste(unique(dt$category), collapse=", ")))
}

#===============================================================================
# 3. RUN
#===============================================================================
dt_ejen77 = read_dst_wide(path_ejen77, freq="Q")
check_long(dt_ejen77, "EJEN77")
save_clean(dt_ejen77, "ejen77_long")

dt_ejen88 = read_dst_wide(path_ejen88, freq="A")
check_long(dt_ejen88, "EJEN88")
save_clean(dt_ejen88, "ejen88_long")
