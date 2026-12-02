# Accuracy against the official outlines.
#   precision = share of mapped lava that is really new lava
#   recall    = share of the new lava that was found
#   F1        = balance of the two (1 = perfect)
#   OA        = overall accuracy (share of all pixels right; high even for bad maps,
#               because most pixels are not lava)
# Pixels that are NA in either layer (sea, no radar data) are left out.

confusion <- function(pred, ref) {
  p <- as.vector(values(pred)); r <- as.vector(values(ref))
  ok <- !is.na(p) & !is.na(r)
  p <- p[ok] != 0; r <- r[ok] != 0
  c(tp = sum(p & r), fp = sum(p & !r), fn = sum(!p & r), tn = sum(!p & !r))
}

score <- function(pred, ref, cell_area_m2 = prod(res(ref))) {
  n <- confusion(pred, ref)
  data.frame(precision = n[["tp"]] / (n[["tp"]] + n[["fp"]]),
             recall    = n[["tp"]] / (n[["tp"]] + n[["fn"]]),
             F1        = 2 * n[["tp"]] / (2 * n[["tp"]] + n[["fp"]] + n[["fn"]]),
             OA        = (n[["tp"]] + n[["tn"]]) / sum(n),
             mapped_km2 = (n[["tp"]] + n[["fp"]]) * cell_area_m2 / 1e6)
}

# Recall split by what the new lava covered: older lava or other ground.
recall_by_ground <- function(pred, ref, old) {
  z <- data.frame(p = as.vector(values(pred)), r = as.vector(values(ref)),
                  o = as.vector(values(old)))
  z <- z[!is.na(z$p) & !is.na(z$r) & z$r != 0, ]
  c(on_old_lava = mean(z$p[z$o != 0] != 0), on_other_ground = mean(z$p[z$o == 0] != 0))
}

# Best threshold (highest F1) for each eruption + sensor + map.
pick_best <- function(acc) {
  best <- do.call(rbind, lapply(split(acc, paste(acc$eruption, acc$sensor, acc$map)),
                                function(d) d[which.max(d$F1), ]))
  best <- best[order(best$eruption, -best$F1), ]
  rownames(best) <- NULL
  best
}
