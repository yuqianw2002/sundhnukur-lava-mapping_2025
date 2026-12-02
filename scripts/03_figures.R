# Makes every figure. Run from reykjanes/ after 02_lava_maps.R:  Rscript scripts/03_figures.R
#
# Slide figures (presentation):
#   truecolor_*, swir_*                 Sentinel-2 pictures
#   radar_VH_before/after/change_July   Sentinel-1 VH, track 16, around the July eruption
# Result figures (report):
#   result_maps_July / _April           found / missed / false alarm maps
#   result_recall_by_ground             lava found on older lava vs. other ground
#   result_F1_polarization              F1 of VV, VH and VH/VV per track

source("R/setup.R")

fig     <- function(name) file.path(paths$figures, paste0(name, ".png"))
fig_map <- function(name) file.path(paths$maps, paste0(name, ".tif"))
day     <- function(d) sub("^0", "", format(as.Date(d), "%d %b"))   # "9 Aug"

# ======================= Slide figures =======================

# Open the Sentinel-2 file for one date (bands B02, B03, B04, B8A, B11, B12, SCL)
s2 <- function(d) rast(s2_file(d))

# Turn three bands into a PNG picture
#   x    = three bands in red, green, blue order
#   fn   = output file name
#   maxv = reflectance that becomes full brightness
save_rgb <- function(x, fn, maxv) {
  x <- clamp(x / maxv, 0, 1)^0.8 * 255   # stretch to 0-1, brighten a bit, scale to 0-255
  png(fn, ncol(x), nrow(x))              # one PNG pixel per 10 m pixel
  par(mar = c(0, 0, 0, 0))               # no white border
  plotRGB(x, axes = FALSE, mar = 0, maxcell = Inf)
  dev.off()
}


# True color before the July eruption: red = B04, green = B03, blue = B02
d <- cfg$figures$slide_truecolor; r <- s2(d)
save_rgb(c(r$B04, r$B03, r$B02), fig(paste0("truecolor_", d)), 0.18)

# SWIR false color, during (27 July) and after (13 August): red = B12, green = B8A, blue = B04
for (d in unlist(cfg$figures$slide_swir)) {
  r <- s2(d)
  save_rgb(c(r$B12, r$B8A, r$B04), fig(paste0("swir_", d)), 0.4)
}

# ---- Radar (Sentinel-1 VH, ascending track 16) around the July 2025 eruption ----
# Eruption: 16 Jul - early Aug 2025. Before = 4 passes 22 Jun-10 Jul, after = 4 passes 9-27 Aug.
vh <- rast(s1_file("VH", 16))                     # one layer per date, linear units
before <- mean(vh[[unlist(cfg$figures$slide_radar_before)]], na.rm = TRUE)
after  <- mean(vh[[unlist(cfg$figures$slide_radar_after)]], na.rm = TRUE)
sea <- rast(file.path(paths$data, "terrain.tif"))$elevation <= cfg$study_area$sea_max_elevation_m

# Grayscale VH image (dB), -26 dB = black, -6 dB = white
save_grey <- function(x, fn, lo, hi) {
  v <- clamp((db(x) - lo) / (hi - lo), 0, 1) * 255
  png(fn, ncol(x), nrow(x)); par(mar = c(0, 0, 0, 0))
  plotRGB(c(v, v, v), axes = FALSE, mar = 0, maxcell = Inf); dev.off()
}
save_grey(before, fig("radar_VH_before_July"), -26, -6)
save_grey(after,  fig("radar_VH_after_July"),  -26, -6)

# Log-ratio change map (dB): 0 = no change
chg <- mask(db(after / before), sea, maskvalues = 1)
chg <- chg - global(chg, median, na.rm = TRUE)[1, 1]   # remove the overall shift between dates
chg <- focal(chg, w = 5, fun = mean, na.rm = TRUE)      # 5x5 smoothing to calm the speckle
chg <- mask(chg, sea, maskvalues = 1)

# Colors: blue = weaker signal, neutral = little change, red = stronger; sea = dark gray
pal  <- colorRampPalette(c("#1F4466", "#2B5C8A", "#ECE9E3", "#ECE9E3", "#ECE9E3", "#E0562B", "#8E2A0E"))(255)
v    <- clamp(chg, -3, 3)
cols <- pal[round((values(v) + 3) / 6 * 254) + 1]
cols[is.na(cols)] <- "#4C4A52"
out <- rast(nrows = nrow(v), ncols = ncol(v), nlyrs = 3, ext = ext(v), crs = crs(v))
values(out) <- t(col2rgb(cols))
png(fig("radar_VH_change_July"), ncol(v), nrow(v)); par(mar = c(0, 0, 0, 0))
plotRGB(out, axes = FALSE, mar = 0, maxcell = Inf); dev.off()

# ======================= Result figures =======================

ink   <- "#1F1F1F"; soft <- "#6B6B6B"
found <- "#C8471B"   # lava orange: correctly mapped new lava
miss  <- "#BDBDBD"   # gray: new lava the map missed
false <- "#2B6CB0"   # blue: mapped as lava but outside the outline

