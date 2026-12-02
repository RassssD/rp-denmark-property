#===============================================================================
# ID:   08_slides
# Desc: Short PDF slide deck to show people: the main figures with brief
#       explanations, then a backup section. Figures are read from
#       output/figures (03, 04, 07 must have run); numbers in the text are
#       from the 2026-12-02 pull (see README) and are typed in by hand.
# Auth: Rasmus Duret
# Run:  Rscript R/08_slides.R (from the repo root)
# Out:  output/slides/family_transfers_slides.pdf
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
source(here::here("R", "00_config.R"))
library(grid)
library(gridtext)
library(png)

path_slides = here("output", "slides")
dir.create(path_slides, recursive=T, showWarnings=F)
path_deck = file.path(path_slides, "family_transfers_slides.pdf")

# 16:9 page, inches. All positions below are measured from the top-left corner.
page_w = 13.333
page_h = 7.5
margin = 0.55

font_main  = "Calibri"
col_ink    = "#1F2A44"   # titles, dark slides
col_body   = "#333A48"
col_muted  = "#6B7280"
col_rule   = "#D9DCE1"
col_card   = "#F3F4F6"
col_accent = "#D55E00"   # intra-family orange, as in the figures
col_accent_light = "#F0A060"
col_blue   = "#0072B2"   # free-trade blue, as in the figures

#===============================================================================
# 1. DRAWING HELPERS
#===============================================================================
# Markdown text box at (x, y) = top-left, width w. Returns its height (in).
draw_text = function(md, x, y, w, size=15, colour=col_body, bold=F, lineheight=1.2, draw=T) {
  g = textbox_grob(md, x=unit(x, "in"), y=unit(page_h - y, "in"), width=unit(w, "in"),
                   hjust=0, vjust=1, halign=0, valign=1,
                   gp=gpar(fontfamily=font_main, fontsize=size, col=colour,
                           fontface=if (bold) "bold" else "plain", lineheight=lineheight),
                   box_gp=gpar(col=NA, fill=NA),
                   padding=unit(rep(0, 4), "pt"), margin=unit(rep(0, 4), "pt"))
  if (draw) grid.draw(g)
  invisible(convertHeight(grobHeight(g), "in", valueOnly=T))
}

# Bulleted list; returns the y just below the last item
draw_bullets = function(list_md, x, y, w, size=15, gap=0.16, colour=col_body, col_bullet=col_accent) {
  for (md in list_md) {
    draw_text("•", x, y, 0.2, size, col_bullet, bold=T)
    y = y + draw_text(md, x + 0.24, y, w - 0.24, size, colour) + gap
  }
  invisible(y)
}

# PNG fitted into a w_max x h_max box at (x, y) = top-left; returns c(w, h)
draw_png = function(path, x, y, w_max, h_max) {
  img = readPNG(path)
  asp = dim(img)[2] / dim(img)[1]
  w = min(w_max, h_max * asp)
  h = w / asp
  grid.raster(img, x=unit(x, "in"), y=unit(page_h - y, "in"), width=unit(w, "in"), height=unit(h, "in"),
              just=c("left", "top"), interpolate=T)
  c(w=w, h=h)
}

fill_page = function(colour) grid.rect(gp=gpar(fill=colour, col=NA))
accent_bar = function(x, y, colour=col_accent) {
  grid.rect(x=unit(x, "in"), y=unit(page_h - y, "in"), width=unit(0.6, "in"), height=unit(0.06, "in"),
            just=c("left", "top"), gp=gpar(fill=colour, col=NA))
}

# Eyebrow + title; returns the y just below the title
draw_header = function(eyebrow, title) {
  accent_bar(margin, 0.42)
  draw_text(toupper(eyebrow), margin, 0.58, 8, 11, col_accent, bold=T)
  0.84 + draw_text(title, margin, 0.84, page_w - 2 * margin, 25, col_ink, bold=T, lineheight=1.05)
}

draw_footer = function(n, dark=F) {
  col = if (dark) "#9AA6B8" else col_muted
  draw_text("Family transfers and the 2024 valuation reset  ·  Statistics Denmark public data",
            margin, page_h - 0.42, 9, 9, col)
  grid.text(n, x=unit(page_w - margin, "in"), y=unit(0.30, "in"), just=c("right", "bottom"),
            gp=gpar(fontfamily=font_main, fontsize=10, col=col))
}

