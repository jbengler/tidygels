#' Start a gel figure
#'
#' A gel is one column of strips that share one set of lanes. Strips are cut
#' out of the images with [add_strip()], lanes are labelled with
#' [label_lanes()], size markers come from [add_ladder()], and the gel is
#' drawn when it is printed, saved with [save_gel()] or placed in a
#' 'tidylayouts' layout.
#'
#' Where the lanes are comes from the strips: the first strip's lane
#' dividers place the lane labels (see [add_strip()]).
#'
#' @param images A data frame of images from [read_blots()], with unique
#'   names. Images with the same `membrane` share their ladder marks (see
#'   [read_blots()]); without this column, every image is its own membrane.
#' @param n_lanes Number of lanes on the membranes, counting all lanes the
#'   strips run across, including ladder lanes and lanes to be left out of
#'   the figure with [remove_lanes()].
#' @param geometry Path of a geometry folder, which holds where the strips
#'   and ladder marks are on the images (see [geometry_format]). Without it,
#'   the points are given in the code. The folder doesn't need to exist yet:
#'   [draw_strips()] writes it.
#'
#' @returns A `tidygel` object.
#' @examples
#' \dontrun{
#' images <- read_blots("blots")
#'
#' tidygel(images, n_lanes = 5) |>
#'   label_lanes(c(NA, "ctrl", "ctrl", "IFN", "IFN"))
#'
#' # points from a geometry folder written by draw_strips()
#' tidygel(images, n_lanes = 5, geometry = "fig1_geometry") |>
#'   add_strip("pStat1")
#' }
#' @export
tidygel <- function(images, n_lanes, geometry = NULL) {
  images <- check_images(images)
  if (missing(n_lanes)) {
    cli::cli_abort("{.arg n_lanes} is missing: how many lanes do the membranes have?")
  }
  if (!is.numeric(n_lanes) || length(n_lanes) != 1 || !is.finite(n_lanes) || n_lanes < 1 ||
    n_lanes != round(n_lanes)) {
    cli::cli_abort("{.arg n_lanes} must be a single positive whole number.")
  }
  n_lanes <- as.integer(n_lanes)
  if (!is.null(geometry) && (!rlang::is_string(geometry) || is.na(geometry))) {
    cli::cli_abort("{.arg geometry} must be the path of a folder.")
  }
  gel <- structure(
    list(
      images = images,
      lanes = tibble::tibble(lane = rep("", n_lanes)),
      removed = integer(),
      order = NULL,
      flipped = FALSE,
      strips = list(),
      ladders = list(),
      ladder_show = NULL,
      geometry = NULL,
      style = list(lane_width = NULL, gap = NULL, fontsize = NULL, lane_angle = NULL)
    ),
    class = "tidygel"
  )
  if (!is.null(geometry)) {
    geo <- check_geometry(read_geometry(geometry), images, n_lanes, geometry)
    gel$geometry <- list(path = geometry, data = geo)
    gel <- geometry_ladders(gel, geo$marks, geometry)
  }
  gel
}

#' Label the lanes
#'
#' @param gel A [tidygel()].
#' @param labels Labels of all lanes of the membrane, from left to right,
#'   including lanes that are removed with [remove_lanes()]:
#'   * a character vector, one label per lane.
#'   * a data frame with one column per header level, from top to bottom, and
#'     one row per lane. In all levels but the last, neighbouring lanes with
#'     the same label are joined to one group label with a line underneath,
#'     for example the treatment above the individual samples.
#'
#'   A lane whose labels are all `NA` is a ladder lane: it gets no header,
#'   and saturated pixels in it are not counted. Use `""` for a lane without
#'   a label.
#'
#' @returns The gel with the labels.
#' @examples
#' \dontrun{
#' gel |> label_lanes(c(NA, "ctrl", "ctrl", "IFN", "IFN"))
#'
#' gel |> label_lanes(data.frame(
#'   siRNA = c(NA, "siCtrl", "siCtrl", "siMAVS", "siMAVS"),
#'   time = c(NA, "0 h", "6 h", "0 h", "6 h")
#' ))
#' }
#' @export
label_lanes <- function(gel, labels) {
  check_tidygel(gel)
  labels <- check_lanes(labels)
  if (nrow(labels) != n_lanes(gel)) {
    cli::cli_abort(c(
      "{.arg labels} must label all {n_lanes(gel)} lanes of the gel.",
      "x" = "It has {nrow(labels)} lane{?s}.",
      "i" = "Label removed lanes too; {.fn remove_lanes} leaves them out of the figure."
    ))
  }
  gel$lanes <- labels
  gel
}

