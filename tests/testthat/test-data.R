# Round trips: data -> data_code -> evaluated with the same inputs -> the
# same placements (within the 4 digits the code is rounded to), and the
# same code again.
expect_round_trip <- function(data, images, lanes = 5) {
  code <- tidygels:::data_code_of(data)
  fresh <- eval_data_code(code, images = images, lanes = lanes)
  p <- tidygels:::gel_placements(data)
  q <- tidygels:::gel_placements(fresh)
  expect_equal(vapply(q$strips, `[[`, "", "name"), vapply(p$strips, `[[`, "", "name"))
  expect_equal(q, p, tolerance = 1e-3)
  expect_identical(unclass(tidygels:::data_code_of(fresh)), unclass(code))
  invisible(fresh)
}

test_that("strips round-trip, with span and borders", {
  images <- read_gels(make_blot())
  lanes <- 5
  data <- gel_data(images, lanes = lanes) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_strip("Stat1 long", file = "blot.tif", from = c(30 / 120, 0.75), to = c(110 / 120, 0.75),
                span = c(2, 5), lane_borders = c(0.2, 0.5, 0.75))
  expect_round_trip(data, images)
  code <- tidygels:::data_code_of(data)
  expect_equal(as.character(code)[1:3], c(
    "# Data from edit_data(blots)",
    "blots <-",
    "  gel_data(images, lanes = lanes) |>"
  ))
  expect_true(any(grepl(
    '  mark_strip("Stat1 long", file = "blot.tif", from = c(0.25, 0.75), to = c(0.9167, 0.75), span = c(2, 5), lane_borders = c(0.2, 0.5, 0.75))',
    code, fixed = TRUE
  )))
  expect_false(any(grepl("\\|>$", code[length(code)])))
})

test_that("the code names the inputs as gel_data() was given them", {
  images <- read_gels(make_blot())
  my_images <- images
  # names and constants come back as written
  code <- tidygels:::data_code_of(gel_data(my_images, lanes = c(NA, "a", "b", "c", "d")), "wb5")
  expect_equal(as.character(code), c("# Data from edit_data(wb5)", 'wb5 <- gel_data(my_images, lanes = c(NA, "a", "b", "c", "d"))'))
  expect_length(attr(code, "undefined"), 0)
  expect_equal(tidygels:::input_code(quote(5)), "5")
  # a name piped in is a name (the pipe rewrites the call)
  expect_length(attr(tidygels:::data_code_of(images |> gel_data(lanes = 5)), "undefined"), 0)
  # code can't be written back: placeholders and a hint
  path <- images$filepath
  piped <- read_gels(path) |> gel_data(lanes = rep("", 5))
  code <- tidygels:::data_code_of(piped)
  expect_equal(as.character(code)[2], "blots <- gel_data(images, lanes = lanes)")
  expect_equal(attr(code, "undefined"), c("images", "lanes"))
  expect_match(paste(tidygels:::inputs_hint(code), collapse = "\n"), "Define them above")
  expect_length(tidygels:::inputs_hint(tidygels:::data_code_of(gel_data(images, 5))), 0)
})

test_that("a repeated mark_strip() key updates the strip argument by argument", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5), lane_borders = c(0.2, 0.4, 0.6, 0.8))
  # only the dividers change
  upd <- mark_strip(data, "blot", lane_borders = c(0.1, 0.4, 0.6, 0.8))
  expect_equal(upd$placed$blot$from, c(0.1, 0.5))
  expect_equal(upd$placed$blot$borders, c(0.1, 0.4, 0.6, 0.8))
  # only the line changes, the dividers stay
  upd <- mark_strip(data, "blot", from = c(0.1, 0.4), to = c(0.9, 0.4))
  expect_equal(upd$placed$blot$borders, c(0.2, 0.4, 0.6, 0.8))
  # a new span drops the old dividers
  upd <- mark_strip(data, "blot", span = c(2, 5))
  expect_null(upd$placed$blot$borders)
  expect_error(mark_strip(data, "blot", from = c(0.1, 0.4)), "both")
  expect_error(mark_strip(data, "new", lane_borders = 0.5), "needs")
})

