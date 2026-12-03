test_that("gadget code keeps the user's arguments", {
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5]) |>
    add_strip("blot", from = c(0.1, 0.5), to = c(0.9, 0.5), above = 0.3, label = "Actin") |>
    add_ladder("blot", x = c(0.1, 0.1), y = c(0.3, 0.6), ladder = "PageRuler Plus Prestained",
               sizes = c(100, 55), show = 55)
  st <- tidygels:::gadget_state(gel)
  st$strips[[1]]$to <- c(0.85, 0.52)
  code <- tidygels:::gadget_code(st$strips, st$ladders)
  expect_equal(code[1], '  add_strip("blot", from = c(0.1, 0.5), to = c(0.85, 0.52), above = 0.3, label = "Actin") |>')
  expect_match(code[2], 'sizes = c(100, 55), show = 55)', fixed = TRUE)
  # skipped bands survive the round trip
  expect_equal(st$ladders[[1]]$skip, c(0, 1))
  gel2 <- tidygels:::gadget_gel(gel, st$strips, st$ladders)
  expect_equal(gel2$strips[[1]]$to, c(0.85, 0.52))
  expect_equal(gel2$ladders[[1]]$sizes, c(100, 55))
})

test_that("the gadget draws lines and marks ladders from clicks", {
  skip_if_not_installed("shiny")
  images <- read_blots(make_blot())
  gel <- tidygel(images, lanes = letters[1:5])
  shiny::testServer(tidygels:::gadget_server(gel), {
    session$setInputs(image = "blot", tool = "line", contrast = FALSE,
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
    # a second line on the same image gets its own label
    session$setInputs(click = list(x = 20, y = 70))
    session$setInputs(click = list(x = 100, y = 70))
    expect_equal(state$strips[[2]]$args$label, "blot 2")

    session$setInputs(tool = "ladder", ladder = "PageRuler Plus Prestained", anchor = "130")
    session$setInputs(click = list(x = 10, y = 20))
    session$setInputs(click = list(x = 10, y = 50))
    session$setInputs(click = list(x = 10, y = 35))
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), c(130, 100, 70))
    # select the lowest mark and skip a band
    session$setInputs(click = list(x = 10, y = 50))
    session$setInputs(skip = 1)
    expect_equal(tidygels:::ladder_sizes(state$ladders[[1]]), c(130, 100, 55))
    out <- tidygels:::gadget_gel(gel, state$strips, state$ladders)
    expect_length(out$strips, 2)
    expect_equal(out$ladders[[1]]$sizes, c(130, 100, 55))
  })
})
