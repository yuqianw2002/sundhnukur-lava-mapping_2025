# Small rasters for the tests: n x n cells of 10 m.
r_from <- function(v, n = sqrt(length(v))) {
  r <- rast(nrows = n, ncols = n, xmin = 0, xmax = 10 * n, ymin = 0, ymax = 10 * n, crs = "EPSG:32627")
  values(r) <- v
  r
}
