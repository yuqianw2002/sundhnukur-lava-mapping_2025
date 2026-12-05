# Teaching figures: what the data looks like after each processing step,
# for the July 2025 flow. Not needed for the results; run when you want to see
# the steps:  Rscript scripts/04_explain_steps.R
#   outputs/figures/steps_1_radar.png
#   outputs/figures/steps_2_optical.png
#   outputs/figures/steps_3_hotspots.png

source("R/setup.R")
fig <- function(name) file.path(paths$figures, paste0(name, ".png"))

E    <- cfg$eruptions$July
crop_e <- ext(unlist(cfg$figures$crop_July))
outl <- vect(cfg$outlines$file)
flow <- outl[outl$fid == cfg$outlines$fid$July]
grid <- rast(s1_file("VH", 16))[[1]]
ref  <- rasterize(flow, grid, background = 0)
land <- classify(rast(file.path(paths$data, "terrain.tif"))$elevation > cfg$study_area$sea_max_elevation_m, cbind(0, NA))
best <- read.csv(file.path(paths$tables, "accuracy_best.csv"))
thr  <- function(m) as.numeric(best$threshold[best$eruption == "July" & best$map == m])

ink <- "#1F1F1F"; soft <- "#6B6B6B"
found <- "#C8471B"; miss <- "#BDBDBD"; false <- "#2B6CB0"
grey  <- gray.colors(100, 0, 1)
div   <- colorRampPalette(c("#1F4466", "#2B5C8A", "#F2F0EC", "#E0562B", "#8E2A0E"))(101)
seq_o <- colorRampPalette(c("#F2F0EC", "#E0562B", "#8E2A0E"))(100)

# One panel: raster (cropped), outline, numbered title and a one-line note
panel <- function(x, title, note, col, range = NULL, binary = FALSE) {
  x <- crop(x, crop_e)
  if (binary) {
    plot(x, col = c("#F2F0EC", found), breaks = c(-0.5, 0.5, 1.5), legend = FALSE,
         axes = FALSE, mar = c(0.3, 0.3, 3.6, 0.3), maxcell = Inf)
  } else {
    if (!is.null(range)) x <- clamp(x, range[1], range[2])
    plot(x, col = col, range = range, legend = FALSE, axes = FALSE,
         mar = c(0.3, 0.3, 3.6, 0.3), maxcell = Inf)
  }
  lines(crop(flow, crop_e), col = "#00B3B3", lwd = 1.1)
  mtext(title, side = 3, line = 2.1, adj = 0, cex = 0.95, font = 2, col = ink)
  mtext(note, side = 3, line = 0.6, adj = 0, cex = 0.72, col = soft)
}

outcome_panel <- function(pred, title, note) {
  o <- ifel(pred == 1 & ref == 1, 1, ifel(pred == 0 & ref == 1, 2, ifel(pred == 1 & ref == 0, 3, NA)))
  o <- crop(mask(o, land), crop_e)
  plot(crop(land * 0, crop_e), col = "#F2F0EC", legend = FALSE, axes = FALSE,
       mar = c(0.3, 0.3, 3.6, 0.3), maxcell = Inf)
  plot(o, col = c(found, miss, false), breaks = c(0.5, 1.5, 2.5, 3.5), add = TRUE, legend = FALSE, maxcell = Inf)
  lines(crop(flow, crop_e), col = ink, lwd = 0.8)
  mtext(title, side = 3, line = 2.1, adj = 0, cex = 0.95, font = 2, col = ink)
  mtext(note, side = 3, line = 0.6, adj = 0, cex = 0.72, col = soft)
}

footer <- function(text) {
  par(mar = c(0, 0, 0, 0)); plot.new()
  text(0.005, 0.5, text, adj = 0, col = soft, cex = 0.85)
}

