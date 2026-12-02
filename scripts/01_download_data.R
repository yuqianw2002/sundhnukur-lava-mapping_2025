# Final project: mapping the 2025 Sundhnúkur lava flows, Reykjanes, Iceland
# Downloads every input clipped to the study area on one 10 m UTM 27N grid.
# Run from the reykjanes folder:
#   Rscript scripts/01_download_data.R            everything (about 10-20 minutes)
#   Rscript scripts/01_download_data.R outlines   only the official lava outlines
# No accounts are needed. Settings are in config.yml.

source("R/setup.R")
library(rstac)
library(sf)

out <- paths$data
dir.create(out, showWarnings = FALSE)
args <- commandArgs(trailingOnly = TRUE)

# ---- Official lava outlines (Icelandic Institute of Natural History WFS) ----
download_outlines <- function() {
  url <- paste0(cfg$outlines$wfs, "?service=WFS&version=2.0.0&request=GetFeature",
                "&typeNames=", cfg$outlines$layer,
                "&outputFormat=application/json&srsName=", cfg$study_area$crs)
  download.file(url, cfg$outlines$file, mode = "wb", quiet = TRUE)
  v <- vect(cfg$outlines$file)
  need <- unlist(cfg$outlines$fid)
  if (!all(need %in% v$fid)) stop("Outline records missing: ", paste(setdiff(need, v$fid), collapse = ", "))
  message("Outlines: ", nrow(v), " eruptions saved to ", cfg$outlines$file)
}
download_outlines()
if (identical(args, "outlines")) quit(save = "no")

# ---- Study area and target grid ----
# Sundhnúkur crater row, Grindavík, Svartsengi and the Blue Lagoon.
bbox <- setNames(unlist(cfg$study_area$bbox), c("xmin", "ymin", "xmax", "ymax"))
crs_utm <- cfg$study_area$crs
res_m <- cfg$study_area$res_m

# 2025 eruptions: 1-2 April and 16 July - about 5 August.
period <- cfg$study_area$period

aoi <- st_transform(st_as_sfc(st_bbox(bbox, crs = 4326)), crs_utm)
te <- round(st_bbox(aoi) / res_m) * res_m  # snap extent to the grid
st_write(st_as_sf(aoi), file.path(out, "study_area.geojson"),
         delete_dsn = TRUE, quiet = TRUE)

# Warp one or more GDAL-readable sources onto the target grid. Several sources
# are mosaicked. GDAL reads only the window it needs, so whole scenes are never downloaded.
warp <- function(src, dst, method = "bilinear", res = res_m) {
  sf::gdal_utils("warp", src, dst, options = c(
    "-t_srs", crs_utm,
    "-te", te[["xmin"]], te[["ymin"]], te[["xmax"]], te[["ymax"]],
    "-tr", res, res, "-r", method,
    "-ot", "Float32", "-dstnodata", "-9999",
    "-co", "COMPRESS=DEFLATE", "-overwrite"
  ))
  rast(dst)
}
vsi <- function(href) paste0("/vsicurl/", href)