#' Remove lanes from the figure
#'
#' Leaves lanes out of all strips (to show them in another order, see
#' [reorder_lanes()]). Where lanes are left out between other
#' lanes, the strips are spliced: they are split into panels with a white
#' gap between them, as facets in ggplot2, which marks the place as
#' journals ask for (set the gap's width with
#' `tidygels_options(splice_gap = )`). Lanes at the left or right end are just cut off. The lanes keep
#' their numbers: label all lanes with [label_lanes()] and use the lane
#' numbers of the membrane here. The source data figure
#' ([save_source_data()]) marks removed lanes with a cross.
#'
#' @param gel A [tidygel()].
#' @param lanes Numbers of the lanes to remove, counted from the left of the
#'   membrane. Removing lanes again adds to the lanes removed before.
#'
#' @returns The gel without these lanes.
#' @examples
#' \dontrun{
#' gel |> remove_lanes(6:8)
#' }
#' @export
remove_lanes <- function(gel, lanes) {
  check_tidygel(gel)
  n <- n_lanes(gel)
  if (!is.numeric(lanes) || length(lanes) == 0 || anyNA(lanes) || any(lanes != round(lanes)) ||
    any(lanes < 1) || any(lanes > n)) {
    cli::cli_abort("{.arg lanes} must be lane numbers between 1 and {n}.")
  }
  removed <- sort(unique(c(gel$removed, as.integer(lanes))))
  if (length(removed) == n) {
    cli::cli_abort("Can't remove all lanes of the gel.")
  }
  gel$removed <- removed
  gel
}

#' Reorder lanes
#'
#' Shows the lanes in another order than on the membrane, the same in all
#' strips: for example samples loaded alternately, shown grouped. Lanes keep
#' their labels, their width and whether they are ladder lanes; neighbouring
#' lanes with the same group label are joined in the new order.
#'
#' Wherever lanes that are not neighbours on the membrane come next to each
#' other, the strips are spliced: they are split into panels with a white
#' gap between them, which marks the place as journals ask for. State the rearrangement in the figure
#' legend. The source data figure ([save_source_data()]) numbers the lanes
#' of every crop box by their position in the figure, so each lane can be
#' traced back to the original image.
#'
#' @param gel A [tidygel()].
#' @param lanes All lanes shown in the figure, by their number on the
#'   membrane (counted from the left), in the order they should appear.
#'   Lanes removed with [remove_lanes()] are left out; every other lane is
#'   given exactly once. Reordering again replaces the earlier order.
#'
#' @returns The gel with the lanes reordered.
#' @examples
#' \dontrun{
#' # samples loaded ctrl, IFN, ctrl, IFN after a ladder
#' gel |> reorder_lanes(c(1, 2, 4, 3, 5))
#' }
#' @export
reorder_lanes <- function(gel, lanes) {
  check_tidygel(gel)
  n <- n_lanes(gel)
  if (!is.numeric(lanes) || length(lanes) == 0 || anyNA(lanes) || any(lanes != round(lanes)) ||
    any(lanes < 1) || any(lanes > n)) {
    cli::cli_abort("{.arg lanes} must be lane numbers between 1 and {n}.")
  }
  lanes <- as.integer(lanes)
  dup <- unique(lanes[duplicated(lanes)])
  if (length(dup) > 0) {
    cli::cli_abort(c(
      "{.arg lanes} must give each lane once.",
      "x" = "Given more than once: {dup}.",
      "i" = "A lane can't be shown twice, for example as the control of two groups."
    ))
  }
  removed <- intersect(lanes, gel$removed)
  if (length(removed) > 0) {
    removed <- as.character(removed)
    cli::cli_abort("Lane{?s} {removed} {?was/were} removed with {.fn remove_lanes}; leave {?it/them} out of {.arg lanes}.")
  }
  missing <- setdiff(seq_len(n), c(lanes, gel$removed))
  if (length(missing) > 0) {
    cli::cli_abort(c(
      "{.arg lanes} must give all lanes shown in the figure.",
      "x" = "Missing: lane{?s} {as.character(missing)}.",
      "i" = "To leave lanes out, use {.fn remove_lanes}."
    ))
  }
  gel$order <- lanes
  gel
}

