# A synthetic blot: dark background (fluorescent scan), 5 lanes with bright
# bands at y = 40, lane centres at x = 20, 40, ..., 100 (image 120 x 80 px).
# Lane 3 has a saturated band. A ladder band sits at (20, 60).
make_blot <- function(dir = withr::local_tempdir(.local_envir = parent.frame())) {
  m <- matrix(0.1, 80, 120)
  for (k in 1:5) {
    x <- 20 * k
    m[38:42, (x - 5):(x + 5)] <- 0.4 + 0.1 * k
  }
  m[38:42, 55:65] <- 1
  m[59:61, 15:25] <- 0.6
  path <- file.path(dir, "blot.tif")
  tiff::writeTIFF(m, path, bits.per.sample = 8L)
  path
}
