# The gadget's state for two strips (the second with its own span and
# dividers), a ladder and band marks, as Done receives it.
example_result <- function() {
  list(
    strips = list(
      list(name = "blot", image = "blot", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5),
           args = list(), in_code = FALSE, fixed = character()),
      list(name = "blot 2", image = "blot", from = c(30 / 120, 0.75), to = c(110 / 120, 0.75),
           args = list(span = c(2L, 5L), borders = c(0.2, 0.5, 0.75)), in_code = FALSE, fixed = character())
    ),
    ladders = list(list(image = "blot", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 55),
                        ladder = "PageRuler Plus Prestained", anchor = 100, skip = c(0, 1))),
    bands = list(list(image = "blot", x = c(30, 30) / 120, y = c(35, 45) / 80))
  )
}

done <- function(gel, result, name, file) {
  capture.output(suppressMessages(out <- tidygels:::gadget_done(gel, result, name, file)))
  out
}

test_that("Done writes a placement function that load_placement() applies", {
  images <- read_blots(make_blot())
  file <- file.path(withr::local_tempdir(), "placements.R")
  gel <- tidygel(images, 5)
  expect_error(draw_strips(gel, file = file), "Name the placement")

  out <- done(gel, example_result(), "fig1", file)
  code <- readLines(file)
  expect_match(code[1], "^# Placements")
  expect_true("fig1 <- function(gel) {" %in% code)
  expect_true(any(grepl('place_images(blot = "blot.tif")', code, fixed = TRUE)))
  expect_true(any(grepl('place_strip("blot 2", image = "blot", from = c(0.25, 0.75), to = c(0.9167, 0.75), span = c(2, 5), borders = c(0.2, 0.5, 0.75))', code, fixed = TRUE)))
  expect_true(any(grepl('place_ladder("blot", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained", sizes = c(100, 55))', code, fixed = TRUE)))
  expect_true(any(grepl("place_bands", code, fixed = TRUE)))
  # the returned gel: the new strips added, the placement loaded
  expect_equal(vapply(out$strips, `[[`, character(1), "name"), c("blot", "blot 2"))
  expect_equal(out$placement, list(name = "fig1", file = file))

  gel <- tidygel(images, 5) |>
    load_placement("fig1", file = file) |>
    add_strip("blot", height = 1, label = c("upper", "lower")) |>
    add_strip("blot 2", label = "Actin")
  expect_equal(gel$strips[[1]]$from, c(0.0833, 0.5))
  expect_equal(gel$strips[[2]]$span, c(2L, 5L))
  expect_equal(gel$ladders[[1]]$sizes, c(100, 55))
  expect_equal(tidygels:::strip_labels(gel, gel$strips[[1]])$text, c("upper", "lower"))
  # points in the code win
  moved <- tidygel(images, 5) |> load_placement("fig1", file = file) |>
    add_strip("blot 2", from = c(0.1, 0.4), to = c(0.9, 0.4))
  expect_equal(moved$strips[[1]]$from, c(0.1, 0.4))
  expect_equal(moved$strips[[1]]$span, c(2L, 5L))

  expect_error(load_placement(tidygel(images, 5), "fig9", file = file), "no placement")
  expect_error(add_strip(tidygel(images, 5) |> load_placement("fig1", file = file), "other"), "has no strip")
  expect_error(add_strip(tidygel(images, 5), "other"), "load_placement")
})

test_that("Done replaces the loaded placement and adds new ones", {
  images <- read_blots(make_blot())
  file <- file.path(withr::local_tempdir(), "placements.R")
  gel <- tidygel(images, 5)
  done(gel, example_result(), "fig1", file)
  # a hand-written comment and a second function survive
  cat("\n# my note\nfig2 <- function(gel) {\n  gel\n}\n", file = file, append = TRUE)

  gel <- tidygel(images, 5) |> load_placement("fig1", file = file) |> add_strip("blot")
  st <- tidygels:::gadget_state(gel)
  # the placed strip the script doesn't add is shown too
  expect_equal(vapply(st$strips, `[[`, character(1), "name"), c("blot", "blot 2"))
  expect_equal(vapply(st$strips, `[[`, logical(1), "in_code"), c(TRUE, FALSE))
  st$strips[[1]]$to <- c(0.9, 0.52)
  out <- done(gel, st, NULL %||% gel$placement$name, file)
  code <- readLines(file)
  expect_equal(sum(code == "fig1 <- function(gel) {"), 1)
  expect_true("# my note" %in% code)
  expect_true("fig2 <- function(gel) {" %in% code)
  expect_equal(out$strips[[1]]$to, c(0.9, 0.52))
  expect_equal(length(tidygels:::placement_defs(file)), 2)

  # a new name adds a function
  done(gel, st, "fig1_v2", file)
  expect_equal(names(tidygels:::placement_defs(file)), c("fig1", "fig2", "fig1_v2"))

  # deleting a strip the script adds: a warning, and the strip is left out
  st$strips <- st$strips[2]
  expect_warning(out <- done(gel, st, "fig1", file), "deleted in the gadget")
  expect_equal(vapply(out$strips, `[[`, character(1), "name"), "blot 2")
})

