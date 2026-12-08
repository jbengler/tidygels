test_that("the gadget state keeps the script's arguments and the ladder's skips", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5), above = 0.3, label = "Actin") |>
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained",
                 sizes = c(100, 55))
  st <- tidygels:::gadget_state(gel)
  expect_equal(st$strips[[1]]$args$above, 0.3)
  expect_equal(st$strips[[1]]$name, "blot")
  # skipped bands survive the round trip
  expect_equal(st$ladders[[1]]$skip, c(0, 1))
  expect_equal(tidygels:::ladder_sizes(st$ladders[[1]]), c(100, 55))
})

test_that("the gadget draws lines and marks ladders from clicks", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 20, y = 40))
    session$setInputs(click = list(x = 100, y = 41))
    expect_length(state$strips, 1)
    expect_equal(state$strips[[1]]$from, c(20 / 120, 0.5))
    # select the end of the line and move it
    session$setInputs(click = list(x = 100.5, y = 41))
    expect_equal(state$sel$end, "to")
    session$setInputs(click = list(x = 98, y = 44))
    expect_equal(state$strips[[1]]$to, c(98 / 120, 44 / 80))
    # a second line on the same image gets its own name
    session$setInputs(click = list(x = 20, y = 70))
    session$setInputs(click = list(x = 100, y = 70))
    expect_equal(state$strips[[2]]$name, "blot_2")

    session$setInputs(tool = "ladder", ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 10, y = 20))
    session$setInputs(click = list(x = 10, y = 50))
    session$setInputs(click = list(x = 10, y = 35))
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), c(130, 100, 70))
    # select the lowest mark and skip a band
    session$setInputs(click = list(x = 10, y = 50))
    session$setInputs(key = list(key = "s", shift = FALSE))
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), c(130, 100, 55))
    session$setInputs(key = list(key = "S", shift = TRUE))
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), c(130, 100, 70))
    session$setInputs(key = list(key = "s", shift = FALSE))
    expect_output(
      code <- with_mocked_bindings(
        tidygels:::gadget_done(gel, list(strips = state$strips, ladders = state$ladders), "fig"),
        can_copy = function() FALSE
      ),
      "fig <- function\\(x\\)"
    )
    expect_s3_class(code, "workspace_code")
    out <- eval_workspace(code, "fig", tidygel(images, 5))
    expect_equal(names(out$placed), c("blot", "blot_2"))
    expect_length(out$strips, 0)
    expect_equal(out$ladders[[1]]$sizes, c(130, 100, 55))
  })
})

test_that("keys delete, nudge and deselect", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot") |>
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained", anchor = 100)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "100")
    # select the end of the line and nudge it
    session$setInputs(click = list(x = 110, y = 40))
    session$setInputs(key = list(key = "ArrowUp", shift = FALSE))
    expect_equal(state$strips[[1]]$to, c(110 / 120, 39 / 80))
    session$setInputs(key = list(key = "Escape", shift = FALSE))
    expect_null(state$sel)
    # Backspace deletes the selected line
    session$setInputs(click = list(x = 10, y = 40))
    session$setInputs(key = list(key = "Backspace", shift = FALSE))
    expect_length(state$strips, 0)
    # a mark nudged past its neighbour stays selected
    session$setInputs(tool = "ladder")
    session$setInputs(click = list(x = 12, y = 24))
    for (i in 1:30) session$setInputs(key = list(key = "ArrowDown", shift = FALSE, t = i))
    expect_equal(state$ladders[[1]]$y, c(48, 54) / 80)
    expect_equal(state$sel$j, 2)
    session$setInputs(key = list(key = "Delete", shift = FALSE))
    expect_equal(state$ladders[[1]]$y, 48 / 80)
    # a new first size applies to the marks of the image
    session$setInputs(anchor = "70")
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), 70)
  })
})

test_that("line ends, marks and new lines can be dragged", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot") |>
    place_ladder(file = "blot.tif", x = 0.1, y = 0.3, sizes = 70)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    # press on the end of the line (the plot's click fires on mousedown),
    # then release elsewhere: only the release point reaches R
    session$setInputs(click = list(x = 110, y = 40))
    expect_equal(state$press$end, "to")
    session$setInputs(drag_end = list(x = 104, y = 44))
    expect_equal(state$strips[[1]]$to, c(104 / 120, 44 / 80))
    expect_null(state$sel)
    expect_null(state$press)
    # a press on empty space and a drag draw a new line
    session$setInputs(click = list(x = 20, y = 70))
    session$setInputs(drag_end = list(x = 100, y = 71))
    expect_length(state$strips, 2)
    expect_equal(state$strips[[2]]$to, c(100 / 120, 71 / 80))
    # drag a ladder mark
    session$setInputs(tool = "ladder")
    session$setInputs(click = list(x = 12, y = 24))
    session$setInputs(drag_end = list(x = 13, y = 30))
    expect_equal(state$ladders[[1]]$y, 30 / 80)
    expect_length(state$ladders[[1]]$y, 1)
  })
})