check_fit = function(y, n) if (y > page_h - 0.55) warning(sprintf("Slide %s: text runs to %.2f in (page is %.1f)", n, y, page_h))

# Figure on the left, takeaways on the right, optional note under a rule
slide_figure = function(n, eyebrow, title, file_fig, list_bullets, note=NULL, w_max=8.2) {
  grid.newpage()
  fill_page("white")
  y0 = draw_header(eyebrow, title) + 0.28
  dim_fig = draw_png(file.path(path_figures, file_fig), margin, y0, w_max, page_h - 0.7 - y0)
  x_txt = margin + dim_fig["w"] + 0.45
  w_txt = min(page_w - margin - x_txt, 5.4)
  y = draw_bullets(list_bullets, x_txt, y0 + 0.08, w_txt)
  if (!is.null(note)) {
    y = y + 0.08
    grid.lines(x=unit(c(x_txt, x_txt + w_txt), "in"), y=unit(rep(page_h - y, 2), "in"), gp=gpar(col=col_rule))
    y = y + 0.14 + draw_text(note, x_txt, y + 0.14, w_txt, 11, col_muted)
  }
  check_fit(y, n)
  draw_footer(n)
}

#===============================================================================
# 2. SLIDES
#===============================================================================
# Preview: set SLIDES_PREVIEW to a folder to get one PNG per page there instead
path_preview = Sys.getenv("SLIDES_PREVIEW")
if (nzchar(path_preview)) {
  path_deck = file.path(path_preview, "slide_%02d.png")
  png(path_deck, width=page_w, height=page_h, units="in", res=110, type="cairo", family=font_main)
} else {
  cairo_pdf(path_deck, width=page_w, height=page_h, onefile=T, family=font_main)
}

# 2.1 Cover ---------------------------------------------------------------------
grid.newpage()
fill_page(col_ink)
accent_bar(0.9, 2.05, col_accent_light)
draw_text("STATISTICS DENMARK SALES DATA, 1992–2025", 0.9, 2.3, 11, 14, col_accent_light, bold=T)
y = 2.75 + draw_text("Family transfers and the 2024 valuation reset", 0.9, 2.75, 11, 44, "#F7F5F0",
                     bold=T, lineheight=1.0)
draw_text(paste("How intra-family property sales responded to frozen public valuations,",
                "and to their reset in 2024"), 0.9, y + 0.3, 10, 20, "#C9D1DE")
draw_text("Rasmus Duret, Ethan Ward, Boris Beyen", 0.9, page_h - 1.45, 11, 17, "#F7F5F0")
draw_text(paste("Descriptive analysis of public StatBank tables EJEN77, EJEN88, EJ67 and EJDFOE1",
                "· December 2026"), 0.9, page_h - 1.0, 11, 13, "#9AA6B8")

# 2.2 Background ----------------------------------------------------------------
grid.newpage()
fill_page("white")
y0 = draw_header("Background", "Why family sales should respond to the valuation reset") + 0.4
list_cards = list(
  c("Priced off the valuation",
    paste("Property can pass within a family at up to 15% below the public valuation (20% from 2024),",
          "whatever its market value.")),
  c("Valuations frozen 2012–2023",
    paste("Market prices kept rising. In the median municipality, DST’s estimated market value",
          "was **1.36×** the official valuation for houses in 2023 (1.07× in 2012),",
          "and **1.49×** for flats (1.14×).")),
  c("New valuations from 2024",
    paste("The new valuations sit closer to market prices, so the gain from a family transfer shrinks.",
          "Families had a reason to transfer before they applied. Final new valuations only began",
          "arriving in 2025.")))
