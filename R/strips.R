#' Add a strip
#'
#' Cuts a strip out of an image and adds it to the bottom of the gel. The
#' strip is defined by one line drawn across the bands, from the outer edge
#' of the band in the first lane (on the left) to the outer edge of the band
#' in the last lane (on the right). The line sets the strip's angle, its
#' horizontal centre line and its width: the strip spans exactly the line.
#' Use [draw_strips()] to draw the lines with the mouse.
#'
#' The line usually comes from a placement: [draw_strips()] writes
#' [place_strip()] calls into a placement function, [load_placement()]
#' applies it, and `add_strip("RFP")` takes the line, `span` and `borders`
#' of the strip placed as `"RFP"`. Points, `span` and `borders` given in
#' `add_strip()` win over the placement; with `from` and `to`, a strip needs
#' no placement at all.
#'
#' Lanes are rarely equally wide. Dividers between the lanes are placed
#' along the line: by default, the first strip divides its line into equal
#' lanes, and later strips take over the first strip's dividers. Give
#' `borders` (or drag the dividers in [draw_strips()]) where they don't fit.
#' The first strip's dividers place the lane labels. The strip itself is
#' never stretched: other strips are scaled as a whole to the width of the
#' figure, and a warning tells you if their lanes are off from the first
#' strip's.
#'
#' The direction of the line sets the orientation of the strip. Drawn from
#' left to right, the strip is shown as it is in the image; drawn from right
#' to left, it is rotated by 180 degrees, for a membrane that was scanned
#' upside down.
#'
#' Heights are given in lanes: `height = 2` makes the strip twice as tall as
#' an average lane is wide, whatever the resolution of the image.
#'
#' @param gel A [tidygel()].
#' @param strip Name of the strip: a placed strip (see [place_strip()]), or,
#'   with `from` and `to`, the name of the image to cut the strip from
#'   (column `name` of the images).
#' @param from,to Outer edges of the first and the last lane, as `c(x, y)`
#'   in relative coordinates of the image: `0` is the left or top edge, `1`
#'   the right or bottom edge. Band edges are easy to see, so click the outer
#'   edge of the first band and of the last band. By default from the
#'   placement.
#' @param height Height of the strip, in lanes, centred on the line.
#' @param above,below Height above and below the line, in lanes, for bands
#'   that are not centred in the region to show. Each defaults to half of
#'   `height`.
#' @param label Label on the right of the strip, usually the protein or
#'   antibody. Defaults to the strip's name; `NA` for none. Strips are
#'   referred to by their label (or name), so it must be unique in a gel.
#'   For several labels, each pointing at its band, give a vector from top
#'   to bottom and mark the bands with [draw_strips()] or [place_bands()]: one
#'   label per marked band, `NA` for a band without one. The strip is then
#'   referred to by its name. A single label with one marked band points at
#'   it; without marks, it is centred.
#' @param borders Dividers between the lanes the line runs across, as
#'   positions along the line: `0` is `from`, `1` is `to`. One less than the
#'   number of lanes in `span`, increasing. By default from the
#'   placement, else the first strip's dividers, or equal lanes for the first
#'   strip.
#' @param span The lanes at the ends of the line, as `c(first, last)`. By
#'   default from the placement, else the line spans all lanes. Use it
#'   when the outer lanes have no band to click on, for example ladder
#'   lanes: with `span = c(2, 14)`, the line runs from the outer edge of the
#'   band in lane 2 to the outer edge of the band in lane 14, and lane 1 is
#'   added on the left, as wide as an average lane of the line.
#'
#' @returns The gel with the strip added.
#' @examples
#' \dontrun{
#' # lines from a placement
#' tidygel(images, n_lanes = 5) |>
#'   load_placement("fig1") |>
#'   add_strip("pStat1", height = 2) |>
#'   add_strip("Vinculin", above = 1, below = 0.5)
#'
#' # lines in the code
#' gel |>
#'   add_strip("pStat1", from = c(0.12, 0.43), to = c(0.88, 0.45), height = 2) |>
#'   add_strip("Vinculin", from = c(0.10, 0.62), to = c(0.86, 0.60), above = 1, below = 0.5)
#'
#' # a narrower lane in the middle of five
#' gel |>
#'   add_strip("Stat1", from = c(0.1, 0.5), to = c(0.9, 0.5),
#'             borders = c(0.22, 0.44, 0.56, 0.78))
#' }
#' @export
add_strip <- function(gel, strip, from = NULL, to = NULL, height = 2, above = NULL, below = NULL,
                      label = strip, borders = NULL, span = NULL) {
  check_tidygel(gel)
  gel <- record_call(gel, "add_strip", match.call(), environment())
  mc <- match.call()
  args <- strip_args(mc, environment())
  if (!rlang::is_string(strip) || is.na(strip)) {
    cli::cli_abort("{.arg strip} must be a single string: the name of a strip or an image.")
  }
  if (is.null(from) != is.null(to)) {
    cli::cli_abort("Give both {.arg from} and {.arg to}, or neither.")
  }
  row <- gel$placed[[strip]]
  if (is.null(from) && is.null(row)) {
    known <- names(gel$placed)
    where <- if (!is.null(gel$placement)) "Placement {.fn {gel$placement$name}}" else "The gel"
    cli::cli_abort(c(
      paste(where, "has no strip {.val {strip}}."),
      "i" = if (length(known) > 0) "Placed strips: {.val {known}}." else if (is.null(gel$placement))
        "Load a placement with {.fn load_placement}, or give {.arg from} and {.arg to}.",
      "i" = "Draw strips with {.fn draw_strips}, which writes placements."
    ))
  }
  if (is.null(from)) {
    from <- row$from
    to <- row$to
  }
  image <- if (!is.null(row)) row$image else strip
  if (is.null(span) && !is.null(row)) span <- row$span
  if (is.null(borders) && !is.null(row)) borders <- row$borders
  strip_obj <- new_strip(gel, image, from, to, height, above, below, label, borders, span)
  strip_obj$name <- strip
  strip_obj$args <- args
  # what the gadget needs to show and write the strip again
  strip_obj$given <- list(span = span, borders = borders)
  id <- strip_id(strip_obj)
  if (id %in% vapply(gel$strips, strip_id, character(1))) {
    cli::cli_abort(c(
      "The gel already has a strip called {.val {id}}.",
      "i" = "Give the strip a unique {.arg label}."
    ))
  }
  gel$strips[[length(gel$strips) + 1]] <- strip_obj
  gel
}