# ======================= 1. Radar =======================
s1_dates <- read.csv(file.path(paths$data, "S1_dates.csv"))
d16 <- s1_dates$date[s1_dates$track == 16]
b <- dates_in(d16, unlist(E$radar_before)); a <- dates_in(d16, unlist(E$radar_after))
vh16 <- rast(s1_file("VH", 16))
before_db <- db(mean(vh16[[b]], na.rm = TRUE))
after_db  <- db(mean(vh16[[a]], na.rm = TRUE))
lr        <- mask(after_db - before_db, land)
shift     <- global(lr, median, na.rm = TRUE)[1, 1]
lr_norm   <- lr - shift
lr_smooth <- mask(focal(lr_norm, w = cfg$radar$focal_window, fun = mean, na.rm = TRUE), land)
lr_abs    <- abs(lr_smooth)

# Same steps for track 155, then average the two tracks
d155 <- s1_dates$date[s1_dates$track == 155]
abs155 <- radar_change(rast(s1_file("VV", 155)), rast(s1_file("VH", 155)),
                       dates_in(d155, unlist(E$radar_before)), dates_in(d155, unlist(E$radar_after)),
                       land, cfg$radar$focal_window)$VH
both <- (lr_abs + abs155) / 2
t_r  <- thr("VH, both tracks")
radar_map <- both > t_r

png(fig("steps_1_radar"), 2400, 1720, res = 200, bg = "white")
layout(rbind(1:4, 5:8, 9), heights = c(1, 1, 0.08))
panel(before_db, "1. Average BEFORE", sprintf("VH, track 16, mean of %d images (dB)", length(b)), grey, c(-26, -6))
panel(after_db, "2. Average AFTER", sprintf("VH, track 16, mean of %d images (dB)", length(a)), grey, c(-26, -6))
panel(lr, "3. Log ratio", "after minus before (dB); sea removed", div, c(-4, 4))
panel(lr_norm, "4. Remove overall shift", sprintf("subtract land median (%.2f dB)", shift), div, c(-4, 4))
panel(lr_smooth, "5. Smooth 5 x 5", "mean of each 50 x 50 m window", div, c(-4, 4))
panel(lr_abs, "6. Absolute value", "up or down both count as change", seq_o, c(0, 4))
panel(both, "7. Average both tracks", "track 16 (asc) + track 155 (desc)", seq_o, c(0, 4))
outcome_panel(radar_map, sprintf("8. Threshold > %.1f dB, score", t_r),
              sprintf("orange found, gray missed, blue false; F1 = %.2f",
                      best$F1[best$eruption == "July" & best$map == "VH, both tracks"]))
footer("Cyan line in panels 1-7 = official July 2025 outline. Colors 3-5: blue = signal weaker, white = no change, red = stronger. Panels 6-7: darker red = more change.")
dev.off()

# ======================= 2. Optical darkening =======================
s2 <- function(d) rast(s2_file(d))
bands <- unlist(cfg$optical$darkening_bands)
okb <- usable(s2(E$optical_before)$SCL, unlist(cfg$optical$unusable_scl))
oka <- usable(s2(E$optical_after)$SCL, unlist(cfg$optical$unusable_scl))
br_b <- mean(s2(E$optical_before)[[bands]]); br_a <- mean(s2(E$optical_after)[[bands]])
diff_o <- mask(br_a - br_b, land)
shift_o <- global(diff_o, median, na.rm = TRUE)[1, 1]
dark <- darkening(s2(E$optical_before), s2(E$optical_after), bands, okb, oka, land)
t_o <- thr("before/after darkening")
opt_map <- dark > t_o
both_ok <- mask(okb & oka, land)

