#' Start a gel figure
#'
#' A gel is one column of strips that share one set of lanes. Strips are cut
#' out of the images with [add_strip()], lanes are labelled with
#' [label_lanes()], size markers come from [place_ladder()], and the gel is
#' drawn when it is printed, saved with [save_gel()] or placed in a
#' 'tidylayouts' layout.
#'
#' Where the lanes are comes from the strips: the first strip's lane
#' dividers place the lane labels (see [add_strip()]).
#'
#' @param images A data frame of images from [read_gels()]. Images are
#'   referred to by their file name. Images with the same `membrane` share
#'   their ladder marks (see [read_gels()]); without this column, every
#'   file is its own membrane.
#' @param lanes The lanes of the membranes, counting all lanes the strips
#'   run across, including ladder lanes and lanes to be left out of the
#'   figure with [remove_lanes()]. One of:
#'   * a number: that many lanes, without labels (label them later with
#'     [label_lanes()]);
#'   * a character vector: one label per lane;
#'   * a data frame: one row per lane and one column per header level, from
#'     top to bottom (see [label_lanes()]).
#'
#'   The number of lanes is fixed from here on: [edit_workspace()] draws the
#'   lane dividers from it, and [label_lanes()] can only replace the labels.
#' @returns A `tidygel` object.
#' @examples
#' \dontrun{
#' # Workspace from edit_workspace(gel, name = "my_workspace")
#' my_workspace <- function(x) {
#'   x |>
#'     place_strip("pStat1", file = "pStat1.tif",
#'                 from = c(0.12, 0.43), to = c(0.88, 0.45))
#' }
#'
#' read_gels("blots") |>
#'   tidygel(lanes = c(NA, "ctrl", "ctrl", "IFN", "IFN")) |>
#'   my_workspace() |>
#'   add_strip("pStat1")
#'
#' # lanes counted only, labelled later
#' read_gels("blots") |>
#'   tidygel(lanes = 5)
#' }
#' @export
tidygel <- function(images, lanes) {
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
  gel <- structure(
    list(
      images = images,
      lanes = lanes,
      removed = integer(),
      order = NULL,
      flipped = FALSE,
      strips = list(),
      ladders = list(),
      bands = list(),
      ladder_show = TRUE,
      # where strips are placed (place_strip()), by key
      placed = list(),
      style = list(lane_width = NULL, gap = NULL, fontsize = NULL, lane_angle = NULL)
    ),
    class = "tidygel"
  )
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
#' original images as before ([edit_workspace()]), and the source data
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
    cli::cli_abort("{.arg images} must be a data frame from {.fn read_gels}.", call = call)
  }
  needed <- c("filepath", "channel", "width", "height", "max_value")
  images <- tibble::as_tibble(images)
  missing <- setdiff(needed, names(images))
  if (length(missing) > 0) {
    cli::cli_abort(c(
      "{.arg images} lacks column{?s} {.field {missing}}.",
      "i" = "Read images with {.fn read_gels}."
    ), call = call)
  }
  if (nrow(images) == 0) {
    cli::cli_abort("{.arg images} has no images.", call = call)
  }
  if (anyDuplicated(images[c("filepath", "channel")])) {
    cli::cli_abort("{.arg images} lists an image more than once.", call = call)
  }
  # file follows filepath, whatever the column says
  images$file <- basename(images$filepath)
  # `membrane` as given names strips (their title); `membrane_id` groups
  # the images: NA means the file is its own membrane
  if (!"membrane" %in% names(images)) images$membrane <- NA_character_
  if (!(is.character(images$membrane) || is.factor(images$membrane) || all(is.na(images$membrane)))) {
    cli::cli_abort("{.field membrane} must be a character or factor column.", call = call)
  }
  images$membrane <- as.character(images$membrane)
  images$membrane_id <- ifelse(is.na(images$membrane),
                               paste0(".file:", tools::file_path_sans_ext(basename(images$filepath))),
                               images$membrane)
  images$id <- image_ids(images)
  # images of one membrane must show the same field of view
  ratio <- images$width / images$height
  for (m in unique(images$membrane_id)) {
    r <- ratio[images$membrane_id == m]
    if (max(r) / min(r) > 1.02) {
      cli::cli_warn(c(
        "Images of membrane {.val {membrane_name(m)}} have different aspect ratios.",
        "i" = "Ladder marks are shared by position relative to the image; check that they show the same field of view."
      ), call = call)
    }
  }
  images
}

