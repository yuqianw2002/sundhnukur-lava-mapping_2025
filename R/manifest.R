# Writes outputs/manifest.json: what produced the outputs.
# Records the config, software versions, every input and output file with its
# size and MD5, and the headline result. Run by run_pipeline.R at the end.

file_record <- function(files) {
  files <- sort(files)
  setNames(lapply(files, function(f) list(bytes = file.size(f), md5 = unname(tools::md5sum(f)))), files)
}

write_manifest <- function(steps, path = paths$manifest) {
  inputs <- c(list.files(paths$data, pattern = "[.](tif|csv|geojson)$", full.names = TRUE),
              list.files(paths$s2, pattern = "[.]tif$", full.names = TRUE))
  outputs <- setdiff(list.files("outputs", recursive = TRUE, full.names = TRUE), path)
  best <- read.csv(file.path(paths$tables, "accuracy_best.csv"))
  top <- best[best$eruption == "July" & best$sensor != "Both", ][1, ]
  m <- list(
    project = "ENV751 final project: mapping the 2025 Sundhnúkur lava flows",
    generated_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    steps = steps,
    environment = list(R = paste(R.version$major, R.version$minor, sep = "."),
                       terra = as.character(packageVersion("terra")),
                       yaml = as.character(packageVersion("yaml"))),
    config = cfg,
    headline = list(best_single_map_July = paste(top$sensor, top$map, "at", top$threshold),
                    F1 = round(top$F1, 4)),
    inputs = file_record(inputs),
    outputs = file_record(outputs))
  jsonlite::write_json(m, path, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  invisible(m)
}
