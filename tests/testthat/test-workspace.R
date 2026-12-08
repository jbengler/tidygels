# Round trips: object -> workspace_code -> evaluated on a fresh object ->
# the same placements (within the 4 digits the code is rounded to), and the
# same code again.
expect_round_trip <- function(gel, images, n_lanes = 5) {
  code <- tidygels:::workspace_code_of(gel)
  fresh <- eval_workspace(code, "my_workspace", tidygel(images, n_lanes))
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
                span = c(2, 5), lane_borders = c(0.2, 0.5, 0.75))
  fresh <- expect_round_trip(gel, images)
  # placed, not added
  expect_length(fresh$strips, 0)
  code <- tidygels:::workspace_code_of(gel)
  expect_equal(code[1], '# Workspace from edit_workspace(gel, name = "my_workspace")')
  expect_equal(code[2], "my_workspace <- function(x) {")
  expect_true(any(grepl(
    'place_strip("Stat1 long", file = "blot.tif", from = c(0.25, 0.75), to = c(0.9167, 0.75), span = c(2, 5), lane_borders = c(0.2, 0.5, 0.75))',
    code, fixed = TRUE
  )))
})

test_that("geometry given in add_strip() never reaches the placements or the code", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot", from = c(0.1, 0.45), to = c(0.9, 0.45), height = 1) |>
    add_strip("code only", file = "blot.tif", from = c(0.1, 0.7), to = c(0.9, 0.7))
  # drawn with the override, stored without it
  expect_equal(gel$strips[[1]]$from, c(0.1, 0.45))
  expect_equal(gel$placed$blot$from, c(10 / 120, 0.5))
  expect_equal(names(gel$placed), "blot")
  fresh <- expect_round_trip(gel, images)
  expect_equal(fresh$placed$blot$from, c(10 / 120, 0.5), tolerance = 1e-3)
  expect_equal(names(fresh$placed), "blot")
  # a partial override keeps the rest of the placement
  part <- add_strip(gel, "blot", from = NULL, to = NULL, lane_borders = c(0.1, 0.4, 0.6, 0.8))
  expect_equal(part$strips[[1]]$args$borders, c(0.1, 0.4, 0.6, 0.8))
  expect_null(part$placed$blot$borders)
  placed <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5))
  expect_error(add_strip(placed, "blot", from = c(0.1, 0.4)), "both")
})

test_that("a repeated place_strip() key updates the placement argument by argument", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5), lane_borders = c(0.2, 0.4, 0.6, 0.8))
  # only the dividers change
  upd <- place_strip(gel, "blot", lane_borders = c(0.1, 0.4, 0.6, 0.8))
  expect_equal(upd$placed$blot$from, c(0.1, 0.5))
  expect_equal(upd$placed$blot$borders, c(0.1, 0.4, 0.6, 0.8))
  # only the line changes, the dividers stay
  upd <- place_strip(gel, "blot", from = c(0.1, 0.4), to = c(0.9, 0.4))
  expect_equal(upd$placed$blot$borders, c(0.2, 0.4, 0.6, 0.8))
  # a new span drops the old dividers
  upd <- place_strip(gel, "blot", span = c(2, 5))
  expect_null(upd$placed$blot$borders)
  expect_error(place_strip(gel, "blot", from = c(0.1, 0.4)), "both")
  expect_error(place_strip(gel, "new", lane_borders = 0.5), "needs")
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
  expect_error(add_strip(gel, "blto"), "Did you mean \"blot\"")
  expect_error(place_strip(gel, "x", file = "blto.tif", from = c(0.1, 0.5), to = c(0.9, 0.5)), "Did you mean")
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
  two <- add_strip(two, "blot", lane_borders = c(0.1, 0.4, 0.6, 0.8))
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
  expect_equal(out, c(
    "<tidygel> 1 image, 5 lanes",
    "Membrane blot:",
    "  blot.tif: RFP (added; ladder 100/70), Stat1 long (placed, not added), ladder marks (2)",
    "Overridden in the script: RFP (line)"
  ))
  expect_output(expect_message(print(tidygel(images, 5)), "edit_workspace"), "<tidygel>")
})