w_card = (page_w - 2 * margin - 2 * 0.35) / 3
h_card = 3.05
for (i in seq_along(list_cards)) {
  x = margin + (i - 1) * (w_card + 0.35)
  grid.rect(x=unit(x, "in"), y=unit(page_h - y0, "in"), width=unit(w_card, "in"), height=unit(h_card, "in"),
            just=c("left", "top"), gp=gpar(fill=col_card, col=NA))
  grid.rect(x=unit(x, "in"), y=unit(page_h - y0, "in"), width=unit(w_card, "in"), height=unit(0.06, "in"),
            just=c("left", "top"), gp=gpar(fill=col_accent, col=NA))
  draw_text(sprintf("%d", i), x + 0.3, y0 + 0.3, 1, 15, col_accent, bold=T)
  h = draw_text(list_cards[[i]][1], x + 0.3, y0 + 0.62, w_card - 0.6, 20, col_ink, bold=T)
  h = h + draw_text(list_cards[[i]][2], x + 0.3, y0 + 0.62 + h + 0.18, w_card - 0.6, 15)
  if (0.62 + h + 0.18 > h_card - 0.2) warning("Background card ", i, " overflows")
}
draw_text(paste("**Data.** Sales by type of transfer (ordinary free trade, intra-family, other) and category",
                "(houses, flats, cottages): quarterly (EJEN77) and annual (EJEN88), for All Denmark,",
                "5 regions and 11 provinces. Price indices (EJ67); market value vs official valuation by",
                "municipality (EJDFOE1). Aggregate tables only: no micro data."),
          margin, y0 + h_card + 0.4, page_w - 2 * margin, 13, col_muted)
draw_footer(2)

# 2.3 Main figures --------------------------------------------------------------
slide_figure(3, "1 · Prices",
  "Family sales stayed close to the valuation while market prices ran ahead",
  "f1_ratio_by_type.png",
  c("Free trade: about 165% of the valuation for houses and 210% for flats by 2023.",
    "Family houses: 72–85% for most of the freeze, around the 85% line of the old 15% rule. Family flats rose from 85% to about 110% by 2020.",
    "The gap between the two lines is the family discount (next slide).",
    "The 2025 jump (free-trade flats: 213% to 255%) suggests DST still divides by the old valuation. To check."),
  note="DST’s ‘purchase sum in percent of taxable value’ is in fact per mille; shown here divided by 10.")

slide_figure(4, "2 · Prices",
  "The family discount on flats widened most in Hovedstaden",
  "f2b_discount_flats_regions.png",
  c("**Family discount:** how far below market prices family sales go, for flats with the same valuation.",
    "Hovedstaden: 25% in 2012, **48%** in 2021, 30% in 2024.",
    "Rest of Denmark: 21% in 2012, **36%** in 2021, 23% in 2024.",
    "The gap between the two opened during the freeze. At the 2005–06 peak they were close (38% and 35%)."),
  note=paste("Discount = 1 − (family price ÷ valuation) / (free-trade price ÷ valuation).",
             "Rest of Denmark = All Denmark − Hovedstaden; its ratios are an approximation (weighted difference)."))

slide_figure(5, "3 · Volumes",
  "Family transfers of flats peaked twice: in 2005, and during the freeze",
  "f3_family_volume.png",
  c("Top: family transfers per year. Bottom: family and free-trade sales, indexed to 2015–19 = 100.",
    "Flats: about **2,800** family transfers in both 2005 and 2018, against 600–800 a year in 2009–12. Then 2,249 in 2023 and **999** in 2024.",
    "From 2012 to 2018, family flats grew much faster than free-trade flats (index 35 → 120, against 66 → 95).",
    "Houses barely move: 4,000–5,300 family transfers a year since 2010."),
  note="1992 (houses: 9,457) is an outlier in counts, probably a change in rules or measurement.")

slide_figure(6, "4 · Volumes",
  "Family transfers took a growing share of sales, then dropped sharply in 2024",
  "f4_family_share.png",
  c("All property: family transfers were **14.3%** of family + free-trade sales in 2023, and **9.0%** in 2024.",
    "Flats: from about 6% in 2012 to 12–13% in 2018 and 2023, then under 6% in 2024.",
    "Flats also show a bump in 2005–06, during the previous boom.",
    "The share moves with free-trade sales too: part of the 2022–23 rise is the market slowing."),
  note="1992 (houses 16.7%) is an outlier in counts, probably a change in rules or measurement.")

