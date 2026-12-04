#' Place strips on the images
#'
#' Records where a strip's line is on its image, without adding the strip to
#' the gel: [add_strip()] adds it, by name, with the height, label and other
#' settings. `place_strip()` calls are written by [draw_strips()] into a
#' placement function in `placements.R`, together with [place_ladder()],
#' [place_bands()] and [place_images()] calls, and applied with
#' [load_placement()]. They can also be written by hand, in the placement
#' function or in the script.
#'
#' The line runs from the outer edge of the band in the first lane of `span`
#' (on the left) to the outer edge of the band in the last lane (on the
#' right); see [add_strip()]. Placing a strip again replaces its earlier
#' placement.
#'
#' @param gel A [tidygel()].
#' @param strip Name of the strip, used by [add_strip()]. Unique in a gel.
#' @param from,to Outer edges of the first and the last lane of the span, as
#'   `c(x, y)` in relative coordinates of the image (`0` is the left or top
#'   edge, `1` the right or bottom edge).
#' @param image Name of the image the strip is cut from. Defaults to the
#'   strip's name.
#' @param span The lanes at the ends of the line, as `c(first, last)`. By
#'   default all lanes.
#' @param borders Dividers between the lanes of the span, as positions along
#'   the line (`0` is `from`, `1` is `to`), increasing. By default the first
#'   strip's dividers, or equal lanes for the first strip.
#'
#' @returns The gel with the strip placed.
#' @examples
#' \dontrun{
#' gel |>
#'   place_strip("RFP", from = c(0.1802, 0.6714), to = c(0.7845, 0.6069)) |>
#'   place_strip("RFP 2", image = "RFP", from = c(0.18, 0.81), to = c(0.78, 0.76)) |>
#'   add_strip("RFP", height = 2)
#' }
#' @export
place_strip <- function(gel, strip, from, to, image = strip, span = NULL, borders = NULL) {
  check_tidygel(gel)
  gel <- record_call(gel, "place_strip", match.call(), environment())
  if (!rlang::is_string(strip) || is.na(strip)) {
    cli::cli_abort("{.arg strip} must be a single string.")
  }
  if (!rlang::is_string(image) || !image %in% gel$images$name) {
    cli::cli_warn(c(
      "Strip {.val {strip}} is placed on {.val {image}}, which is not one of the gel's images; it is left out.",
      "i" = "Images: {.val {gel$images$name}}."
    ))
    return(gel)
  }
  # the checks of add_strip(), on a strip of the default height
  new_strip(gel, image, from, to, 2, NULL, NULL, strip, borders, span)
  gel$placed[[strip]] <- list(
    strip = strip, image = image, from = as.numeric(from), to = as.numeric(to),
    span = if (!is.null(span)) as.integer(span), borders = if (!is.null(borders)) as.numeric(borders)
  )
  gel
}

#' Check the files of the placed images
#'
#' Written by [draw_strips()] at the top of a placement function: the file
#' (and channel) each image name pointed to when the strips were drawn.
#' Placements are positions on images, so if an image name points to
#' another file now (images renamed or reordered), they would land on the
#' wrong image: `place_images()` warns.
#'
#' @param gel A [tidygel()].
#' @param ... Image names and their files, as `name = "file.tif"`, without
#'   folder; for one channel of a multi-channel image, `"file.tif:red"`.
#'   Images that are not in the gel are skipped.
#'
#' @returns The gel, unchanged.
#' @export
place_images <- function(gel, ...) {
  check_tidygel(gel)
  gel <- record_call(gel, "place_images", match.call(), environment())
  files <- list(...)
  if (length(files) > 0 && (is.null(names(files)) || any(!nzchar(names(files))))) {
    cli::cli_abort("Give each file with the image's name: {.code name = \"file.tif\"}.")
  }
  im <- gel$images
  known <- intersect(names(files), im$name)
  now <- image_file_id(im[match(known, im$name), ])
  moved <- known[unlist(files[known]) != now]
  if (length(moved) > 0) {
    cli::cli_warn(c(
      "Image{?s} {.val {moved}} point{?s/} to another file or channel than when {?it was/they were} placed.",
      "i" = "Check the image names, or draw the strips again with {.fn draw_strips}."
    ))
  }
  gel
}

# The file (and channel) of images, as place_images() records them.
image_file_id <- function(images) {
  single <- is.na(images$channel) | images$channel == "grey"
  ifelse(single, basename(images$file), paste0(basename(images$file), ":", images$channel))
}

