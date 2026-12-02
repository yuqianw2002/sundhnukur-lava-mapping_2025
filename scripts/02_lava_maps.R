# Maps the April and July 2025 Sundhnúkur lava flows with Sentinel-1 radar and
# Sentinel-2 optical, then checks every map against the official lava outlines.
# Run from reykjanes/ after 01_download_data.R:  Rscript scripts/02_lava_maps.R
#
# Outputs
#   outputs/maps/*.tif                     change layers and lava maps
#   outputs/tables/accuracy_all.csv        every map at every threshold
#   outputs/tables/accuracy_best.csv       best threshold (highest F1) of each map
#   outputs/tables/recall_by_ground.csv    lava found on older lava vs. other ground
#   outputs/tables/dates_used.csv          which images went into each map

source("R/setup.R")

# ---- Reference data ----
outl <- vect(cfg$outlines$file)
grid <- rast(s1_file("VH", cfg$radar$tracks[[1]]))[[1]]
to_grid <- function(fid) rasterize(outl[outl$fid %in% fid], grid, background = 0)
ref <- list(April = to_grid(cfg$outlines$fid$April), July = to_grid(cfg$outlines$fid$July))
old_lava <- to_grid(unlist(cfg$outlines$fid$older))

land <- rast(file.path(paths$data, "terrain.tif"))$elevation > cfg$study_area$sea_max_elevation_m
land <- classify(land, cbind(0, NA))   # 1 = land, NA = sea

s1_dates <- read.csv(file.path(paths$data, "S1_dates.csv"))
eruptions <- names(cfg$eruptions)
used <- list()

# ---- Sentinel-1 change maps ----
radar <- list()
for (e in eruptions) {
  E <- cfg$eruptions[[e]]
  per_track <- list()
  for (i in seq_along(cfg$radar$tracks)) {
    trk <- cfg$radar$tracks[[i]]
    d <- s1_dates$date[s1_dates$track == trk]
    b <- dates_in(d, unlist(E$radar_before)); a <- dates_in(d, unlist(E$radar_after))
    used[[length(used) + 1]] <- data.frame(eruption = e, sensor = "Sentinel-1",
      what = paste("track", trk), before = paste(b, collapse = " "), after = paste(a, collapse = " "))
    per_track[[i]] <- radar_change(rast(s1_file("VV", trk)), rast(s1_file("VH", trk)),
                                   b, a, land, cfg$radar$focal_window)
  }
  for (pol in c("VV", "VH", "VH/VV")) {
    for (i in seq_along(per_track))
      radar[[paste(e, pol, cfg$radar$track_labels[[i]], sep = "|")]] <- per_track[[i]][[pol]]
    radar[[paste(e, pol, "both tracks", sep = "|")]] <-
      Reduce(`+`, lapply(per_track, `[[`, pol)) / length(per_track)
  }
}

# ---- Sentinel-2 ----
s2   <- function(d) rast(s2_file(d))
ok   <- function(d) usable(s2(d)$SCL, unlist(cfg$optical$unusable_scl))
bands <- unlist(cfg$optical$darkening_bands)

optical <- list()
for (e in eruptions) {
  E <- cfg$eruptions[[e]]
  optical[[e]] <- darkening(s2(E$optical_before), s2(E$optical_after), bands,
                            ok(E$optical_before), ok(E$optical_after), land)
  used[[length(used) + 1]] <- data.frame(eruption = e, sensor = "Sentinel-2",
    what = "darkening", before = E$optical_before, after = E$optical_after)
}

hot <- list()
for (e in eruptions) {
  hd <- unlist(cfg$eruptions[[e]]$hot_spot_dates)
  if (!length(hd)) next
  hot[[e]] <- max(rast(lapply(hd, function(d) hot_map(s2(d), ok(d), land))))  # hot on any image
  used[[length(used) + 1]] <- data.frame(eruption = e, sensor = "Sentinel-2",
    what = "hot spots", before = "", after = paste(hd, collapse = " "))
}

