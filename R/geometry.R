#' The geometry folder
#'
#' Where the strips and the ladder marks are on the images can live in a
#' geometry folder instead of the script: name it in
#' `tidygel(geometry = )`, draw with [draw_strips()], which writes the folder
#' when you click Done, and add the strips with `add_strip("RFP")`, without
#' points. The folder holds measurements only, where was clicked; what the
#' figure shows stays in the script: which strips and in which order, their
#' height and label, lanes, exposure, size and which ladder sizes are shown
#' ([adjust_ladder()]).
#'
#' The folder holds three plain CSV tables, one row per line, that can be
#' read, compared in version control and edited by hand. Coordinates are
#' relative to the image (`0` is the left or top edge, `1` the right or
#' bottom edge), with 5 decimals; `NA` marks a missing value.
#'
#' @section `strips.csv`: One row per strip.
#'   * `strip`: the name of the strip, used by `add_strip()`, unique. By
#'     default the image name, then `"RFP 2"` for a second strip from the
#'     same image.
#'   * `image`: the name of the image the strip is cut from.
#'   * `file`, `channel`: the image's file (without folder) and channel when
#'     the strip was drawn. Only a check: if the image name points to
#'     another file now, [tidygel()] warns.
#'   * `from_x`, `from_y`, `to_x`, `to_y`: the line across the bands (see
#'     [add_strip()]).
#'   * `span_first`, `span_last`: the lanes at the ends of the line, `NA`
#'     for the first and the last lane.
#'
#' @section `dividers.csv`: One row per lane divider that was moved by hand.
#'   * `strip`: the strip's name.
#'   * `divider`: the number of the divider along the line, from 1 (between
#'     the first two lanes of the span).
#'   * `position`: the position along the line, `0` at `from`, `1` at `to`.
#'
#'   A strip without rows takes over the first strip's dividers. A strip with
#'   rows has all dividers of its span.
#'
#' @section `marks.csv`: One row per ladder mark.
#'   * `image`: the image the band was marked on. Marks are pooled per
#'     membrane (see [add_ladder()]).
#'   * `x`, `y`: the position of the band.
#'   * `size`: the size of the band, `NA` for a band marked but not labelled.
#'   * `ladder`: the name of the ladder in [gel_ladders()], or `NA`.
#'   * `unit`: the unit of the size, for example `"kDa"` or `"bp"`.
#'
#' @section What wins: Points, `span` and `borders` given in an `add_strip()`
#'   call win over the folder, and `add_ladder()` replaces the folder's
#'   marks of that image. A strip named in the script but missing from the
#'   folder is an error; a strip of the folder that the script doesn't add
#'   gets a message when the gel is drawn.
#'
#' @name geometry_format
#' @examples
#' \dontrun{
#' images <- read_blots("blots")
#'
#' # draw once; Done writes the folder
#' tidygel(images, n_lanes = 13, geometry = "fig2b_geometry") |>
#'   draw_strips()
#'
#' # the script names the strips
#' tidygel(images, n_lanes = 13, geometry = "fig2b_geometry") |>
#'   add_strip("RFP", height = 2) |>
#'   add_strip("Vinculin", above = 1, below = 0.5) |>
#'   adjust_ladder(show = c(100, 75))
#' }
NULL

geometry_columns <- list(
  strips = c(
    strip = "character", image = "character", file = "character", channel = "character",
    from_x = "numeric", from_y = "numeric", to_x = "numeric", to_y = "numeric",
    span_first = "integer", span_last = "integer"
  ),
  dividers = c(strip = "character", divider = "integer", position = "numeric"),
  marks = c(image = "character", x = "numeric", y = "numeric", size = "numeric",
            ladder = "character", unit = "character")
)

empty_table <- function(cols) {
  out <- lapply(cols, function(type) vector(type, 0))
  as.data.frame(out, stringsAsFactors = FALSE)
}

