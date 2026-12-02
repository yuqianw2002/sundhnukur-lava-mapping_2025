# Sentinel-1 radar change functions.

db <- function(x) 10 * log10(x)

# Dates (character "YYYY-MM-DD") that fall inside a window c(first, last), inclusive.
dates_in <- function(dates, window) {
  dates[dates >= window[1] & dates <= window[2]]
}

# Log ratio in dB between the mean of the after dates and the mean of the before
# dates. Means are taken in linear power, which reduces speckle.
log_ratio <- function(stack, before, after) {
  db(mean(stack[[after]], na.rm = TRUE)) - db(mean(stack[[before]], na.rm = TRUE))
}

# Keep land only, set the land median to 0 (removes overall wetness changes
# between dates), smooth with a w x w mean filter, keep land again.
normalize_smooth <- function(x, land, w = 5) {
  x <- mask(x, land)
  x <- x - global(x, median, na.rm = TRUE)[1, 1]
  x <- focal(x, w = w, fun = mean, na.rm = TRUE)
  mask(x, land)
}

# Absolute change for VV, VH and the VH/VV ratio for one track.
# Fresh lava can make the signal go up or down, so the absolute value is used.
# VH/VV ratio change in dB = VH change minus VV change.
radar_change <- function(vv, vh, before, after, land, w = 5) {
  ch <- list(VV = log_ratio(vv, before, after), VH = log_ratio(vh, before, after))
  ch[["VH/VV"]] <- ch$VH - ch$VV
  lapply(ch, function(x) abs(normalize_smooth(x, land, w)))
}
