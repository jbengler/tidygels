test_that("read_gels reads a greyscale TIFF", {
  path <- make_blot()
  images <- read_gels(path)
  expect_equal(names(images), c("filepath", "file", "membrane", "channel", "width", "height", "max_value"))
  expect_equal(basename(images$filepath), "blot.tif")
  expect_equal(images$file, "blot.tif")
  expect_equal(images$channel, "grey")
  expect_equal(c(images$width, images$height), c(120, 80))
  expect_equal(images$max_value, 255)
  expect_equal(images$membrane, NA_character_)
})

test_that("images of a membrane pool their ladder marks", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  # one membrane per file by default
  expect_equal(images$membrane, c(NA_character_, NA_character_))
  strip_gel <- function(images) {
    gel_data(images, 5) |>
      mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
      mark_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70)) |>
      mark_ladder(file = "blot.tif", x = 20 / 120, y = 45.5 / 80, sizes = 70) |>
      tidygel() |>
      add_strip("blot", above = 1, below = 1)
  }
  # different membranes: the white-light marks stay on their image
  gel <- strip_gel(images)
  expect_equal(tidygels:::strip_marks(gel, gel$strips[[1]])$pos, 25.5 / 40)
  images$membrane <- "m1"
  gel <- strip_gel(images)
  marks <- tidygels:::strip_marks(gel, gel$strips[[1]])
  expect_equal(marks$size, c(100, 70))
  # 70 is marked on both images: mean position (20 px box above the line)
  expect_equal(marks$pos, c(10, 25.25) / 40)
  # a new ladder replaces only the one of its own image
  data <- gel_data(images, 5) |>
    mark_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70)) |>
    mark_ladder(file = "blot.tif", x = 20 / 120, y = 45.5 / 80, sizes = 70)
  data2 <- mark_ladder(data, file = "blot.tif", x = 0.1, y = 0.3, sizes = 130)
  expect_length(data2$ladders, 2)
  expect_error(mark_ladder(data, c("blot.tif", "white.tif"), x = 0.1, y = 0.3, sizes = 70), "single file name")
  # marks belong to the data, not to the figure
  expect_error(mark_ladder(gel, file = "blot.tif", x = 0.1, y = 0.3, sizes = 130), "not a figure")
  # the overview of the signal image shows the white-light marks too
  m <- tidygels:::membrane_marks(gel, "blot.tif", all = TRUE)
  expect_equal(nrow(m), 3)
  # different fields of view are suspicious
  images$width[2] <- 200
  expect_warning(gel_data(images, 5), "aspect ratios")
  # without the column, every image is its own membrane
  one <- gel_data(images[setdiff(names(images), "membrane")][1, ], 5)
  expect_equal(one$images$membrane, NA_character_)
  expect_equal(tidygels:::membrane_name(one$images$membrane_id), "blot")
})

test_that("a strip spans its lanes and follows the line's direction", {
  images <- read_gels(make_blot())
  gel <- one_strip(images, height = 1)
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

  rev <- one_strip(images, from = c(110 / 120, 0.5), to = c(10 / 120, 0.5), height = 1)
  px_rev <- tidygels:::strip_pixels(rev$strips[[1]], img)
  expect_equal(as.vector(px_rev), as.vector(px[nrow(px):1, ncol(px):1]), tolerance = 1e-6)
})