# The arguments the user gave, with their values, so that draw_strips() can
# print the call again with new points.
strip_args <- function(call, env) {
  given <- setdiff(names(as.list(call))[-1], c("gel", ""))
  stats::setNames(lapply(given, function(a) get(a, envir = env)), given)
}

new_strip <- function(gel, image, from, to, height, above, below, label, borders, span,
                      call = rlang::caller_env()) {
  if (!rlang::is_string(image) || !image %in% gel$images$name) {
    cli::cli_abort(c(
      "{.val {image}} is not one of the gel's images.",
      "i" = "Images: {.val {gel$images$name}}.",
      "i" = if (length(gel$placed) > 0) "Placed strips: {.val {names(gel$placed)}}."
    ), call = call)
  }
  check_point(from, "from", call)
  check_point(to, "to", call)
  img <- gel$images[gel$images$name == image, ]
  dist <- sqrt(((to[1] - from[1]) * img$width)^2 + ((to[2] - from[2]) * img$height)^2)
  if (dist < 1) {
    cli::cli_abort("{.arg from} and {.arg to} must be different points.", call = call)
  }
  check_length(height, "height", call)
  above <- above %||% (height / 2)
  below <- below %||% (height / 2)
  check_length(above, "above", call, zero = TRUE)
  check_length(below, "below", call, zero = TRUE)
  if (above + below <= 0) {
    cli::cli_abort("The strip must have a height above zero.", call = call)
  }
  ok <- (length(label) == 1 && is.na(label)) ||
    (length(label) >= 1 && (is.character(label) || all(is.na(label))) && !all(is.na(label)))
  if (!ok) {
    cli::cli_abort("{.arg label} must be a string, a vector of strings from top to bottom, or {.code NA}.", call = call)
  }
  label <- if (length(label) == 1 && is.na(label)) NA_character_ else as.character(label)
  n <- n_lanes(gel)
  if (!is.null(span)) {
    if (!is.numeric(span) || length(span) != 2 || anyNA(span) || any(span < 1) || any(span > n) ||
      any(span != round(span)) || span[1] > span[2]) {
      cli::cli_abort(
        "{.arg span} must be {.code c(first, last)}, two lane numbers from 1 to {n} with {.code first <= last}.",
        call = call
      )
    }
  }
  span <- as.integer(span %||% c(1, n))
  if (!is.null(borders)) {
    k <- span[2] - span[1]
    if (!is.numeric(borders) || length(borders) != k || anyNA(borders) ||
      any(diff(c(0, borders, 1)) <= 0)) {
      cli::cli_abort(c(
        "{.arg borders} must be {k} increasing number{?s} between 0 and 1.",
        "i" = "One divider between each two neighbouring lanes of the line ({span[1]} to {span[2]})."
      ), call = call)
    }
  }
  first <- if (length(gel$strips) > 0) gel$strips[[1]]$edges
  list(
    image = image, from = as.numeric(from), to = as.numeric(to),
    above = above, below = below, label = label, span = span,
    edges = strip_edges(n, span, borders, first),
    exposure = list(min = "p0.1", max = "p99.9", invert = NA)
  )
}