# Images are identified by file name (without folder), plus the channel for
# a file with several images: "blot.tif", "scan.tif:red". A file name used in
# two folders gets its path, so ids stay unique (such images can't be
# referred to by file name; resolve_image() says so).
image_ids <- function(images) {
  file <- basename(images$filepath)
  several <- stats::ave(seq_along(file), images$filepath, FUN = length) > 1
  id <- ifelse(several, paste0(file, ":", images$channel), file)
  names_per_file <- file[!duplicated(images$filepath)]
  repeated <- file %in% names_per_file[duplicated(names_per_file)]
  id[repeated] <- ifelse(several[repeated], paste0(images$filepath[repeated], ":", images$channel[repeated]),
                         images$filepath[repeated])
  id
}

# The id of the image a verb names by `file` (and `channel`).
resolve_image <- function(gel, file, channel = NULL, call = rlang::caller_env()) {
  im <- gel$images
  if (!rlang::is_string(file) || is.na(file)) {
    cli::cli_abort("{.arg file} must be a single file name.", call = call)
  }
  if (!is.null(channel) && (!rlang::is_string(channel) || is.na(channel))) {
    cli::cli_abort("{.arg channel} must be a single string.", call = call)
  }
  rows <- which(basename(im$filepath) == file)
  if (length(rows) == 0) {
    close <- closest(file, unique(basename(im$filepath)))
    cli::cli_abort(c(
      "{.file {file}} is not one of the gel's images.",
      "i" = if (length(close) > 0) "Did you mean {.or {.file {close}}}?",
      "i" = "Files: {.file {unique(basename(im$filepath))}}.",
      "i" = if (grepl("[/\\\\]", file)) "Give the file name without the folder."
    ), call = call)
  }
  if (length(unique(im$filepath[rows])) > 1) {
    cli::cli_abort(c(
      "The file name {.file {file}} is used in more than one folder: {.file {unique(dirname(im$filepath[rows]))}}.",
      "i" = "Rename the raw files to tell them apart."
    ), call = call)
  }
  if (!is.null(channel)) {
    hit <- rows[im$channel[rows] == channel]
    if (length(hit) == 0) {
      cli::cli_abort(c(
        "{.file {file}} has no channel {.val {channel}}.",
        "i" = "Channels: {.val {im$channel[rows]}}."
      ), call = call)
    }
    rows <- hit
  }
  if (length(rows) > 1) {
    cli::cli_abort(c(
      "{.file {file}} holds {length(rows)} images; give {.arg channel}.",
      "i" = "Channels: {.val {im$channel[rows]}}."
    ), call = call)
  }
  im$id[rows]
}

# The arguments that name an image in code: file, and channel where the
# file holds several images.
image_ref <- function(gel, id) {
  im <- gel$images[gel$images$id == id, ]
  several <- sum(gel$images$filepath == im$filepath) > 1
  c(list(file = basename(im$filepath)), if (several) list(channel = im$channel))
}

