#===============================================================================
# Desc: Shared helper functions for R figures (any folder in the repo)
# Auth: Rasmus Duret
# Use:  source(here::here("utilities", "R", "helpers.R"))
#       All sizes are in mm.
#===============================================================================

# Output graph saver ===========================================================
# Saves p as <path_output>/<id_code>_<name>.<ext>, once per device. PNG by
# default (works in Typst, HTML and markdown); add "pdf" for a vector copy.
# id_code is optional: no prefix if it is NULL or not set globally.
save_graph = function(p, name,
                      path_output = get("path_output", envir=globalenv()),
                      id_code = get0("id_code", envir=globalenv(), ifnotfound=NULL),
                      width=300, height=200,
                      device="png", dpi=300) {
  stem = if (is.null(id_code)) name else paste0(id_code, "_", name)

  for (dev in device) {
    filename = file.path(path_output, paste0(stem, ".", dev))
    ggplot2::ggsave(filename=filename, plot=p,
                    width=width, height=height, units="mm",
                    device = if (dev == "pdf") grDevices::cairo_pdf else dev,
                    dpi=dpi, bg="white")
    cat(paste0("Saved at: '", filename, "'\n"))
  }
  invisible(filename)
}


# ggplot size drawer ===========================================================
# Previews a plot at its final size (x_mm by y_mm) on a grey background, so
# text sizes in the RStudio pane match the saved file.
draw_acc = function(plot, x_mm = 100, y_mm = 100) {
  grid::grid.newpage()
  grid::rectGrob(gp=grid::gpar(fill="grey")) |>
    grid::grid.draw()

  grid::viewport(width=ggplot2::unit(x_mm, "mm"),
                 height=ggplot2::unit(y_mm, "mm")) |>
    grid::pushViewport()

  ggplot2::ggplot_build(plot) |>
    ggplot2::ggplot_gtable() |>
    grid::grid.draw()
}


# ODS sheet reader =============================================================
# Reads one sheet of an .ods file (LibreOffice/gov.uk tables) into a character
# matrix, without readODS: an .ods is a zip holding content.xml. Repeated
# empty cells are capped, so trailing filler doesn't blow up the width.
read_ods_sheet = function(path, sheet, max_repeat=50) {
  dir_tmp = tempfile()
  dir.create(dir_tmp)
  on.exit(unlink(dir_tmp, recursive=T))
  utils::unzip(path, files="content.xml", exdir=dir_tmp)

  doc = xml2::read_xml(file.path(dir_tmp, "content.xml"))
  ns = xml2::xml_ns(doc)
  tbl = xml2::xml_find_first(doc, sprintf("//table:table[@table:name='%s']", sheet), ns)
  if (inherits(tbl, "xml_missing")) stop("No sheet '", sheet, "' in ", path)

  rows = xml2::xml_find_all(tbl, ".//table:table-row", ns)
  list_rows = lapply(rows, function(r) {
    cells = xml2::xml_find_all(r, "./table:table-cell|./table:covered-table-cell", ns)
    unlist(lapply(cells, function(cl) {
      txt = paste(xml2::xml_text(xml2::xml_find_all(cl, "./text:p", ns)), collapse=" ")
      n = as.integer(xml2::xml_attr(cl, "table:number-columns-repeated", ns))
      n = if (is.na(n)) 1L else if (txt == "") min(n, max_repeat) else n
      rep(txt, n)
    }))
  })
  n_col = max(lengths(list_rows))
  do.call(rbind, lapply(list_rows, function(x) c(x, rep("", n_col - length(x)))))
}
