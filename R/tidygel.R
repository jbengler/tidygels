#' Start a gel figure
#'
#' A gel is one column of strips that share one set of lanes. Strips are cut
#' out of the images with [add_strip()], size markers come from
#' [add_ladder()], and the gel is drawn when it is printed, saved with
#' [save_gel()] or placed in a 'tidylayouts' layout.
#'
#' @param images A data frame of images from [read_blots()], with unique
#'   names.
#' @param lanes The lanes of the gel, from left to right:
#'   * a character vector of lane labels. Its length is the number of lanes.
#'   * a data frame with one column per header level, from top to bottom, and
#'     one row per lane. In all levels but the last, neighbouring lanes with
#'     the same label are joined to one group label with a line underneath,
#'     for example the treatment above the individual samples.
#'
#'   A lane whose labels are all `NA` is a ladder lane: it is kept in the
#'   strips but gets no header. Use `""` for a lane without a label.
#'
#' @returns A `tidygel` object.
#' @examples
#' \dontrun{
#' images <- read_blots("blots")
#'
#' tidygel(images, lanes = c(NA, "ctrl", "ctrl", "IFN", "IFN"))
#'
#' tidygel(images, lanes = data.frame(
#'   siRNA = c(NA, "siCtrl", "siCtrl", "siMAVS", "siMAVS"),
#'   time = c(NA, "0 h", "6 h", "0 h", "6 h")
#' ))
#' }
#' @export
tidygel <- function(images, lanes) {
  images <- check_images(images)
  lanes <- check_lanes(lanes)
  structure(
    list(
      images = images,
      lanes = lanes,
      strips = list(),
      ladders = list(),
      style = list(lane_width = NULL, gap = NULL, fontsize = NULL, lane_angle = NULL)
    ),
    class = "tidygel"
  )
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
  tibble::as_tibble(images)
}

check_lanes <- function(lanes, call = rlang::caller_env()) {
  if (is.factor(lanes)) lanes <- as.character(lanes)
  if (is.character(lanes) || (is.logical(lanes) && all(is.na(lanes)))) {
    lanes <- data.frame(lane = as.character(lanes), stringsAsFactors = FALSE)
  }
  if (!is.data.frame(lanes)) {
    cli::cli_abort("{.arg lanes} must be a character vector or a data frame.", call = call)
  }
  if (nrow(lanes) < 1 || ncol(lanes) < 1) {
    cli::cli_abort("{.arg lanes} must describe at least one lane.", call = call)
  }
  lanes[] <- lapply(lanes, function(v) as.character(v))
  tibble::as_tibble(lanes)
}

n_lanes <- function(gel) nrow(gel$lanes)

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
