test_that("read_blots reads a greyscale TIFF", {
  path <- make_blot()
  images <- read_blots(path)
  expect_equal(images$name, "blot")
  expect_equal(images$channel, "grey")
  expect_equal(c(images$width, images$height), c(120, 80))
  expect_equal(images$max_value, 255)
})

test_that("a strip spans its lanes and follows the line's direction", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = c("a", "b", "c", "d", "e")) |>
    add_strip("blot", from = c(20 / 120, 0.5), to = c(100 / 120, 0.5), height = 1)
  s <- gel$strips[[1]]
  img <- images[1, ]
  fr <- tidygels:::strip_frame(s, img)
  expect_equal(fr$spacing, 20)
  expect_equal(fr$angle, 0)
  px <- tidygels:::strip_pixels(s, img)
  expect_equal(dim(px), c(20, 100))
  # band of lane 1 in the first lane block, brightest band in the middle one
  expect_gt(max(px[, 1:20]), 100)
  expect_equal(max(px[, 41:60]), 255)

  rev <- tidygel(images, lanes = letters[1:5]) |>
    add_strip("blot", from = c(100 / 120, 0.5), to = c(20 / 120, 0.5), height = 1)
  px_rev <- tidygels:::strip_pixels(rev$strips[[1]], img)
  expect_equal(px_rev, px[nrow(px):1, ncol(px):1], tolerance = 1e-6)
})

test_that("add_strip checks its arguments", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5])
  expect_error(add_strip(gel, "nope", c(0.1, 0.5), c(0.9, 0.5)), "image")
  expect_error(add_strip(gel, "blot", c(0.1, 0.5), c(0.1, 0.5)), "different")
  expect_error(add_strip(gel, "blot", c(0.1, 0.5), c(0.9, 0.5), lanes = 1:3), "as many lanes")
  g2 <- add_strip(gel, "blot", c(0.1, 0.5), c(0.9, 0.5))
  expect_error(add_strip(g2, "blot", c(0.1, 0.5), c(0.9, 0.5)), "already has a strip")
  expect_length(add_strip(g2, "blot", c(0.1, 0.5), c(0.9, 0.5), label = "other")$strips, 2)
})

test_that("splice lines follow left-out lanes", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:4]) |>
    add_strip("blot", from = c(20 / 120, 0.5), to = c(100 / 120, 0.5), lanes = c(1, 2, 4, 5))
  expect_equal(tidygels:::splice_positions(gel$strips[[1]]), 2)
  expect_equal(gel$strips[[1]]$n_lanes, 5L)
})

test_that("exposure inverts dark backgrounds and reports saturation", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5]) |>
    add_strip("blot", from = c(20 / 120, 0.5), to = c(100 / 120, 0.5), height = 1) |>
    adjust_exposure(min = 0, max = 255)
  d <- tidygels:::strip_display(gel$strips[[1]], images[1, ])
  expect_true(d$invert)
  expect_gt(d$saturated, 0)
  # background light after inversion
  expect_gt(stats::median(d$grey), 0.8)
  expect_error(adjust_exposure(gel, max = "q99"), "percentile")
  expect_error(adjust_exposure(gel, strip = "nope"), "Unknown strip")
})

test_that("ladder marks are projected onto strips", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5]) |>
    add_strip("blot", from = c(20 / 120, 0.5), to = c(100 / 120, 0.5), above = 0.5, below = 1.5) |>
    add_ladder("blot", x = 20 / 120, y = 60 / 80, ladder = "PageRuler Plus Prestained", anchor = 70)
  marks <- tidygels:::strip_marks(gel, gel$strips[[1]])
  expect_equal(marks$size, 70)
  # 10 px above + 20 px down out of 40 px
  expect_equal(marks$pos, 30 / 40)
  expect_error(
    add_ladder(gel, "blot", x = c(0.1, 0.1), y = c(0.2, 0.3), ladder = "PageRuler Plus Prestained", sizes = c(70, 60)),
    "Not bands of"
  )
  with_show <- add_ladder(gel, "blot", x = 20 / 120, y = 60 / 80, sizes = 70, show = 55)
  expect_null(tidygels:::strip_marks(with_show, with_show$strips[[1]]))
})

test_that("a gel renders to a gtable with panels and saves", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = data.frame(g = c(NA, "x", "x", "y", "y"), l = c(NA, "1", "2", "1", "2"))) |>
    add_strip("blot", from = c(20 / 120, 0.5), to = c(100 / 120, 0.5), height = 1.5) |>
    add_ladder("blot", x = 20 / 120, y = 0.55, sizes = 70)
  gt <- suppressWarnings(tidygels:::gel_gtable(gel))
  expect_true(any(grepl("^panel", gt$layout$name)))
  expect_equal(as.numeric(gt$widths)[2], 5 * 4)
  f <- withr::local_tempfile(fileext = ".png")
  expect_warning(save_gel(gel, f), "saturated")
  expect_true(file.exists(f))
  f2 <- withr::local_tempfile(fileext = ".pdf")
  expect_message(save_source_data(gel, f2), "Saved")
  expect_true(file.exists(f2))
})

test_that("adjust_size sets the lane width", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5])
  expect_equal(adjust_size(gel, width = 30)$style$lane_width, 6)
  expect_equal(adjust_size(gel, lane_width = 1, units = "cm")$style$lane_width, 10)
  expect_error(adjust_size(gel, height = 10), "height")
  expect_error(adjust_size(list()), "needs a gel")
})