#' Flip a gel left to right
#'
#' Mirrors the whole gel: every strip is shown mirrored, so the last lane of
#' the membrane comes first, and the bands within each lane are mirrored
#' too. Lanes keep their labels and the header follows them. Lanes that are
#' neighbours on the membrane stay neighbours, so no splices appear (unlike
#' reversing the lanes with [reorder_lanes()]). Use it for a membrane that
#' was loaded or imaged the other way round.
#'
#' The flip is applied last, after [remove_lanes()] and [reorder_lanes()],
#' which still use the lane numbers of the membrane. Lines are drawn on the
#' original images as before ([draw_strips()]), and the source data
#' ([save_source_data()]) shows the original images, with the lanes of every
#' crop box numbered by their position in the figure. Say in the figure
#' legend that the gel is shown mirrored.
#'
#' @param gel A [tidygel()].
#' @param flip `TRUE` to flip the gel, `FALSE` to show it as it is on the
#'   membrane again.
#'
#' @returns The gel, flipped.
#' @examples
#' \dontrun{
#' gel |> flip_gel()
#' }
#' @export
flip_gel <- function(gel, flip = TRUE) {
  check_tidygel(gel)
  if (!rlang::is_bool(flip)) {
    cli::cli_abort("{.arg flip} must be {.code TRUE} or {.code FALSE}.")
  }
  gel$flipped <- flip
  gel
}

#' Test if an object is a gel
#'
#' @param x An object.
#' @returns `TRUE` if `x` is a [tidygel()], otherwise `FALSE`.
#' @export
is_tidygel <- function(x) {
  inherits(x, "tidygel")
}

check_tidygel <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (!is_tidygel(x)) {
    cli::cli_abort("{.arg {arg}} must be a gel from {.fn tidygel}, not {.obj_type_friendly {x}}.", call = call)
  }
  invisible(x)
}

check_images <- function(images, call = rlang::caller_env()) {
  if (!is.data.frame(images)) {
    cli::cli_abort("{.arg images} must be a data frame from {.fn read_blots}.", call = call)
  }
  needed <- c("name", "file", "channel", "width", "height", "max_value")
  images <- tibble::as_tibble(images)
  if (!"membrane" %in% names(images)) images$membrane <- images$name
  missing <- setdiff(needed, names(images))
  if (length(missing) > 0) {
    cli::cli_abort(c(
      "{.arg images} lacks column{?s} {.field {missing}}.",
      "i" = "Read images with {.fn read_blots}."
    ), call = call)
  }
  if (anyNA(images$name) || anyDuplicated(images$name)) {
    dup <- unique(images$name[duplicated(images$name)])
    cli::cli_abort(c(
      "Image names must be unique and not missing.",
      if (length(dup) > 0) c("x" = "Duplicated: {.val {dup}}.")
    ), call = call)
  }
  if (anyNA(images$membrane)) {
    cli::cli_abort("{.field membrane} must not have missing values.", call = call)
  }
  images$membrane <- as.character(images$membrane)
  # images of one membrane must show the same field of view
  ratio <- images$width / images$height
  for (m in unique(images$membrane)) {
    r <- ratio[images$membrane == m]
    if (max(r) / min(r) > 1.02) {
      cli::cli_warn(c(
        "Images of membrane {.val {m}} have different aspect ratios.",
        "i" = "Ladder marks are shared by position relative to the image; check that they show the same field of view."
      ), call = call)
    }
  }
  images
}

