# Round trips: object -> workspace_code -> evaluated on a fresh object ->
# the same placements (within the 4 digits the code is rounded to), and the
# same code again.
expect_round_trip <- function(gel, images, n_lanes = 5) {
  code <- tidygels:::workspace_code_of(gel)
  fresh <- eval_workspace(code, "apply_workspace", tidygel(images, n_lanes))
  p <- tidygels:::gel_placements(gel)
  q <- tidygels:::gel_placements(fresh)
  expect_equal(vapply(q$strips, `[[`, "", "name"), vapply(p$strips, `[[`, "", "name"))
  expect_equal(q, p, tolerance = 1e-3)
  expect_identical(unclass(tidygels:::workspace_code_of(fresh)), unclass(code))
  invisible(fresh)
}

test_that("strips round-trip, with span and borders", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    place_strip("Stat1 long", file = "blot.tif", from = c(30 / 120, 0.75), to = c(110 / 120, 0.75),
                span = c(2, 5), borders = c(0.2, 0.5, 0.75))
  fresh <- expect_round_trip(gel, images)
  # placed, not added
  expect_length(fresh$strips, 0)
  code <- tidygels:::workspace_code_of(gel)
  expect_equal(code[1], "apply_workspace <- function(x) {")
  expect_true(any(grepl(
    'place_strip("Stat1 long", file = "blot.tif", from = c(0.25, 0.75), to = c(0.9167, 0.75), span = c(2, 5), borders = c(0.2, 0.5, 0.75))',
    code, fixed = TRUE
  )))
})

test_that("added strips and their overrides round-trip as placements", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot", from = c(0.1, 0.45), to = c(0.9, 0.45), height = 1) |>
    add_strip("code only", file = "blot.tif", from = c(0.1, 0.7), to = c(0.9, 0.7))
  fresh <- expect_round_trip(gel, images)
  # what you see is what you get: the overridden line comes back
  expect_equal(fresh$placed$blot$from, c(0.1, 0.45))
  expect_equal(names(fresh$placed), c("blot", "code only"))
})

test_that("ladder and band label marks round-trip", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  gel <- tidygel(images, 5) |>
    place_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained",
                 sizes = c(100, 55)) |>
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(70, NA)) |>
    place_band_labels(file = "blot.tif", x = c(0.25, 0.25), y = c(0.45, 0.55))
  fresh <- expect_round_trip(gel, images)
  expect_equal(fresh$ladders[[1]]$ladder, "PageRuler Plus Prestained")
  expect_equal(fresh$ladders[[2]]$sizes, c(70, NA))
})

test_that("channels of one file are named in the code", {
  images <- read_gels(make_rgb())
  expect_equal(images$channel, c("red", "green"))
  gel <- tidygel(images, 5)
  expect_error(place_strip(gel, "a", file = "scan.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "give `channel`")
  gel <- gel |>
    place_strip("red", file = "scan.tif", channel = "red", from = c(0.1, 0.5), to = c(0.9, 0.5)) |>
    place_ladder(file = "scan.tif", channel = "green", x = 0.2, y = 0.6, sizes = 70)
  code <- tidygels:::workspace_code_of(gel)
  expect_true(any(grepl('file = "scan.tif", channel = "red"', code, fixed = TRUE)))
  expect_round_trip(gel, images)
  # the channels share a membrane: the green mark shows on the red strip
  gel <- add_strip(gel, "red")
  expect_equal(tidygels:::strip_marks(gel, gel$strips[[1]])$size, 70)
})

test_that("keyed verbs update on repeat and resolve keys right away", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot", height = 1) |>
    adjust_exposure(max = 200, strip = "blot")
  expect_error(add_strip(gel, "nope"), "Placed strips: \"blot\"")
  # a new placement moves the added strip, keeps its settings
  moved <- place_strip(gel, "blot", file = "blot.tif", from = c(0.1, 0.4), to = c(0.9, 0.4))
  expect_length(moved$strips, 1)
  expect_equal(moved$strips[[1]]$from, c(0.1, 0.4))
  expect_equal(moved$strips[[1]]$above, 0.5)
  expect_equal(moved$strips[[1]]$exposure$max, 200)
  # pasting a new workspace next to an old one gives the new geometry
  new_ws <- function(x) place_strip(x, "blot", file = "blot.tif", from = c(0.2, 0.3), to = c(0.8, 0.3))
  expect_equal(new_ws(gel)$strips[[1]]$from, c(0.2, 0.3))
  # the first strip's new borders reach the strips that take them over
  two <- gel |> add_strip("b2", file = "blot.tif", from = c(0.1, 0.7), to = c(0.9, 0.7))
  two <- add_strip(two, "blot", borders = c(0.1, 0.4, 0.6, 0.8))
  expect_equal(two$strips[[2]]$edges, two$strips[[1]]$edges)
})

test_that("the print method lists keys, marks and overrides", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("RFP", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    place_strip("Stat1 long", file = "blot.tif", from = c(10 / 120, 0.7), to = c(110 / 120, 0.7)) |>
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 70)) |>
    add_strip("RFP", from = c(0.1, 0.45), to = c(0.9, 0.45))
  out <- format(gel)
  expect_equal(out[1], "<tidygel> 1 image, 5 lanes")
  expect_equal(out[2], "Strips: RFP (added); Stat1 long (placed, not added)")
  expect_equal(out[3], "Ladder marks: blot.tif (2)")
  expect_equal(out[4], "Overridden in the script: RFP (line)")
  expect_output(expect_message(print(tidygel(images, 5)), "edit_workspace"), "<tidygel>")
})

