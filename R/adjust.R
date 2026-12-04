#' Adjust the exposure of strips
#'
#' Sets the display range of strips: values at `min` are shown as background
#' and values at `max` as the darkest band (or the other way round, see
#' `invert`). The change is linear and applies to the whole strip, as
#' journals require. Display ranges are computed from the pixels of each
#' strip, not from the whole image, which often contains the edge of the
#' dish, halos or a lot of background.
#'
#' Bands are shown dark on a light background. With `invert = NA` (the
#' default) the orientation follows from the strip itself: the background is
#' the most common value, and the strip is inverted if the background is
#' dark, as in fluorescent scans. Chemiluminescence images stored with an
#' inverted palette are handled the same way.
#'
#' A warning reports strips with saturated pixels: pixels at the end of the
#' file's range on the band side, that is at the detector's (or the export's)
#' maximum. These are bands whose real intensity is unknown.
#'
#' @param gel A [tidygel()].
#' @param min,max Lower and upper end of the display range: a number in the
#'   units of the file (as ImageJ / Fiji shows them), or a percentile of the
#'   strip's pixels as a string, such as `"p0.1"` or `"p99.9"`.
#' @param invert `TRUE` to show high values dark, `FALSE` to show them light,
#'   `NA` to decide from the strip's background.
#' @param strip Labels (or image names) of the strips to adjust. By default
#'   all strips added so far.
#' @param ... Not used; an error if anything is given.
#'
#' @returns The gel with the new display ranges.
#' @examples
#' \dontrun{
#' gel |>
#'   adjust_exposure(max = "p99.5") |>
#'   adjust_exposure(min = 2, max = 120, strip = "pStat1")
#' }
#' @export
adjust_exposure <- function(gel, min = "p0.1", max = "p99.9", invert = NA, strip = NULL, ...) {
  if (!is_tidygel(gel)) {
    return(forward_verb("adjust_exposure", gel, sys.call(), parent.frame()))
  }
  rlang::check_dots_empty()
  gel <- record_call(gel, "adjust_exposure", match.call(), environment())
  check_limit(min, "min")
  check_limit(max, "max")
  if (!(length(invert) == 1 && is.logical(invert))) {
    cli::cli_abort("{.arg invert} must be {.code TRUE}, {.code FALSE} or {.code NA}.")
  }
  for (i in find_strips(gel, strip)) {
    gel$strips[[i]]$exposure <- list(min = min, max = max, invert = invert)
  }
  gel
}

check_limit <- function(x, arg, call = rlang::caller_env()) {
  ok <- (is.numeric(x) && length(x) == 1 && is.finite(x)) ||
    (rlang::is_string(x) && grepl("^p[0-9.]+$", x) && !is.na(suppressWarnings(as.numeric(sub("^p", "", x)))) &&
      as.numeric(sub("^p", "", x)) <= 100)
  if (!ok) {
    cli::cli_abort("{.arg {arg}} must be a number or a percentile such as {.val p99.9}.", call = call)
  }
}

resolve_limit <- function(x, values) {
  if (is.numeric(x)) {
    return(x)
  }
  stats::quantile(values, as.numeric(sub("^p", "", x)) / 100, names = FALSE)
}

# Grey levels of a strip for display (0 = black, 1 = white), with the
# resolved display range, orientation and share of saturated pixels.
strip_display <- function(strip, image, runs = list(seq_len(length(strip$edges) - 1)), ladder = NULL,
                          mirror = FALSE) {
  v <- strip_pixels(strip, image, runs, mirror = mirror)
  ex <- strip$exposure
  lo <- resolve_limit(ex$min, v)
  hi <- resolve_limit(ex$max, v)
  if (hi <= lo) {
    cli::cli_warn("The display range of strip {.val {strip_id(strip)}} is empty ({lo} to {hi}); showing the full range.")
    lo <- min(v)
    hi <- max(v)
    if (hi <= lo) hi <- lo + 1
  }
  bg <- stats::median(v)
  invert <- if (is.na(ex$invert)) (bg - lo) < (hi - bg) else ex$invert
  g <- pmin(pmax((v - lo) / (hi - lo), 0), 1)
  if (invert) g <- 1 - g
  attributes(g) <- attributes(v)
  # saturation at the band side of the file's range
  raw <- strip_pixels(strip, image, runs, nearest = TRUE, mirror = mirror)
  # shown dark = bands: with invert, high values are bands
  extreme <- if (invert) image$max_value else 0
  # ladder lanes are often saturated and don't matter
  if (any(ladder)) {
    raw <- raw[, !ladder[attr(raw, "lane")], drop = FALSE]
  }
  list(grey = g, min = lo, max = hi, invert = invert, saturated = if (length(raw)) mean(raw == extreme) else 0)
}

