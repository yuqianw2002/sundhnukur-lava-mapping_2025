# Independent checks of the pipeline outputs.
#   Rscript scripts/verify_outputs.R      writes outputs/verification_report.md
#
# This script does NOT source R/. It reads the inputs again and recomputes the
# key numbers with its own plain code (plain vectors instead of the pipeline's
# functions), then compares them with outputs/tables/. Exit status is 1 if any
# check fails.

suppressPackageStartupMessages({ library(terra); library(yaml) })
if (!file.exists("config.yml")) stop("Run from the reykjanes/ folder.")
cfg <- read_yaml("config.yml")
tab <- function(f) read.csv(file.path("outputs/tables", f))

results <- list()
check <- function(name, ok, detail = "") {
  results[[length(results) + 1]] <<- data.frame(check = name, pass = isTRUE(ok), detail = detail)
  cat(if (isTRUE(ok)) "PASS " else "FAIL ", name, if (nzchar(detail)) paste0(" (", detail, ")"), "\n", sep = "")
}

# ---- 1. Reference outlines ----
outl <- vect(cfg$outlines$file)
need <- unlist(cfg$outlines$fid)
check("All outline records in config exist", all(need %in% outl$fid),
      paste(length(need), "records"))
for (e in c("April", "July")) {
  p <- outl[outl$fid == cfg$outlines$fid[[e]]]
  a <- expanse(p) / 1e6
  check(sprintf("%s outline area matches the NI attribute (within 5%%)", e),
        abs(a - p$km2) / p$km2 < 0.05, sprintf("%.2f vs %.2f km2", a, p$km2))
  check(sprintf("%s outline dates match the eruption in config", e),
        format(as.Date(p$dags_upphaf_goss)) == cfg$eruptions[[e]]$start,
        format(as.Date(p$dags_upphaf_goss)))
}

# ---- 2. Dates used ----
du <- tab("dates_used.csv")
s1 <- read.csv("data/S1_dates.csv")
for (i in seq_len(nrow(du))) {
  E <- cfg$eruptions[[du$eruption[i]]]
  b <- strsplit(du$before[i], " ")[[1]]; a <- strsplit(du$after[i], " ")[[1]]
  ok <- all(b < E$start) && all(a > E$end) && length(a) > 0 &&
        (du$what[i] == "hot spots" || length(b) > 0)
  if (du$what[i] == "hot spots") ok <- all(a >= E$start & a <= E$end)
  check(sprintf("%s %s %s: images on the right side of the eruption", du$eruption[i], du$sensor[i], du$what[i]),
        ok, paste(length(b), "before,", length(a), "after/during"))
  if (du$sensor[i] == "Sentinel-1") {
    trk <- as.integer(sub("track ", "", du$what[i]))
    d <- s1$date[s1$track == trk]
    expect <- d[d >= E$radar_before[[1]] & d <= E$radar_before[[2]]]
    check(sprintf("%s %s: every radar date in the before window was used", du$eruption[i], du$what[i]),
          identical(sort(b), sort(expect)))
  }
}

# ---- 3. Tables are consistent ----
acc <- tab("accuracy_all.csv"); best <- tab("accuracy_best.csv")
check("All scores are between 0 and 1",
      all(unlist(acc[, c("precision", "recall", "F1", "OA")]) >= 0 &
          unlist(acc[, c("precision", "recall", "F1", "OA")]) <= 1, na.rm = TRUE))
f1_from_pr <- with(acc, ifelse(precision + recall > 0, 2 * precision * recall / (precision + recall), 0))
check("F1 equals 2PR/(P+R) in every row", max(abs(f1_from_pr - acc$F1), na.rm = TRUE) < 1e-9)
grp <- paste(acc$eruption, acc$sensor, acc$map)
mx <- tapply(acc$F1, grp, max)
check("Best table holds the highest F1 of every map",
      all(abs(mx[paste(best$eruption, best$sensor, best$map)] - best$F1) < 1e-12),
      paste(nrow(best), "maps"))

# ---- 4. Recompute three key scores from the raw inputs ----
grid  <- rast(sprintf("data/S1_VH_track%d_linear.tif", cfg$radar$tracks[[1]]))
elev  <- values(rast("data/terrain.tif")$elevation)[, 1]
landv <- elev > cfg$study_area$sea_max_elevation_m
refv  <- values(rasterize(outl[outl$fid == cfg$outlines$fid$July], grid[[1]], background = 0))[, 1]

f1_vec <- function(pred, ref, keep) {
  k <- keep & !is.na(pred) & !is.na(ref)
  tp <- sum(pred[k] & ref[k] == 1); fp <- sum(pred[k] & ref[k] == 0); fn <- sum(!pred[k] & ref[k] == 1)
  2 * tp / (2 * tp + fp + fn)
}
best_row <- function(map) best[best$eruption == "July" & best$map == map, ]

