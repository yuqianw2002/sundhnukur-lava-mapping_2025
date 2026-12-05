# Unit tests on small synthetic rasters with known answers. No real data needed.
#   Rscript tests/testthat.R      (from the reykjanes/ folder)

suppressPackageStartupMessages({ library(testthat); library(terra) })
for (f in c("R/radar.R", "R/optical.R", "R/accuracy.R")) source(f)
res <- test_dir("tests/testthat", reporter = "summary", stop_on_failure = FALSE)
df <- as.data.frame(res)
if (any(df$failed > 0 | df$error)) {
  # In RStudio show an error; from the terminal exit with status 1
  if (interactive()) stop("Some tests failed.") else quit(save = "no", status = 1)
}
