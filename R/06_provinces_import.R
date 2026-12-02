#===============================================================================
# ID:   06_provinces_import
# Desc: Province-level property sales (EJEN77, EJEN88), price indices (EJ56,
#       EJ67) and municipality market vs official valuations (EJDFOE1), from
#       the DST StatBank API -> tidy tables.
# Auth: Rasmus Duret
# Run:  Rscript R/06_provinces_import.R (from the repo root). The download in
#       section 1 runs only when switched on; the files in data/raw/ are then
#       kept as downloaded (see manifest.md).
# Out:  data/clean/province_long.{rds,csv}, price_index.{rds,csv},
#       municipal_values.{rds,csv}
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))

path_api      = function(table) file.path(path_raw, paste0("api_", table, ".csv"))
path_api_info = function(table) file.path(path_raw, paste0("api_", table, "_tableinfo.json"))

#===============================================================================
# 1. DOWNLOAD (DST StatBank API; run once)
#===============================================================================
# Long CSV (semicolon), English labels. The tableinfo JSON is saved alongside:
# it lists every code, and gives the municipality -> region nesting for EJDFOE1.
dst_download = function(table, query) {
  str_query = paste(paste0(vapply(names(query), URLencode, "", reserved=T), "=", unlist(query)), collapse="&")
  url = paste0("https://api.statbank.dk/v1/data/", table, "/CSV?lang=en&", str_query)
  download.file(url, path_api(table), mode="wb", quiet=T)
  download.file(paste0("https://api.statbank.dk/v1/tableinfo/", table, "?lang=en&format=JSON"),
                path_api_info(table), mode="wb", quiet=T)
  cat(sprintf("Downloaded %s: %s\n", table, url))
}

if (F) {
  # Sales: all regions and provinces; houses, flats, cottages, total; 4 key figures; all transfer types
  q_ejen = list("OMRÅDE" = "*", "EJENDOMSKATE" = "0111,2103,0801,9999", "BNØGLE" = "1,2,3,5",
                "OVERDRAG" = "*", "Tid" = "*")
  dst_download("EJEN77", q_ejen)
  dst_download("EJEN88", q_ejen)
  # Price indices: all regions and provinces, all categories, index level
  q_idx = list("OMRÅDE" = "*", "EJENDOMSKATE" = "*", "TAL" = "100", "Tid" = "*")
  dst_download("EJ56", q_idx)
  dst_download("EJ67", q_idx)
  # Market value vs official valuation: all municipalities; total, houses, flats, cottages
  dst_download("EJDFOE1", list("VAERDI" = "*", "BOPKOM" = "*", "ENHED" = "*", "EJENTYP" = "T,A,B,H", "Tid" = "*"))
}

#===============================================================================
# 2. HELPERS
#===============================================================================
read_api = function(table) fread(path_api(table), sep=";", encoding="UTF-8", colClasses="character", na.strings=NULL)

parse_value = function(x) {
  x = trimws(x)
  x[x %in% list_na_markers] = NA
  v = suppressWarnings(as.numeric(x))
  if (any(!is.na(x) & is.na(v))) stop("non-numeric values: ", paste(head(unique(x[!is.na(x) & is.na(v)])), collapse=", "))
  v
}

# Area label -> level (country / region / province) and short name
add_area = function(dt, col) {
  dt[, level := fcase(get(col) == region_all, "country",
                      startsWith(get(col), "Region "), "region",
                      startsWith(get(col), "Province "), "province")]
  stopifnot("unknown area label" = !anyNA(dt$level))
  dt[, region := sub("^Province ", "", get(col))]
  dt[level == "province", region_parent := unname(list_province_region[region])]
  stopifnot("province missing from list_province_region" = dt[level == "province", !anyNA(region_parent)])
  dt[level != "province", region_parent := region]
  dt[, (col) := NULL]
}

add_time = function(dt) {
  dt[, freq := fifelse(grepl("Q", period), "Q", "A")]
  dt[, `:=`(year = as.integer(substr(period, 1, 4)),
            quarter = fifelse(freq == "Q", as.integer(substr(period, 6, 6)), NA_integer_))]
}

check_known = function(x, list_known, what) {
  x_new = setdiff(unique(x), names(list_known))
  if (length(x_new)) stop("unknown ", what, ": ", paste(x_new, collapse="; "))
}

#===============================================================================
# 3. SALES BY PROVINCE (EJEN77, EJEN88)
#===============================================================================
import_ejen_api = function(table) {
  dt = read_api(table)
  setnames(dt, c("area", "category", "measure", "transfer_type", "period", "value_chr"))
  check_known(dt$category, list_categories, "category")
  check_known(dt$measure, list_measures, "measure")
  check_known(dt$transfer_type, list_types, "transfer type")
  dt[, `:=`(category      = unname(list_categories[category]),
            measure       = unname(list_measures[measure]),
            transfer_type = unname(list_types[transfer_type]),
            value         = parse_value(value_chr))][, value_chr := NULL]
  add_area(dt, "area")
  add_time(dt)

  # Cells with no sales in the price calculation report 0 for price and ratio: NA
  dt[, n_pc := value[measure == "n_price_calc"], by=.(region, category, transfer_type, period)]
  n_zero = dt[measure %in% c("avg_price_k", "ratio_permille") & n_pc %in% 0 & value %in% 0, .N]
  dt[measure %in% c("avg_price_k", "ratio_permille") & n_pc %in% 0, value := NA_real_]
  dt[, n_pc := NULL]
  cat(sprintf("%s: %d rows; %d price/ratio cells with no sales set to NA\n", table, nrow(dt), n_zero))

  dt = rbind(dt, dt[measure == "ratio_permille"][, `:=`(measure = "ratio_pct", value = value / 10)])
  stopifnot("duplicate keys" = anyDuplicated(dt, by=c("region", "category", "transfer_type", "measure", "period")) == 0)
  stopifnot("negative values" = dt[!is.na(value), all(value >= 0)])
  dt
}

