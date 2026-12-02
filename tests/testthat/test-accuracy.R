ref <- r_from(c(1, 1, 1, 1, 0, 0, 0, 0, 0))

test_that("a perfect map scores F1 = 1", {
  s <- score(ref, ref)
  expect_equal(s$F1, 1); expect_equal(s$precision, 1); expect_equal(s$recall, 1); expect_equal(s$OA, 1)
})

test_that("known counts give the right precision, recall and F1", {
  pred <- r_from(c(1, 1, 0, 0, 1, 0, 0, 0, 0))   # tp = 2, fn = 2, fp = 1, tn = 4
  expect_equal(confusion(pred, ref), c(tp = 2, fp = 1, fn = 2, tn = 4))
  s <- score(pred, ref)
  expect_equal(s$precision, 2 / 3); expect_equal(s$recall, 0.5)
  expect_equal(s$F1, 2 * 2 / (2 * 2 + 1 + 2)); expect_equal(s$OA, 6 / 9)
  expect_equal(s$mapped_km2, 3 * 100 / 1e6)       # 3 mapped cells of 10 x 10 m
})

test_that("an empty map finds nothing", {
  s <- score(r_from(rep(0, 9)), ref)
  expect_equal(s$recall, 0); expect_equal(s$F1, 0)
})

test_that("NA cells (sea, no data) are left out", {
  pred <- r_from(c(NA, 1, 1, 1, NA, 0, 0, 0, 0))
  expect_equal(confusion(pred, ref), c(tp = 3, fp = 0, fn = 0, tn = 4))
})

test_that("recall_by_ground splits found lava by what it covered", {
  old  <- r_from(c(1, 1, 0, 0, 0, 0, 0, 0, 0))   # first two lava cells are on older lava
  pred <- r_from(c(1, 0, 1, 1, 0, 0, 0, 0, 0))
  expect_equal(recall_by_ground(pred, ref, old), c(on_old_lava = 0.5, on_other_ground = 1))
})

test_that("pick_best keeps the highest F1 of each map", {
  acc <- data.frame(eruption = "July", sensor = "S1", map = c("VH", "VH", "VV"),
                    threshold = c("1", "2", "1"), F1 = c(0.3, 0.5, 0.4))
  b <- pick_best(acc)
  expect_equal(nrow(b), 2)
  expect_equal(b$threshold[b$map == "VH"], "2")
  expect_equal(b$map[1], "VH")                    # sorted by F1, highest first
})