#' Load a placement
#'
#' Applies a placement function from a file of placements: where the strips,
#' ladder marks and band marks are on the images, as [draw_strips()] wrote
#' them. Only the named function is read; the file is not run, so it can hold
#' any number of placements (for example one per figure, or versions of
#' one). Strips are then added by name with [add_strip()].
#'
#' A placement function holds only [place_images()], [place_strip()],
#' [place_ladder()] and [place_bands()] calls on its argument, so loading it
#' can't do anything else; anything more is an error. Edit it by hand if you
#' like, or draw again: [draw_strips()] replaces the function the gel was
#' loaded from.
#'
#' @param gel A [tidygel()].
#' @param name Name of the placement function in the file.
#' @param file The file of placements.
#'
#' @returns The gel with the placements.
#' @examples
#' \dontrun{
#' tidygel(images, n_lanes = 13) |>
#'   load_placement("fig2b") |>
#'   add_strip("RFP", height = 2) |>
#'   add_strip("Stat1", label = c("STAT1a", "STAT1b"))
#' }
#' @export
load_placement <- function(gel, name, file = "placements.R") {
  check_tidygel(gel)
  if (!rlang::is_string(name) || is.na(name)) {
    cli::cli_abort("{.arg name} must be the name of a placement function.")
  }
  defs <- placement_defs(file)
  def <- defs[[name]]
  if (is.null(def)) {
    cli::cli_abort(c(
      "{.file {file}} has no placement {.fn {name}}.",
      "i" = if (length(defs) > 0) "Placements: {.fn {names(defs)}}." else "It has no placements yet.",
      "i" = "Draw one with {.code draw_strips(gel, name = {deparse1(name)})}."
    ))
  }
  fn <- check_placement(def$expr, name, file)
  gel <- record_call(gel, "load_placement", match.call(), environment())
  gel$recipe_from <- name
  gel <- fn(gel)
  gel$recipe_from <- NULL
  check_tidygel(gel, arg = paste0(name, "()"))
  gel$placement <- list(name = name, file = file)
  gel
}

# The top-level function definitions of a placements file, by name:
# list(expr, first, last) with the lines they span.
placement_defs <- function(file, call = rlang::caller_env()) {
  if (!file.exists(file)) {
    if (identical(call, rlang::global_env())) call <- NULL
    cli::cli_abort(c(
      "The file of placements {.file {file}} doesn't exist.",
      "i" = "Draw strips with {.fn draw_strips}, which writes it."
    ), call = call)
  }
  exprs <- parse(file, keep.source = TRUE)
  refs <- attr(exprs, "srcref")
  out <- list()
  for (i in seq_along(exprs)) {
    e <- exprs[[i]]
    if (is.call(e) && (identical(e[[1]], as.name("<-")) || identical(e[[1]], as.name("="))) &&
      is.name(e[[2]]) && is.call(e[[3]]) && identical(e[[3]][[1]], as.name("function"))) {
      out[[as.character(e[[2]])]] <- list(expr = e[[3]], first = refs[[i]][1], last = refs[[i]][3])
    }
  }
  out
}

placement_verbs <- c("place_images", "place_strip", "place_ladder", "place_bands")

# A placement function, checked to hold nothing but place_*() calls on its
# argument and constants, and built in the package's namespace.
check_placement <- function(def, name, file, call = rlang::caller_env()) {
  args <- names(def[[2]])
  ok_calls <- c("{", "(", "c", "-", placement_verbs)
  ok_names <- c(args, "TRUE", "FALSE", "NA", "NULL", "NA_real_", "NA_character_", "NA_integer_")
  bad <- character()
  walk <- function(x) {
    if (is.call(x)) {
      f <- x[[1]]
      if (!is.name(f) || !as.character(f) %in% ok_calls) bad <<- c(bad, deparse1(f))
      for (a in as.list(x)[-1]) walk(a)
    } else if (is.name(x) && nzchar(as.character(x)) && !as.character(x) %in% ok_names) {
      bad <<- c(bad, as.character(x))
    }
  }
  if (length(args) != 1) bad <- "arguments"
  walk(def[[3]])
  if (length(bad) > 0) {
    cli::cli_abort(c(
      "Placement {.fn {name}} in {.file {file}} must hold only {.fn place_*} calls on its argument.",
      "x" = "Not allowed: {.code {unique(bad)}}."
    ), call = call)
  }
  eval(def, new.env(parent = asNamespace("tidygels")))
}