Sys.setenv(GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR")

pc <- stac("https://planetarycomputer.microsoft.com/api/stac/v1")
search <- function(collection, datetime = NULL) {
  s <- stac_search(pc, collections = collection, bbox = unname(bbox),
                   datetime = datetime, limit = 200)
  items_sign(items_fetch(post_request(s)), sign_planetary_computer())
}
tmp <- file.path(out, "tmp")
dir.create(tmp, showWarnings = FALSE)

# ---- Sentinel-1 RTC (gamma0, linear power), one layer per date and track ----
# Tracks 16 (ascending) and 155 (descending) see the slopes from opposite sides,
# so they are kept in separate files. Frames from the same pass are mosaicked.
it <- search("sentinel-1-rtc", period)
s1 <- data.frame(
  date = as.Date(substr(sapply(it$features, function(f) f$properties$datetime), 1, 10)),
  platform = toupper(sapply(it$features, function(f) f$properties$platform)),
  orbit = sapply(it$features, function(f) f$properties[["sat:orbit_state"]]),
  track = sapply(it$features, function(f) f$properties[["sat:relative_orbit"]]))
s1$id <- seq_len(nrow(s1))
passes <- unique(s1[, c("date", "platform", "orbit", "track")])
passes <- passes[order(passes$track, passes$date), ]
# Keep tracks with a real time series; occasional extra passes are dropped.
passes <- passes[passes$track %in% names(which(table(passes$track) >= 5)), ]
write.csv(passes, file.path(out, "S1_dates.csv"), row.names = FALSE)

for (trk in unique(passes$track)) {
  p <- passes[passes$track == trk, ]
  for (pol in c("vv", "vh")) {
    layers <- lapply(seq_len(nrow(p)), function(i) {
      ids <- s1$id[s1$date == p$date[i] & s1$track == trk]
      message("Sentinel-1 track ", trk, " ", p$date[i], " ", pol)
      hrefs <- sapply(it$features[ids], function(f) vsi(f$assets[[pol]]$href))
      warp(hrefs, file.path(tmp, paste0(pol, "_", trk, "_", p$date[i], ".tif")))
    })
    r <- rast(layers)
    r[r <= 0] <- NA
    names(r) <- as.character(p$date)
    writeRaster(r, file.path(out, paste0("S1_", toupper(pol), "_track", trk, "_linear.tif")),
                overwrite = TRUE)
  }
}

# ---- Sentinel-2 L2A: every fairly clear scene, as surface reflectance ----
# SWIR bands (B11, B12) pick up hot, active lava; B8A, B04, B03, B02 for true and
# false color. Baseline 04.00+ scenes carry a +1000 DN offset, removed here.
dir.create(file.path(out, "S2"), showWarnings = FALSE)
s2 <- search("sentinel-2-l2a", period)
s2$features <- Filter(function(f) f$properties[["eo:cloud_cover"]] < 40, s2$features)
bands <- c("B02", "B03", "B04", "B8A", "B11", "B12")
s2_list <- list()
for (i in seq_along(s2$features)) {
  f <- s2$features[[i]]
  d <- substr(f$properties$datetime, 1, 10)
  tile <- f$properties[["s2:mgrs_tile"]]
  scl <- warp(vsi(f$assets$SCL$href), file.path(tmp, paste0("s2_", i, "_SCL.tif")), "near")
  clear <- global(scl %in% c(4, 5, 6, 7), "mean", na.rm = TRUE)[[1]]
  # Skip scenes that are mostly cloud or off the tile edge, and keep only the
  # clearest scene per date (the area falls on two tiles, and some dates are reprocessed).
  done <- do.call(rbind, s2_list)
  if (clear < 0.3 || (!is.null(done) && any(done$date == d & done$clear_frac >= clear))) next
  message("Sentinel-2 ", d, " ", tile, " clear ", round(clear, 2))
  off <- if (as.numeric(f$properties[["s2:processing_baseline"]]) >= 4) 1000 else 0
  refl <- rast(lapply(bands, function(b)
    (warp(vsi(f$assets[[b]]$href), file.path(tmp, paste0("s2_", i, "_", b, ".tif"))) - off) / 10000))
  r <- c(refl, scl)
  names(r) <- c(bands, "SCL")
  fn <- paste0("S2_", d, ".tif")
  writeRaster(r, file.path(out, "S2", fn), overwrite = TRUE)
  s2_list[[d]] <- data.frame(date = d, tile = tile, file = fn,
                             cloud_cover = round(f$properties[["eo:cloud_cover"]], 1),
                             clear_frac = round(clear, 2))
}
s2_scenes <- do.call(rbind, s2_list)
write.csv(s2_scenes[order(s2_scenes$date), ], file.path(out, "S2_scenes.csv"), row.names = FALSE)

# ---- Terrain from the Copernicus 30 m DEM (pre-2025 surface) ----
dem_items <- search("cop-dem-glo-30")
dem <- warp(sapply(dem_items$features, function(f) vsi(f$assets$data$href)),
            file.path(tmp, "dem.tif"))
terrain_r <- c(dem, terrain(dem, c("slope", "aspect"), unit = "degrees"))
names(terrain_r) <- c("elevation", "slope", "aspect")
writeRaster(terrain_r, file.path(out, "terrain.tif"), overwrite = TRUE)

unlink(tmp, recursive = TRUE)
message("Done. Files in ", normalizePath(out))
print(list.files(out, recursive = TRUE))
