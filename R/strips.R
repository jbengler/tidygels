#' Add a strip
#'
#' Cuts a strip out of an image and adds it to the bottom of the gel. The
#' strip is defined by one line drawn across the bands, from the centre of
#' the first lane to the centre of the last lane. The line sets the strip's
#' angle, its horizontal centre line and its width: lanes are spaced evenly
#' along the line, and the strip extends half a lane beyond each end. Use
#' [draw_strips()] to draw the lines with the mouse; it prints the matching
#' `add_strip()` calls.
#'
#' The direction of the line sets the orientation of the strip. Drawn from
#' left to right, the strip is shown as it is in the image; drawn from right
#' to left, it is rotated by 180 degrees, for a membrane that was scanned
#' upside down.
#'
#' Heights are given in lanes: `height = 2` makes the strip twice as tall as
#' one lane is wide, whatever the resolution of the image. In the figure,
#' one lane is as wide as the gel's lane width (see [adjust_size()]).
#'
#' @param gel A [tidygel()].
#' @param image Name of the image to cut the strip from (column `name` of the
#'   images).
#' @param from,to Centres of the first and the last lane, as `c(x, y)` in
#'   relative coordinates of the image: `0` is the left or top edge, `1` the
#'   right or bottom edge.
#' @param height Height of the strip, in lanes, centred on the line.
#' @param above,below Height above and below the line, in lanes, for bands
#'   that are not centred in the region to show. Each defaults to half of
#'   `height`.
#' @param label Label on the right of the strip, usually the protein or
#'   antibody. Defaults to the image name; `NA` for none. Strips are referred
#'   to by their label (or image name), so it must be unique in a gel.
#' @param lanes Which lanes of the membrane to show, as positions along the
#'   line (`1` = the lane at `from`), one per lane of the gel. Lanes that are
#'   left out or reordered are separated by splice lines. By default, the
#'   gel's lanes in order.
#' @param n_lanes Number of lanes on the membrane between `from` and `to`
#'   (both included). Defaults to the largest of `lanes`.
#'
#' @returns The gel with the strip added.
#' @examples
#' \dontrun{
#' gel |>
#'   add_strip("pStat1", from = c(0.12, 0.43), to = c(0.88, 0.45), height = 2) |>
#'   add_strip("Vinculin", from = c(0.10, 0.62), to = c(0.86, 0.60), above = 1, below = 0.5)
#'
#' # a membrane with 14 lanes, of which lanes 6 to 8 are left out
#' gel |>
#'   add_strip("Stat1", from = c(0.1, 0.5), to = c(0.9, 0.5), lanes = c(1:5, 9:14))
#' }
#' @export
add_strip <- function(gel, image, from, to, height = 2, above = NULL, below = NULL,
                      label = image, lanes = NULL, n_lanes = NULL) {
  check_tidygel(gel)
  mc <- match.call()
  args <- strip_args(mc, environment())
  strip <- new_strip(gel, image, from, to, height, above, below, label, lanes, n_lanes)
  strip$args <- args
  id <- strip_id(strip)
  if (id %in% vapply(gel$strips, strip_id, character(1))) {
    cli::cli_abort(c(
      "The gel already has a strip called {.val {id}}.",
      "i" = "Give the strip a unique {.arg label}."
    ))
  }
  gel$strips[[length(gel$strips) + 1]] <- strip
  gel
}

# The arguments the user gave, with their values, so that draw_strips() can
# print the call again with new points.
strip_args <- function(call, env) {
  given <- setdiff(names(as.list(call))[-1], c("gel", ""))
  stats::setNames(lapply(given, function(a) get(a, envir = env)), given)
}