test_that("mark_strip and add_strip check their arguments", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5)
  expect_error(mark_strip(data, "nope", file = "nope.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "not one of the gel's images")
  expect_error(mark_strip(data, "nope", from = c(0.1, 0.5), to = c(0.9, 0.5)), "needs")
  expect_error(mark_strip(data, "blot", file = "blot.tif", from = c(0.1, 0.5), c(0.1, 0.5)), "different")
  expect_error(mark_strip(data, "blot", file = "blot.tif", from = c(0.1, 0.5), c(0.9, 0.5), lane_borders = c(0.5, 0.2, 0.7, 0.9)), "increasing")
  expect_error(mark_strip(data, "blot", file = "blot.tif", from = c(0.1, 0.5), c(0.9, 0.5), lane_borders = 0.5), "4 increasing")
  expect_error(add_strip(tidygel(data), "nope"), "is marked in the data")
  expect_error(gel_data(images), "lanes")
  expect_equal(nrow(gel_data(images, c("a", "b", NA))$lanes), 3)
  expect_equal(names(gel_data(images, data.frame(g = c("x", "x"), s = 1:2))$lanes), c("g", "s"))
  expect_error(gel_data(images, list(1)), "character vector or a data frame")
  expect_error(gel_data(images, 2.5), "whole number")
  expect_error(tidygel(images), "not a data frame")
  # add_strip() takes no geometry
  expect_error(add_strip(tidygel(data), "blot", file = "blot.tif"), "unused argument")
  # a key added twice is an error: each strip appears once
  g2 <- data |>
    mark_strip("blot", file = "blot.tif", from = c(0.1, 0.5), c(0.9, 0.5)) |>
    tidygel() |>
    add_strip("blot")
  expect_error(add_strip(g2, "blot", height = 1), "already in the figure")
  expect_equal(g2$strips[[1]]$above, 1)
})

test_that("removed lanes are checked", {
  images <- read_gels(make_blot())
  gel <- tidygel(gel_data(images, 5))
  expect_equal(remove_lanes(remove_lanes(gel, 4), 2)$removed, c(2L, 4L))
  expect_error(remove_lanes(gel, 6), "between 1 and 5")
  expect_error(remove_lanes(gel, 1:5), "all lanes")
})

test_that("removed lanes splice the strips", {
  images <- read_gels(make_blot())
  img <- images[1, ]
  gel <- one_strip(images, height = 1) |>
    remove_lanes(c(1, 3))
  # lane 1 is cut off, lane 3 leaves a splice between lanes 2 and 4
  expect_equal(tidygels:::lane_runs(gel), list(2L, 4:5))
  px <- tidygels:::strip_pixels(gel$strips[[1]], img, tidygels:::lane_runs(gel))
  expect_equal(as.vector(table(attr(px, "run"))), c(20, 40))
  expect_equal(unique(attr(px, "lane")), c(2, 4, 5))
  gt <- suppressWarnings(tidygels:::gel_gtable(gel))
  # three lanes of 4 mm and a white gap of 1 mm at the splice
  expect_equal(as.numeric(gt$widths)[2], 3 * 4 + 1)
  panel <- gt$grobs[[which(gt$layout$name == "panel-1")]]
  # each run is framed as its own panel, with no line in the gap
  expect_length(Filter(function(g) inherits(g, "segments"), panel$children), 0)
  frames <- Filter(function(g) inherits(g, "rect"), panel$children)[[1]]
  expect_equal(as.numeric(frames$x), c(0, 5 / 13))
  expect_equal(as.numeric(frames$width), c(4, 8) / 13)
  rasters <- Filter(function(g) inherits(g, "rastergrob"), panel$children)
  expect_equal(unname(vapply(rasters, function(r) as.numeric(r$x), 1)), c(0, 5 / 13))
  # no gap: the frames touch; without frames either, a line marks the splice
  withr::local_options(tidygels.splice_gap = 0)
  gt0 <- suppressWarnings(tidygels:::gel_gtable(gel))
  expect_equal(as.numeric(gt0$widths)[2], 3 * 4)
  withr::local_options(tidygels.border = FALSE)
  gt0 <- suppressWarnings(tidygels:::gel_gtable(gel))
  panel <- gt0$grobs[[which(gt0$layout$name == "panel-1")]]
  splices <- Filter(function(g) inherits(g, "segments"), panel$children)
  expect_equal(as.numeric(splices[[1]]$x0), 1 / 3)
  withr::local_options(tidygels.border = TRUE)
  # a width given includes the gap
  withr::local_options(tidygels.splice_gap = 1)
  gt1 <- suppressWarnings(tidygels:::gel_gtable(adjust_size(gel, width = 31)))
  expect_equal(as.numeric(gt1$widths)[2], 31)
})