test_that("placements hold only place_*() calls", {
  images <- read_blots(make_blot())
  file <- withr::local_tempfile(fileext = ".R")
  writeLines(c(
    "ok <- function(gel) {",
    "  gel |> place_strip(\"blot\", from = c(0.1, 0.5), to = c(0.9, 0.5))",
    "}",
    "bad <- function(gel) {",
    "  unlink(\"x\")",
    "  gel |> place_strip(\"blot\", from = c(0.1, 0.5), to = c(0.9, 0.5))",
    "}",
    "stop(\"the file is never run\")"
  ), file)
  gel <- load_placement(tidygel(images, 5), "ok", file = file)
  expect_equal(names(gel$placed), "blot")
  expect_error(load_placement(tidygel(images, 5), "bad", file = file), "unlink")
  expect_error(load_placement(tidygel(images, 5), "ok", file = "nope.R"), "doesn't exist")
})

test_that("place_images() warns when an image points to another file", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, 5)
  expect_silent(place_images(gel, blot = "blot.tif", gone = "x.tif"))
  expect_warning(place_images(gel, blot = "other.tif"), "another file")
  expect_warning(gel <- place_strip(gel, "x", image = "gone", from = c(0.1, 0.5), to = c(0.9, 0.5)), "left out")
  expect_length(gel$placed, 0)
})

test_that("unused placed strips get a message when the gel is drawn", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    place_strip("blot 2", image = "blot", from = c(10 / 120, 0.75), to = c(110 / 120, 0.75)) |>
    add_strip("blot")
  expect_message(suppressWarnings(tidygels:::gel_gtable(gel)), 'add_strip\\("blot 2"\\)')
  expect_no_message(suppressWarnings(tidygels:::gel_gtable(add_strip(gel, "blot 2"))))
})

test_that("the recipe shows the whole pipeline, with the placement's calls", {
  images <- read_blots(make_blot())
  file <- file.path(withr::local_tempdir(), "placements.R")
  done(tidygel(images, 5), example_result(), "fig1", file)
  gel <- tidygel(images, n_lanes = 5) |>
    label_lanes(c(NA, "a", "b", "c", "d")) |>
    load_placement("fig1", file = file) |>
    add_strip("blot", height = 1, label = c("upper", "lower")) |>
    adjust_exposure(max = "p99")
  r <- gel_recipe(gel)
  expect_s3_class(r, "tidygel_recipe")
  expect_match(r[1], "# images")
  expect_true(any(grepl("blot  blot      blot.tif  grey", r, fixed = TRUE)))
  steps <- r[!startsWith(r, "#")]
  expect_equal(steps[1], "tidygel(images, n_lanes = 5L) |>")
  expect_equal(steps[2], '  label_lanes(labels = c(NA, "a", "b", "c", "d")) |>')
  expect_match(steps[3], paste0('  # load_placement(name = "fig1", file = "', file, '"):'), fixed = TRUE)
  expect_match(steps[4], '    place_images(blot = "blot.tif") |>', fixed = TRUE)
  expect_match(steps[length(steps)], '  adjust_exposure(max = "p99")', fixed = TRUE)
  expect_false(endsWith(steps[length(steps)], "|>"))
  expect_output(print(r), "place_strip")
  # the recipe builds the same gel again
  again <- tidygels:::replay_recipe(gel)
  expect_equal(again$strips, gel$strips)
  expect_equal(again$placed, gel$placed)
})