# Positions of all n + 1 lane borders along a strip's line, as fractions of
# the line (0 at `from`, 1 at `to`). The line runs from the left border of
# lane span[1] to the right border of lane span[2]; `borders` divide it.
# Without them, the dividers of the first strip (`first`, all its edges) are
# taken over, or the line is divided equally. Lanes outside the span are as
# wide as an average lane of the span.
strip_edges <- function(n, span, borders = NULL, first = NULL) {
  a <- span[1]
  b <- span[2]
  inner <- if (!is.null(borders)) {
    c(0, borders, 1)
  } else if (!is.null(first)) {
    e <- first[a:(b + 1)]
    (e - e[1]) / (e[length(e)] - e[1])
  } else {
    seq(0, 1, length.out = b - a + 2)
  }
  w <- 1 / (b - a + 1)
  c(-rev(seq_len(a - 1)) * w, inner, 1 + seq_len(n - b) * w)
}

check_point <- function(p, arg, call) {
  if (!is.numeric(p) || length(p) != 2 || anyNA(p)) {
    cli::cli_abort("{.arg {arg}} must be {.code c(x, y)}.", call = call)
  }
  if (any(p < 0 | p > 1)) {
    cli::cli_abort("{.arg {arg}} must be relative coordinates between 0 and 1.", call = call)
  }
}

check_length <- function(x, arg, call, zero = FALSE) {
  ok <- is.numeric(x) && length(x) == 1 && is.finite(x) && (if (zero) x >= 0 else x > 0)
  if (!ok) {
    cli::cli_abort("{.arg {arg}} must be a single {if (zero) 'non-negative' else 'positive'} number.", call = call)
  }
}

strip_id <- function(strip) {
  if (length(strip$label) != 1 || is.na(strip$label)) strip$name %||% strip$image else strip$label
}

find_strips <- function(gel, strip, call = rlang::caller_env()) {
  ids <- vapply(gel$strips, strip_id, character(1))
  if (is.null(strip)) {
    return(seq_along(ids))
  }
  unknown <- setdiff(strip, ids)
  if (length(unknown) > 0) {
    cli::cli_abort(c(
      "Unknown strip{?s}: {.val {unknown}}.",
      "i" = "Strips: {.val {ids}}."
    ), call = call)
  }
  match(strip, ids)
}

# Geometry ------------------------------------------------------------------------
#
# Image coordinates are pixels counted from 0 at the top-left corner, as in
# ImageJ / Fiji (pixel k spans [k, k + 1]). A strip has its own frame: u runs
# along the line from `from`, v runs across it, positive below the line (for
# a line drawn left to right). `edges` are the borders of all lanes along u,
# in pixels; `spacing` is the width of an average lane of the line, the unit
# of the strip's height.

strip_frame <- function(strip, image) {
  p0 <- c(strip$from[1] * image$width, strip$from[2] * image$height)
  p1 <- c(strip$to[1] * image$width, strip$to[2] * image$height)
  d <- p1 - p0
  len <- sqrt(sum(d^2))
  e <- d / len
  spacing <- len / (strip$span[2] - strip$span[1] + 1)
  list(
    origin = p0, e = e, n = c(-e[2], e[1]), spacing = spacing, len = len,
    edges = strip$edges * len, n_lanes = length(strip$edges) - 1,
    above = strip$above * spacing, below = strip$below * spacing,
    # degrees, counterclockwise as in Fiji
    angle = atan2(-d[2], d[1]) * 180 / pi
  )
}

# Position of the left edge of lane k along the line (k may be n_lanes + 1
# for the right edge of the last lane).
lane_left <- function(fr, k) fr$edges[k]