new_strip <- function(gel, image, from, to, height, above, below, label, lanes, n_lanes,
                      call = rlang::caller_env()) {
  if (!rlang::is_string(image) || !image %in% gel$images$name) {
    cli::cli_abort(c(
      "{.arg image} must be the name of one of the gel's images.",
      "i" = "Images: {.val {gel$images$name}}."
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
  if (!(length(label) == 1 && (is.na(label) || is.character(label)))) {
    cli::cli_abort("{.arg label} must be a single string or {.code NA}.", call = call)
  }
  g <- n_lanes(gel)
  lanes <- lanes %||% seq_len(g)
  if (!is.numeric(lanes) || anyNA(lanes) || any(lanes < 1) || any(lanes != round(lanes))) {
    cli::cli_abort("{.arg lanes} must be positive whole numbers.", call = call)
  }
  if (length(lanes) != g) {
    cli::cli_abort(c(
      "The strip must show as many lanes as the gel has.",
      "x" = "{.arg lanes} has {length(lanes)} lane{?s}, the gel {g}."
    ), call = call)
  }
  n_lanes <- n_lanes %||% max(lanes)
  if (!is.numeric(n_lanes) || length(n_lanes) != 1 || n_lanes < 2 || n_lanes != round(n_lanes)) {
    cli::cli_abort("{.arg n_lanes} must be a whole number of at least 2.", call = call)
  }
  if (max(lanes) > n_lanes) {
    cli::cli_abort("{.arg lanes} refers to lane {max(lanes)}, but the line spans only {n_lanes} lanes.", call = call)
  }
  list(
    image = image, from = as.numeric(from), to = as.numeric(to),
    above = above, below = below, label = label,
    lanes = as.integer(lanes), n_lanes = as.integer(n_lanes),
    exposure = list(min = "p0.1", max = "p99.9", invert = NA)
  )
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
  if (is.na(strip$label)) strip$image else strip$label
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
# a line drawn left to right).

strip_frame <- function(strip, image) {
  p0 <- c(strip$from[1] * image$width, strip$from[2] * image$height)
  p1 <- c(strip$to[1] * image$width, strip$to[2] * image$height)
  d <- p1 - p0
  len <- sqrt(sum(d^2))
  e <- d / len
  spacing <- len / (strip$n_lanes - 1)
  list(
    origin = p0, e = e, n = c(-e[2], e[1]), spacing = spacing,
    above = strip$above * spacing, below = strip$below * spacing,
    # degrees, counterclockwise as in Fiji
    angle = atan2(-d[2], d[1]) * 180 / pi
  )
}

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
  u <- c(-0.5, strip$n_lanes - 0.5, strip$n_lanes - 0.5, -0.5) * fr$spacing
  v <- c(-fr$above, -fr$above, fr$below, fr$below)
  frame_to_image(fr, u, v)
}

# The pixels of a strip: each shown lane sampled on the strip's grid with
# bilinear interpolation, about one output pixel per image pixel. `nearest`
# samples the nearest pixel instead, to count saturated pixels.
strip_pixels <- function(strip, image, nearest = FALSE) {
  fr <- strip_frame(strip, image)
  m <- image_pixels(image)
  cw <- max(1L, round(fr$spacing))
  h <- max(1L, round(fr$above + fr$below))
  v <- -fr$above + (seq_len(h) - 0.5) * (fr$above + fr$below) / h
  lanes <- lapply(strip$lanes, function(k) {
    u <- (k - 1) * fr$spacing - fr$spacing / 2 + (seq_len(cw) - 0.5) * fr$spacing / cw
    uu <- rep(u, each = h)
    vv <- rep(v, times = cw)
    p <- frame_to_image(fr, uu, vv)
    vals <- if (nearest) nearest_px(m, p$x, p$y) else bilinear(m, p$x, p$y)
    matrix(vals, h, cw)
  })
  do.call(cbind, lanes)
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

# Positions (in lanes of the gel) after which a splice line is drawn.
splice_positions <- function(strip) {
  which(diff(strip$lanes) != 1)
}

strip_outside <- function(strip, image) {
  c <- strip_corners(strip, image)
  any(c$x < 0 | c$x > image$width | c$y < 0 | c$y > image$height)
}
