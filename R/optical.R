# Sentinel-2 optical functions.

# TRUE where the Scene Classification Layer is not in the unusable classes.
usable <- function(scl, unusable_classes) {
  !(scl %in% unusable_classes)
}

# Darkening between a before and an after image: mean of the given bands, after
# minus before, land median set to 0, sign flipped so positive = darker. Pixels
# that are unusable in either image are set to 0 (not detected), because clouds
# are part of the optical problem.
darkening <- function(before, after, bands, ok_before, ok_after, land) {
  x <- mask(mean(after[[bands]]) - mean(before[[bands]]), land)
  x <- x - global(x, median, na.rm = TRUE)[1, 1]
  x <- ifel(ok_before & ok_after, -x, 0)
  mask(x, land)
}

# Hot pixels, spectral tests of Massimetti et al. (2020), Section 2.3.1, Eqs. 1-3,
# on B8A (865 nm), B11 (1610 nm) and B12 (2190 nm):
#   alpha: B12/B11 >= 1.4 and B12/B8A >= 1.2 and B12 >= 0.15
#   beta:  B11/B8A >= 2   and B11 >= 0.5    and B12 >= 0.5
#   S:     (B12 >= 1.2 and B8A <= 1) or (B11 >= 1.5 and B8A >= 1)   (saturated)
# Their gamma test and contextual step are not used.
massimetti_hot <- function(b8a, b11, b12) {
  alpha <- b12 / b11 >= 1.4 & b12 / b8a >= 1.2 & b12 >= 0.15
  beta  <- b11 / b8a >= 2 & b11 >= 0.5 & b12 >= 0.5
  S     <- (b12 >= 1.2 & b8a <= 1) | (b11 >= 1.5 & b8a >= 1)
  alpha | beta | S
}

# Hot pixels on one image, unusable pixels set to 0, land only.
hot_map <- function(img, ok, land) {
  mask(ifel(ok, massimetti_hot(img$B8A, img$B11, img$B12), 0), land)
}
