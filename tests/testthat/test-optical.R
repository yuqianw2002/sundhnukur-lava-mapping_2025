test_that("usable drops only the listed scene classes", {
  scl <- r_from(c(3, 4, 6, 8, 9, 10, 11, 5, 0))
  ok <- values(usable(scl, c(0, 1, 8, 9, 10, 11)))[, 1]
  expect_equal(as.logical(ok), c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE))
})

make_img <- function(v) {
  r <- c(r_from(v), r_from(v), r_from(v)); names(r) <- c("B8A", "B11", "B12"); r
}

test_that("darkening is positive where the after image is darker", {
  land <- r_from(rep(1, 9))
  before <- make_img(rep(0.3, 9))
  after  <- make_img(c(0.05, rep(0.3, 8)))                  # first cell turned black
  all_ok <- r_from(rep(TRUE, 9))
  x <- values(darkening(before, after, c("B8A", "B11", "B12"), all_ok, all_ok, land))[, 1]
  expect_equal(x[1], 0.25)
  expect_equal(unique(x[-1]), 0)
})

test_that("darkening is 0 where either image is cloudy", {
  land <- r_from(rep(1, 9))
  x <- darkening(make_img(rep(0.3, 9)), make_img(rep(0.05, 9)), c("B8A", "B11", "B12"),
                 r_from(c(FALSE, rep(TRUE, 8))), r_from(rep(TRUE, 9)), land)
  expect_equal(unname(values(x)[1, 1]), 0)
})

test_that("Massimetti tests: alpha, beta, saturated and a cold surface", {
  hot <- function(b8a, b11, b12) massimetti_hot(b8a, b11, b12)
  expect_true(hot(0.10, 0.15, 0.30))      # alpha: B12/B11 = 2, B12/B8A = 3, B12 >= 0.15
  expect_false(hot(0.10, 0.15, 0.14))     # B12 below 0.15 and below B11
  expect_true(hot(0.25, 0.60, 0.70))      # beta: B11/B8A = 2.4, B11 and B12 >= 0.5
  expect_true(hot(0.50, 0.90, 1.30))      # S: saturated B12 with B8A <= 1
  expect_false(hot(0.30, 0.25, 0.20))     # moss / old lava: SWIR lower than NIR
  expect_false(hot(0.03, 0.03, 0.05))     # fresh cold black lava: B12 too low
})

test_that("hot_map sets unusable pixels to 0 and keeps land only", {
  img <- make_img(rep(0.1, 4)); img$B11 <- r_from(rep(0.15, 4)); img$B12 <- r_from(rep(0.3, 4))
  h <- values(hot_map(img, r_from(c(TRUE, FALSE, TRUE, TRUE)), r_from(c(1, 1, 1, NA))))[, 1]
  expect_equal(h, c(1, 0, 1, NA))
})