#' Adjust the size of a gel
#'
#' The size of a gel follows from the width of its lanes: all strips are as
#' wide as the lanes shown times the lane width, and their heights are given
#' in lanes (see [add_strip()]). Labels and markers are added around the
#' strips.
#'
#' @param gel A [tidygel()].
#' @param width Width of the strips (all lanes shown, together, with the
#'   white gaps at splices). Sets the lane width to fit.
#' @param height Not supported for gels: their height follows from the
#'   strips. Must be `NULL`.
#' @param units Units of `width`, `lane_width` and `gap`: `"mm"`, `"cm"` or
#'   `"in"`.
#' @param lane_width Width of an average lane. Default: 4 mm (see
#'   [tidygels_options()]).
#' @param gap Vertical gap between strips. Default: 1 mm.
#' @param ... Not used; an error if anything is given.
#'
#' @returns The gel with the new size.
#' @examples
#' \dontrun{
#' gel |> adjust_size(lane_width = 5)
#' gel |> adjust_size(width = 60, gap = 1.5)
#' }
#' @export
adjust_size <- function(gel, width = NULL, height = NULL, units = c("mm", "cm", "in"),
                        lane_width = NULL, gap = NULL, ...) {
  if (!is_tidygel(gel)) {
    return(forward_verb("adjust_size", gel, sys.call(), parent.frame()))
  }
  rlang::check_dots_empty()
  gel <- record_call(gel, "adjust_size", match.call(), environment())
  units <- rlang::arg_match(units)
  f <- c(mm = 1, cm = 10, `in` = 25.4)[[units]]
  if (!is.null(height)) {
    cli::cli_abort(c(
      "The height of a gel can't be set.",
      "i" = "It follows from the strips' heights, see {.fn add_strip}."
    ))
  }
  if (!is.null(width) && !is.null(lane_width)) {
    cli::cli_abort("Give either {.arg width} or {.arg lane_width}, not both.")
  }
  if (!is.null(width)) {
    check_length(width, "width", rlang::current_env())
    # lanes get their widths from the strips, so the lane width is resolved
    # when the gel is drawn
    gel$style$width <- width * f
    gel$style$lane_width <- NULL
  }
  if (!is.null(lane_width)) {
    check_length(lane_width, "lane_width", rlang::current_env())
    gel$style$lane_width <- lane_width * f
    gel$style$width <- NULL
  }
  if (!is.null(gap)) {
    check_length(gap, "gap", rlang::current_env(), zero = TRUE)
    gel$style$gap <- gap * f
  }
  gel
}

#' Adjust the lane labels
#'
#' @param gel A [tidygel()].
#' @param angle Angle of the lane labels (the lowest header level) in
#'   degrees: `0` (horizontal), `45` or `90`. `NULL` chooses `0` if all labels
#'   fit their lane, otherwise `90`.
#' @param fontsize Font size of all text of the gel, in points. Default: 7.
#'
#' @returns The gel with the new settings.
#' @export
adjust_lane_labels <- function(gel, angle = NULL, fontsize = NULL) {
  check_tidygel(gel)
  gel <- record_call(gel, "adjust_lane_labels", match.call(), environment())
  if (!is.null(angle) && !(is.numeric(angle) && length(angle) == 1 && angle %in% c(0, 45, 90))) {
    cli::cli_abort("{.arg angle} must be 0, 45 or 90.")
  }
  if (!is.null(fontsize)) check_length(fontsize, "fontsize", rlang::current_env())
  gel$style$lane_angle <- angle
  if (!is.null(fontsize)) gel$style$fontsize <- fontsize
  gel
}