slide_figure(7, "5 · Timing",
  "Quarterly: the 2023Q4 spike was specific to family transfers",
  "f5b_event_dev.png",
  c("Sales relative to the same quarter in 2017–19, so seasonal patterns drop out.",
    "Family sales jumped to about **1.4×** usual in 2023Q4 for houses and flats (1.8× for all property), while free trade stayed below 1.",
    "Family flats then fell to about **0.3×** in 2024Q1 and stayed below free trade into 2026.",
    "Free trade had its own boom in 2020–21 and slump in 2022."),
  note="Orange band: run-up 2022Q3–2023Q4. Grey band: last four quarters, preliminary.")

slide_figure(8, "6 · Provinces",
  "Across provinces, family sales of flats rose with the valuation gap",
  "f10_provinces_share_vs_gap.png",
  c("Each point is a province in one year, sized by its share of national sales.",
    "Flats, during the freeze: family share from about 5% to **13–14%** as free-trade prices go from 1× to 2–2.5× the valuation.",
    "After 2024: a similar slope, 4–5 points lower.",
    "Houses: mildly negative in every period. Cheaper areas have smaller gaps and more family transfers; within a province the link is positive during the freeze (slide 16)."),
  note=paste("Lines: weighted fit per period. Province-years with under 50 sales, and 1992, left out.",
             "Pools differences across provinces and over time: co-movement, not a response."))

slide_figure(9, "7 · Municipalities",
  "The valuation gap grew everywhere, but unevenly",
  "f11_municipal_valuation_gap.png",
  c("DST’s estimated market value ÷ official valuation, by municipality, 2004–2025.",
    "Median, houses: 1.07 in 2012, **1.36** in 2023. Flats: 1.14 → **1.49**.",
    "Houses in 2023: 1.20 to 1.58 across municipalities (10th–90th percentile).",
    "No split by type of transfer at municipality level, so this measures exposure only."),
  note="EJDFOE1. Possible break between 2023 and 2024 (new data sources); 2025 is preliminary.")

# 2.4 Summary -------------------------------------------------------------------
grid.newpage()
fill_page("white")
y0 = draw_header("Summary", "What the data show, and what they can’t") + 0.4
w_col = (page_w - 2 * margin - 0.6) / 2
list_cols = list(
  list(head="What the data show", col=col_blue, items=c(
    "Family sales stayed tied to the valuation while market prices ran ahead. The discount widened to 2021, most for flats in Hovedstaden, and narrowed after the 2024 reset.",
    "Family transfers spiked in 2023Q4 and dropped in 2024. Free trade shows no such spike.",
    "Family sales of flats rose most where market prices ran furthest ahead of the valuations.")),
  list(head="What they can’t show", col=col_muted, items=c(
    "Who transferred what: these are aggregate tables, with no household or property detail (no price per m² for houses or flats).",
    "Cause and effect: there are only 11 provinces, and price growth and the valuation gap move together.",
    "Still to check: which valuation the 2022–25 price ratios use, when the new valuations (and the 20% rule) actually applied to family transfers, and the 2022 change of data source.")))
for (i in seq_along(list_cols)) {
  x = margin + (i - 1) * (w_col + 0.6)
  grid.rect(x=unit(x, "in"), y=unit(page_h - y0, "in"), width=unit(w_col, "in"), height=unit(0.06, "in"),
            just=c("left", "top"), gp=gpar(fill=list_cols[[i]]$col, col=NA))
  draw_text(list_cols[[i]]$head, x, y0 + 0.25, w_col, 21, col_ink, bold=T)
  y = draw_bullets(list_cols[[i]]$items, x, y0 + 0.85, w_col, size=17, gap=0.28, col_bullet=list_cols[[i]]$col)
  check_fit(y, 10)
}
draw_footer(10)

# 2.5 Backup --------------------------------------------------------------------
grid.newpage()
fill_page(col_ink)
accent_bar(0.9, 2.05, col_accent_light)
draw_text("Backup", 0.9, 2.3, 10, 44, "#F7F5F0", bold=T)
draw_bullets(c("12 · Family discount by category",
               "13 · Number of sales by category",
               "14 · Retiming: actual vs counterfactual",
               "15 · Provinces: family sales after the spike vs price growth",
               "16 · Provinces: family share vs valuation gap, within provinces"),
             0.9, 3.3, 10, size=18, gap=0.14, colour="#C9D1DE", col_bullet=col_accent_light)
