# Shared setup: packages, config and file paths. Every script starts with
#   source("R/setup.R")
# and must be run from the reykjanes/ folder.

suppressPackageStartupMessages({
  library(terra)
  library(yaml)
})

if (!file.exists("config.yml") || !dir.exists("R")) {
  stop("Run this from the final_project/reykjanes/ folder (the one with config.yml).")
}

cfg <- yaml::read_yaml("config.yml")

paths <- list(
  data    = "data",
  s2      = "data/S2",
  maps    = "outputs/maps",
  tables  = "outputs/tables",
  figures = "outputs/figures",
  manifest = "outputs/manifest.json"
)
for (p in c(paths$maps, paths$tables, paths$figures)) dir.create(p, recursive = TRUE, showWarnings = FALSE)

s1_file <- function(pol, track) file.path(paths$data, sprintf("S1_%s_track%d_linear.tif", pol, track))
s2_file <- function(d) file.path(paths$s2, paste0("S2_", d, ".tif"))

for (f in list.files("R", pattern = "[.]R$", full.names = TRUE)) {
  if (basename(f) != "setup.R") source(f)
}