check_lanes <- function(lanes, arg = "labels", call = rlang::caller_env()) {
  if (is.factor(lanes) || is.numeric(lanes)) lanes <- as.character(lanes)
  if (is.character(lanes) || (is.logical(lanes) && all(is.na(lanes)))) {
    lanes <- data.frame(lane = as.character(lanes), stringsAsFactors = FALSE)
  }
  if (!is.data.frame(lanes)) {
    cli::cli_abort("{.arg {arg}} must be a character vector or a data frame.", call = call)
  }
  if (nrow(lanes) < 1 || ncol(lanes) < 1) {
    cli::cli_abort("{.arg {arg}} must describe at least one lane.", call = call)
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

# Ids of the images of the same membrane as `image` (including itself).
membrane_images <- function(gel, image) {
  im <- gel$images
  im$id[im$membrane_id == im$membrane_id[im$id == image]]
}

# A membrane id as shown to users: files that are their own membrane go by
# their stem.
membrane_name <- function(id) sub("^\\.file:", "", id)

ladder_lanes <- function(gel) {
  apply(is.na(as.matrix(gel$lanes)), 1, all)
}

#' @export
print.tidygel <- function(x, ...) {
  if (length(x$strips) == 0) {
    cat(format(x), sep = "\n")
    inform_start(x)
    return(invisible(x))
  }
  if (rlang::is_interactive()) cat(format(x), sep = "\n")
  gt <- gel_gtable(x)
  draw_fixed(gt)
  invisible(x)
}

#' @export
format.tidygel <- function(x, ...) {
  n_img <- nrow(x$images)
  out <- sprintf("<tidygel> %d image%s, %d lane%s", n_img, if (n_img == 1) "" else "s",
                 n_lanes(x), if (n_lanes(x) == 1) "" else "s")
  c(out, format_tree(x), format_overrides(x))
}

# The gel's membranes, their images and what each image holds: strips
# (added or only placed, with the ladder sizes and band marks each added
# strip found), ladder and band marks. Images holding nothing are left out.
format_tree <- function(gel) {
  im <- gel$images
  added <- gel$strips
  lines <- character()
  for (m in unique(im$membrane_id)) {
    rows <- character()
    for (id in im$id[im$membrane_id == m]) {
      parts <- character()
      for (s in Filter(function(s) identical(s$image, id), added)) {
        found <- c(
          if (!is.null(mk <- strip_marks(gel, s))) paste0("ladder ", paste(format_size(mk$size), collapse = "/")),
          if (length(b <- strip_bands(gel, s)) > 0) paste0(length(b), " band mark", if (length(b) > 1) "s")
        )
        parts <- c(parts, paste0(s$name, " (added", if (length(found) > 0) paste0("; ", paste(found, collapse = ", ")), ")"))
      }
      for (key in unused_strips(gel)) {
        if (identical(gel$placed[[key]]$image, id)) parts <- c(parts, paste0(key, " (placed, not added)"))
      }
      for (l in Filter(function(l) identical(l$image, id), gel$ladders)) {
        to <- if (!is.null(l$membrane)) paste0(" for membrane ", membrane_name(l$membrane))
        parts <- c(parts, paste0("ladder marks (", length(l$y), ")", to))
      }
      for (b in Filter(function(b) identical(b$image, id), gel$bands)) {
        parts <- c(parts, paste0("band marks (", length(b$y), ")"))
      }
      if (length(parts) > 0) rows <- c(rows, paste0("  ", id, ": ", paste(parts, collapse = ", ")))
    }
    if (length(rows) > 0) lines <- c(lines, paste0("Membrane ", membrane_name(m), ":"), rows)
  }
  lines
}

format_overrides <- function(gel) {
  over <- Filter(function(s) length(s$overridden) > 0, gel$strips)
  if (length(over) == 0) {
    return(character())
  }
  paste("Overridden in the script:", paste0(
    vapply(over, `[[`, character(1), "name"), " (",
    vapply(over, function(s) paste(s$overridden, collapse = ", "), character(1)), ")",
    collapse = ", "
  ))
}

# What to do next with a gel that shows no strips: the script template
# when nothing is placed yet, else the keys to add.
inform_start <- function(gel) {
  placed <- names(gel$placed)
  if (length(placed) > 0) {
    cli::cli_inform(c("i" = "Add the placed strips with {.fn add_strip}: {.val {placed}}."))
    return(invisible())
  }
  cli::cli_inform(c(
    "i" = "Place strips with {.fn edit_workspace}. A script starts with an empty workspace, which the gadget's code replaces:",
    " " = "{.code my_workspace <- function(x) x}",
    " " = "{.code gel <- tidygel(images, lanes = ...) |> my_workspace() |> add_strip(...)}",
    " " = "{.code # edit_workspace(gel)}"
  ))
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