# Radar VH, both tracks: recomputed with a plain 5 x 5 moving mean on a matrix
box_mean <- function(m, w) {
  h <- (w - 1) / 2; nr <- nrow(m); nc <- ncol(m)
  s <- matrix(0, nr, nc); n <- matrix(0, nr, nc); z <- !is.na(m); m0 <- ifelse(z, m, 0)
  for (di in -h:h) for (dj in -h:h) {
    ri <- (1:nr) + di; cj <- (1:nc) + dj
    okr <- ri >= 1 & ri <= nr; okc <- cj >= 1 & cj <= nc
    s[okr, okc] <- s[okr, okc] + m0[ri[okr], cj[okc]]
    n[okr, okc] <- n[okr, okc] + z[ri[okr], cj[okc]]
  }
  ifelse(n > 0, s / n, NA)
}
E <- cfg$eruptions$July
chg <- 0
for (trk in unlist(cfg$radar$tracks)) {
  r <- rast(sprintf("data/S1_VH_track%d_linear.tif", trk))
  d <- names(r)
  b <- d[d >= E$radar_before[[1]] & d <= E$radar_before[[2]]]
  a <- d[d >= E$radar_after[[1]] & d <= E$radar_after[[2]]]
  mb <- rowMeans(values(r[[b]]), na.rm = TRUE); ma <- rowMeans(values(r[[a]]), na.rm = TRUE)
  x <- 10 * log10(ma) - 10 * log10(mb)
  x[!landv] <- NA
  x <- x - median(x, na.rm = TRUE)
  m <- box_mean(matrix(x, nrow(r), ncol(r), byrow = TRUE), cfg$radar$focal_window)
  x <- as.vector(t(m)); x[!landv] <- NA
  chg <- chg + abs(x)
}
chg <- chg / length(cfg$radar$tracks)
br <- best_row("VH, both tracks")
f1 <- f1_vec(chg > as.numeric(br$threshold), refv, landv)
check("July radar VH F1 recomputed independently", abs(f1 - br$F1) < 0.005,
      sprintf("%.4f vs table %.4f", f1, br$F1))

# Optical darkening
img <- function(d) rast(file.path("data/S2", paste0("S2_", d, ".tif")))
okv <- function(d) !(values(img(d)$SCL)[, 1] %in% unlist(cfg$optical$unusable_scl))
bands <- unlist(cfg$optical$darkening_bands)
dk <- rowMeans(values(img(E$optical_after)[[bands]])) - rowMeans(values(img(E$optical_before)[[bands]]))
dk[!landv] <- NA
dk <- -(dk - median(dk, na.rm = TRUE))
dk[!(okv(E$optical_before) & okv(E$optical_after))] <- 0
dk[!landv] <- NA
br <- best_row("before/after darkening")
f1 <- f1_vec(dk > as.numeric(br$threshold), refv, landv)
check("July optical darkening F1 recomputed independently", abs(f1 - br$F1) < 0.005,
      sprintf("%.4f vs table %.4f", f1, br$F1))

# Hot spots (Massimetti alpha / beta / S tests, written out again)
hotv <- rep(FALSE, length(refv))
for (d in unlist(E$hot_spot_dates)) {
  v <- values(img(d)[[c("B8A", "B11", "B12")]]); b8 <- v[, 1]; b11 <- v[, 2]; b12 <- v[, 3]
  h <- (b12 / b11 >= 1.4 & b12 / b8 >= 1.2 & b12 >= 0.15) | (b11 / b8 >= 2 & b11 >= 0.5 & b12 >= 0.5) |
       (b12 >= 1.2 & b8 <= 1) | (b11 >= 1.5 & b8 >= 1)
  h[is.na(h)] <- FALSE
  hotv <- hotv | (h & okv(d))
}
br <- best_row("hot spots")
f1 <- f1_vec(hotv, refv, landv)
check("July hot-spot F1 recomputed independently", abs(f1 - br$F1) < 0.005,
      sprintf("%.4f vs table %.4f", f1, br$F1))

# ---- Report ----
res <- do.call(rbind, results)
lines <- c("# Verification report", "",
           sprintf("Run %s UTC by `scripts/verify_outputs.R`. %d of %d checks passed.",
                   format(Sys.time(), "%Y-%m-%d %H:%M", tz = "UTC"), sum(res$pass), nrow(res)), "",
           "| Result | Check | Detail |", "|---|---|---|",
           sprintf("| %s | %s | %s |", ifelse(res$pass, "PASS", "**FAIL**"), res$check, res$detail))
writeLines(lines, "outputs/verification_report.md")
cat(sprintf("\n%d of %d checks passed. Report: outputs/verification_report.md\n", sum(res$pass), nrow(res)))
if (!all(res$pass)) {
  # In RStudio show an error; from the terminal exit with status 1
  if (interactive()) stop("Some checks failed.") else quit(save = "no", status = 1)
}