test_that("workspace_code prints as code, empty as 'No changes'", {
  code <- tidygels:::new_workspace_code(c("place_strip(\"a\", file = \"a.tif\", from = c(0, 0), to = c(1, 1))"),
                                        "apply_wsp_v2")
  expect_output(print(code), "apply_wsp_v2 <- function\\(x\\) \\{\n  x \\|>\n    place_strip")
  expect_output(print(tidygels:::new_workspace_code(NULL)), "No changes")
  expect_length(tidygels:::new_workspace_code(NULL), 0)
})

test_that("edit_workspace() checks its name, the session and file names", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  expect_error(edit_workspace(gel, name = "1wsp"), "syntactic")
  expect_error(edit_workspace(gel), "interactive")
  expect_error(edit_workspace(list()), "needs a gel")
  d1 <- withr::local_tempdir()
  d2 <- withr::local_tempdir()
  expect_warning(twice <- read_gels(c(make_blot(d1), make_blot(d2))), "more than one folder")
  gel2 <- tidygel(twice, 5)
  expect_error(tidygels:::check_unique_files(gel2), "rename the raw files")
  expect_error(place_strip(gel2, "a", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "more than one folder")
})

test_that("ladders of one membrane are checked when the gel is drawn", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  images$membrane <- "m1"
  base <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  conflict <- base |>
    place_ladder(file = "white.tif", x = 0.1, y = 0.3, ladder = "PageRuler Plus Prestained", sizes = 100) |>
    place_ladder(file = "blot.tif", x = 0.1, y = 0.3, ladder = "Precision Plus Protein", sizes = 100)
  expect_error(suppressWarnings(tidygels:::gel_gtable(conflict)), "different ladders")
  apart <- base |>
    place_ladder(file = "white.tif", x = 0.1, y = 0.31, sizes = 150) |>
    place_ladder(file = "blot.tif", x = 0.1, y = 0.48, sizes = 150)
  w <- capture_warnings(tidygels:::gel_gtable(apart))
  expect_match(w, "150 .*0.31.*0.48", all = FALSE)
})

test_that("adjust_ladder() shows chosen sizes or hides the marks", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), height = 3) |>
    add_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.45, 0.55), sizes = c(100, 70))
  expect_equal(tidygels:::strip_marks(gel, gel$strips[[1]])$size, c(100, 70))
  expect_equal(tidygels:::strip_marks(adjust_ladder(gel, show = 70), gel$strips[[1]])$size, 70)
  expect_null(tidygels:::strip_marks(adjust_ladder(gel, show = FALSE), gel$strips[[1]]))
  expect_error(adjust_ladder(gel, show = "all"), "TRUE")
})

test_that("Copy code prints the code before the gadget stops", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  local_mocked_bindings(can_copy = function() TRUE, copy_code = function(code) invisible())
  stopped <- NULL
  local_mocked_bindings(stopApp = function(returnValue = invisible()) stopped <<- returnValue, .package = "shiny")
  shiny::testServer(tidygels:::gadget_server(gel, "wsp1"), {
    expect_output(session$setInputs(done = 1), "wsp1 <- function(.|\n)*\n}\n.*Copied `wsp1\\(\\)`")
    expect_s3_class(stopped, "workspace_code")
    expect_output(session$setInputs(cancel = 1), "No changes")
    expect_length(stopped, 0)
  })
})

test_that("edit_workspace() returns the gadget's code invisibly", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  withr::local_options(rlang_interactive = TRUE)
  code <- new_workspace_code(list(quote(place_strip(x, "a"))), "wsp1")
  local_mocked_bindings(runGadget = function(...) code, .package = "shiny")
  res <- withVisible(edit_workspace(gel, name = "wsp1"))
  expect_false(res$visible)
  expect_identical(res$value, code)
  # closing the window
  local_mocked_bindings(runGadget = function(...) NULL, .package = "shiny")
  expect_length(edit_workspace(gel), 0)
})

test_that("the source data gives the ladder sizes in the margin, pooled per membrane", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  images$membrane <- "m1"
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    place_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 70)) |>
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.62, 0.8), sizes = c(70, NA))
  blot <- gel$images[gel$images$id == "blot.tif", ]
  m <- tidygels:::margin_marks(gel, blot)
  # one tick per size, at the mean height; marks without size left out
  expect_equal(m$size, c(100, 70))
  expect_equal(m$y, c(0.3, 0.61))
  expect_equal(m$own, c(FALSE, TRUE))
  # nothing is drawn on the image but the raster, its frame and the box
  grobs <- tidygels:::image_overview_grobs(gel, blot, 7)
  expect_false(any(vapply(grobs, inherits, logical(1), "points")))
  expect_true(any(vapply(grobs, inherits, logical(1), "segments")))
  f <- withr::local_tempfile(fileext = ".pdf")
  expect_message(suppressWarnings(save_source_data(gel, f)), "Saved")
})

test_that("copy_note() tells whether the code was copied", {
  expect_match(copy_note("apply_workspace", TRUE), "Copied `apply_workspace\\(\\)`")
  expect_match(copy_note("apply_workspace", FALSE), "clipr")
})
