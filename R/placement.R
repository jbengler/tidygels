#' Place strips on the images
#'
#' Records where a strip's line is on its image, without adding the strip to
#' the gel: [add_strip()] adds it, by its key, with the height, label and
#' other settings. `place_strip()` calls are printed by [edit_workspace()]
#' as a function to paste into the script, together with [place_ladder()]
#' and [place_band_labels()] calls; they can also be typed anywhere in a
#' pipe.
#'
#' A placement holds what is decided by looking at the image: the file, the
#' line, the lanes it spans and where the lanes are. What is decided by
#' looking at the figure (height, labels) belongs to [add_strip()].
#'
#' The line runs from the outer edge of the band in the first lane of `span`
#' (on the left) to the outer edge of the band in the last lane (on the
#' right); see [add_strip()].
#'
#' Placing a strip again with the same key updates its placement, argument
#' by argument: `place_strip("RFP", lane_borders = ...)` keeps the file and
#' the line. `from` and `to` are only given together. A strip already added
#' with that key follows its new placement.
#'
#' @param gel A [tidygel()].
#' @param strip Key of the strip, used by [add_strip()] and the other verbs.
#'   Unique in a gel.
#' @param file The image the strip is cut from, by file name (without
#'   folder). Needed for a new key.
#' @param from,to Outer edges of the first and the last lane of the span, as
#'   `c(x, y)` in relative coordinates of the image (`0` is the left or top
#'   edge, `1` the right or bottom edge). Needed for a new key.
#' @param span The lanes at the ends of the line, as `c(first, last)`. By
#'   default all lanes.
#' @param lane_borders Dividers between the lanes of the span, as positions
#'   along the line (`0` is `from`, `1` is `to`, not image coordinates):
#'   one less than the lanes in `span`, increasing. By default the first
#'   strip's dividers, or equal lanes for the first strip.
#' @param channel The channel, for a file that holds several images.
#'
#' @returns The gel with the strip placed.
#' @examples
#' \dontrun{
#' gel |>
#'   place_strip("RFP", file = "RFP_10sec.tif",
#'               from = c(0.1802, 0.6714), to = c(0.7845, 0.6069)) |>
#'   place_strip("RFP_long", file = "RFP_10sec.tif",
#'               from = c(0.18, 0.81), to = c(0.78, 0.76)) |>
#'   add_strip("RFP", height = 2)
#' }
#' @export
place_strip <- function(gel, strip, file = NULL, from = NULL, to = NULL, span = NULL, lane_borders = NULL,
                        channel = NULL) {
  check_tidygel(gel)
  if (!rlang::is_string(strip) || is.na(strip) || !nzchar(strip)) {
    cli::cli_abort("{.arg strip} must be a single string: the key of the strip.")
  }
  if (is.null(from) != is.null(to)) {
    cli::cli_abort("Give both {.arg from} and {.arg to}, or neither.")
  }
  old <- gel$placed[[strip]]
  if (is.null(old) && (is.null(file) || is.null(from))) {
    cli::cli_abort(c(
      "A new strip needs {.arg file}, {.arg from} and {.arg to}.",
      "i" = "No strip {.val {strip}} is placed yet, so there is nothing to update."
    ))
  }
  image <- if (!is.null(file)) resolve_image(gel, file, channel) else old$image
  from <- if (!is.null(from)) as.numeric(from) else old$from
  to <- if (!is.null(to)) as.numeric(to) else old$to
  # other lanes make the old dividers meaningless
  borders <- if (!is.null(lane_borders)) as.numeric(lane_borders) else if (is.null(span)) old$borders
  span <- if (!is.null(span)) as.integer(span) else old$span
  # the checks of add_strip(), on a strip of the default height
  new_strip(gel, image, from, to, 2, NULL, NULL, NA, NULL, borders, span)
  gel$placed[[strip]] <- list(strip = strip, image = image, from = from, to = to, span = span, borders = borders)
  # a strip added with this key follows its new placement
  i <- match(strip, strip_keys(gel))
  if (!is.na(i)) {
    old <- gel$strips[[i]]
    gel$strips[[i]] <- build_strip_obj(gel, strip, old$args)
    gel$strips[[i]]$exposure <- old$exposure
    gel <- refresh_edges(gel)
  }
  gel
}

# Placed strips that the gel doesn't add.
unused_strips <- function(gel) {
  setdiff(names(gel$placed), strip_keys(gel))
}

# Workspace code ---------------------------------------------------------------------
#
# The state of the placements as a function of place_*() calls. Kept in step
# with the verbs' signatures by the round-trip tests.