test_that("reordered lanes are spliced and keep their labels", {
  images <- read_gels(make_blot())
  img <- images[1, ]
  gel <- one_strip(images, lanes = data.frame(g = c(NA, "ctrl", "IFN", "ctrl", "IFN"), l = c(NA, "a", "b", "c", "d")),
                   height = 1) |>
    reorder_lanes(c(1, 2, 4, 3, 5))
  expect_equal(tidygels:::kept_lanes(gel), c(1L, 2L, 4L, 3L, 5L))
  expect_equal(tidygels:::lane_runs(gel), list(1:2, 4L, 3L, 5L))
  # the pixels of each lane come from its place on the membrane
  px <- tidygels:::strip_pixels(gel$strips[[1]], img, tidygels:::lane_runs(gel))
  expect_equal(unique(attr(px, "lane")), c(1, 2, 4, 3, 5))
  expect_equal(px[, attr(px, "lane") == 4], tidygels:::strip_pixels(gel$strips[[1]], img, list(4L)), ignore_attr = TRUE)
  gt <- suppressWarnings(tidygels:::gel_gtable(gel))
  panel <- gt$grobs[[which(gt$layout$name == "panel-1")]]
  frames <- Filter(function(g) inherits(g, "rect"), panel$children)[[1]]
  # runs of 2, 1, 1 and 1 lanes of 4 mm, with 1 mm gaps between them
  expect_equal(as.numeric(frames$x), c(0, 9, 14, 19) / 23)
  # the groups are joined in the new order: one label each
  header <- gt$grobs[[which(gt$layout$name == "header-1")]]
  texts <- Filter(function(g) inherits(g, "text"), header$children)
  expect_equal(unname(vapply(texts, function(g) g$label, "")), c("ctrl", "IFN"))
  # with removed lanes
  gel2 <- remove_lanes(gel, 3)
  expect_equal(tidygels:::kept_lanes(gel2), c(1L, 2L, 4L, 5L))
  expect_equal(tidygels:::kept_lanes(reorder_lanes(gel2, c(4, 1, 2, 5))), c(4L, 1L, 2L, 5L))
  expect_error(reorder_lanes(gel2, c(1, 2, 3, 4, 5)), "removed")
  expect_error(reorder_lanes(gel, c(1, 2, 4, 3)), "Missing: lane 5")
  expect_error(reorder_lanes(gel, c(1, 2, 2, 3, 4, 5)), "once")
  expect_error(reorder_lanes(gel, c(1, 2, 4, 3, 6)), "between 1 and 5")
  expect_false(tidygels:::is_reordered(reorder_lanes(gel, 1:5)))
  # the uncropped gels number the lanes by their place in the figure
  f <- withr::local_tempfile(fileext = ".pdf")
  expect_message(save_uncropped_gels(gel, f), "Saved")
})

test_that("exposure inverts dark backgrounds and reports saturation", {
  images <- read_gels(make_blot())
  gel <- one_strip(images, height = 1) |>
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
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_ladder(file = "blot.tif", x = 20 / 120, y = 60 / 80, ladder = "PageRuler Plus Prestained", anchor = 70)
  gel <- tidygel(data) |>
    add_strip("blot", above = 0.5, below = 1.5)
  marks <- tidygels:::strip_marks(gel, gel$strips[[1]])
  expect_equal(marks$size, 70)
  # 10 px above + 20 px down out of 40 px
  expect_equal(marks$pos, 30 / 40)
  expect_error(
    mark_ladder(data, file = "blot.tif", x = c(0.1, 0.1), y = c(0.2, 0.3), ladder = "PageRuler Plus Prestained", sizes = c(70, 60)),
    "Not bands of"
  )
  with_show <- adjust_ladder(gel, show = 55)
  expect_null(tidygels:::strip_marks(with_show, with_show$strips[[1]]))
  expect_equal(tidygels:::strip_marks(adjust_ladder(with_show), gel$strips[[1]])$size, 70)
  expect_error(adjust_ladder(gel, show = "70"), "numeric")
})

