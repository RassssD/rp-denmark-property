#===============================================================================
# ID:   run_all
# Desc: Runs the whole EJEN77/EJEN88 pipeline in order (about 30 seconds).
# Auth: Rasmus Duret
# Run:  Rscript run_all.R (from the repo root)
#===============================================================================

#===============================================================================
# 0. SETUP
#===============================================================================
list_scripts = c("01_import.R", "02_construct.R", "03_figures.R", "04_retiming.R", "05_checks.R",
                 "06_provinces_import.R", "07_provinces.R", "08_slides.R")

#===============================================================================
# 1. RUN
#===============================================================================
for (script in list_scripts) {
  cat("\n#### ", script, " ####\n", sep="")
  source(here::here("R", script), local=new.env())
}
