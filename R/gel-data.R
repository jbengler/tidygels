#' The data of a gel figure
#'
#' Holds what is decided by looking at the images: the images, the lanes,
#' and where strips, ladders and bands are marked ([mark_strip()],
#' [mark_ladder()], [mark_bands()]). [tidygel()] makes a figure from
#' it, which only says how to show what the data holds: one data object can
#' feed several figures.
#'
#' The usual way to mark them is [gel_gadget()]: its "Copy code" prints
#' the whole assignment, `gel_data()` and the `mark_*()` calls, to paste
#' over the old one. Define `images` and `lanes` above it as variables: the
#' printed code repeats the names it was given, and can't write back the
#' code that made them.
#'
#' @param images A data frame of images from [read_gels()]. Images are
#'   referred to by their file name. Images with the same `membrane` share
#'   their ladder marks (see [read_gels()]); without this column, every
#'   file is its own membrane.
#' @param lanes The lanes of the membranes, counting all lanes the strips
#'   run across, including ladder lanes and lanes to be left out of the
#'   figure with [remove_lanes()]. One of:
#'   * a number: that many lanes, without labels;
#'   * a character vector: one label per lane;
#'   * a data frame: one row per lane and one column per header level, from
#'     top to bottom. In all levels but the last, neighbouring lanes with the
#'     same label are joined to one group label with a line underneath, for
#'     example the treatment above the individual samples.
#'
#'   A lane whose labels are all `NA` is a ladder lane (or a spacer): it
#'   gets no header, and saturated pixels in it are not counted. Use `""`
#'   for a lane without a label. [gel_gadget()] draws the lane dividers from
#'   the number of lanes.
#'
#' @returns A `gel_data` object.
#' @examples
#' \dontrun{
#' images <- read_gels("blots")
#' lanes <- c(NA, "ctrl", "ctrl", "IFN", "IFN")
#'
#' # Data from gel_gadget(blots)
#' blots <-
#'   gel_data(images, lanes = lanes) |>
#'   mark_strip("pStat1", file = "pStat1.tif",
#'               from = c(0.12, 0.43), to = c(0.88, 0.45))
#'
#' # gel_gadget(blots)
#'
#' tidygel(blots) |>
#'   add_strip("pStat1")
#' }
#' @export
gel_data <- function(images, lanes) {
  # how the inputs were given, for the code gel_gadget() prints
  inputs <- list(images = substitute(images), lanes = if (!missing(lanes)) substitute(lanes))
  images <- check_images(images)
  if (missing(lanes)) {
    cli::cli_abort(c(
      "{.arg lanes} is missing: how many lanes do the membranes have?",
      "i" = "Give their number, or their labels (a character vector or a data frame)."
    ))
  }
  if (is.numeric(lanes) && length(lanes) == 1) {
    if (!is.finite(lanes) || lanes < 1 || lanes != round(lanes)) {
      cli::cli_abort("{.arg lanes} must be a positive whole number, a character vector or a data frame.")
    }
    lanes <- tibble::tibble(lane = rep("", as.integer(lanes)))
  } else {
    lanes <- check_lanes(lanes, arg = "lanes")
  }
  structure(
    list(
      images = images,
      lanes = lanes,
      # where strips are marked (mark_strip()), by key
      marked = list(),
      ladders = list(),
      bands = list(),
      inputs = inputs
    ),
    class = "gel_data"
  )
}

#' Test if an object is gel data
#'
#' @param x An object.
#' @returns `TRUE` if `x` is from [gel_data()], otherwise `FALSE`.
#' @export
is_gel_data <- function(x) {
  inherits(x, "gel_data")
}

check_gel_data <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  if (is_gel_data(x)) {
    return(invisible(x))
  }
  if (is_tidygel(x)) {
    cli::cli_abort(c(
      "{.arg {arg}} must be data from {.fn gel_data}, not a figure from {.fn tidygel}.",
      "i" = "Marks belong to the data: mark it there, then make the figure again with {.fn tidygel}."
    ), call = call)
  }
  cli::cli_abort("{.arg {arg}} must be data from {.fn gel_data}, not {.obj_type_friendly {x}}.", call = call)
}

# The inputs of gel_data() as code: a name comes back as written, so do
# constants (5, c(NA, "a")). Anything else is NULL: it can't be written
# back without losing its comments and formatting.
input_code <- function(expr) {
  if (is.symbol(expr)) {
    return(as.character(expr))
  }
  if (is_constant(expr)) {
    return(deparse1(expr))
  }
  NULL
}

is_constant <- function(expr) {
  if (is.atomic(expr) && length(expr) <= 1) {
    return(TRUE)
  }
  if (is.call(expr) && (identical(expr[[1]], quote(c)) || identical(expr[[1]], quote(`-`)))) {
    return(all(vapply(as.list(expr)[-1], is_constant, logical(1))))
  }
  FALSE
}

#' @export
print.gel_data <- function(x, ...) {
  cat(format(x), sep = "\n")
  if (length(x$marked) == 0 && length(x$ladders) == 0 && length(x$bands) == 0) {
    cli::cli_inform(c("i" = "Nothing marked yet: mark strips with {.fn gel_gadget}."))
  }
  invisible(x)
}

#' @export
format.gel_data <- function(x, ...) {
  n_img <- nrow(x$images)
  out <- sprintf("<gel_data> %d image%s, %d lane%s", n_img, if (n_img == 1) "" else "s",
                 n_lanes(x), if (n_lanes(x) == 1) "" else "s")
  c(out, format_tree(x))
}