test_that("a gel renders to a gtable with panels and saves", {
  images <- read_gels(make_blot())
  gel <- gel_data(images, data.frame(g = c(NA, "x", "x", "y", "y"), l = c(NA, "1", "2", "1", "2"))) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_ladder(file = "blot.tif", x = 20 / 120, y = 0.55, sizes = 70) |>
    tidygel() |>
    add_strip("blot", height = 1.5)
  gt <- suppressWarnings(tidygels:::gel_gtable(gel))
  expect_true(any(grepl("^panel", gt$layout$name)))
  expect_equal(as.numeric(gt$widths)[2], 5 * 4)
  f <- withr::local_tempfile(fileext = ".png")
  expect_warning(expect_message(saved <- withVisible(save_gel(gel, f)), "Saved the gel"), "saturated")
  expect_true(file.exists(f))
  # the gel comes back visibly, to be drawn and piped on
  expect_true(saved$visible)
  expect_identical(saved$value, gel)
  # view_ companions draw and return the gel invisibly
  pdf(NULL)
  own <- dev.cur()
  withr::defer(if (own %in% dev.list()) dev.off(own))
  viewed <- withVisible(suppressWarnings(view_gel(gel)))
  expect_false(viewed$visible)
  expect_identical(viewed$value, gel)
  viewed <- withVisible(view_uncropped_gels(gel))
  expect_false(viewed$visible)
  expect_identical(viewed$value, gel)
  f2 <- withr::local_tempfile(fileext = ".pdf")
  expect_message(saved <- withVisible(save_uncropped_gels(gel, f2)), "Saved the uncropped gels")
  expect_true(saved$visible)
  expect_true(file.exists(f2))
})

test_that("adjust_size sets the lane width", {
  images <- read_gels(make_blot())
  gel <- tidygel(gel_data(images, 5))
  expect_equal(tidygels:::gel_style(adjust_size(gel, width = 30))$lane_width, 6)
  expect_equal(adjust_size(gel, lane_width = 1, units = "cm")$style$lane_width, 10)
  expect_error(adjust_size(gel, height = 10), "height")
  expect_error(adjust_size(list()), "needs a gel")
})

test_that("span lets the line skip outer lanes", {
  images <- read_gels(make_blot())
  img <- images[1, ]
  full <- one_strip(images, height = 1)
  # the line runs from the left edge of lane 2 to the right edge of lane 5
  part <- one_strip(images, from = c(30 / 120, 0.5), to = c(110 / 120, 0.5), height = 1, span = c(2, 5))
  expect_equal(tidygels:::strip_frame(part$strips[[1]], img)$spacing, 20)
  expect_equal(tidygels:::strip_corners(part$strips[[1]], img)$x, c(10, 110, 110, 10))
  expect_equal(
    tidygels:::strip_pixels(part$strips[[1]], img),
    tidygels:::strip_pixels(full$strips[[1]], img)
  )
  expect_error(
    mark_strip(gel_data(images, 5), "blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5), span = c(3, 2)),
    "first <= last"
  )
})

test_that("lane dividers divide the line, the first strip's place the labels", {
  images <- read_gels(make_blot())
  img <- images[1, ]
  # lanes 10-30, 30-50, 50-60 (half width), 60-80, 80-100
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(100 / 120, 0.5),
                lane_borders = c(20, 40, 50, 70) / 90) |>
    mark_strip("b", file = "blot.tif", from = c(30 / 120, 0.6), to = c(100 / 120, 0.6), span = c(2, 5)) |>
    mark_strip("c", file = "blot.tif", from = c(10 / 120, 0.6), to = c(100 / 120, 0.6),
                lane_borders = c(0.2, 0.4, 0.7, 0.8))
  gel <- tidygel(data) |>
    add_strip("blot", height = 1)
  fr <- tidygels:::strip_frame(gel$strips[[1]], img)
  expect_equal(fr$edges, c(0, 20, 40, 50, 70, 90))
  # height in average lanes of the line
  expect_equal(fr$spacing, 18)
  px <- tidygels:::strip_pixels(gel$strips[[1]], img)
  expect_equal(as.vector(table(attr(px, "lane"))), c(20, 20, 10, 20, 20))
  expect_equal(tidygels:::figure_widths(gel), c(20, 20, 10, 20, 20) / 18)
  gt <- suppressWarnings(tidygels:::gel_gtable(gel))
  expect_equal(as.numeric(gt$widths)[2], 5 * 4)
  expect_equal(tidygels:::gel_style(adjust_size(gel, width = 45))$lane_width, 9)

  # a later strip takes over the dividers, also with another span
  gel2 <- gel |>
    add_strip("b")
  expect_equal(gel2$strips[[2]]$edges * 70, c(-17.5, 0, 20, 30, 50, 70))
  expect_silent(tidygels:::warn_lanes(gel2))
  # one that is off by more than a quarter lane warns
  gel3 <- gel |>
    add_strip("c")
  expect_warning(tidygels:::warn_lanes(gel3), "off from the first strip")
})