test_that("workspace_code prints as code, empty as 'No changes'", {
  code <- tidygels:::new_workspace_code(c("place_strip(\"a\", file = \"a.tif\", from = c(0, 0), to = c(1, 1))"),
                                        "my_workspace_v2")
  expect_output(print(code), "my_workspace_v2 <- function\\(x\\) \\{\n  x \\|>\n    place_strip")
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
    place_ladder(file = "blot.tif", x = c(0.1, 0.1), y = c(0.45, 0.55), sizes = c(100, 70))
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
  # the first line names the variable the gadget was opened on
  gel2 <- gel
  seen <- NULL
  local_mocked_bindings(runGadget = function(ui, server, ...) {
    seen <<- environment(server)$object
    code
  }, .package = "shiny")
  edit_workspace(gel2, name = "wsp1")
  expect_equal(seen, "gel2")
  edit_workspace(tidygel(images, 5), name = "wsp1")
  expect_equal(seen, "gel")
  expect_equal(unclass(new_workspace_code(character(), "wsp2", "gel2"))[1],
               '# Workspace from edit_workspace(gel2, name = "wsp2")')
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
  expect_match(copy_note("my_workspace", TRUE), "Copied `my_workspace\\(\\)`")
  expect_match(copy_note("my_workspace", FALSE), "clipr")
})

test_that("a strip's title defaults to its membrane, then its key; bands label single bands", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  gel <- tidygel(images, 5) |>
    add_strip("blot_2", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  expect_equal(gel$strips[[1]]$label, "blot_2")
  images$membrane <- c("Vinculin", "Vinculin")
  gel <- tidygel(images, 5) |>
    add_strip("Vinculin_Bok", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  expect_equal(gel$strips[[1]]$label, "Vinculin")
  expect_equal(add_strip(gel, "Vinculin_Bok", label = "beta-actin")$strips[[1]]$label, "beta-actin")
  expect_equal(add_strip(gel, "Vinculin_Bok", label = NA)$strips[[1]]$label, NA_character_)
  expect_error(add_strip(gel, "Vinculin_Bok", label = c("a", "b")), "use `bands`")
  # bands replace the title on the right
  two <- gel |>
    place_band_labels(file = "blot.tif", x = c(0.3, 0.3), y = c(0.45, 0.55)) |>
    add_strip("Vinculin_Bok", bands = c("upper", "lower"))
  expect_equal(tidygels:::strip_labels(two, two$strips[[1]])$text, c("upper", "lower"))
})

test_that("ladder marks are drawn with their strip, or left out per strip", {
  dir <- withr::local_tempdir()
  images <- read_gels(c(make_blot(dir), make_white(dir)))
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), above = 1, below = 1) |>
    place_ladder(file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70))
  # white.tif is its own membrane: nothing on the blot strip
  expect_null(tidygels:::strip_marks(gel, gel$strips[[1]]))
  # linked by membrane = in code
  linked <- place_ladder(gel, file = "white.tif", x = c(0.1, 0.1), y = c(30, 45) / 80, sizes = c(100, 70),
                         membrane = "blot")
  expect_equal(tidygels:::strip_marks(linked, linked$strips[[1]])$size, c(100, 70))
  expect_true(any(grepl('membrane = "blot"', tidygels:::workspace_code_of(linked), fixed = TRUE)))
  expect_error(place_ladder(gel, file = "white.tif", x = 0.1, y = 0.3, sizes = 70, membrane = "blto"),
               "Did you mean")
  # and left out of one strip
  off <- add_strip(linked, "blot", ladder = FALSE)
  expect_null(tidygels:::strip_marks(off, off$strips[[1]]))
  expect_error(add_strip(linked, "blot", ladder = "no"), "TRUE")
  expect_false(exists("add_ladder", asNamespace("tidygels")))
  expect_false(exists("add_band_labels", asNamespace("tidygels")))
})

