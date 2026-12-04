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
  images <- read_blots(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), height = 1,
              label = c("pSTAT1", "STAT1"))
  # the strip is referred to by its name
  expect_equal(tidygels:::strip_id(gel$strips[[1]]), "blot")
  expect_error(suppressWarnings(tidygels:::gel_gtable(gel)), "no band marks")

  # the box runs from y = 30 to 50 px; the mark at 60 px is outside
  gel <- place_bands(gel, "blot", x = c(30, 30, 30) / 120, y = c(45, 35, 60) / 80)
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
  # far enough apart: straight pointers, no staircase
  segs <- Filter(function(x) inherits(x, "segments"), g$children)[[1]]
  expect_length(segs$x0, 2)

  # close bands: the labels move apart and get staircase pointers
  close <- place_bands(gel, "blot", x = c(30, 30) / 120, y = c(39.5, 40.5) / 80)
  gt <- suppressWarnings(tidygels:::gel_gtable(close))
  g <- gt$grobs[[which(gt$layout$name == "label-1")]]
  segs <- Filter(function(x) inherits(x, "segments"), g$children)[[1]]
  expect_length(segs$x0, 6)

  # NA leaves a band without a label
  skip <- gel
  skip$strips[[1]]$label <- c("pSTAT1", NA)
  expect_equal(tidygels:::strip_labels(skip, skip$strips[[1]])$text, "pSTAT1")

  # the number of labels must match the marks
  wrong <- place_bands(gel, "blot", x = 30 / 120, y = 35 / 80)
  expect_error(suppressWarnings(tidygels:::gel_gtable(wrong)), "2 labels, but 1 band mark")
  # one label and one mark: it points at the band
  one <- tidygel(images, 5) |>
    add_strip("blot", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), height = 1, label = "Actin") |>
    place_bands("blot", x = 30 / 120, y = 35 / 80)
  expect_equal(tidygels:::strip_labels(one, one$strips[[1]])$target, 0.25)

  expect_error(add_strip(gel, "blot", from = c(0.1, 0.5), to = c(0.9, 0.5), label = c(NA, NA)), "label")
  expect_error(place_bands(gel, "blot", x = 0.5, y = c(0.1, 0.2)), "same length")
})

test_that("the gadget's Bands tool adds, selects, moves and deletes marks", {
  skip_if_not_installed("shiny")
  images <- read_blots(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), height = 1,
              label = c("pSTAT1", "STAT1"))
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot", tool = "bands",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 30, y = 45))
    session$setInputs(click = list(x = 30, y = 35))
    expect_equal(state$bands[[1]]$y, c(35, 45) / 80)
    ov <- tidygels:::gadget_overlay(gel, list(strips = state$strips, ladders = state$ladders, bands = state$bands),
                                    "blot", NULL, NULL, NULL)
    # the labels match the marks: each mark shows its label
    expect_equal(vapply(ov$bands, `[[`, "", "label"), c("pSTAT1", "STAT1"))
    # select the lower mark, nudge it, delete it
    session$setInputs(click = list(x = 30.5, y = 45))
    expect_equal(state$sel$type, "band")
    session$setInputs(key = list(key = "ArrowDown", shift = FALSE, t = 1))
    expect_equal(state$bands[[1]]$y[2], 46 / 80)
    session$setInputs(key = list(key = "Backspace", shift = FALSE, t = 2))
    expect_equal(state$bands[[1]]$y, 35 / 80)
    ov <- tidygels:::gadget_overlay(gel, list(strips = state$strips, ladders = state$ladders, bands = state$bands),
                                    "blot", NULL, NULL, NULL)
    # one mark for two labels: numbered
    expect_equal(ov$bands[[1]]$label, "1")
  })
})
