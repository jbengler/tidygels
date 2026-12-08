#' Add a strip
#'
#' Cuts a strip out of an image and adds it to the bottom of the gel. The
#' strip is defined by one line drawn across the bands, from the outer edge
#' of the band in the first lane (on the left) to the outer edge of the band
#' in the last lane (on the right). The line sets the strip's angle, its
#' horizontal centre line and its width: the strip spans exactly the line.
#'
#' The line usually comes from a placement: [edit_workspace()] prints a
#' function of [place_strip()] calls to paste into the script, and
#' `add_strip("RFP")` takes the file, line, `span` and `lane_borders` of
#' the strip placed as `"RFP"`. The workspace places, the script decides
#' what is shown: a placed strip appears only once it is added.
#'
#' Geometry given in `add_strip()` (`file`, `from` and `to`, `span`,
#' `lane_borders`) overrides the placement for this strip only, argument by
#' argument, as a layer's `aes()` overrides the plot's in ggplot2: the
#' placement itself never changes, so other figures from the same workspace
#' keep it. `from` and `to` are only given together. With `file`, `from`
#' and `to`, a strip needs no placement at all. [edit_workspace()] shows
#' such geometry but can't change it: remove it here to edit it there.
#'
#' Calling `add_strip()` again with the same key updates the strip,
#' argument by argument, and keeps its place in the gel:
#' `add_strip("RFP") |> add_strip("RFP", height = 3)`.
#'
#' Lanes are rarely equally wide. Dividers between the lanes are placed
#' along the line: by default, the first strip divides its line into equal
#' lanes, and later strips take over the first strip's dividers. Give
#' `lane_borders` (or drag the dividers in [edit_workspace()]) where they
#' don't fit. The first strip's dividers place the lane labels. The strip
#' itself is never stretched: other strips are scaled as a whole to the
#' width of the figure, and a warning tells you if their lanes are off from
#' the first strip's.
#'
#' The direction of the line sets the orientation of the strip. Drawn from
#' left to right, the strip is shown as it is in the image; drawn from right
#' to left, it is rotated by 180 degrees, for a membrane that was scanned
#' upside down.
#'
#' Heights are given in lanes: `height = 2` makes the strip twice as tall as
#' an average lane is wide, whatever the resolution of the image.
#'
#' Ladder marks ([place_ladder()]) of the strip's membrane and band marks
#' ([place_band_labels()]) of its image are drawn with the strip; they have
#' no `add_` verb of their own.
#'
#' @param gel A [tidygel()].
#' @param strip Key of the strip: the key it was placed with (see
#'   [place_strip()]), or a new key when `file`, `from` and `to` are given.
#'   Other verbs refer to the strip by its key.
#' @param from,to Outer edges of the first and the last lane, as `c(x, y)`
#'   in relative coordinates of the image: `0` is the left or top edge, `1`
#'   the right or bottom edge. Band edges are easy to see, so click the outer
#'   edge of the first band and of the last band. By default from the
#'   placement.
#' @param height Height of the strip, in lanes, centred on the line.
#' @param above,below Height above and below the line, in lanes, for bands
#'   that are not centred in the region to show. Each defaults to half of
#'   `height`.
#' @param label Title on the right of the strip, usually the protein or
#'   antibody. Defaults to the `membrane` of the strip's image (see
#'   [read_gels()]), else the key; `NA` for none. Not shown when the strip
#'   has `bands`.
#' @param bands Labels of single bands, each pointing at its band, from top
#'   to bottom as shown in the figure: for example the phosphorylated and
#'   the total protein, or two isoforms. Mark the bands with the "Band
#'   labels" tool of [edit_workspace()] (see [place_band_labels()]): one
#'   label per marked band, `NA` for a band without one.
#' @param ladder `FALSE` to leave out the ladder marks of this strip. To
#'   hide them in all strips, or choose the sizes shown, see
#'   [adjust_ladder()].
#' @param lane_borders Dividers between the lanes the line runs across, as
#'   positions along the line (`0` is `from`, `1` is `to`, not image
#'   coordinates). One less than the number of lanes in `span`, increasing.
#'   By default from the placement, else the first strip's dividers, or
#'   equal lanes for the first strip.
#' @param span The lanes at the ends of the line, as `c(first, last)`. By
#'   default from the placement, else the line spans all lanes. Use it
#'   when the outer lanes have no band to click on, for example ladder
#'   lanes: with `span = c(2, 14)`, the line runs from the outer edge of the
#'   band in lane 2 to the outer edge of the band in lane 14, and lane 1 is
#'   added on the left, as wide as an average lane of the line.
#' @param file,channel The image to cut the strip from, by file name
#'   (without folder), and the channel for a file with several images. By
#'   default from the placement.
#'
#' @returns The gel with the strip added or updated.
#' @examples
#' \dontrun{
#' # lines from a placement
#' gel |>
#'   my_workspace() |>
#'   add_strip("pStat1", height = 2) |>
#'   add_strip("Stat1", bands = c("STAT1\u03b1", "STAT1\u03b2")) |>
#'   add_strip("Vinculin_Bok", above = 1, below = 0.5, ladder = FALSE)
#'
#' # lines in the code
#' gel |>
#'   add_strip("pStat1", file = "pStat1.tif", from = c(0.12, 0.43), to = c(0.88, 0.45)) |>
#'   add_strip("Vinculin", file = "Vinculin.tif", from = c(0.10, 0.62), to = c(0.86, 0.60),
#'             above = 1, below = 0.5)
#'
#' # a narrower lane in the middle of five
#' gel |>
#'   add_strip("Stat1", file = "Stat1.tif", from = c(0.1, 0.5), to = c(0.9, 0.5),
#'             lane_borders = c(0.22, 0.44, 0.56, 0.78))
#' }
#' @export
add_strip <- function(gel, strip, from = NULL, to = NULL, height = 2, above = NULL, below = NULL,
                      label = NULL, bands = NULL, ladder = TRUE, lane_borders = NULL, span = NULL,
                      file = NULL, channel = NULL) {
  check_tidygel(gel)
  if (!rlang::is_string(strip) || is.na(strip) || !nzchar(strip)) {
    cli::cli_abort("{.arg strip} must be a single string: the key of a strip.")
  }
  given <- strip_args(match.call(), environment())
  i <- match(strip, strip_keys(gel))
  args <- if (is.na(i)) given else utils::modifyList(gel$strips[[i]]$args, given, keep.null = FALSE)
  obj <- build_strip_obj(gel, strip, args)
  if (is.na(i)) {
    i <- length(gel$strips) + 1
  } else {
    obj$exposure <- gel$strips[[i]]$exposure
  }
  gel$strips[[i]] <- obj
  refresh_edges(gel)
}

