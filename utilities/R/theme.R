#===============================================================================
# Desc: Main ggplot theme for the project's figures
# Auth: Rasmus Duret
# Use:  source(here::here("utilities", "R", "theme.R"))
#       p + theme_plots()               horizontal gridlines (vertical bars)
#       p + theme_plots(grid="x")       vertical gridlines (horizontal bars)
#       Colours: scale_fill_rd() / scale_colour_rd() from theme_rd.R.
#===============================================================================

theme_plots = function(base_size=14, base_family="", grid="y") {
  th = ggplot2::theme_light(base_size=base_size, base_family=base_family) +
    ggplot2::theme(
      # Facets
      strip.background=element_rect(colour="grey40", fill=NA, linewidth=0.4),
      strip.text=element_text(colour="grey20", face="bold",
                              size=rel(0.9), margin=margin(b=4, t=2)),

      # Panel border
      panel.border=element_rect(colour="grey40", fill=NA, linewidth=0.4),
      panel.grid.minor=element_blank(),
      panel.grid.major=element_line(colour="grey92", linewidth=0.3),
      panel.spacing=unit(1.1, "lines"),

      # Ticks, axes
      axis.line=element_line(colour="grey40", linewidth=0.4),
      axis.ticks=element_line(colour="grey85", linewidth=0.3),
      axis.title=element_text(colour="grey20", size=rel(0.95)),
      axis.text=element_text(colour="grey35"),
      axis.title.x=element_text(margin=margin(t=8)),
      axis.title.y=element_text(margin=margin(r=8)),

      # Titles
      plot.title=element_text(face="bold", size=rel(1.15), margin=margin(b=4)),
      plot.subtitle=element_text(colour="grey30", margin=margin(b=10)),
      plot.caption=element_text(colour="grey45", size=rel(0.8), hjust=0),
      plot.title.position="plot",
      plot.caption.position="plot",

      # Legend
      legend.position="bottom",
      legend.title=element_text(size=rel(0.9)),
      legend.key=element_blank(),
      legend.background=element_blank(),
      legend.margin=margin(t=0)
    )

  if (grid == "y")    th = th + theme(panel.grid.major.x=element_blank())
  if (grid == "x")    th = th + theme(panel.grid.major.y=element_blank())
  if (grid == "none") th = th + theme(panel.grid.major=element_blank())
  th
}