day <- function(d) sub("^0", "", format(as.Date(d), "%d %b"))
png(fig("steps_2_optical"), 2400, 1720, res = 200, bg = "white")
layout(rbind(1:4, 5:8, 9), heights = c(1, 1, 0.08))
r <- s2(E$optical_before); rgb_b <- clamp(c(r$B04, r$B03, r$B02) / 0.18, 0, 1)
r <- s2(E$optical_after);  rgb_a <- clamp(c(r$B04, r$B03, r$B02) / 0.18, 0, 1)
for (k in list(list(rgb_b, paste("0a. True color BEFORE,", day(E$optical_before))),
               list(rgb_a, paste("0b. True color AFTER,", day(E$optical_after))))) {
  plotRGB(crop(k[[1]], crop_e) * 255, mar = c(0.3, 0.3, 3.6, 0.3), maxcell = Inf)
  lines(crop(flow, crop_e), col = "#00B3B3", lwd = 1.1)
  mtext(k[[2]], side = 3, line = 2.1, adj = 0, cex = 0.95, font = 2, col = ink)
  mtext("for orientation only", side = 3, line = 0.6, adj = 0, cex = 0.72, col = soft)
}
panel(br_b, "1. Brightness BEFORE", "mean of B8A, B11, B12 (reflectance)", grey, c(0, 0.35))
panel(br_a, "2. Brightness AFTER", "same bands", grey, c(0, 0.35))
panel(diff_o, "3. After minus before", "blue = darker, red = brighter", div, c(-0.15, 0.15))
panel(both_ok, "4. Usable pixels", "white = cloud/snow in either image", c("white", "#9A9A9A"), c(0, 1))
panel(dark, "5. Darkening", sprintf("land median (%.3f) removed; flipped so + = darker", shift_o), seq_o, c(0, 0.15))
outcome_panel(opt_map, sprintf("6. Threshold > %.2f, score", t_o),
              sprintf("orange found, gray missed, blue false; F1 = %.2f",
                      best$F1[best$eruption == "July" & best$map == "before/after darkening"]))
footer("Cyan line = official July 2025 outline. In panel 4, gray = usable. New lava on moss turns dark (panel 5); new lava on older lava hardly changes.")
dev.off()

# ======================= 3. Hot spots =======================
hd <- unlist(E$hot_spot_dates)
png(fig("steps_3_hotspots"), 2400, 1720, res = 200, bg = "white")
layout(rbind(1:4, 5:8, 9), heights = c(1, 1, 0.08))
hots <- list()
for (d in hd) {
  r <- s2(d); ok <- usable(r$SCL, unlist(cfg$optical$unusable_scl))
  swir <- clamp(c(r$B12, r$B8A, r$B04) / 0.4, 0, 1)
  plotRGB(crop(swir, crop_e) * 255, mar = c(0.3, 0.3, 3.6, 0.3), maxcell = Inf)
  lines(crop(flow, crop_e), col = "#00B3B3", lwd = 1.1)
  mtext(paste("SWIR false color,", day(d)), side = 3, line = 2.1, adj = 0, cex = 0.95, font = 2, col = ink)
  mtext("R = B12, G = B8A, B = B4; hot lava shows red", side = 3, line = 0.6, adj = 0, cex = 0.72, col = soft)
  b8 <- r$B8A; b11 <- r$B11; b12 <- r$B12
  alpha <- mask(b12 / b11 >= 1.4 & b12 / b8 >= 1.2 & b12 >= 0.15, land)
  bs    <- mask((b11 / b8 >= 2 & b11 >= 0.5 & b12 >= 0.5) | (b12 >= 1.2 & b8 <= 1) | (b11 >= 1.5 & b8 >= 1), land)
  panel(classify(alpha, cbind(NA, 0)), paste("alpha test,", day(d)), "B12 > B11 and B8A, B12 >= 0.15", NULL, binary = TRUE)
  panel(classify(bs, cbind(NA, 0)), paste("beta or saturated,", day(d)), "very hot pixels", NULL, binary = TRUE)
  h <- hot_map(r, ok, land)
  panel(classify(h, cbind(NA, 0)), paste("Hot (any test, no cloud),", day(d)), "cloudy pixels set to not hot", NULL, binary = TRUE)
  hots[[d]] <- h
}
footer(sprintf("Both dates are then combined (hot on either date) and scored: F1 = %.2f. Few pixels are hot on any one day, so most of the flow is missed.",
               best$F1[best$eruption == "July" & best$map == "hot spots"]))
dev.off()

cat("Wrote steps_1_radar, steps_2_optical, steps_3_hotspots to", paths$figures, "\n")