test_that("marks belong to the data, display to the figure", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  gel <- tidygel(data) |> add_strip("blot", height = 1)
  expect_error(mark_strip(gel, "x", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "not a figure")
  expect_error(mark_bands(gel, file = "blot.tif", x = 0.1, y = 0.5), "not a figure")
  expect_error(mark_strip(images, "x"), "must be data from")
  # one data object feeds several figures
  a <- tidygel(data) |> add_strip("blot", height = 1)
  b <- tidygel(data) |> add_strip("blot", height = 3)
  expect_equal(a$strips[[1]]$from, b$strips[[1]]$from)
  expect_false(identical(a$strips[[1]]$above, b$strips[[1]]$above))
})

test_that("ladder and band label marks round-trip", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  data <- gel_data(images, lanes = 5) |>
    mark_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained",
                 sizes = c(100, 55)) |>
    mark_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(70, NA)) |>
    mark_bands(file = "blot.tif", x = c(0.25, 0.25), y = c(0.45, 0.55))
  fresh <- expect_round_trip(data, images)
  expect_equal(fresh$ladders[[1]]$ladder, "PageRuler Plus Prestained")
  expect_equal(fresh$ladders[[2]]$sizes, c(70, NA))
})

test_that("channels of one file are named in the code", {
  images <- read_gels(make_rgb())
  expect_equal(images$channel, c("red", "green"))
  data <- gel_data(images, lanes = 5)
  expect_error(mark_strip(data, "a", file = "scan.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "give `channel`")
  data <- data |>
    mark_strip("red", file = "scan.tif", channel = "red", from = c(0.1, 0.5), to = c(0.9, 0.5)) |>
    mark_ladder(file = "scan.tif", channel = "green", x = 0.2, y = 0.6, sizes = 70)
  code <- tidygels:::data_code_of(data)
  expect_true(any(grepl('file = "scan.tif", channel = "red"', code, fixed = TRUE)))
  expect_round_trip(data, images)
  # the channels share a membrane: the green mark shows on the red strip
  gel <- add_strip(tidygel(data), "red")
  expect_equal(tidygels:::strip_marks(gel, gel$strips[[1]])$size, 70)
})

test_that("keys resolve right away; a strip is added once", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_strip("b2", file = "blot.tif", from = c(0.1, 0.7), to = c(0.9, 0.7))
  gel <- tidygel(data) |>
    add_strip("blot", height = 1) |>
    adjust_exposure(max = 200, strip = "blot")
  expect_error(add_strip(gel, "nope"), "Marked strips: \"blot\" and \"b2\"")
  expect_error(add_strip(gel, "blto"), "Did you mean \"blot\"")
  expect_error(mark_strip(data, "x", file = "blto.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "Did you mean")
  expect_error(add_strip(gel, "blot", height = 2), "already in the figure")
  # the first strip's borders reach the strips that take them over
  bordered <- mark_strip(data, "blot", lane_borders = c(0.1, 0.4, 0.6, 0.8))
  two <- tidygel(bordered) |> add_strip("blot") |> add_strip("b2")
  expect_equal(two$strips[[2]]$edges, two$strips[[1]]$edges)
})

test_that("the print methods list keys and marks", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("RFP", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_strip("Stat1 long", file = "blot.tif", from = c(10 / 120, 0.7), to = c(110 / 120, 0.7)) |>
    mark_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 70))
  expect_equal(format(data), c(
    "<gel_data> 1 image, 5 lanes",
    "Membrane blot:",
    "  blot.tif: strip RFP, strip Stat1 long, ladder marks (2)"
  ))
  gel <- add_strip(tidygel(data), "RFP")
  expect_equal(format(gel), c(
    "<tidygel> 1 image, 5 lanes",
    "Membrane blot:",
    "  blot.tif: RFP (added; ladder 100/70), Stat1 long (marked, not added), ladder marks (2)"
  ))
  expect_output(expect_message(print(gel_data(images, 5)), "edit_data"), "<gel_data>")
  expect_output(expect_message(print(tidygel(gel_data(images, 5))), "edit_data"), "<tidygel>")
  expect_output(expect_message(print(tidygel(data)), "Add the marked strips"), "RFP \\(marked, not added\\)")
})

test_that("data_code prints as code, empty as 'No changes'", {
  code <- tidygels:::new_data_code(c("mark_strip(\"a\", file = \"a.tif\", from = c(0, 0), to = c(1, 1))"),
                                   list(images = quote(images), lanes = quote(5)), "blots_v2")
  expect_output(print(code), "blots_v2 <-\n  gel_data\\(images, lanes = 5\\) \\|>\n  mark_strip")
  expect_output(print(tidygels:::new_data_code(NULL)), "No changes")
  expect_length(tidygels:::new_data_code(NULL), 0)
})

test_that("edit_data() checks its input, the session and file names", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5)
  expect_error(edit_data(data), "interactive")
  expect_error(edit_data(list()), "needs data")
  expect_error(edit_data(tidygel(data)), "not a figure")
  d1 <- withr::local_tempdir()
  d2 <- withr::local_tempdir()
  expect_warning(twice <- read_gels(c(make_blot(d1), make_blot(d2))), "more than one folder")
  data2 <- gel_data(twice, 5)
  expect_error(tidygels:::check_unique_files(data2), "rename the raw files")
  expect_error(mark_strip(data2, "a", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "more than one folder")
})