test_that("a flipped gel mirrors every strip without splices", {
  images <- read_gels(make_blot())
  img <- images[1, ]
  gel <- one_strip(images, lanes = c(NA, "a", "b", "c", "d"), height = 1)
  flipped <- flip_gel(gel)
  expect_equal(tidygels:::kept_lanes(flipped), 5:1)
  expect_equal(tidygels:::lane_runs(flipped), list(5:1))
  # the pixels are the strip's, mirrored
  px <- tidygels:::strip_pixels(gel$strips[[1]], img)
  pm <- tidygels:::strip_pixels(gel$strips[[1]], img, tidygels:::lane_runs(flipped), mirror = TRUE)
  expect_equal(pm, px[, rev(seq_len(ncol(px)))], ignore_attr = TRUE)
  expect_equal(unique(attr(pm, "lane")), 5:1)
  gt <- suppressWarnings(tidygels:::gel_gtable(flipped))
  panel <- gt$grobs[[which(gt$layout$name == "panel-1")]]
  expect_length(Filter(function(g) inherits(g, "rastergrob"), panel$children), 1)
  expect_equal(as.numeric(gt$widths)[2], 5 * 4)
  # labels follow their lanes
  header <- gt$grobs[[which(gt$layout$name == "header-1")]]
  expect_equal(header$label, c("d", "c", "b", "a"))
  # removed and reordered lanes still use membrane numbers; the flip comes last
  both <- flipped |> remove_lanes(2) |> reorder_lanes(c(1, 4, 3, 5))
  expect_equal(tidygels:::kept_lanes(both), c(5L, 3L, 4L, 1L))
  expect_equal(tidygels:::lane_runs(both), list(5L, 3L, 4L, 1L))
  expect_equal(tidygels:::kept_lanes(flip_gel(flipped, FALSE)), 1:5)
  expect_error(flip_gel(gel, NA), "TRUE")
})

test_that("PDFs fall back to pdf() when Cairo can't be loaded", {
  images <- read_gels(make_blot())
  gel <- one_strip(images, height = 1)
  # as on macOS without XQuartz: Cairo is reported, but no device opens
  local_mocked_bindings(
    cairo_pdf = function(...) warning("failed to load cairo DLL"),
    .package = "grDevices"
  )
  pdf(NULL)
  own <- dev.cur()
  withr::defer(if (own %in% dev.list()) dev.off(own))
  f <- withr::local_tempfile(fileext = ".pdf")
  expect_equal(tidygels:::pdf_device(f), "pdf")
  dev.off()
  expect_equal(dev.cur(), own)
  f2 <- withr::local_tempfile(fileext = ".pdf")
  suppressWarnings(save_uncropped_gels(gel, f2)) |> expect_message("Saved")
  expect_true(file.exists(f2))
  # measuring text leaves the open device alone
  expect_gt(tidygels:::text_mm("abc", 7), 0)
  expect_equal(dev.cur(), own)
})