# The calls (as text) that rebuild the given strips, ladders and band marks.
# Strips: list(name, image, from, to, span, borders); ladders: list(image,
# x, y, sizes, ladder, membrane); bands: list(image, x, y).
workspace_calls <- function(gel, strips, ladders, bands) {
  r <- function(x) round(x, 4)
  calls <- character()
  for (s in strips) {
    calls <- c(calls, format_call("place_strip", s$name, c(
      image_ref(gel, s$image),
      list(from = r(s$from), to = r(s$to)),
      if (!is.null(s$span)) list(span = as.numeric(s$span)),
      if (!is.null(s$borders)) list(lane_borders = r(s$borders))
    )))
  }
  for (l in Filter(function(l) length(l$y) > 0, ladders)) {
    calls <- c(calls, format_call("place_ladder", NULL, c(
      image_ref(gel, l$image),
      list(x = r(l$x), y = r(l$y)),
      if (!is.null(l$ladder)) list(ladder = l$ladder),
      list(sizes = l$sizes),
      if (!is.null(l$membrane)) list(membrane = membrane_name(l$membrane))
    )))
  }
  for (b in Filter(function(b) length(b$y) > 0, bands)) {
    calls <- c(calls, format_call("place_band_labels", NULL, c(
      image_ref(gel, b$image), list(x = r(b$x), y = r(b$y))
    )))
  }
  calls
}

# The strips of a gel as the gadget shows them: every added strip with the
# geometry it is drawn with, then the placed strips the gel doesn't add.
# `locked` names the geometry groups (see geometry_groups) that add_strip()
# gives, which the gadget shows but can't change; `placed` is the strip's
# placement (NULL for a strip that only add_strip() gives, which is all
# locked).
gel_strips <- function(gel) {
  strips <- lapply(gel$strips, function(s) {
    list(name = s$name, image = s$image, from = s$from, to = s$to,
         span = s$given$span, borders = s$given$borders,
         locked = if (isTRUE(s$placed)) s$overridden %||% character() else names(geometry_groups),
         placed = gel$placed[[s$name]])
  })
  for (key in unused_strips(gel)) {
    p <- gel$placed[[key]]
    strips[[length(strips) + 1]] <- list(name = key, image = p$image, from = p$from, to = p$to,
                                         span = p$span, borders = p$borders, locked = character(), placed = p)
  }
  strips
}

# Strips as placements, for the code: locked geometry comes from the
# placement, and strips without one are left out (their geometry is in the
# script).
strip_placements <- function(strips) {
  out <- list()
  for (s in strips) {
    if (is.null(s$placed) && length(s$locked) > 0) next
    p <- s$placed
    lock <- function(group) group %in% (s$locked %||% character()) || "file" %in% (s$locked %||% character())
    out[[length(out) + 1]] <- list(
      name = s$name,
      image = if (lock("file")) p$image else s$image,
      from = if (lock("line")) p$from else s$from,
      to = if (lock("line")) p$to else s$to,
      span = if (lock("span")) p$span else s$span,
      borders = if (lock("lane_borders") || lock("line")) p$borders else s$borders
    )
  }
  out
}

# The placements a gel holds, as workspace_calls() takes them.
gel_placements <- function(gel) {
  ladders <- lapply(gel$ladders, function(l) l[c("image", "x", "y", "sizes", "ladder", "membrane")])
  bands <- lapply(gel$bands, function(b) b[c("image", "x", "y")])
  list(strips = strip_placements(gel_strips(gel)), ladders = ladders, bands = bands)
}

workspace_code_of <- function(gel, name = "my_workspace", object = "gel") {
  p <- gel_placements(gel)
  new_workspace_code(workspace_calls(gel, p$strips, p$ladders, p$bands), name, object)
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

# workspace_code: the code edit_workspace() returns. To move to tidygenerics,
# which will own the class and its print method; kept internal until then.

# Above the function, one line says where it came from and how to reopen
# it: `object` is the variable the gadget was opened on. No date or version,
# so an unchanged workspace gives the same code.
new_workspace_code <- function(calls = character(), name = "my_workspace", object = "gel") {
  header <- sprintf('# Workspace from edit_workspace(%s, name = "%s")', object, name)
  code <- if (is.null(calls)) {
    character()
  } else if (length(calls) == 0) {
    c(header, paste(format_name(name), "<- function(x) {"), "  x", "}")
  } else {
    c(
      header,
      paste(format_name(name), "<- function(x) {"),
      "  x |>",
      paste0("    ", calls, c(rep(" |>", length(calls) - 1), "")),
      "}"
    )
  }
  structure(code, class = "workspace_code", name = name)
}

#' @export
print.workspace_code <- function(x, ...) {
  if (length(x) == 0) {
    cat("No changes\n")
  } else {
    cat(unclass(x), sep = "\n")
  }
  invisible(x)
}

is_valid_name <- function(x) {
  rlang::is_string(x) && !is.na(x) && nzchar(x) && make.names(x) == x
}
