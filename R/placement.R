#' Mark strips on the images
#'
#' Records in the data where a strip's line is on its image. [tidygel()]
#' makes a figure from the data, and [add_strip()] adds the strip there by
#' its key, with its height, title and other settings. `mark_strip()` calls
#' are printed by [edit_data()], as part of the code that builds the data,
#' together with [mark_ladder()] and [mark_bands()] calls; they can
#' also be typed.
#'
#' A strip's marks hold what is decided by looking at the image: the file, the
#' line, the lanes it spans and where the lanes are. What is decided by
#' looking at the figure (height, labels) belongs to [add_strip()].
#'
#' The line runs from the outer edge of the band in the first lane of `span`
#' (on the left) to the outer edge of the band in the last lane (on the
#' right). Its direction sets the strip's orientation: drawn from right to
#' left, the strip is shown rotated by 180 degrees.
#'
#' Lanes are rarely equally wide. By default, the first strip divides its
#' line into equal lanes, and later strips take over the first strip's
#' dividers; give `lane_borders` (or drag the dividers in [edit_data()])
#' where they don't fit.
#'
#' Marking a strip again with the same key updates it, argument
#' by argument: `mark_strip("RFP", lane_borders = ...)` keeps the file and
#' the line. `from` and `to` are only given together.
#'
#' @param data Data from [gel_data()].
#' @param strip Key of the strip, used by [add_strip()] and the other verbs.
#'   Unique in the data.
#' @param file The image the strip is cut from, by file name (without
#'   folder). Needed for a new key.
#' @param from,to Outer edges of the first and the last lane of the span, as
#'   `c(x, y)` in relative coordinates of the image (`0` is the left or top
#'   edge, `1` the right or bottom edge). Needed for a new key.
#' @param span The lanes at the ends of the line, as `c(first, last)`. By
#'   default all lanes. Use it when the outer lanes have no band to click
#'   on, for example ladder lanes: with `span = c(2, 14)`, lane 1 is added
#'   on the left, as wide as an average lane of the line.
#' @param lane_borders Dividers between the lanes of the span, as positions
#'   along the line (`0` is `from`, `1` is `to`, not image coordinates):
#'   one less than the lanes in `span`, increasing. By default the first
#'   strip's dividers, or equal lanes for the first strip.
#' @param channel The channel, for a file that holds several images.
#'
#' @returns The data with the strip marked.
#' @examples
#' \dontrun{
#' blots <-
#'   gel_data(images, lanes = 13) |>
#'   mark_strip("RFP", file = "RFP_10sec.tif",
#'               from = c(0.1802, 0.6714), to = c(0.7845, 0.6069)) |>
#'   mark_strip("RFP_long", file = "RFP_10sec.tif",
#'               from = c(0.18, 0.81), to = c(0.78, 0.76),
#'               lane_borders = c(0.08, 0.16, 0.25, 0.33, 0.42, 0.5,
#'                                0.58, 0.67, 0.75, 0.83, 0.92, 0.96))
#'
#' tidygel(blots) |>
#'   add_strip("RFP", height = 2)
#' }
#' @export
mark_strip <- function(data, strip, file = NULL, from = NULL, to = NULL, span = NULL, lane_borders = NULL,
                        channel = NULL) {
  check_gel_data(data)
  if (!rlang::is_string(strip) || is.na(strip) || !nzchar(strip)) {
    cli::cli_abort("{.arg strip} must be a single string: the key of the strip.")
  }
  if (is.null(from) != is.null(to)) {
    cli::cli_abort("Give both {.arg from} and {.arg to}, or neither.")
  }
  old <- data$placed[[strip]]
  if (is.null(old) && (is.null(file) || is.null(from))) {
    cli::cli_abort(c(
      "A new strip needs {.arg file}, {.arg from} and {.arg to}.",
      "i" = "No strip {.val {strip}} is marked yet, so there is nothing to update."
    ))
  }
  image <- if (!is.null(file)) resolve_image(data, file, channel) else old$image
  from <- if (!is.null(from)) as.numeric(from) else old$from
  to <- if (!is.null(to)) as.numeric(to) else old$to
  # other lanes make the old dividers meaningless
  borders <- if (!is.null(lane_borders)) as.numeric(lane_borders) else if (is.null(span)) old$borders
  span <- if (!is.null(span)) as.integer(span) else old$span
  # the checks of add_strip(), on a strip of the default height
  new_strip(data, image, from, to, 2, NULL, NULL, NA, NULL, borders, span)
  data$placed[[strip]] <- list(strip = strip, image = image, from = from, to = to, span = span, borders = borders)
  data
}