test_that("ladders of one membrane are checked when the gel is drawn", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  images$membrane <- "m1"
  base <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  show <- function(data) add_strip(tidygel(data), "blot")
  conflict <- base |>
    mark_ladder(file = "white.tif", x = 0.1, y = 0.3, ladder = "PageRuler Plus Prestained", sizes = 100) |>
    mark_ladder(file = "blot.tif", x = 0.1, y = 0.3, ladder = "Precision Plus Protein", sizes = 100)
  expect_error(suppressWarnings(tidygels:::gel_gtable(show(conflict))), "different ladders")
  apart <- base |>
    mark_ladder(file = "white.tif", x = 0.1, y = 0.31, sizes = 150) |>
    mark_ladder(file = "blot.tif", x = 0.1, y = 0.48, sizes = 150)
  w <- capture_warnings(tidygels:::gel_gtable(show(apart)))
  expect_match(w, "150 .*0.31.*0.48", all = FALSE)
})

test_that("adjust_ladder() shows chosen sizes or hides the marks", {
  images <- read_gels(make_blot())
  gel <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.45, 0.55), sizes = c(100, 70)) |>
    tidygel() |>
    add_strip("blot", height = 3)
  expect_equal(tidygels:::strip_marks(gel, gel$strips[[1]])$size, c(100, 70))
  expect_equal(tidygels:::strip_marks(adjust_ladder(gel, show = 70), gel$strips[[1]])$size, 70)
  expect_null(tidygels:::strip_marks(adjust_ladder(gel, show = FALSE), gel$strips[[1]]))
  expect_error(adjust_ladder(gel, show = "all"), "TRUE")
})

test_that("Copy code prints the code before the gadget stops", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  local_mocked_bindings(can_copy = function() TRUE, copy_code = function(code) invisible())
  stopped <- NULL
  local_mocked_bindings(stopApp = function(returnValue = invisible()) stopped <<- returnValue, .package = "shiny")
  shiny::testServer(tidygels:::gadget_server(data, "wb1"), {
    expect_output(session$setInputs(done = 1), "wb1 <-\n  gel_data\\(images, lanes = 5\\)(.|\n)*Copied the code for `wb1`")
    expect_s3_class(stopped, "data_code")
    expect_output(session$setInputs(cancel = 1), "No changes")
    expect_length(stopped, 0)
  })
})

test_that("edit_data() returns the gadget's code invisibly", {
  images <- read_gels(make_blot())
  data <- gel_data(images, 5)
  withr::local_options(rlang_interactive = TRUE)
  code <- tidygels:::new_data_code(character(), data$inputs, "wb1")
  local_mocked_bindings(runGadget = function(...) code, .package = "shiny")
  res <- withVisible(edit_data(data))
  expect_false(res$visible)
  expect_identical(res$value, code)
  # the code assigns to the variable the gadget was opened on
  wb5 <- data
  seen <- NULL
  local_mocked_bindings(runGadget = function(ui, server, ...) {
    seen <<- environment(server)$object
    code
  }, .package = "shiny")
  edit_data(wb5)
  expect_equal(seen, "wb5")
  edit_data(gel_data(images, 5))
  expect_equal(seen, "blots")
  # closing the window
  local_mocked_bindings(runGadget = function(...) NULL, .package = "shiny")
  expect_length(edit_data(data), 0)
})

test_that("the uncropped gels give the ladder sizes in the margin, pooled per membrane", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  images$membrane <- "m1"
  gel <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 70)) |>
    mark_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.62, 0.8), sizes = c(70, NA)) |>
    tidygel() |>
    add_strip("blot")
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
  expect_message(suppressWarnings(save_uncropped_gels(gel, f)), "Saved")
})