combined <- function(e, tr, to) radar[[paste(e, "VH", "both tracks", sep = "|")]] > tr | optical[[e]] > to

# ---- Accuracy ----
rows <- list()
add <- function(e, sensor, map, thr, pred) {
  rows[[length(rows) + 1]] <<- cbind(eruption = e, sensor = sensor, map = map,
                                     threshold = as.character(thr), score(pred, ref[[e]]))
}
for (k in names(radar)) {
  p <- strsplit(k, "|", fixed = TRUE)[[1]]
  for (t in unlist(cfg$radar$thresholds_db)) add(p[1], "Sentinel-1", paste(p[2], p[3], sep = ", "), t, radar[[k]] > t)
}
for (e in names(optical))
  for (t in unlist(cfg$optical$thresholds)) add(e, "Sentinel-2", "before/after darkening", t, optical[[e]] > t)
for (e in names(hot)) add(e, "Sentinel-2", "hot spots", 0, hot[[e]])
for (e in eruptions)
  for (tr in unlist(cfg$combined$radar_thresholds_db)) for (to in unlist(cfg$combined$optical_thresholds))
    add(e, "Both", "radar VH or optical darkening", paste(tr, "/", to), combined(e, tr, to))

acc <- do.call(rbind, rows)
write.csv(acc, file.path(paths$tables, "accuracy_all.csv"), row.names = FALSE)
best <- pick_best(acc)
write.csv(best, file.path(paths$tables, "accuracy_best.csv"), row.names = FALSE)
write.csv(do.call(rbind, used), file.path(paths$tables, "dates_used.csv"), row.names = FALSE)

# ---- Best map of each kind: recall by ground type, and save the map ----
best_map <- function(b) {
  if (b$sensor == "Both") {
    t2 <- as.numeric(strsplit(b$threshold, " / ")[[1]]); combined(b$eruption, t2[1], t2[2])
  } else if (b$sensor == "Sentinel-1") {
    p <- strsplit(b$map, ", ")[[1]]
    radar[[paste(b$eruption, p[1], p[2], sep = "|")]] > as.numeric(b$threshold)
  } else if (b$map == "hot spots") hot[[b$eruption]]
  else optical[[b$eruption]] > as.numeric(b$threshold)
}
keep <- c("VH, both tracks", "VV, both tracks", "VH/VV, both tracks", "before/after darkening",
          "hot spots", "radar VH or optical darkening")
g <- list()
for (i in seq_len(nrow(best))) {
  b <- best[i, ]; pred <- best_map(b)
  g[[i]] <- cbind(b[, c("eruption", "sensor", "map", "threshold")],
                  t(recall_by_ground(pred, ref[[b$eruption]], old_lava)))
  if (b$map %in% keep)
    writeRaster(pred, file.path(paths$maps, sprintf("lava_%s_%s.tif", b$eruption,
                gsub("[^A-Za-z0-9]+", "_", paste(b$sensor, b$map)))), overwrite = TRUE)
}
write.csv(do.call(rbind, g), file.path(paths$tables, "recall_by_ground.csv"), row.names = FALSE)

writeRaster(rast(c(lapply(setNames(eruptions, paste0(eruptions, "_VH")),
                          function(e) radar[[paste(e, "VH", "both tracks", sep = "|")]]),
                   setNames(optical, paste0(names(optical), "_S2")))),
            file.path(paths$maps, "change_layers.tif"), overwrite = TRUE)

options(width = 200)
print(best[, c("eruption", "sensor", "map", "threshold", "precision", "recall", "F1")],
      row.names = FALSE, digits = 2)
for (e in eruptions)
  cat(sprintf("Share of the %s outline on older lava: %.2f\n", e,
              global(ref[[e]] * old_lava, sum)[1, 1] / global(ref[[e]], sum)[1, 1]))