dt_prov = rbind(import_ejen_api("EJEN77"), import_ejen_api("EJEN88"))
setcolorder(dt_prov, c("level", "region", "region_parent", "transfer_type", "category", "measure",
                       "period", "year", "quarter", "freq", "value"))

# Checks: provinces add up to their region; the API pull matches the CSV exports
dt_add = dt_prov[measure %in% c("n_est", "n_price_calc")]
dt_add = merge(dt_add[level == "province", .(sum_prov = sum(value)), by=.(region = region_parent, transfer_type, category, measure, period)],
               dt_add[level == "region", .(region, transfer_type, category, measure, period, value)],
               by=c("region", "transfer_type", "category", "measure", "period"))
cat(sprintf("Provinces vs region totals (counts): max abs difference %.0f\n", dt_add[, max(abs(sum_prov - value), na.rm=T)]))

dt_old = rbind(readRDS(file.path(path_clean, "ejen77_long.rds")), readRDS(file.path(path_clean, "ejen88_long.rds")))
dt_cmp = merge(dt_old, dt_prov[, .(transfer_type, region = fifelse(level == "province", paste("Province", region), region),
                                    category, measure, period, value_api = value)],
               by=c("transfer_type", "region", "category", "measure", "period"))
cat(sprintf("API pull vs CSV exports: %d of %d values differ (non-zero = DST revisions between downloads)\n",
            dt_cmp[value != value_api | xor(is.na(value), is.na(value_api)), .N], nrow(dt_cmp)))

save_clean(dt_prov, "province_long")

#===============================================================================
# 4. PRICE INDICES (EJ56 quarterly, EJ67 annual)
#===============================================================================
import_index = function(table) {
  dt = read_api(table)
  setnames(dt, c("area", "category", "unit", "period", "value_chr"))
  check_known(dt$category, list_categories, "category")
  stopifnot(all(dt$unit == "Index"))
  dt[, `:=`(category = unname(list_categories[category]), value = parse_value(value_chr))]
  dt[, c("value_chr", "unit") := NULL]
  add_area(dt, "area")
  add_time(dt)
  dt
}
dt_idx = rbind(import_index("EJ56"), import_index("EJ67"))
cat(sprintf("Price indices: %d rows, %d NA (e.g. flats on Bornholm)\n", nrow(dt_idx), dt_idx[, sum(is.na(value))]))
save_clean(dt_idx, "price_index")

#===============================================================================
# 5. MARKET VALUE VS OFFICIAL VALUATION BY MUNICIPALITY (EJDFOE1)
#===============================================================================
# DST: the municipality is where the property is located. Possible break in
# the series between 2023 and 2024 (new data sources); the latest year is
# preliminary.
dt_mv = read_api("EJDFOE1")
setnames(dt_mv, c("valuation", "area", "unit", "type", "period", "value_chr"))
dt_mv[, `:=`(valuation = fcase(trimws(valuation) == "Market value", "market",
                               trimws(valuation) == "Official real estate valuations", "official"),
             unit = fcase(unit == "Properties (Number)", "n", unit == "Total (DKK million)", "total_mdkk",
                          unit == "Average (DKK)", "avg_dkk"),
             type = fcase(type == "TOTAL, REAL ESTATE", "total", type == "One-family houses", "houses",
                          type == "Flats (in a block of flats)", "flats", type == "Holiday cottages", "cottages"),
             value = parse_value(value_chr))][, value_chr := NULL]
stopifnot("unmapped EJDFOE1 labels" = !anyNA(dt_mv[, .(valuation, unit, type)]))

# Municipality -> region from the nesting order in the tableinfo listing
list_info = jsonlite::fromJSON(path_api_info("EJDFOE1"))
dt_areas = as.data.table(list_info$variables$values[[which(list_info$variables$id == "BOPKOM")]])
dt_areas[, is_region := grepl("^08[1-5]$", id)]
dt_areas[, region_parent := fill_down(fifelse(is_region, text, NA_character_))]
dt_areas[, level := fcase(id == "000", "country", is_region, "region", default = "municipality")]
dt_areas[level == "country", region_parent := region_all]
dt_mv = merge(dt_mv, dt_areas[, .(area = text, area_code = id, level, region_parent)], by="area", all.x=T)
stopifnot("area not in tableinfo" = !anyNA(dt_mv$level))
setnames(dt_mv, "area", "municipality")
add_time(dt_mv)
cat(sprintf("EJDFOE1: %d rows, %d municipalities, %s-%s\n", nrow(dt_mv), dt_mv[level == "municipality", uniqueN(municipality)],
            min(dt_mv$period), max(dt_mv$period)))
save_clean(dt_mv, "municipal_values")