frame_to_image <- function(fr, u, v) {
  list(
    x = fr$origin[1] + u * fr$e[1] + v * fr$n[1],
    y = fr$origin[2] + u * fr$e[2] + v * fr$n[2]
  )
}

image_to_frame <- function(fr, x, y) {
  dx <- x - fr$origin[1]
  dy <- y - fr$origin[2]
  list(u = dx * fr$e[1] + dy * fr$e[2], v = dx * fr$n[1] + dy * fr$n[2])
}

# Corners of the part of the membrane a strip spans, in image pixels
# (top-left, top-right, bottom-right, bottom-left in the strip's frame).
strip_corners <- function(strip, image) {
  fr <- strip_frame(strip, image)
  u <- lane_left(fr, c(1, fr$n_lanes + 1, fr$n_lanes + 1, 1))
  v <- c(-fr$above, -fr$above, fr$below, fr$below)
  frame_to_image(fr, u, v)
}

# The pixels of a strip, run by run (`runs`: lists of neighbouring lanes,
# see lane_runs()), sampled on the strip's grid with bilinear interpolation,
# about one output pixel per image pixel. Each run is sampled evenly from
# its left to its right border: nothing inside it is stretched. `nearest`
# samples the nearest pixel instead, to count saturated pixels. The columns
# of all runs are joined; attributes say which run and which lane each
# column belongs to. `mirror` mirrors each run left to right (flip_gel()).
strip_pixels <- function(strip, image, runs = list(seq_len(length(strip$edges) - 1)), nearest = FALSE,
                         mirror = FALSE) {
  fr <- strip_frame(strip, image)
  m <- image_pixels(image)
  h <- max(1L, round(fr$above + fr$below))
  v <- -fr$above + (seq_len(h) - 0.5) * (fr$above + fr$below) / h
  parts <- lapply(runs, function(r) {
    u0 <- lane_left(fr, min(r))
    u1 <- lane_left(fr, max(r) + 1)
    cw <- max(1L, round(u1 - u0))
    u <- u0 + (seq_len(cw) - 0.5) * (u1 - u0) / cw
    p <- frame_to_image(fr, rep(u, each = h), rep(v, times = cw))
    vals <- if (nearest) nearest_px(m, p$x, p$y) else bilinear(m, p$x, p$y)
    o <- if (mirror) rev(seq_len(cw)) else seq_len(cw)
    list(m = matrix(vals, h, cw)[, o, drop = FALSE], lane = findInterval(u, fr$edges, all.inside = TRUE)[o])
  })
  out <- do.call(cbind, lapply(parts, `[[`, "m"))
  attr(out, "lane") <- unlist(lapply(parts, `[[`, "lane"))
  attr(out, "run") <- rep(seq_along(parts), vapply(parts, function(p) ncol(p$m), integer(1)))
  out
}

# Values of image m at image coordinates (pixel k spans [k, k + 1], its value
# sits at k + 0.5). Edges are extended. From tidymontage.
bilinear <- function(m, x, y) {
  nx <- ncol(m)
  ny <- nrow(m)
  fx <- x - 0.5
  fy <- y - 0.5
  x0 <- pmin(pmax(floor(fx), 0), nx - 1)
  y0 <- pmin(pmax(floor(fy), 0), ny - 1)
  tx <- pmin(pmax(fx - x0, 0), 1)
  ty <- pmin(pmax(fy - y0, 0), 1)
  x1 <- pmin(x0 + 1, nx - 1)
  y1 <- pmin(y0 + 1, ny - 1)
  at <- function(yy, xx) m[yy + 1 + xx * ny]
  at(y0, x0) * (1 - tx) * (1 - ty) + at(y0, x1) * tx * (1 - ty) +
    at(y1, x0) * (1 - tx) * ty + at(y1, x1) * tx * ty
}

nearest_px <- function(m, x, y) {
  xi <- pmin(pmax(floor(x), 0), ncol(m) - 1)
  yi <- pmin(pmax(floor(y), 0), nrow(m) - 1)
  m[yi + 1 + xi * nrow(m)]
}

# Does the shown part of a strip reach beyond the image?
strip_outside <- function(strip, image, lanes = seq_len(length(strip$edges) - 1)) {
  fr <- strip_frame(strip, image)
  u <- lane_left(fr, c(min(lanes), max(lanes) + 1, max(lanes) + 1, min(lanes)))
  c <- frame_to_image(fr, u, c(-fr$above, -fr$above, fr$below, fr$below))
  any(c$x < 0 | c$x > image$width | c$y < 0 | c$y > image$height)
}