# The three tables of a geometry folder; empty tables for missing files (a
# folder that draw_strips() has not written yet).
read_geometry <- function(path, call = rlang::caller_env()) {
  out <- lapply(geometry_columns, empty_table)
  for (t in names(geometry_columns)) {
    f <- file.path(path, paste0(t, ".csv"))
    if (!file.exists(f)) next
    cols <- geometry_columns[[t]]
    d <- utils::read.csv(f, colClasses = "character", na.strings = "NA", check.names = FALSE)
    missing <- setdiff(names(cols), names(d))
    if (length(missing) > 0) {
      cli::cli_abort(c(
        "{.file {f}} lacks column{?s} {.field {missing}}.",
        "i" = "See {.help tidygels::geometry_format} for the format."
      ), call = call)
    }
    d <- d[names(cols)]
    for (col in names(cols)) {
      v <- d[[col]]
      if (cols[[col]] == "character") next
      v[!is.na(v) & trimws(v) == ""] <- NA
      num <- suppressWarnings(as.numeric(v))
      if (any(is.na(num) & !is.na(v)) || (cols[[col]] == "integer" && any(num != round(num), na.rm = TRUE))) {
        cli::cli_abort(c(
          "Column {.field {col}} of {.file {f}} must be {if (cols[[col]] == 'integer') 'whole numbers' else 'numbers'}.",
          "i" = "See {.help tidygels::geometry_format} for the format."
        ), call = call)
      }
      d[[col]] <- if (cols[[col]] == "integer") as.integer(num) else num
    }
    out[[t]] <- d
  }
  out
}

# Checks a geometry folder against the gel's images and lanes. Strips and
# marks of images that are not in the gel are dropped with a warning (an
# image may have been left out on purpose); everything else that doesn't fit
# is an error.
check_geometry <- function(geo, images, n, path, call = rlang::caller_env()) {
  f <- function(t) file.path(path, paste0(t, ".csv"))
  fmt <- "See {.help tidygels::geometry_format} for the format."
  s <- geo$strips
  if (anyNA(s$strip) || anyDuplicated(s$strip)) {
    dup <- unique(s$strip[duplicated(s$strip)])
    cli::cli_abort(c(
      "Strip names in {.file {f('strips')}} must be unique and not missing.",
      if (length(dup) > 0) c("x" = "Duplicated: {.val {dup}}.")
    ), call = call)
  }
  pts <- as.matrix(s[c("from_x", "from_y", "to_x", "to_y")])
  if (anyNA(pts) || any(pts < 0 | pts > 1)) {
    cli::cli_abort(c("The points in {.file {f('strips')}} must be between 0 and 1, without missing values.", "i" = fmt), call = call)
  }
  sp_na <- is.na(s$span_first) | is.na(s$span_last)
  if (any(xor(is.na(s$span_first), is.na(s$span_last))) ||
    any(!sp_na & (s$span_first < 1 | s$span_last > n | s$span_first > s$span_last))) {
    bad <- s$strip[xor(is.na(s$span_first), is.na(s$span_last)) |
      (!sp_na & (s$span_first < 1 | s$span_last > n | s$span_first > s$span_last))]
    cli::cli_abort(c(
      "{cli::qty(length(bad))}The span of strip{?s} {.val {bad}} in {.file {f('strips')}} doesn't fit the gel's {n} lane{?s}.",
      "i" = "Both {.field span_first} and {.field span_last} are lanes from 1 to {n}, or both {.code NA}."
    ), call = call)
  }
  unknown <- setdiff(s$image, images$name)
  if (length(unknown) > 0) {
    cli::cli_warn(c(
      "{.file {f('strips')}} has strips of {cli::qty(length(unknown))}image{?s} that {?is/are} not in the gel: {.val {unknown}}.",
      "i" = "They are left out."
    ), call = call)
    s <- s[s$image %in% images$name, , drop = FALSE]
  }
  # does each image name still point to the same file?
  img <- images[match(s$image, images$name), ]
  same_file <- is.na(s$file) | s$file == basename(img$file)
  same_channel <- (is.na(s$channel) & is.na(img$channel)) |
    (!is.na(s$channel) & !is.na(img$channel) & s$channel == as.character(img$channel))
  moved <- !(same_file & same_channel)
  if (any(moved)) {
    cli::cli_warn(c(
      "Image{?s} {.val {unique(s$image[moved])}} point{?s/} to another file or channel than when the strips were drawn.",
      "i" = "Check the image names, or draw the strips again with {.fn draw_strips}."
    ), call = call)
  }
  geo$strips <- s

  d <- geo$dividers
  orphans <- setdiff(d$strip, geo$strips$strip)
  if (length(orphans) > 0) {
    d <- d[d$strip %in% geo$strips$strip, , drop = FALSE]
  }
  for (name in unique(d$strip)) {
    row <- geo$strips[geo$strips$strip == name, ]
    span <- if (is.na(row$span_first)) c(1L, n) else c(row$span_first, row$span_last)
    k <- span[2] - span[1]
    dd <- d[d$strip == name, ]
    dd <- dd[order(dd$divider), ]
    if (anyNA(dd$divider) || !identical(as.integer(dd$divider), seq_len(k)) || anyNA(dd$position) ||
      any(diff(c(0, dd$position, 1)) <= 0)) {
      cli::cli_abort(c(
        "The dividers of strip {.val {name}} in {.file {f('dividers')}} don't fit its lanes.",
        "i" = "Its line runs across lanes {span[1]} to {span[2]}: dividers 1 to {k}, increasing between 0 and 1.",
        "i" = "Delete its rows to take over the first strip's dividers."
      ), call = call)
    }
  }
  geo$dividers <- d

  m <- geo$marks
  if (anyNA(m$x) || anyNA(m$y) || any(c(m$x, m$y) < 0 | c(m$x, m$y) > 1)) {
    cli::cli_abort(c("The marks in {.file {f('marks')}} must be between 0 and 1, without missing values.", "i" = fmt), call = call)
  }
  unknown <- setdiff(m$image, images$name)
  if (length(unknown) > 0) {
    cli::cli_warn(c(
      "{.file {f('marks')}} has marks of {cli::qty(length(unknown))}image{?s} that {?is/are} not in the gel: {.val {unknown}}.",
      "i" = "They are left out."
    ), call = call)
    m <- m[m$image %in% images$name, , drop = FALSE]
  }
  geo$marks <- m
  geo
}