# Placed strips that the gel doesn't add.
unused_strips <- function(gel) {
  setdiff(names(gel$placed), vapply(gel$strips, `[[`, character(1), "name"))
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
  where <- if (!is.null(gel$placement)) "Placement {.fn {gel$placement$name}}" else "The gel"
  cli::cli_inform(c(
    "i" = paste(where, "places {cli::qty(n)}strip{?s} that the gel doesn't add: {.val {unused}}."),
    " " = "{cli::qty(n)}To show {?it/them}, add:",
    lines
  ))
}

# Writing ---------------------------------------------------------------------------

# The code of a placement function for the gadget's strips, ladders and band
# marks.
placement_code <- function(name, gel, strips, ladders, bands) {
  r <- function(x) round(x, 4)
  used <- unique(c(
    vapply(strips, `[[`, character(1), "image"),
    vapply(Filter(function(l) length(l$y) > 0, ladders), `[[`, character(1), "image"),
    vapply(Filter(function(b) length(b$y) > 0, bands), `[[`, character(1), "image")
  ))
  used <- gel$images$name[gel$images$name %in% used]
  calls <- character()
  if (length(used) > 0) {
    ids <- image_file_id(gel$images[match(used, gel$images$name), ])
    calls <- paste0("place_images(", paste(
      paste(vapply(used, format_name, character(1)), "=", vapply(ids, deparse1, character(1))),
      collapse = ", "
    ), ")")
  }
  for (s in strips) {
    calls <- c(calls, format_call("place_strip", s$name, c(
      if (!identical(s$name, s$image)) list(image = s$image),
      list(from = r(s$from), to = r(s$to)),
      if (!is.null(s$args$span)) list(span = as.numeric(s$args$span)),
      if (!is.null(s$args$borders)) list(borders = r(s$args$borders))
    )))
  }
  for (l in Filter(function(l) length(l$y) > 0, ladders)) {
    calls <- c(calls, format_call("place_ladder", l$image, c(
      list(x = r(l$x), y = r(l$y)),
      if (!is.null(l$ladder)) list(ladder = l$ladder),
      list(sizes = ladder_sizes(l))
    )))
  }
  for (b in Filter(function(b) length(b$y) > 0, bands)) {
    calls <- c(calls, format_call("place_bands", b$image, list(x = r(b$x), y = r(b$y))))
  }
  body <- if (length(calls) == 0) {
    "  gel"
  } else {
    c("  gel |>", paste0("    ", calls, c(rep(" |>", length(calls) - 1), "")))
  }
  c(paste(format_name(name), "<- function(gel) {"), body, "}")
}

format_call <- function(fn, first, args) {
  parts <- c(
    deparse1(first),
    vapply(names(args), function(n) paste(n, "=", deparse1(args[[n]])), character(1), USE.NAMES = FALSE)
  )
  paste0(fn, "(", paste(parts, collapse = ", "), ")")
}

# A name as R code: backticks where it isn't a syntactic name.
format_name <- function(x) if (make.names(x) == x) x else paste0("`", x, "`")

# Writes a placement function into the file: replaces the function of that
# name, or adds it at the end (a new file gets a header).
write_placement <- function(file, code, name) {
  lines <- if (file.exists(file)) readLines(file, warn = FALSE) else c(
    "# Placements of strips, ladder marks and bands on the images, written by",
    "# tidygels::draw_strips(). Apply one with load_placement(\"name\"); draw again",
    "# to update it.",
    ""
  )
  defs <- if (file.exists(file)) placement_defs(file) else list()
  d <- defs[[name]]
  if (!is.null(d)) {
    lines <- c(lines[seq_len(d$first - 1)], code, lines[-seq_len(d$last)])
  } else {
    while (length(lines) > 0 && !nzchar(trimws(lines[length(lines)]))) lines <- lines[-length(lines)]
    lines <- c(lines, if (length(lines) > 0) "", code)
  }
  writeLines(lines, file)
  invisible(file)
}

# The recipe ------------------------------------------------------------------------
#
# Every verb records its call on the gel, with the values of its arguments,
# so the whole pipeline can be printed (gel_recipe()) and run again
# (replay_recipe()), including the calls made inside a placement function.