outl <- vect(cfg$outlines$file)
grid <- rast(file.path(paths$maps, "change_layers.tif"))[[1]]
fid  <- list(April = cfg$outlines$fid$April, July = cfg$outlines$fid$July)
ref  <- lapply(fid, function(f) rasterize(outl[outl$fid == f], grid, background = 0))
land <- rast(file.path(paths$data, "terrain.tif"))$elevation > cfg$study_area$sea_max_elevation_m

# Light gray background: Sentinel-2 NIR before each eruption, faded
bg_img <- function(d) {
  b <- rast(s2_file(d))$B8A
  clamp(b / 0.35, 0, 1)
}

# 1 = found, 2 = missed, 3 = false alarm, NA = correct non-lava
outcome <- function(pred, r) {
  o <- ifel(pred == 1 & r == 1, 1, ifel(pred == 0 & r == 1, 2, ifel(pred == 1 & r == 0, 3, NA)))
  mask(o, land, maskvalues = 0)
}

map_panel <- function(pred, eruption, title, sub, e, bg, f1) {
  o <- crop(outcome(pred, ref[[eruption]]), e)
  plot(crop(bg, e), col = gray.colors(50, 0.72, 0.98), legend = FALSE, axes = FALSE,
       mar = c(0.5, 0.5, 4, 0.5), maxcell = Inf)
  plot(o, col = c(found, miss, false), breaks = c(0.5, 1.5, 2.5, 3.5), add = TRUE,
       legend = FALSE, maxcell = Inf)
  lines(crop(outl[outl$fid == fid[[eruption]]], e), col = ink, lwd = 0.8)
  # F1 is for the whole study area (accuracy_best.csv), not just this crop
  mtext(title, side = 3, line = 2.2, adj = 0, cex = 1.05, font = 2, col = ink)
  mtext(sprintf("%s   F1 = %.2f", sub, f1), side = 3, line = 0.8, adj = 0, cex = 0.8, col = soft)
}

key <- function() {
  par(mar = c(0, 0, 0, 0)); plot.new()
  x <- c(0.02, 0.30, 0.56, 0.84)
  rect(x[1], 0.35, x[1] + 0.03, 0.65, col = found, border = NA)
  text(x[1] + 0.04, 0.5, "Found: new lava mapped", adj = 0, col = ink, cex = 0.9)
  rect(x[2], 0.35, x[2] + 0.03, 0.65, col = miss, border = NA)
  text(x[2] + 0.04, 0.5, "Missed: new lava not mapped", adj = 0, col = ink, cex = 0.9)
  rect(x[3], 0.35, x[3] + 0.03, 0.65, col = false, border = NA)
  text(x[3] + 0.04, 0.5, "False alarm: mapped, not lava", adj = 0, col = ink, cex = 0.9)
  segments(x[4], 0.5, x[4] + 0.03, 0.5, col = ink, lwd = 1)
  text(x[4] + 0.04, 0.5, "Official outline", adj = 0, col = ink, cex = 0.9)
}

best <- read.csv(file.path(paths$tables, "accuracy_best.csv"))
thr <- function(e, m) best$threshold[best$eruption == e & best$map == m]
f1  <- function(e, m) best$F1[best$eruption == e & best$map == m]

# ---- July maps ----
e_july <- ext(unlist(cfg$figures$crop_July))
bgJ <- bg_img(cfg$eruptions$July$optical_before)
mJ <- list(
  list(rast(fig_map("lava_July_Sentinel_1_VH_both_tracks")), "Radar VH",
       paste0("Sentinel-1, both tracks, > ", thr("July", "VH, both tracks"), " dB")),
  list(rast(fig_map("lava_July_Sentinel_2_before_after_darkening")), "Optical darkening",
       paste("Sentinel-2,", day(cfg$eruptions$July$optical_before), "vs.", day(cfg$eruptions$July$optical_after))),
  list(rast(fig_map("lava_July_Sentinel_2_hot_spots")), "Optical hot spots",
       paste("Sentinel-2,", paste(sapply(cfg$eruptions$July$hot_spot_dates, day), collapse = " + "))),
  list(rast(fig_map("lava_July_Both_radar_VH_or_optical_darkening")), "Radar or optical",
       "VH or darkening"))

png(fig("result_maps_July"), 2400, 900, res = 200, bg = "white")
layout(rbind(1:4, 5), heights = c(1, 0.12))
kJ <- c("VH, both tracks", "before/after darkening", "hot spots", "radar VH or optical darkening")
for (i in seq_along(mJ)) map_panel(mJ[[i]][[1]], "July", mJ[[i]][[2]], mJ[[i]][[3]], e_july, bgJ, f1("July", kJ[i]))
key()
dev.off()

# ---- April maps ----
e_apr <- ext(unlist(cfg$figures$crop_April))
bgA <- bg_img(cfg$eruptions$April$optical_after)
mA <- list(
  list(rast(fig_map("lava_April_Sentinel_1_VH_both_tracks")), "Radar VH",
       paste0("Sentinel-1, both tracks, > ", thr("April", "VH, both tracks"), " dB")),
  list(rast(fig_map("lava_April_Sentinel_2_before_after_darkening")), "Optical darkening",
       paste("Sentinel-2,", day(cfg$eruptions$April$optical_before), "vs.", day(cfg$eruptions$April$optical_after))),
  list(rast(fig_map("lava_April_Both_radar_VH_or_optical_darkening")), "Radar or optical",
       "VH or darkening"))
