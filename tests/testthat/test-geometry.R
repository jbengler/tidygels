# A gel with a geometry folder, written as the gadget would on Done: one
# strip with its own dividers and span, a second strip from the same image,
# and ladder marks.
write_example <- function(gel) {
  strips <- list(
    list(name = "blot", image = "blot", from = c(30 / 120, 0.5), to = c(110 / 120, 0.5),
         args = list(span = c(2L, 5L), borders = c(0.2, 0.5, 0.75)), in_code = FALSE, fixed = character()),
    list(name = "blot 2", image = "blot", from = c(10 / 120, 0.75), to = c(110 / 120, 0.75),
         args = list(), in_code = FALSE, fixed = character())
  )
  ladders <- list(list(image = "blot", x = c(0.1, 0.1), y = c(0.3, 0.6), sizes = c(100, 55),
                       ladder = "PageRuler Plus Prestained", anchor = 100, skip = c(0, 1)))
  suppressMessages(capture.output(
    out <- tidygels:::gadget_done_geometry(gel, strips, ladders)
  ))
  out
}

test_that("draw_strips writes a geometry folder that add_strip reads", {
  images <- read_blots(make_blot())
  path <- file.path(withr::local_tempdir(), "fig_geometry")
  gel <- tidygel(images, 5, geometry = path)
  expect_false(dir.exists(path))
  expect_error(add_strip(gel, "blot"), "has no strip")

  expect_message(
    capture.output(tidygels:::gadget_done_geometry(gel, list(), list())),
    "Wrote 0 strips"
  )
  out <- write_example(gel)
  expect_setequal(list.files(path), c("strips.csv", "dividers.csv", "marks.csv"))
  st <- utils::read.csv(file.path(path, "strips.csv"))
  expect_equal(st$strip, c("blot", "blot 2"))
  expect_equal(st$file, c("blot.tif", "blot.tif"))
  expect_equal(st$span_first, c(2, NA))
  expect_equal(nrow(utils::read.csv(file.path(path, "dividers.csv"))), 3)
  mk <- utils::read.csv(file.path(path, "marks.csv"))
  expect_equal(mk$size, c(100, 55))
  expect_equal(mk$unit, c("kDa", "kDa"))
  # the returned gel has the new strips
  expect_equal(vapply(out$strips, `[[`, character(1), "name"), c("blot", "blot 2"))

  gel <- tidygel(images, 5, geometry = path)
  expect_length(gel$ladders, 1)
  expect_equal(gel$ladders[[1]]$sizes, c(100, 55))
  gel <- gel |> add_strip("blot", height = 1) |> add_strip("blot 2", label = "Actin")
  s1 <- gel$strips[[1]]
  expect_equal(s1$from, c(30 / 120, 0.5), tolerance = 1e-5)
  expect_equal(s1$span, c(2L, 5L))
  expect_equal(s1$above, 0.5)
  # the second strip takes over the first strip's dividers
  expect_equal(gel$strips[[2]]$edges, c(0, 0.2, 0.36, 0.6, 0.8, 1), tolerance = 1e-5)
  expect_equal(gel$strips[[2]]$label, "Actin")
  # code wins over the folder
  moved <- tidygel(images, 5, geometry = path) |> add_strip("blot", from = c(0.1, 0.4), to = c(0.9, 0.4))
  expect_equal(moved$strips[[1]]$from, c(0.1, 0.4))
  expect_equal(moved$strips[[1]]$span, c(2L, 5L))
  expect_error(add_strip(gel, "blot", from = c(0.1, 0.4)), "both")
})