test_that("copy_note() tells whether the code was copied", {
  expect_match(copy_note("blots", TRUE), "Copied the code for `blots`")
  expect_match(copy_note("blots", FALSE), "clipr")
})

test_that("a strip's title defaults to its membrane, then its key; bands label single bands", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  gel <- gel_data(images, 5) |>
    mark_strip("blot_2", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)) |>
    tidygel() |>
    add_strip("blot_2")
  expect_equal(gel$strips[[1]]$label, "blot_2")
  images$membrane <- c("Vinculin", "Vinculin")
  data <- gel_data(images, 5) |>
    mark_strip("Vinculin_Bok", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  gel <- add_strip(tidygel(data), "Vinculin_Bok")
  expect_equal(gel$strips[[1]]$label, "Vinculin")
  fig <- tidygel(data)
  expect_equal(add_strip(fig, "Vinculin_Bok", label = "beta-actin")$strips[[1]]$label, "beta-actin")
  expect_equal(add_strip(fig, "Vinculin_Bok", label = NA)$strips[[1]]$label, NA_character_)
  expect_error(add_strip(fig, "Vinculin_Bok", label = c("a", "b")), "use `bands`")
  # bands replace the title on the right
  two <- data |>
    mark_bands(file = "blot.tif", x = c(0.3, 0.3), y = c(0.45, 0.55)) |>
    tidygel() |>
    add_strip("Vinculin_Bok", bands = c("upper", "lower"))
  expect_equal(tidygels:::strip_labels(two, two$strips[[1]])$text, c("upper", "lower"))
})

test_that("ladder marks are drawn with their strip, or left out per strip", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  data <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70))
  show <- function(data, ...) add_strip(tidygel(data), "blot", above = 1, below = 1, ...)
  gel <- show(data)
  # white.tif is its own membrane: nothing on the blot strip
  expect_null(tidygels:::strip_marks(gel, gel$strips[[1]]))
  # linked by membrane = in code
  linked <- mark_ladder(data, file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70),
                         membrane = "blot")
  lg <- show(linked)
  expect_equal(tidygels:::strip_marks(lg, lg$strips[[1]])$size, c(100, 70))
  expect_true(any(grepl('membrane = "blot"', tidygels:::data_code_of(linked), fixed = TRUE)))
  expect_error(mark_ladder(data, file = "white.tif", x = 0.1, y = 0.3, sizes = 70, membrane = "blto"),
               "Did you mean")
  # and left out of one strip
  off <- show(linked, ladder = FALSE)
  expect_null(tidygels:::strip_marks(off, off$strips[[1]]))
  expect_error(show(linked, ladder = "no"), "TRUE")
  expect_false(exists("add_ladder", asNamespace("tidygels")))
  expect_false(exists("add_band_labels", asNamespace("tidygels")))
})

test_that("new strips in the gadget are named after their membrane", {
  images <- read_gels(make_blot())
  images$membrane <- "RFP"
  data <- gel_data(images, 5)
  strips <- list()
  expect_equal(tidygels:::unique_name(strips, "blot.tif", data), "RFP")
  strips <- list(list(name = "RFP"))
  expect_equal(tidygels:::unique_name(strips, "blot.tif", data), "RFP_2")
})

test_that("a count mismatch says when band marks lie outside the strip", {
  images <- read_gels(make_blot())
  gel <- gel_data(images, 5) |>
    mark_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    mark_bands(file = "blot.tif", x = c(0.3, 0.3), y = c(0.5, 0.9)) |>
    tidygel() |>
    add_strip("blot", height = 0.5, bands = c("a", "b"))
  expect_error(suppressWarnings(tidygels:::gel_gtable(gel)), "outside the strip")
})

test_that("Copy code on code-given inputs says to define them", {
  path <- make_blot()
  data <- read_gels(path) |> gel_data(lanes = 5)
  st <- tidygels:::gadget_state(data)
  st$strips <- list(list(name = "blot", image = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5), args = list()))
  out <- with_mocked_bindings(
    capture.output(tidygels:::gadget_done(data, st, "blots")),
    can_copy = function() FALSE
  )
  expect_true(any(grepl("gel_data(images, lanes = 5) |>", out, fixed = TRUE)))
  expect_true(any(grepl("was given code for `images`", out, fixed = TRUE)))
})