test_that("the overlay sent to the browser matches the strip's box", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(0.1, 0.4), to = c(0.9, 0.55), span = c(2, 5)) |>
    remove_lanes(3) |>
    place_ladder(file = "blot.tif", x = 0.1, y = 0.3, sizes = 70)
  st <- tidygels:::gadget_state(gel)
  ov <- tidygels:::gadget_overlay(gel, st, "blot.tif", sel = NULL, pending = c(0.2, 0.2), span = c(2, 4))
  s <- ov$strips[[1]]
  # rebuild the corners the way the browser does
  d <- s$to - s$from
  at <- function(t, v) s$from + t * d + v * c(-d[2], d[1])
  t <- range(s$edges)
  box <- rbind(at(t[1], -s$above), at(t[2], -s$above), at(t[2], s$below), at(t[1], s$below))
  cr <- tidygels:::strip_corners(gel$strips[[1]], images)
  expect_equal(unname(box), cbind(cr$x, cr$y))
  expect_length(s$hidden, 1)
  expect_equal(ov$marks[[1]]$label, "70")
  expect_equal(ov$pending, c(24, 16))
  # a new line between lanes 2 and 4 runs from the left edge of lane 2
  expect_equal(ov$template$edges[2], 0)
  expect_equal(ov$template$edges[5], 1)
})

test_that("lane dividers can be dragged and later lines take them over", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot")
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    # the divider between lanes 3 and 4 sits at x = 70; grab it inside the box
    session$setInputs(click = list(x = 71, y = 48))
    expect_equal(state$press$type, "divider")
    expect_equal(state$press$k, 4)
    session$setInputs(drag_end = list(x = 75, y = 30))
    expect_equal(state$strips[[1]]$args$borders, c(0.2, 0.4, 0.65, 0.8))
    # it can't pass its neighbour
    session$setInputs(click = list(x = 75, y = 40))
    session$setInputs(drag_end = list(x = 115, y = 40))
    expect_lt(state$strips[[1]]$args$borders[3], 0.8)
    # a new line starts with the first line's dividers
    session$setInputs(click = list(x = 10, y = 70))
    session$setInputs(click = list(x = 110, y = 70))
    built <- tidygels:::gadget_strips(gel, state$strips)
    expect_equal(built[[2]]$edges, built[[1]]$edges)
    expect_null(state$strips[[2]]$args$borders)
  })
})

test_that("the gadget shows marks and strips of the whole membrane", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  images$membrane <- "m1"
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    place_ladder(file = "white.tif", x = 0.1, y = 0.375, sizes = 100)
  st <- tidygels:::gadget_state(gel)
  ov <- tidygels:::gadget_overlay(gel, st, "white.tif", sel = NULL, pending = NULL, span = NULL)
  expect_length(ov$strips, 0)
  expect_length(ov$ghosts, 1)
  expect_equal(ov$ghosts[[1]]$from, c(5, 20))
  ov2 <- tidygels:::gadget_overlay(gel, st, "blot.tif", sel = NULL, pending = NULL, span = NULL)
  expect_true(ov2$marks[[1]]$other)
  expect_equal(c(ov2$marks[[1]]$x, ov2$marks[[1]]$y), c(12, 30))
  skip_if_not_installed("shiny")
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "ladder",
                      ladder = "PageRuler Plus Prestained", anchor = "70")
    # the white-light mark can be grabbed on the signal image
    session$setInputs(click = list(x = 12, y = 30))
    expect_equal(state$press$i, 1)
    session$setInputs(drag_end = list(x = 12, y = 32))
    expect_equal(state$ladders[[1]]$y, 32 / 80)
    # a new mark goes to the image shown
    session$setInputs(click = list(x = 12, y = 60))
    expect_length(state$ladders, 2)
    expect_equal(state$ladders[[2]]$image, "blot.tif")
  })
})