test_that("the gadget state holds the folder's strips and names new lines", {
  skip_if_not_installed("shiny")
  images <- read_blots(make_blot())
  path <- file.path(withr::local_tempdir(), "geo")
  write_example(tidygel(images, 5, geometry = path))
  gel <- tidygel(images, 5, geometry = path) |> add_strip("blot")
  st <- tidygels:::gadget_state(gel)
  expect_equal(vapply(st$strips, `[[`, character(1), "name"), c("blot", "blot 2"))
  expect_equal(vapply(st$strips, `[[`, logical(1), "in_code"), c(TRUE, FALSE))
  expect_equal(st$strips[[1]]$args$borders, c(0.2, 0.5, 0.75))
  expect_equal(st$strips[[1]]$args$span, c(2L, 5L))
  expect_length(st$strips[[1]]$fixed, 0)

  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot", tool = "line",
                      ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 20, y = 70))
    session$setInputs(click = list(x = 100, y = 70))
    expect_length(state$strips, 3)
    expect_equal(state$strips[[3]]$name, "blot 3")
    expect_null(state$strips[[3]]$args$label)
  })

  # Done lists the strips the script doesn't add yet
  out <- capture.output(suppressMessages(tidygels:::gadget_done_geometry(gel, st$strips, st$ladders)))
  expect_equal(out, '  add_strip("blot 2")')
  # strips the script gives points for win, with a warning
  fixed <- tidygel(images, 5, geometry = path) |> add_strip("blot", from = c(0.1, 0.4), to = c(0.9, 0.4))
  st <- tidygels:::gadget_state(fixed)
  expect_equal(st$strips[[1]]$fixed, c("from", "to"))
  expect_warning(
    capture.output(suppressMessages(tidygels:::gadget_done_geometry(fixed, st$strips, st$ladders))),
    "win over the geometry folder"
  )
})

test_that("unused strips get a message when the gel is drawn", {
  images <- read_blots(make_blot())
  path <- file.path(withr::local_tempdir(), "geo")
  write_example(tidygel(images, 5, geometry = path))
  gel <- tidygel(images, 5, geometry = path) |> add_strip("blot")
  expect_message(suppressWarnings(tidygels:::gel_gtable(gel)), 'add_strip\\("blot 2"\\)')
  gel <- add_strip(gel, "blot 2")
  expect_no_message(suppressWarnings(tidygels:::gel_gtable(gel)))
})

test_that("geometry folders are checked against the gel", {
  images <- read_blots(make_blot())
  path <- file.path(withr::local_tempdir(), "geo")
  write_example(tidygel(images, 5, geometry = path))
  f <- function(t) file.path(path, paste0(t, ".csv"))

  # too many lanes for the dividers and span
  expect_error(tidygel(images, 4, geometry = path), "doesn't fit")
  # the image name points to another file
  st <- utils::read.csv(f("strips"))
  st$file[1] <- "other.tif"
  utils::write.csv(st, f("strips"), row.names = FALSE)
  expect_warning(tidygel(images, 5, geometry = path), "another file")
  st$file[1] <- "blot.tif"
  st$image[2] <- "gone"
  utils::write.csv(st, f("strips"), row.names = FALSE)
  expect_warning(gel <- tidygel(images, 5, geometry = path), "not in the gel")
  expect_equal(gel$geometry$data$strips$strip, "blot")
  st$image[2] <- "blot"
  utils::write.csv(st, f("strips"), row.names = FALSE)
  # dividers that don't fit the span
  dv <- utils::read.csv(f("dividers"))
  utils::write.csv(dv[-3, ], f("dividers"), row.names = FALSE)
  expect_error(tidygel(images, 5, geometry = path), "dividers of strip")
  utils::write.csv(dv, f("dividers"), row.names = FALSE)
  # a missing column
  mk <- utils::read.csv(f("marks"))
  utils::write.csv(mk[-1], f("marks"), row.names = FALSE)
  expect_error(tidygel(images, 5, geometry = path), "lacks column")
  # marks without a catalogue ladder keep their unit
  mk$ladder <- NA
  mk$unit <- "bp"
  utils::write.csv(mk, f("marks"), row.names = FALSE)
  expect_equal(tidygel(images, 5, geometry = path)$ladders[[1]]$unit, "bp")

  expect_error(add_strip(tidygel(images, 5), "blot"), "missing")
})