test_that("the gadget shows geometry from add_strip() locked and doesn't print it", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    place_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5)) |>
    add_strip("blot", from = c(0.1, 0.45), to = c(0.9, 0.45)) |>
    add_strip("code only", file = "blot.tif", from = c(0.1, 0.7), to = c(0.9, 0.7))
  st <- tidygels:::gadget_state(gel)
  expect_equal(st$strips[[1]]$locked, "line")
  expect_equal(st$strips[[1]]$from, c(0.1, 0.45))
  expect_setequal(st$strips[[2]]$locked, c("file", "line", "span", "lane_borders"))
  ov <- tidygels:::gadget_overlay(gel, st, "blot.tif", sel = NULL, pending = NULL, span = NULL)
  expect_true(ov$strips[[1]]$locked)
  expect_length(ov$strips[[1]]$drag, 0)
  expect_match(ov$strips[[1]]$label, "set in add_strip")
  # Copy code writes the placement, not the override, and leaves out the
  # strip that only add_strip() gives
  code <- with_mocked_bindings(
    suppressMessages(capture.output(out <- tidygels:::gadget_done(gel, list(strips = st$strips), "fig"))),
    can_copy = function() FALSE
  )
  expect_true(any(grepl("from = c(0.0833, 0.5)", out, fixed = TRUE)))
  expect_false(any(grepl("code only", out, fixed = TRUE)))
  skip_if_not_installed("shiny")
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot.tif", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    # a click on a locked line end starts a new line instead of grabbing it
    session$setInputs(click = list(x = 0.9 * 120, y = 0.45 * 80))
    expect_null(state$sel)
    expect_equal(state$press$type, "new")
  })
})

test_that("new strips in the gadget are named after their membrane", {
  images <- read_gels(make_blot())
  images$membrane <- "RFP"
  gel <- tidygel(images, 5)
  strips <- list()
  expect_equal(tidygels:::unique_name(strips, "blot.tif", gel), "RFP")
  strips <- list(list(name = "RFP"))
  expect_equal(tidygels:::unique_name(strips, "blot.tif", gel), "RFP_2")
})

test_that("a count mismatch says when band marks lie outside the strip", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5) |>
    add_strip("blot", file = "blot.tif", from = c(10 / 120, 0.5), to = c(110 / 120, 0.5), height = 0.5,
              bands = c("a", "b")) |>
    place_band_labels(file = "blot.tif", x = c(0.3, 0.3), y = c(0.5, 0.9))
  expect_error(suppressWarnings(tidygels:::gel_gtable(gel)), "outside the strip")
})

test_that("the first Copy code says where the code goes, and warns before replacing another figure's", {
  images <- read_gels(make_blot())
  gel <- tidygel(images, 5)
  copy <- function(gel, existing = NULL) {
    st <- tidygels:::gadget_state(gel)
    st$strips <- list(list(name = "blot", image = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5),
                           args = list(), locked = character(), placed = NULL))
    with_mocked_bindings(
      capture.output(tidygels:::gadget_done(gel, st, "my_workspace", existing)),
      can_copy = function() FALSE
    )
  }
  # first run, empty template in the script
  out <- copy(gel, existing = function(x) x)
  expect_true(any(grepl("First workspace", out)))
  expect_true(any(grepl("my_workspace() |>", out, fixed = TRUE)))
  expect_false(any(grepl("already places", out)))
  # no function in the script yet: the same hint
  expect_true(any(grepl("First workspace", copy(gel))))
  # the script's my_workspace() places strips: another figure's
  other <- function(x) place_strip(x, "a", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  out <- copy(gel, existing = other)
  expect_true(any(grepl("already places strips", out)))
  expect_true(any(grepl("my_workspace_2", out)))
  # later runs: no hint
  placed <- place_strip(gel, "blot", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  out <- copy(placed, existing = other)
  expect_false(any(grepl("First workspace|already places", out)))
  expect_true(tidygels:::is_empty_workspace(function(x) x))
  expect_false(tidygels:::is_empty_workspace(other))
})

test_that("a gel without strips prints the script template", {
  images <- read_gels(make_blot())
  expect_output(expect_message(print(tidygel(images, 5)), "my_workspace <- function\\(x\\) x"), "<tidygel>")
  placed <- place_strip(tidygel(images, 5), "RFP", file = "blot.tif", from = c(0.1, 0.5), to = c(0.9, 0.5))
  expect_output(expect_message(print(placed), "Add the placed strips"), "RFP \\(placed, not added\\)")
})
