# Runs the whole analysis after the data are downloaded:
#   Rscript run_pipeline.R            tests, maps, figures, verification, manifest (~1 minute)
#   Rscript run_pipeline.R download   also downloads all data first (adds 10-20 minutes)
# In RStudio: open sundhnukur-lava-mapping.Rproj, open this file and click Source.
# Stops at the first failing step.

args <- commandArgs(trailingOnly = TRUE)
steps <- c(
  if ("download" %in% args) "scripts/01_download_data.R",
  "tests/testthat.R",
  "scripts/02_lava_maps.R",
  "scripts/03_figures.R",
  "scripts/verify_outputs.R")

Sys.setenv(LANG = "en_US.UTF-8")   # the outline names have Icelandic characters
rscript <- file.path(R.home("bin"), "Rscript")
for (s in steps) {
  cat("\n==== ", s, " ====\n", sep = "")
  t0 <- Sys.time()
  status <- system2(rscript, s)
  cat(sprintf("---- %s: %s in %.0f s\n", s, if (status == 0) "done" else "FAILED",
              as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  if (status != 0) {
    # In RStudio show an error; from the terminal exit with the step's status
    if (interactive()) stop(s, " failed. See the messages above.") else quit(save = "no", status = status)
  }
}

source("R/setup.R")
write_manifest(steps)
cat("\nAll steps passed. Manifest:", paths$manifest, "\n")