# Placed strips that the gel doesn't add.
unused_strips <- function(gel) {
  setdiff(names(gel$placed), strip_keys(gel))
}

# Data code ----------------------------------------------------------------------------
#
# The data as code: gel_data() and mark_*() calls. Kept in step with the
# verbs' signatures by the round-trip tests.

# The calls (as text) that rebuild the given strips, ladders and band marks.
# Strips: list(name, image, from, to, span, borders); ladders: list(image,
# x, y, sizes, ladder, membrane); bands: list(image, x, y).
placement_calls <- function(gel, strips, ladders, bands) {
  r <- function(x) round(x, 4)
  calls <- character()
  for (s in strips) {
    calls <- c(calls, format_call("mark_strip", s$name, c(
      image_ref(gel, s$image),
      list(from = r(s$from), to = r(s$to)),
      if (!is.null(s$span)) list(span = as.numeric(s$span)),
      if (!is.null(s$borders)) list(lane_borders = r(s$borders))
    )))
  }
  for (l in Filter(function(l) length(l$y) > 0, ladders)) {
    calls <- c(calls, format_call("mark_ladder", NULL, c(
      image_ref(gel, l$image),
      list(x = r(l$x), y = r(l$y)),
      if (!is.null(l$ladder)) list(ladder = l$ladder),
      list(sizes = l$sizes),
      if (!is.null(l$membrane)) list(membrane = membrane_name(l$membrane))
    )))
  }
  for (b in Filter(function(b) length(b$y) > 0, bands)) {
    calls <- c(calls, format_call("mark_bands", NULL, c(
      image_ref(gel, b$image), list(x = r(b$x), y = r(b$y))
    )))
  }
  calls
}

# The placements the data holds, as placement_calls() takes them.
gel_placements <- function(data) {
  strips <- lapply(names(data$placed), function(key) {
    p <- data$placed[[key]]
    list(name = key, image = p$image, from = p$from, to = p$to, span = p$span, borders = p$borders)
  })
  ladders <- lapply(data$ladders, function(l) l[c("image", "x", "y", "sizes", "ladder", "membrane")])
  bands <- lapply(data$bands, function(b) b[c("image", "x", "y")])
  list(strips = strips, ladders = ladders, bands = bands)
}

data_code_of <- function(data, object = "blots") {
  p <- gel_placements(data)
  new_data_code(placement_calls(data, p$strips, p$ladders, p$bands), data$inputs, object)
}

format_call <- function(fn, first, args) {
  parts <- c(
    if (!is.null(first)) deparse1(first),
    vapply(names(args), function(n) paste(n, "=", deparse1(args[[n]])), character(1), USE.NAMES = FALSE)
  )
  paste0(fn, "(", paste(parts, collapse = ", "), ")")
}

# A name as R code: backticks where it isn't a syntactic name.
format_name <- function(x) if (make.names(x) == x) x else paste0("`", x, "`")

# The code edit_data() returns: the assignment that builds the data,
# pasted over the old one. Above it, one line says where it came from and
# how to reopen it: `object` is the variable the gadget was opened on. No
# date or version, so unchanged data gives the same code. `inputs` are the
# expressions gel_data() was given; those that can't be written back
# (input_code()) are written as `images` and `lanes`, and the attribute
# `undefined` names them for a hint.
new_data_code <- function(calls = character(), inputs = list(), object = "blots") {
  if (is.null(calls)) {
    return(structure(character(), class = "data_code"))
  }
  images <- input_code(inputs$images)
  lanes <- input_code(inputs$lanes)
  undefined <- c(if (is.null(images)) "images", if (is.null(lanes)) "lanes")
  start <- sprintf("gel_data(%s, lanes = %s)", images %||% "images", lanes %||% "lanes")
  header <- sprintf("# Data from edit_data(%s)", object)
  code <- if (length(calls) == 0) {
    c(header, paste(format_name(object), "<-", start))
  } else {
    c(
      header,
      paste(format_name(object), "<-"),
      paste0("  ", start, " |>"),
      paste0("  ", calls, c(rep(" |>", length(calls) - 1), ""))
    )
  }
  structure(code, class = "data_code", object = object, undefined = undefined)
}

#' @export
print.data_code <- function(x, ...) {
  if (length(x) == 0) {
    cat("No changes\n")
  } else {
    cat(unclass(x), sep = "\n")
  }
  invisible(x)
}