strip_keys <- function(gel) vapply(gel$strips, `[[`, character(1), "name")

# The arguments the user gave, with their values. `lane_borders` is kept as
# `borders` inside.
strip_args <- function(call, env) {
  given <- setdiff(names(as.list(call))[-1], c("gel", ""))
  out <- stats::setNames(lapply(given, function(a) get(a, envir = env)), given)
  names(out)[names(out) == "lane_borders"] <- "borders"
  out
}

# Geometry arguments of add_strip() that override a placement, in groups
# that are only overridden together, and their names in code.
geometry_groups <- list(file = c("file", "channel"), line = c("from", "to"), span = "span", lane_borders = "borders")

# Which groups of a strip's arguments override its placement.
overridden_groups <- function(args) {
  names(Filter(function(g) any(g %in% names(args)), geometry_groups))
}

# A strip from the arguments given to add_strip() (args) and its placement.
build_strip_obj <- function(gel, strip, args, call = rlang::caller_env()) {
  a <- args
  if (is.null(a$from) != is.null(a$to)) {
    cli::cli_abort("Give both {.arg from} and {.arg to}, or neither.", call = call)
  }
  row <- gel$placed[[strip]]
  if (is.null(row) && (is.null(a$from) || is.null(a$file))) {
    known <- names(gel$placed)
    close <- closest(strip, known)
    cli::cli_abort(c(
      "No strip {.val {strip}} is placed.",
      "i" = if (length(close) > 0) "Did you mean {.or {.val {close}}}?",
      "i" = if (length(known) > 0) "Placed strips: {.val {known}}." else "No strips are placed yet.",
      "i" = "Place strips with {.fn edit_workspace} or {.fn place_strip}, or give {.arg file}, {.arg from} and {.arg to}."
    ), call = call)
  }
  image <- if (!is.null(a$file)) resolve_image(gel, a$file, a$channel, call) else row$image
  # other lanes make the placement's dividers meaningless
  span <- a$span %||% row$span
  borders <- if (!is.null(a$borders)) a$borders else if (is.null(a$span)) row$borders
  label <- if ("label" %in% names(a) && !is.null(a$label)) a$label else default_label(gel, image, strip)
  if (!rlang::is_bool(a$ladder %||% TRUE)) {
    cli::cli_abort("{.arg ladder} must be {.code TRUE} or {.code FALSE}.", call = call)
  }
  obj <- new_strip(gel, image, a$from %||% row$from, a$to %||% row$to, a$height %||% 2,
                   a$above, a$below, label, a$bands, borders, span, call)
  obj$name <- strip
  obj$args <- a
  obj$ladder <- a$ladder %||% TRUE
  # the geometry as used
  obj$given <- list(span = span, borders = borders)
  obj$overridden <- if (!is.null(row)) overridden_groups(a)
  obj$placed <- !is.null(row)
  obj
}