# The ladders of a geometry folder's marks, one add_ladder() per image.
geometry_ladders <- function(gel, marks, path, call = rlang::caller_env()) {
  for (image in unique(marks$image)) {
    m <- marks[marks$image == image, ]
    ladder <- unique(m$ladder[!is.na(m$ladder)])
    unit <- unique(m$unit[!is.na(m$unit)])
    if (length(ladder) > 1 || length(unit) > 1) {
      cli::cli_abort(
        "The marks of image {.val {image}} in {.file {file.path(path, 'marks.csv')}} must be of one ladder and one unit.",
        call = call
      )
    }
    gel <- rlang::try_fetch(
      add_ladder(gel, image, x = m$x, y = m$y, sizes = m$size, ladder = if (length(ladder) == 1) ladder),
      error = function(e) {
        cli::cli_abort("The marks of image {.val {image}} in {.file {file.path(path, 'marks.csv')}} don't fit.",
                       parent = e, call = call)
      }
    )
    k <- length(gel$ladders)
    gel$ladders[[k]]$args <- list()
    if (length(ladder) == 0 && length(unit) == 1) gel$ladders[[k]]$unit <- unit
  }
  units <- unique(vapply(gel$ladders, `[[`, character(1), "unit"))
  if (length(units) > 1) {
    cli::cli_abort("All ladders of a gel must use the same unit, not {.val {units}}.", call = call)
  }
  gel
}

# The folder's row of a strip, or NULL.
geometry_strip <- function(gel, name) {
  s <- gel$geometry$data$strips
  if (is.null(s)) {
    return(NULL)
  }
  i <- match(name, s$strip)
  if (is.na(i)) NULL else s[i, ]
}