#' Set global defaults for gels
#'
#' Sets defaults for the rest of the session, as `tidyplots_options()` and
#' `tidymontage_options()` do. Settings of a gel itself (for example from
#' [adjust_size()]) take precedence. Each call sets all options; options not
#' given are reset to the package defaults.
#'
#' @param lane_width Width of one lane in mm. Package default: 4.
#' @param gap Vertical gap between strips in mm. Package default: 1.
#' @param fontsize Font size in points. Package default: 7.
#' @param border Draw a thin black line around each strip. Package default:
#'   `TRUE`.
#' @param splice_gap Width of the white gap between the panels of a spliced
#'   strip, in mm. With `0`, the panels' borders touch, which gives a single
#'   line (a black line marks the splice when `border = FALSE`). Package
#'   default: 1.
#'
#' @returns The previous options, invisibly, as a list for [options()].
#' @export
tidygels_options <- function(lane_width = NULL, gap = NULL, fontsize = NULL, border = NULL,
                             splice_gap = NULL) {
  if (!is.null(lane_width)) check_length(lane_width, "lane_width", rlang::current_env())
  if (!is.null(gap)) check_length(gap, "gap", rlang::current_env(), zero = TRUE)
  if (!is.null(fontsize)) check_length(fontsize, "fontsize", rlang::current_env())
  if (!is.null(splice_gap)) check_length(splice_gap, "splice_gap", rlang::current_env(), zero = TRUE)
  if (!is.null(border) && !rlang::is_bool(border)) {
    cli::cli_abort("{.arg border} must be {.code TRUE} or {.code FALSE}.")
  }
  invisible(options(
    tidygels.lane_width = lane_width, tidygels.gap = gap, tidygels.fontsize = fontsize,
    tidygels.border = border, tidygels.splice_gap = splice_gap
  ))
}

gel_style <- function(gel) {
  lw <- gel$style$lane_width %||% getOption("tidygels.lane_width", 4)
  splice_gap <- getOption("tidygels.splice_gap", 1)
  if (!is.null(gel$style$width)) {
    # the width includes the gaps at splices
    gaps <- (length(lane_runs(gel)) - 1) * splice_gap
    lw <- max(gel$style$width - gaps, 0.01) / sum(figure_widths(gel)[kept_lanes(gel)])
  }
  list(
    lane_width = lw,
    gap = gel$style$gap %||% getOption("tidygels.gap", 1),
    fontsize = gel$style$fontsize %||% getOption("tidygels.fontsize", 7),
    lane_angle = gel$style$lane_angle,
    border = getOption("tidygels.border", TRUE),
    splice_gap = splice_gap
  )
}

# Shared verbs ----------------------------------------------------------------------
#
# adjust_size() and adjust_exposure() are also exported by tidyplots and
# tidymontage. Until they become generics in tidygenerics, tidygels passes
# objects of those packages on to their own function, so loading tidygels
# last doesn't break them.

forward_verb <- function(verb, x, call, env) {
  owners <- c(tidyplot = "tidyplots", tidymontage = "tidymontage")
  for (cl in names(owners)) {
    pkg <- owners[[cl]]
    if (inherits(x, cl) && requireNamespace(pkg, quietly = TRUE) &&
      verb %in% getNamespaceExports(pkg)) {
      call[[1]] <- getExportedValue(pkg, verb)
      # the object is already evaluated: don't build it twice
      call[[2]] <- x
      return(eval(call, env))
    }
  }
  cli::cli_abort(
    "{.fn {verb}} needs a gel from {.fn tidygel}, not {.obj_type_friendly {x}}.",
    call = env
  )
}