check_lanes <- function(lanes, call = rlang::caller_env()) {
  if (is.factor(lanes) || is.numeric(lanes)) lanes <- as.character(lanes)
  if (is.character(lanes) || (is.logical(lanes) && all(is.na(lanes)))) {
    lanes <- data.frame(lane = as.character(lanes), stringsAsFactors = FALSE)
  }
  if (!is.data.frame(lanes)) {
    cli::cli_abort("{.arg labels} must be a character vector or a data frame.", call = call)
  }
  if (nrow(lanes) < 1 || ncol(lanes) < 1) {
    cli::cli_abort("{.arg labels} must describe at least one lane.", call = call)
  }
  lanes[] <- lapply(lanes, function(v) as.character(v))
  tibble::as_tibble(lanes)
}

n_lanes <- function(gel) nrow(gel$lanes)

# Lanes shown in the figure, in the figure's order (flip_gel() reverses it).
kept_lanes <- function(gel) {
  k <- setdiff(gel$order %||% seq_len(n_lanes(gel)), gel$removed)
  if (isTRUE(gel$flipped)) rev(k) else k
}

# Are the lanes shown in another order than on the membrane?
is_reordered <- function(gel) is.unsorted(kept_lanes(gel))

# Runs of lanes that are neighbours on the membrane, in the figure's order,
# as a list of lane numbers; splices go between them. In a flipped gel,
# neighbours run from right to left (5, 4, 3).
lane_runs <- function(gel) {
  k <- kept_lanes(gel)
  step <- if (isTRUE(gel$flipped)) -1 else 1
  unname(split(k, cumsum(c(1, diff(k) != step))))
}

# Relative widths of all lanes in the figure, with a mean of 1: from the
# first strip's lane dividers, equal without strips.
figure_widths <- function(gel) {
  if (length(gel$strips) == 0) {
    return(rep(1, n_lanes(gel)))
  }
  w <- diff(gel$strips[[1]]$edges)
  w / mean(w)
}

# Names of the images of the same membrane as `image` (including itself).
membrane_images <- function(gel, image) {
  im <- gel$images
  im$name[im$membrane == im$membrane[im$name == image]]
}

ladder_lanes <- function(gel) {
  apply(is.na(as.matrix(gel$lanes)), 1, all)
}

#' @export
print.tidygel <- function(x, ...) {
  if (length(x$strips) == 0) {
    cli::cli_inform(c(
      "A gel with {n_lanes(x)} lane{?s} and no strips yet.",
      "i" = "Add strips with {.fn add_strip}, or draw them with {.fn draw_strips}."
    ))
    return(invisible(x))
  }
  gt <- gel_gtable(x)
  draw_fixed(gt)
  invisible(x)
}

# Draw a gtable at its fixed size, centred on a new page.
draw_fixed <- function(gt) {
  size <- gtable_size(gt)
  grid::grid.newpage()
  vp <- grid::viewport(width = grid::unit(size[1], "mm"), height = grid::unit(size[2], "mm"))
  grid::pushViewport(vp)
  grid::grid.draw(gt)
  grid::popViewport()
}

# All tracks are in mm, so the size is known without a device.
gtable_size <- function(gt) {
  c(sum(as.numeric(gt$widths)), sum(as.numeric(gt$heights)))
}
