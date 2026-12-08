# A synthetic blot: dark background (fluorescent scan), 5 lanes with bright
# bands at y = 40, lane centres at x = 20, 40, ..., 100, lanes 10 to 110
# (image 120 x 80 px).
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

# A white-light image of the same membrane at half the resolution (60 x 40
# px): the ladder bands are dark on a light background.
make_white <- function(dir = withr::local_tempdir(.local_envir = parent.frame())) {
  m <- matrix(0.8, 40, 60)
  m[15, 4:8] <- 0.2
  m[22:23, 4:8] <- 0.2
  path <- file.path(dir, "white.tif")
  tiff::writeTIFF(m, path, bits.per.sample = 8L)
  path
}

# Evaluates data code (as pasted into a script), with the inputs it names
# (`images`, `lanes`, ...) given in `...`, and returns the object it assigns.
eval_data_code <- function(code, ...) {
  env <- list2env(list(...), parent = asNamespace("tidygels"))
  eval(parse(text = unclass(code)), env)
  get(attr(code, "object"), envir = env)
}

# A gel with one strip "blot" on blot.tif: the line (and span, borders)
# marked in the data, the rest given to add_strip().
one_strip <- function(images, lanes = 5, from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), span = NULL,
                      lane_borders = NULL, ...) {
  gel_data(images, lanes) |>
    mark_strip("blot", file = "blot.tif", from = from, to = to, span = span, lane_borders = lane_borders) |>
    tidygel() |>
    add_strip("blot", ...)
}

# A file with two different channels (red and green): one membrane, two
# images.
make_rgb <- function(dir = withr::local_tempdir(.local_envir = parent.frame())) {
  a <- array(0.1, c(80, 120, 3))
  a[38:42, 15:25, 1] <- 0.9
  a[58:62, 15:25, 2] <- 0.7
  path <- file.path(dir, "scan.tif")
  tiff::writeTIFF(a, path, bits.per.sample = 8L)
  path
}