# The default title of a strip: the membrane of its image, else its key.
default_label <- function(gel, image, strip) {
  m <- gel$images$membrane[gel$images$id == image]
  if (length(m) == 1 && !is.na(m)) m else strip
}

# The candidates closest to x (by edit distance), for "did you mean".
closest <- function(x, candidates, max = 2) {
  if (length(candidates) == 0) return(character())
  d <- utils::adist(tolower(x), tolower(candidates))[1, ]
  ok <- d <= max(2, nchar(x) %/% 4)
  candidates[ok][order(d[ok])][seq_len(min(max, sum(ok)))]
}

# Lane borders of all strips, in order: strips without borders take over
# the first strip's.
refresh_edges <- function(gel) {
  first <- NULL
  for (i in seq_along(gel$strips)) {
    s <- gel$strips[[i]]
    gel$strips[[i]]$edges <- strip_edges(n_lanes(gel), s$span, s$given$borders, first)
    if (i == 1) first <- gel$strips[[1]]$edges
  }
  gel
}

new_strip <- function(gel, image, from, to, height, above, below, label, bands, borders, span,
                      call = rlang::caller_env()) {
  check_point(from, "from", call)
  check_point(to, "to", call)
  img <- gel$images[gel$images$id == image, ]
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
  if (length(label) > 1 && is.character(label)) {
    cli::cli_abort(c(
      "{.arg label} must be a single string, the strip's title.",
      "i" = "For labels pointing at single bands, use {.arg bands}."
    ), call = call)
  }
  if (length(label) != 1 || !(is.character(label) || is.na(label))) {
    cli::cli_abort("{.arg label} must be a single string or {.code NA}.", call = call)
  }
  label <- as.character(label)
  if (!is.null(bands)) {
    if (length(bands) < 1 || !(is.character(bands) || all(is.na(bands))) || all(is.na(bands))) {
      cli::cli_abort("{.arg bands} must be a vector of strings from top to bottom, {.code NA} for a band without a label.", call = call)
    }
    bands <- as.character(bands)
  }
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
        "{.arg lane_borders} must be {k} increasing number{?s} between 0 and 1.",
        "i" = "One divider between each two neighbouring lanes of the line ({span[1]} to {span[2]})."
      ), call = call)
    }
  }
  first <- if (length(gel$strips) > 0) gel$strips[[1]]$edges
  list(
    image = image, from = as.numeric(from), to = as.numeric(to),
    above = above, below = below, label = label, bands = bands, span = span,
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

strip_id <- function(strip) strip$name %||% strip$image

find_strips <- function(gel, strip, call = rlang::caller_env()) {
  ids <- strip_keys(gel)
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