png(fig("result_maps_April"), 2000, 950, res = 200, bg = "white")
layout(rbind(1:3, 4), heights = c(1, 0.13))
kA <- c("VH, both tracks", "before/after darkening", "radar VH or optical darkening")
for (i in seq_along(mA)) map_panel(mA[[i]][[1]], "April", mA[[i]][[2]], mA[[i]][[3]], e_apr, bgA, f1("April", kA[i]))
key()
dev.off()

# ---- Recall by ground type, July ----
g <- read.csv(file.path(paths$tables, "recall_by_ground.csv"))
g <- g[g$eruption == "July" & g$map %in% c("VH, both tracks", "before/after darkening",
                                         "hot spots", "radar VH or optical darkening"), ]
g$label <- c("VH, both tracks" = "Radar VH", "before/after darkening" = "Optical darkening",
             "hot spots" = "Optical hot spots",
             "radar VH or optical darkening" = "Radar or optical")[g$map]
g <- g[match(c("Radar VH", "Optical darkening", "Optical hot spots", "Radar or optical"), g$label), ]

png(fig("result_recall_by_ground"), 1800, 1000, res = 200, bg = "white")
par(mfrow = c(1, 2), mar = c(3, 9, 4, 2), oma = c(0, 0, 1.5, 0))
for (k in c("on_old_lava", "on_other_ground")) {
  v <- 100 * g[[k]]; y <- rev(seq_along(v))
  plot(NA, xlim = c(0, 112), ylim = c(0.5, length(v) + 0.5), axes = FALSE, xlab = "", ylab = "")
  abline(v = seq(0, 100, 25), col = "#EAEAEA")
  rect(0, y - 0.3, v, y + 0.3, col = ifelse(g$label == "Radar VH", found, "#8C8C8C"), border = NA)
  text(v + 2, y, sprintf("%.0f%%", v), adj = 0, col = ink, cex = 0.9)
  axis(2, at = y, labels = g$label, las = 1, tick = FALSE, col.axis = ink, cex.axis = 0.95)
  axis(1, at = seq(0, 100, 25), labels = paste0(seq(0, 100, 25), "%"), col = NA, col.ticks = NA,
       col.axis = soft, cex.axis = 0.8)
  mtext(ifelse(k == "on_old_lava", "New lava on top of 2023-24 lava (60%)",
               "New lava on other ground (40%)"), side = 3, line = 0.8, adj = 0, font = 2, col = ink)
}
mtext("Only radar finds new lava on top of older lava", outer = TRUE, side = 3, adj = 0.02,
      line = 0, cex = 1.15, font = 2, col = ink)
dev.off()

# ---- F1 by polarization and track ----
a <- read.csv(file.path(paths$tables, "accuracy_best.csv"))
a <- a[a$sensor == "Sentinel-1", ]
a$pol <- sub(",.*", "", a$map); a$trk <- sub(".*, ", "", a$map)
pols <- c("VV", "VH", "VH/VV"); trks <- c("track 16 (asc)", "track 155 (desc)", "both tracks")

png(fig("result_F1_polarization"), 1800, 900, res = 200, bg = "white")
par(mfrow = c(1, 2), mar = c(4, 5, 3.5, 1), oma = c(0, 0, 1.5, 0))
for (e in c("July", "April")) {
  plot(NA, xlim = c(0.6, 3.4), ylim = c(0, 0.6), axes = FALSE, xlab = "", ylab = "")
  abline(h = seq(0, 0.6, 0.2), col = "#EAEAEA")
  for (j in seq_along(trks)) {
    v <- sapply(pols, function(p) a$F1[a$eruption == e & a$pol == p & a$trk == trks[j]])
    col <- if (trks[j] == "both tracks") found else c("#9A9A9A", "#5E5E5E")[j]
    lines(1:3, v, col = col, lwd = 2); points(1:3, v, pch = 19, col = col, cex = 1.2)
    if (e == "July") text(3.08, v[3], trks[j], adj = 0, col = ink, cex = 0.75, xpd = NA)
  }
  axis(1, at = 1:3, labels = pols, tick = FALSE, col.axis = ink)
  axis(2, at = seq(0, 0.6, 0.2), las = 1, col = NA, col.axis = soft, cex.axis = 0.8)
  mtext(ifelse(e == "July", "July flow (3.4 km²)", "April flow (0.2 km²)"),
        side = 3, line = 0.8, adj = 0, font = 2, col = ink)
  mtext("F1", side = 2, line = 3, col = soft, cex = 0.8)
}
mtext("VH maps the July lava best; nothing maps the small April flow well", outer = TRUE,
      side = 3, adj = 0.02, line = 0, cex = 1.1, font = 2, col = ink)
dev.off()