draw_footer(11, dark=T)

slide_figure(12, "Backup · Prices",
  "While valuations were frozen, family sales drifted further below market prices",
  "f2a_discount_by_category.png",
  c("Family discount, All Denmark: 23–30% in 2012, **43–45%** in 2021, for houses and flats alike.",
    "Fell back to 26–32% in 2024–25, once the new valuations applied.",
    "A similar peak in 2005–06 (35–39%), at the height of the previous boom."),
  note="Which valuation DST divides by for 2022–25 sales is not yet confirmed.")

slide_figure(13, "Backup · Volumes",
  "Raw counts: free trade dwarfs family transfers",
  "f3c_sales_by_category.png",
  c("Estimated number of sales per year, All Denmark.",
    "Family transfers, 2023 → 2024 → 2025: flats 2,249 → 999 → 1,621; houses 5,335 → 4,229 → 5,008; cottages 4,383 → 2,110 → 2,339.",
    "Cottages had the sharpest 2023 spike of any category.",
    "Full table: output/tables/sales_by_category.csv."),
  note="DST changed data source between 2022Q1 and 2022Q2, which affects the estimated number of sales.",
  w_max=7.0)

slide_figure(14, "Backup · Timing",
  "Family transfers bunched in late 2023, then fell well below trend",
  "f8b_retiming_wide.png",
  c("All property: about **6,750** family transfers in 2023Q4, against about 4,050 expected. Only about **1,800** in 2024Q1.",
    paste("The 2024 shortfall (about **4,500** over four quarters) is larger than the 2023Q4 bunching",
          "(about **2,700**). Part is retiming; part may be a lasting fall."),
    paste("Over the whole run-up from 2022Q3 there is no net excess: family sales were below trend",
          "through 2022–23, like the whole market."),
    "For flats the trend already overpredicts from 2020, so the shortfall for flats is overstated."),
  note=paste("Expected = linear trend + quarter effects, fitted on 2015Q1–2022Q2 without the COVID quarters",
             "(2020Q2–2021Q4). The last four quarters are preliminary; DST changed data source in 2022Q2."))

slide_figure(15, "Backup · Provinces",
  "In 2024, family sales of flats fell most where prices had risen most",
  "f9c_provinces_post_vs_price_growth.png",
  c(paste("Each point is one of 11 provinces: family (orange) or free-trade (blue) sales in the four quarters",
          "after the spike, against the same quarters in the base years."),
    paste("Flats, 2024: family sales fell to **0.32×** their usual level in Byen København,",
          "but only to **0.77×** in Sydjylland (correlation −0.57). Free-trade flats did the opposite (+0.59)."),
    "Houses, 2024: family and free-trade sales both fell more where prices had risen, so the fall is not specific to family transfers.",
    "2006: after the previous boom, family sales of houses stayed high where prices had risen most."),
  note=paste("Price growth from DST’s price index (EJ67): 2012–23 and 2002–05.",
             "Points sized by share of national sales. 11 points per panel: patterns, not estimates."),
  w_max=7.0)

slide_figure(16, "Backup · Provinces",
  "Within a province, a wider valuation gap meant more family transfers, but only during the freeze",
  "f10b_provinces_share_vs_gap_within.png",
  c("Slide 8 again, with each province measured against its own average and the national level that year.",
    "Valuations frozen (2012–23): 10 pp more gap went with **+0.58 pp** family share for houses and **+0.53 pp** for flats.",
    "Before the freeze (1993–2011): no positive link (houses −0.33, flats −0.12).",
    "2024–25: two years only, too early to say."),
  note=paste("Gap = free-trade price ÷ valuation (EJEN88). Weighted by share of national sales.",
             "Standard errors clustered by province (11 clusters, rough): 0.09 for houses, 0.15 for flats."))

invisible(dev.off())
cat(paste0("Saved at: '", path_deck, "'\n"))
