test_that("db converts linear power to decibels", {
  expect_equal(db(1), 0)
  expect_equal(db(10), 10)
  expect_equal(db(100), 20)
})

test_that("dates_in keeps dates inside the window, both ends included", {
  d <- c("2025-06-19", "2025-06-20", "2025-07-01", "2025-07-15", "2025-07-16")
  expect_equal(dates_in(d, c("2025-06-20", "2025-07-15")), d[2:4])
})

test_that("log_ratio of a doubled signal is about +3 dB", {
  s <- c(r_from(rep(1, 9)), r_from(rep(1, 9)), r_from(rep(2, 9)), r_from(rep(2, 9)))
  names(s) <- c("b1", "b2", "a1", "a2")
  x <- log_ratio(s, c("b1", "b2"), c("a1", "a2"))
  expect_equal(unique(values(x)[, 1]), 10 * log10(2))
})

test_that("log_ratio averages in linear power, not in dB", {
  s <- c(r_from(rep(1, 4)), r_from(rep(1, 4)), r_from(rep(1, 4)), r_from(rep(3, 4)))
  names(s) <- c("b1", "b2", "a1", "a2")
  x <- log_ratio(s, c("b1", "b2"), c("a1", "a2"))
  expect_equal(unique(values(x)[, 1]), 10 * log10(2))     # mean(1, 3) = 2
})

test_that("normalize_smooth sets the land median to 0 and keeps the sea NA", {
  land <- r_from(c(NA, rep(1, 24)))                         # first cell is sea
  x <- normalize_smooth(r_from(rep(5, 25)), land, w = 3)
  v <- values(x)[, 1]
  expect_true(is.na(v[1]))
  expect_equal(unique(v[-1]), 0)
})

test_that("radar_change returns VV, VH and VH/VV = VH - VV, all non-negative", {
  set.seed(1)
  land <- r_from(rep(1, 25))
  mk <- function() { s <- c(r_from(runif(25, 0.5, 2)), r_from(runif(25, 0.5, 2))); names(s) <- c("b", "a"); s }
  vv <- mk(); vh <- mk()
  ch <- radar_change(vv, vh, "b", "a", land, w = 3)
  expect_named(ch, c("VV", "VH", "VH/VV"))
  expect_true(all(sapply(ch, function(x) min(values(x), na.rm = TRUE) >= 0)))
  lr_vv <- log_ratio(vv, "b", "a"); lr_vh <- log_ratio(vh, "b", "a")
  expect_equal(values(ch$VH), values(abs(normalize_smooth(lr_vh, land, 3))))
  expect_equal(values(ch[["VH/VV"]]), values(abs(normalize_smooth(lr_vh - lr_vv, land, 3))))
})