test_that("the display range is set per image", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  # a dark background is inverted; values outside the range are clipped
  blot <- images[1, ]
  r <- tidygels:::gadget_raster(blot, c(25, 76))
  m <- tidygels:::gadget_pixels(blot)
  g <- 1 - pmin(pmax((m - 25) / 51, 0), 1)
  expect_equal(as.vector(col2rgb(r[40, 40])[1, ]), round(255 * g[40, 40]), tolerance = 1)
  expect_equal(as.character(r[1, 1]), "#FFFFFF")
  expect_equal(tidygels:::auto_range(m), c(25, 255))
  skip_if_not_installed("shiny")
  gel <- tidygel(images, 5)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line", range = c(0, 255))
    session$setInputs(range = c(10, 100))
    session$elapse(200)
    expect_equal(ranges[["blot.tif"]], c(10, 100))
    # another image starts at its full range; the slider's move there is
    # not stored for it
    session$setInputs(image = "white.tif")
    session$setInputs(range = c(0, 255))
    session$elapse(200)
    expect_null(ranges[["white.tif"]])
    session$setInputs(range = c(50, 200))
    session$elapse(200)
    expect_equal(ranges[["white.tif"]], c(50, 200))
    expect_equal(ranges[["blot.tif"]], c(10, 100))
  })
})

test_that("images are numbered buttons, with the file name as tooltip", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_rgb(dir)))
  gel <- tidygel(images, 5)
  imgs <- tidygels:::membrane_images(gel, "scan.tif:red")
  expect_equal(imgs, c("scan.tif:red", "scan.tif:green"))
  ch <- tidygels:::image_choices(gel, imgs)
  expect_equal(ch$choiceValues, imgs)
  expect_equal(as.character(ch$choiceNames[[2]]), '<span title="scan.tif, channel green">2</span>')
  expect_equal(tidygels:::image_label(gel, "blot.tif"), "blot.tif")
})

test_that("a click on the other end selects it; a line can't shrink to a point", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 20, y = 40))
    session$setInputs(click = list(x = 100, y = 41))
    line <- state$strips[[1]]
    # select the end point, then click the start point: it is selected,
    # nothing moves
    session$setInputs(click = list(x = 100, y = 41))
    expect_equal(state$sel$end, "to")
    session$setInputs(click = list(x = 20, y = 40))
    expect_equal(state$sel$end, "from")
    expect_equal(state$strips[[1]]$from, line$from)
    expect_equal(state$strips[[1]]$to, line$to)
    expect_length(state$strips, 1)
    # dragging an end onto the other end is refused
    session$setInputs(click = list(x = 100, y = 41))
    session$setInputs(drag_end = list(x = 21, y = 40))
    expect_equal(state$strips[[1]]$to, line$to)
    # an end moved by a click on empty space
    session$setInputs(click = list(x = 100, y = 41))
    session$setInputs(click = list(x = 90, y = 50))
    expect_equal(state$strips[[1]]$to, c(90 / 120, 50 / 80))
    expect_null(state$sel)
  })
})

test_that("the key field renames a strip when the key is committed", {
  skip_if_not_installed("shiny")
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line", strip_key = "",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 20, y = 40))
    session$setInputs(click = list(x = 100, y = 41))
    # the new strip is the field's target, without selecting a line end
    expect_equal(state$key_strip, 1)
    expect_null(state$sel)
    # typing alone renames nothing
    session$setInputs(strip_key = "RFP")
    expect_equal(state$strips[[1]]$name, "blot")
    # committing does (Enter or leaving the field), also after the next
    # click has moved the field on: the commit names the old key
    session$setInputs(click = list(x = 20, y = 70))
    session$setInputs(strip_key_commit = list(from = "blot", to = "RFP", t = 1))
    expect_equal(state$strips[[1]]$name, "RFP")
    session$setInputs(click = list(x = 100, y = 70))
    expect_equal(state$strips[[2]]$name, "blot")
    # keys stay unique; empty keys are ignored
    session$setInputs(strip_key_commit = list(from = "blot", to = "RFP", t = 2))
    expect_equal(state$strips[[2]]$name, "blot")
    session$setInputs(strip_key_commit = list(from = "blot", to = " ", t = 3))
    expect_equal(state$strips[[2]]$name, "blot")
    # selecting a line end makes its strip the field's target
    session$setInputs(key = list(key = "Escape", shift = FALSE))
    session$setInputs(click = list(x = 100, y = 41))
    expect_equal(state$key_strip, 1)
  })
})