geometry_borders <- function(gel, name) {
  d <- gel$geometry$data$dividers
  d <- d[d$strip == name, , drop = FALSE]
  if (nrow(d) == 0) NULL else d$position[order(d$divider)]
}

# Strips of the folder that the gel doesn't add.
unused_strips <- function(gel) {
  s <- gel$geometry$data$strips
  if (is.null(s)) {
    return(character())
  }
  setdiff(s$strip, vapply(gel$strips, `[[`, character(1), "name"))
}

inform_unused <- function(gel) {
  unused <- unused_strips(gel)
  if (length(unused) == 0) {
    return(invisible())
  }
  lines <- paste0("add_strip(", vapply(unused, deparse1, character(1)), ")")
  lines <- gsub("}", "}}", gsub("{", "{{", lines, fixed = TRUE), fixed = TRUE)
  names(lines) <- rep(" ", length(lines))
  n <- length(unused)
  cli::cli_inform(c(
    "i" = "The geometry folder {.file {gel$geometry$path}} has {cli::qty(n)}strip{?s} that the gel doesn't add: {.val {unused}}.",
    " " = "{cli::qty(n)}To show {?it/them}, add:",
    lines
  ))
}

# Writes the gadget's strips and ladders to a geometry folder. Strips are
# list(name, image, from, to, args); span and borders are taken from args.
write_geometry <- function(path, gel, strips, ladders) {
  dir.create(path, showWarnings = FALSE, recursive = TRUE)
  img <- gel$images[match(vapply(strips, `[[`, character(1), "image"), gel$images$name), ]
  span <- lapply(strips, function(s) s$args$span %||% c(NA_integer_, NA_integer_))
  st <- data.frame(
    strip = vapply(strips, `[[`, character(1), "name"),
    image = vapply(strips, `[[`, character(1), "image"),
    file = basename(img$file),
    channel = as.character(img$channel),
    from_x = vapply(strips, function(s) s$from[1], numeric(1)),
    from_y = vapply(strips, function(s) s$from[2], numeric(1)),
    to_x = vapply(strips, function(s) s$to[1], numeric(1)),
    to_y = vapply(strips, function(s) s$to[2], numeric(1)),
    span_first = vapply(span, function(x) as.integer(x[1]), integer(1)),
    span_last = vapply(span, function(x) as.integer(x[2]), integer(1)),
    stringsAsFactors = FALSE
  )
  if (length(strips) == 0) st <- empty_table(geometry_columns$strips)
  dv <- do.call(rbind, c(
    list(empty_table(geometry_columns$dividers)),
    lapply(Filter(function(s) !is.null(s$args$borders), strips), function(s) {
      data.frame(strip = s$name, divider = seq_along(s$args$borders), position = s$args$borders,
                 stringsAsFactors = FALSE)
    })
  ))
  mk <- do.call(rbind, c(
    list(empty_table(geometry_columns$marks)),
    lapply(Filter(function(l) length(l$y) > 0, ladders), function(l) {
      unit <- if (!is.null(l$ladder)) find_ladder(l$ladder)$unit else l$unit %||% "kDa"
      data.frame(image = l$image, x = l$x, y = l$y, size = ladder_sizes(l),
                 ladder = l$ladder %||% NA_character_, unit = unit, stringsAsFactors = FALSE)
    })
  ))
  for (col in c("from_x", "from_y", "to_x", "to_y")) st[[col]] <- round(st[[col]], 5)
  dv$position <- round(dv$position, 5)
  mk$x <- round(mk$x, 5)
  mk$y <- round(mk$y, 5)
  utils::write.csv(st, file.path(path, "strips.csv"), row.names = FALSE, na = "NA")
  utils::write.csv(dv, file.path(path, "dividers.csv"), row.names = FALSE, na = "NA")
  utils::write.csv(mk, file.path(path, "marks.csv"), row.names = FALSE, na = "NA")
  invisible(path)
}
