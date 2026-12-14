test_that("labels are spread apart as little as possible, inside the strip", {
  spread <- tidygels:::spread_labels
  # far apart: unchanged
  expect_equal(spread(c(2, 8), h = 2, H = 10), c(2, 8))
  # too close: both move, symmetrically, to one line height apart
  expect_equal(spread(c(5, 5.5), h = 2, H = 10), c(4.25, 6.25))
  # three close labels around the middle one
  expect_equal(spread(c(4, 5, 6), h = 2, H = 20), c(3, 5, 7))
  # kept inside the strip
  expect_equal(spread(c(0.2, 0.5), h = 2, H = 10), c(1, 3))
  expect_equal(spread(c(9.8, 9.9), h = 2, H = 10), c(7, 9))
  # too many for the strip: spread evenly around its middle
  expect_equal(spread(c(1, 2, 3), h = 4, H = 10), c(1, 5, 9))
  expect_equal(spread(numeric(), h = 2, H = 10), numeric())
})

test_that("band marks give a strip several labels", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  show <- function(data, ...) add_strip(tidygel(data), "blot", height = 1, ...)
  gel <- show(data, bands = c("pSTAT1", "STAT1"))
  # the strip is referred to by its key
  expect_equal(gel$strips[[1]]$name, "blot")
  expect_error(suppressWarnings(tidygels:::gel_gtable(gel)), "no band marks")

  # the box runs from y = 30 to 50 px; the mark at 60 px is outside
  data <- mark_bands(data, file = "blot.tif", x = c(30, 30, 30) / 120, y = c(45, 35, 60) / 80)
  gel <- show(data, bands = c("pSTAT1", "STAT1"))
  expect_equal(gel$bands[[1]]$y, c(35, 45, 60) / 80)
  expect_equal(tidygels:::strip_bands(gel, gel$strips[[1]]), c(0.25, 0.75))
  lab <- tidygels:::strip_labels(gel, gel$strips[[1]])
  expect_equal(lab$text, c("pSTAT1", "STAT1"))
  expect_equal(lab$target, c(0.25, 0.75))

  # a strip of 10 mm: the bands are 5 mm apart, room for both labels
  gt <- suppressWarnings(tidygels:::gel_gtable(adjust_size(gel, lane_width = 10)))
  g <- gt$grobs[[which(gt$layout$name == "label-1")]]
  texts <- Filter(function(x) inherits(x, "text"), g$children)[[1]]
  expect_equal(texts$label, c("pSTAT1", "STAT1"))
  # far enough apart: straight pointers, two points each
  lines <- Filter(function(x) inherits(x, "polyline"), g$children)[[1]]
  expect_equal(as.vector(table(lines$id)), c(2, 2))

  # close bands: the labels move apart and get dog-leg pointers (out,
  # diagonally across, in: four points each)
  close <- mark_bands(data, file = "blot.tif", x = c(30, 30) / 120, y = c(39.5, 40.5) / 80)
  gt <- suppressWarnings(tidygels:::gel_gtable(show(close, bands = c("pSTAT1", "STAT1"))))
  g <- gt$grobs[[which(gt$layout$name == "label-1")]]
  lines <- Filter(function(x) inherits(x, "polyline"), g$children)[[1]]
  expect_equal(as.vector(table(lines$id)), c(4, 4))

  # NA leaves a band without a label
  skip <- gel
  skip$strips[[1]]$bands <- c("pSTAT1", NA)
  expect_equal(tidygels:::strip_labels(skip, skip$strips[[1]])$text, "pSTAT1")

  # the number of labels must match the marks
  wrong <- show(mark_bands(data, file = "blot.tif", x = 30 / 120, y = 35 / 80), bands = c("pSTAT1", "STAT1"))
  expect_error(suppressWarnings(tidygels:::gel_gtable(wrong)), "2 labels in `bands`, but 1 band mark")
  # one label and one mark: it points at the band
  one <- show(mark_bands(data, file = "blot.tif", x = 30 / 120, y = 35 / 80), label = "Actin")
  expect_equal(tidygels:::strip_labels(one, one$strips[[1]])$target, 0.25)

  expect_error(add_strip(tidygel(data), "blot", label = c(NA, NA)), "label")
  expect_error(mark_bands(data, file = "blot.tif", x = 0.5, y = c(0.1, 0.2)), "same length")
})

test_that("the gadget's Bands tool adds, selects, moves and deletes marks", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "bands",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 30, y = 45))
    session$setInputs(click = list(x = 30, y = 35))
    expect_equal(state$bands[[1]]$y, c(35, 45) / 80)
    ov <- tidygels:::gadget_overlay(gel, list(strips = state$strips, ladders = state$ladders, bands = state$bands),
                                    "blot.tif", NULL, NULL, NULL)
    # plain arrows: no texts
    expect_length(ov$bands, 2)
    expect_null(ov$bands[[1]]$label)
    # select the lower mark, nudge it, delete it
    session$setInputs(click = list(x = 30.5, y = 45))
    expect_equal(state$sel$type, "band")
    session$setInputs(key = list(key = "ArrowDown", shift = FALSE, t = 1))
    expect_equal(state$bands[[1]]$y[2], 46 / 80)
    session$setInputs(key = list(key = "Backspace", shift = FALSE, t = 2))
    expect_equal(state$bands[[1]]$y, 35 / 80)
  })
})