record_call <- function(gel, fn, call, env, drop = character()) {
  if (fn == "place_images") {
    args <- eval(quote(list(...)), env)
  } else {
    given <- setdiff(names(as.list(call))[-1], c("gel", "", drop))
    args <- stats::setNames(lapply(given, function(a) get(a, envir = env)), given)
  }
  gel$recipe[[length(gel$recipe) + 1]] <- list(fn = fn, args = args, from = gel$recipe_from)
  gel
}

#' The recipe of a gel
#'
#' Every verb records its call on the gel, with the values it was given. The
#' recipe is the whole pipeline that built the gel, written out as code:
#' the placements loaded with [load_placement()] are shown with the calls
#' inside them. The images are listed at the top, since they were read
#' before the gel existed. Use it to check what a gel is made of, or as a
#' record for the methods or the source data.
#'
#' @param gel A [tidygel()].
#'
#' @returns The recipe as a character vector, one line each, printed as
#'   code.
#' @examples
#' \dontrun{
#' gel_recipe(gel)
#' }
#' @export
gel_recipe <- function(gel) {
  check_tidygel(gel)
  im <- gel$images
  rows <- format(data.frame(
    name = im$name, membrane = im$membrane, file = basename(im$file), channel = im$channel
  ))
  head <- c(
    "# images",
    paste0("#   ", format(c("name", rows$name)), "  ", format(c("membrane", rows$membrane)), "  ",
           format(c("file", rows$file)), "  ", c("channel", rows$channel))
  )
  steps <- character()
  ends <- logical()
  for (r in gel$recipe) {
    if (r$fn == "tidygel") {
      steps <- c(steps, format_recipe_call("tidygel", c(list(quote(images)), r$args)))
      ends <- c(ends, TRUE)
    } else if (r$fn == "load_placement") {
      steps <- c(steps, paste0("  # ", format_recipe_call("load_placement", r$args), ":"))
      ends <- c(ends, FALSE)
    } else {
      steps <- c(steps, paste0(if (!is.null(r$from)) "    " else "  ", format_recipe_call(r$fn, r$args)))
      ends <- c(ends, TRUE)
    }
  }
  # pipes after every call but the last
  last <- max(which(ends))
  pipe <- ends & seq_along(steps) < last
  steps[pipe] <- paste(steps[pipe], "|>")
  structure(c(head, steps), class = "tidygel_recipe")
}

#' @export
print.tidygel_recipe <- function(x, ...) {
  cat(unclass(x), sep = "\n")
  invisible(x)
}

format_recipe_call <- function(fn, args) {
  parts <- vapply(seq_along(args), function(i) {
    v <- args[[i]]
    n <- names(args)[i]
    code <- if (is.data.frame(v)) {
      paste0("data.frame(", paste(names(v), "=", vapply(v, deparse1, character(1)), collapse = ", "), ")")
    } else if (is.name(v)) {
      as.character(v)
    } else {
      deparse1(v)
    }
    if (is.null(n) || !nzchar(n)) code else paste(format_name(n), "=", code)
  }, character(1))
  paste0(fn, "(", paste(parts, collapse = ", "), ")")
}

# Builds the gel again from its recipe, on the same images. Calls made inside
# a placement function are left out and the placement is loaded again (from
# the file as it is now). With `placement`, the placement is loaded (or
# loaded instead) right after tidygel(). add_strip() calls for strips that
# are no longer placed (and have no points in the code) are skipped; their
# names are returned in the attribute "skipped".
replay_recipe <- function(gel, placement = NULL) {
  ns <- asNamespace("tidygels")
  out <- NULL
  skipped <- character()
  loaded <- FALSE
  for (r in gel$recipe) {
    if (!is.null(r$from)) next
    if (r$fn == "tidygel") {
      out <- do.call(tidygel, c(list(gel$images), r$args))
      if (!is.null(placement)) {
        out <- load_placement(out, placement$name, placement$file)
        loaded <- TRUE
      }
      next
    }
    if (r$fn == "load_placement" && loaded) next
    if (r$fn == "add_strip" && is.null(r$args$from) && is.null(out$placed[[r$args$strip]])) {
      skipped <- c(skipped, r$args$strip)
      next
    }
    out <- do.call(get(r$fn, envir = ns), c(list(out), r$args))
  }
  attr(out, "skipped") <- skipped
  out
}
