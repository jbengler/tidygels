#' Place strips and mark ladders with the mouse
#'
#' Opens the images of a gel in a Shiny gadget, with its strips, ladder and
#' band marks. When you click "Copy code", it returns the placements as
#' code: a function of [place_strip()], [place_ladder()] and
#' [place_band_labels()] calls,
#'
#' ```
#' # Workspace from edit_workspace(gel, name = "my_workspace")
#' my_workspace <- function(x) {
#'   x |>
#'     place_strip("RFP", file = "RFP_10sec.tif", from = ..., to = ...) |>
#'     ...
#' }
#' ```
#'
#' printed at the console, copied to the clipboard and returned invisibly.
#' Its first line says which gel it belongs to and how to open it again.
#' Paste it into the script over the old one, that line included. The gadget only places; what
#' the figure shows stays in the script, which adds the strips by key.
#' Cancel prints "No changes" and returns empty code. The gel itself is
#' never changed, and no file is written.
#'
#' The gadget reads the gel, not the script: it shows every placement the
#' gel holds, also strips placed but not added. Open it on the finished
#' gel, below the pipe that builds it, so it starts from the current
#' placements and shows the strips as the figure draws them. "Copy code"
#' prints all placements.
#'
#' Geometry the script gives in [add_strip()] (`file`, `from` and `to`,
#' `span`, `lane_borders`) is shown but can't be changed here, and isn't
#' printed: [add_strip()] would override any change on the next run. Such a
#' line is drawn faintly, without handles, and labelled "set in
#' add_strip()"; dividers given there can't be dragged. To edit it here,
#' remove it from [add_strip()].
#'
#' * **Line tool**: click the outer edge of the first band (on the left),
#'   then the outer edge of the last band (on the right). Each line becomes
#'   one strip; the box shows the region that will be cut out, divided into
#'   lanes. Drag a lane divider where it doesn't sit between the lanes; the
#'   placement then gets `lane_borders`. Dividers of the first strip are taken
#'   over by later strips and place the lane labels, so fix them there
#'   first. Instead of two clicks, you can also drag from one edge to the
#'   other. Drag the end of a line to move it, or click it and then click
#'   where it should go. A line runs from the first to the last lane; if the
#'   outer lanes have no band to click on (ladder lanes, for example), give
#'   `span` in [place_strip()]. The height and all other settings of a strip
#'   stay in the code.
#' * **Keys of strips**: a new line gets the `membrane` of its image as key
#'   (else the file name), then "RFP_2", "RFP_3": rename it to something
#'   meaningful, such as "Vinculin_Bok". Right after a line is drawn, the field "Strip key" has the
#'   cursor with the key selected: type to replace it and press Enter (or
#'   click elsewhere); Esc keeps the old key. Select a line end to rename its strip later. Keys
#'   are unique. The script adds strips by key, so its [add_strip()] calls
#'   must follow a rename.
#' * **Ladder tool**: choose the ladder and the size of the first band you
#'   mark, then click the ladder bands from top to bottom. The size of each
#'   mark is written next to it. Drag a mark to move it, and click it to
#'   select it. Changing the ladder or the first size applies to the marks
#'   of the image shown.
#' * **Band labels tool**: click on each band that gets its own label, for
#'   strips with several labels (see [place_band_labels()]). The labels
#'   themselves are given in the code, top to bottom (`add_strip(bands = )`).
#'   Drag a mark to move it, click it to select it.
#' * **Keys**, for the selected line end or mark: the arrow keys move it by
#'   one pixel, Backspace (or Delete) deletes the line or the mark, Esc
#'   deselects or cancels a started line. For a mark, S skips a band (the
#'   sizes of the mark and all marks below it move on by one band, for a
#'   band that is faint, merged or cut off), and Shift+S undoes it. The line
#'   under the controls says what can be done.
#' * **Membrane and image**: choose the membrane in the list, and its image
#'   (a channel, the white-light image) with the numbered buttons below it,
#'   or the keys 1 to 9. Images are numbered in the order of the images
#'   table; the file name of the image shown is written above it. Images of
#'   one membrane (the same `membrane`, see [read_gels()]) show each
#'   other's ladder marks, lighter, and strips, faint. Mark each band on the
#'   image where it is visible: the marks are pooled. The gadget opens on
#'   the image shown last in the session.
#' * **Display range**: the two handles set the values shown as black and
#'   as white, to find faint bands or the ladder on a white-light image;
#'   "Auto" sets them to the 0.5 % and 99.5 % percentiles of the image. Each
#'   image keeps its own range. It only changes the display in the gadget
#'   and never reaches the figure (see [adjust_exposure()] for that).
#'
#' @section A script with a workspace: Start the script with an empty
#'   workspace, call it in the pipe right after [tidygel()], and open the
#'   gadget below the pipe, on the finished gel:
#'
#'   ```
#'   my_workspace <- function(x) x
#'
#'   gel <- tidygel(images, lanes = 13) |>
#'     my_workspace() |>
#'     add_strip("RFP")
#'
#'   # edit_workspace(gel)
#'   ```
#'
#'   The first "Copy code" replaces the empty function, and every later one
#'   the function before it: the script runs the same way the first time
#'   and every time after. On a gel without placements, "Copy code" also
#'   says where the code goes.
#'
#'   `place_*()` calls edited by hand in the function are kept: the gadget
#'   reads the gel, so the next "Copy code" prints them back. Comments and
#'   other code inside the function are not.
#'
#'   **Several figures in one script** each need their own workspace
#'   function, or the second paste replaces the first: give it with `name`,
#'   `edit_workspace(gel2, name = "my_workspace_2")`. When a gel without
#'   placements is edited while the script's `my_workspace()` already places
#'   strips, "Copy code" warns about this.
#'
#' @param x A [tidygel()], with or without placements.
#' @param name Name of the function to print, any syntactic R name: one
#'   per figure of a script (`"my_workspace_2"`), or for a variant to
#'   compare (`"my_workspace_v2"`).
#' @param ... Not used; an error if anything is given.
#' @param viewer Where to show the gadget, see [shiny::runGadget()].
#'
#' @returns The code, invisibly (it is printed already), as a
#'   `workspace_code` object (a character vector that prints as code);
#'   empty after Cancel.
#' @examples
#' \dontrun{
#' # the script, the first time: an empty workspace
#' my_workspace <- function(x) x
#'
#' gel <- read_gels("blots") |>
#'   tidygel(lanes = 5) |>
#'   my_workspace() |>
#'   add_strip("pStat1", height = 2)
#'
#' # "Copy code" prints my_workspace(): paste it over the empty one, run the
#' # script again, and edit it again here whenever needed
#' # edit_workspace(gel)
#'
#' # a second figure in the same script gets its own workspace
#' # edit_workspace(gel2, name = "my_workspace_2")
#' }
#' @export
edit_workspace <- function(x, name = "my_workspace", ...) {
  UseMethod("edit_workspace")
}

#' @rdname edit_workspace
#' @export
edit_workspace.tidygel <- function(x, name = "my_workspace", ...,
                                   viewer = shiny::dialogViewer("tidygels: edit workspace", width = 1300, height = 850)) {
  rlang::check_dots_empty()
  if (!is_valid_name(name)) {
    cli::cli_abort("{.arg name} must be a syntactic R name, such as {.val my_workspace}, not {.val {name}}.")
  }
  if (!rlang::is_interactive()) {
    cli::cli_abort("{.fn edit_workspace} opens a gadget and needs an interactive session.")
  }
  rlang::check_installed(c("shiny", "miniUI"), reason = "to edit the workspace.")
  check_unique_files(x)
  image <- gadget_memory$image
  if (is.null(image) || !image %in% x$images$id) {
    image <- if (length(x$strips) > 0) x$strips[[1]]$image else x$images$id[1]
  }
  # The gadget prints (and copies) the code itself before it stops: output
  # printed while the gadget closes can get lost in RStudio.
  # what the script already calls `name`, for the first-run hint
  existing <- get0(name, envir = parent.frame(), mode = "function")
  # the variable the gadget is opened on, for the code's first line
  object <- object_name(substitute(x))
  code <- shiny::runGadget(gadget_ui(x, image), gadget_server(x, name, existing, object), viewer = viewer,
                           stopOnCancel = FALSE)
  invisible(code %||% new_workspace_code(NULL, name))
}

# The name of the variable a verb was called on, or "gel" for an
# expression.
object_name <- function(expr) {
  if (is.symbol(expr)) as.character(expr) else "gel"
}

#' @export
edit_workspace.default <- function(x, name = "my_workspace", ...) {
  cli::cli_abort("{.fn edit_workspace} needs a gel from {.fn tidygel}, not {.obj_type_friendly {x}}.")
}

# Where the gadget opens next time in this session.
gadget_memory <- new.env(parent = emptyenv())

# Placements name images by file name, so file names must be unique.
check_unique_files <- function(gel, call = rlang::caller_env()) {
  files <- unique(gel$images$filepath)
  dup <- unique(basename(files)[duplicated(basename(files))])
  if (length(dup) > 0) {
    cli::cli_abort(c(
      "File name{?s} {.file {dup}} {?is/are} used in more than one folder.",
      "i" = "Placements refer to images by file name; rename the raw files to tell them apart."
    ), call = call)
  }
}

# Copy code: the code of the gadget's placements, printed and copied while
# the gadget still runs.
gadget_done <- function(gel, result, name, existing = NULL, object = "gel") {
  strips <- strip_placements(lapply(result$strips, function(s) {
    list(name = s$name, image = s$image, from = s$from, to = s$to, span = s$args$span, borders = s$args$borders,
         locked = s$locked %||% character(), placed = s$placed)
  }))
  ladders <- lapply(result$ladders %||% list(), function(l) {
    list(image = l$image, x = l$x, y = l$y, sizes = ladder_sizes(l), ladder = l$ladder, membrane = l$membrane)
  })
  bands <- result$bands %||% list()
  code <- new_workspace_code(workspace_calls(gel, strips, ladders, bands), name, object)
  print(code)
  copy <- can_copy()
  if (copy) copy_code(code)
  cat(copy_note(name, copy), "\n", sep = "")
  hint <- first_run_hint(gel, name, existing)
  if (length(hint) > 0) cat(hint, sep = "\n")
  code
}

# Has the gel no placements yet? Then its workspace is new to the script.
is_first_run <- function(gel) {
  length(gel$placed) == 0 && length(gel$ladders) == 0 && length(gel$bands) == 0
}

# Is f the empty workspace of the template, function(x) x?
is_empty_workspace <- function(f) {
  args <- names(formals(f))
  length(args) == 1 && identical(body(f), as.name(args))
}

# On the first "Copy code" for a gel, where the code goes. `existing` is the
# function the script already calls `name`: when it places something, it is
# probably another figure's workspace, which pasting would replace.
first_run_hint <- function(gel, name, existing = NULL) {
  if (!is_first_run(gel)) {
    return(character())
  }
  if (!is.null(existing) && !is_empty_workspace(existing)) {
    other <- paste0(name, "_2")
    return(c(
      cli::format_inline("{cli::col_yellow('!')} {.fn {name}} already places strips, probably for another figure: pasting would replace it."),
      cli::format_inline("  To keep both, rename the pasted function, for example to {.code {other}}, and call {.code {other}() |>} in this figure's pipe."),
      cli::format_inline("  Next time, give the name right away: {.code edit_workspace(gel, name = \"{other}\")}.")
    ))
  }
  c(
    cli::format_inline("{cli::col_cyan(cli::symbol$info)} First workspace of this gel: paste it over {.code {name} <- function(x) x} at the top of the script (or above the pipe),"),
    cli::format_inline("  and call it in the pipe right after {.fn tidygel}: {.code tidygel(images, lanes = ...) |> {name}() |> add_strip(...)}.")
  )
}

can_copy <- function() {
  requireNamespace("clipr", quietly = TRUE) && clipr::clipr_available()
}

copy_note <- function(name, copy) {
  if (copy) {
    cli::format_inline("{cli::col_green(cli::symbol$tick)} Copied {.fn {name}} to the clipboard.")
  } else {
    cli::format_inline("{cli::col_cyan(cli::symbol$info)} Copy {.fn {name}} above into the script (install {.pkg clipr} to have it copied).")
  }
}

copy_code <- function(code) {
  clipr::write_clip(unclass(code))
  invisible()
}

# State --------------------------------------------------------------------------
#
# The gadget keeps strips as list(name, image, from, to, args, locked,
# placed), where name is the key and args holds span and borders and, for
# strips the script adds, its other arguments (height, label, ...: for
# drawing). `locked` names the geometry groups add_strip() gives: shown,
# but not editable, and written from the placement (`placed`); a strip
# without placement is not written at all (see gel_strips()).
# Ladders are list(image, x, y, sizes, ladder, membrane, anchor, skip): sizes of a
# ladder from the catalogue follow from the anchor and the skips; without a
# catalogue ladder, they are kept as given. Band marks are list(image, x, y).

gadget_state <- function(gel) {
  strips <- lapply(gel_strips(gel), function(st) {
    added <- Find(function(s) identical(s$name, st$name), gel$strips)
    geom <- unlist(geometry_groups)
    shown <- if (!is.null(added)) added$args[setdiff(names(added$args), geom)] else list()
    list(name = st$name, image = st$image, from = st$from, to = st$to,
         args = c(shown, Filter(Negate(is.null), list(span = st$span, borders = st$borders))),
         locked = st$locked, placed = st$placed)
  })
  ladders <- lapply(gel$ladders, function(l) {
    o <- order(l$y)
    st <- list(image = l$image, x = l$x[o], y = l$y[o], sizes = l$sizes[o], ladder = l$ladder,
               membrane = l$membrane, anchor = NULL, skip = rep(0, length(o)), unit = l$unit)
    if (!is.null(l$ladder) && !anyNA(l$sizes)) {
      cat_sizes <- find_ladder(l$ladder)$sizes
      idx <- match(st$sizes, cat_sizes)
      st$anchor <- st$sizes[1]
      st$skip <- c(0, diff(idx) - 1)
    }
    st
  })
  bands <- lapply(gel$bands, function(b) list(image = b$image, x = b$x, y = b$y))
  list(strips = strips, ladders = ladders, bands = bands)
}

# Sizes of a ladder's marks (sorted from top to bottom).
ladder_sizes <- function(l) {
  if (is.null(l$ladder) || is.null(l$anchor)) {
    return(l$sizes %||% rep(NA_real_, length(l$y)))
  }
  cat_sizes <- find_ladder(l$ladder)$sizes
  idx <- match(l$anchor, cat_sizes) + seq_along(l$y) - 1 + cumsum(l$skip)
  cat_sizes[idx]
}

sort_ladder <- function(l) {
  o <- order(l$y)
  l$x <- l$x[o]
  l$y <- l$y[o]
  l$skip <- l$skip[o]
  if (is.null(l$anchor)) l$sizes <- l$sizes[o]
  l
}

# A strip as add_strip() would build it, for drawing in the gadget. Strips
# without borders take over the first strip's (`first`, its edges).
gadget_strip <- function(gel, s, first = NULL) {
  a <- s$args
  height <- a$height %||% 2
  span <- as.integer(a$span %||% c(1, n_lanes(gel)))
  list(
    image = s$image, from = s$from, to = s$to,
    above = a$above %||% (height / 2), below = a$below %||% (height / 2),
    span = span, edges = strip_edges(n_lanes(gel), span, a$borders, first),
    label = if (is_locked(s, "line")) paste(s$name, "(set in add_strip())") else s$name %||% ""
  )
}

# Is this geometry group of a gadget strip set by add_strip()? A strip
# from another file is locked whole; the dividers follow the line.
is_locked <- function(s, group) {
  locked <- s$locked %||% character()
  group %in% locked || "file" %in% locked || (group == "lane_borders" && "line" %in% locked)
}

# All strips of the gadget's state as add_strip() would build them.
gadget_strips <- function(gel, strips) {
  out <- vector("list", length(strips))
  first <- NULL
  for (i in seq_along(strips)) {
    out[[i]] <- gadget_strip(gel, strips[[i]], first)
    if (i == 1) first <- out[[1]]$edges
  }
  out
}

# A key for a new strip on image `image`: its membrane, else the file name
# without extension (and the channel, for a file with several images), then
# "RFP_2", "RFP_3".
unique_name <- function(strips, image, gel) {
  m <- gel$images$membrane[gel$images$id == image]
  if (length(m) == 1 && !is.na(m)) {
    base <- m
  } else {
    ref <- image_ref(gel, image)
    base <- tools::file_path_sans_ext(ref$file)
    if (!is.null(ref$channel)) base <- paste(base, ref$channel)
  }
  used <- vapply(strips, `[[`, character(1), "name")
  if (!base %in% used) {
    return(base)
  }
  k <- 2
  while (paste0(base, "_", k) %in% used) k <- k + 1
  paste0(base, "_", k)
}

# Display -------------------------------------------------------------------------

# The image's pixels, thinned out to at most max_px along each side, for
# display.
gadget_pixels <- function(image, max_px = 1400) {
  m <- image_pixels(image)
  step <- max(1, ceiling(max(dim(m)) / max_px))
  if (step > 1) m <- m[seq(1, nrow(m), by = step), seq(1, ncol(m), by = step), drop = FALSE]
  m
}

# The image shown linearly between the values `range` (by default its full
# range). Bands are dark: an image whose background (the median) is in the
# lower half of the file's range, such as a fluorescent scan, is inverted.
# The orientation comes from the full range, so it doesn't flip while the
# range is changed.
gadget_raster <- function(image, range = NULL, m = gadget_pixels(image)) {
  range <- range %||% c(0, image$max_value)
  lo <- range[1]
  hi <- max(range[2], lo + 1)
  g <- pmin(pmax((m - lo) / (hi - lo), 0), 1)
  if (stats::median(m) < image$max_value / 2) g <- 1 - g
  dim(g) <- dim(m)
  grDevices::as.raster(g)
}

# A starting range: the 0.5 % and 99.5 % percentiles of the image.
auto_range <- function(m) {
  r <- round(stats::quantile(m, c(0.005, 0.995), names = FALSE))
  if (r[2] <= r[1]) r[2] <- r[1] + 1
  r
}

# Only the image is drawn by R; strips and marks are drawn over it in the
# browser (see gadget_js), so editing them never redraws the image.
gadget_plot <- function(image, raster) {
  W <- image$width
  H <- image$height
  op <- graphics::par(mar = c(0, 0, 0, 0))
  on.exit(graphics::par(op))
  graphics::plot.new()
  graphics::plot.window(c(0, W), c(H, 0), xaxs = "i", yaxs = "i", asp = 1)
  graphics::rasterImage(raster, 0, H, W, 0, interpolate = FALSE)
}

# What the browser draws over the image, in image pixels. A strip's box,
# lane borders and hidden lanes are given relative to its line (positions
# along it as fractions of its length, offsets across it as fractions of its
# length too), so the browser can move them with the line while it is
# dragged.
gadget_overlay <- function(gel, state, image_name, sel, pending, span) {
  image <- gel$images[gel$images$id == image_name, ]
  W <- image$width
  H <- image$height
  built <- gadget_strips(gel, state$strips)
  same <- membrane_images(gel, image_name)
  strips <- list()
  ghosts <- list()
  for (i in seq_along(state$strips)) {
    s <- state$strips[[i]]
    if (s$image != image_name) {
      # strips on other images of the membrane, shown faintly
      if (s$image %in% same) {
        g <- strip_geometry(gel, built[[i]], image)
        if (!is.null(g)) {
          ghosts[[length(ghosts) + 1]] <- c(g, list(
            from = c(s$from[1] * W, s$from[2] * H), to = c(s$to[1] * W, s$to[2] * H)
          ))
        }
      }
      next
    }
    g <- strip_geometry(gel, built[[i]], image)
    if (is.null(g)) next
    strips[[length(strips) + 1]] <- c(g, list(
      id = i,
      from = c(s$from[1] * W, s$from[2] * H), to = c(s$to[1] * W, s$to[2] * H),
      sel = if (!is.null(sel) && sel$type == "strip" && sel$i == i) sel$end else "",
      locked = is_locked(s, "line")
    ))
    if (is_locked(s, "lane_borders")) strips[[length(strips)]]$drag <- I(integer())
  }
  # the box a new line gets, from the lanes chosen for it
  args <- if (!is.null(span)) list(span = span) else list()
  first <- if (length(built) > 0) built[[1]]$edges
  template <- strip_geometry(
    gel, gadget_strip(gel, list(image = image_name, from = c(0, 0), to = c(1, 0), args = args), first), image
  )
  marks <- list()
  for (k in seq_along(state$ladders)) {
    l <- state$ladders[[k]]
    # marks of the whole membrane; those of other images are lighter
    if (!identical(ladder_membrane(gel, l), gel$images$membrane_id[gel$images$id == image_name]) ||
      length(l$y) == 0) next
    sizes <- ladder_sizes(l)
    for (j in seq_along(l$y)) {
      marks[[length(marks) + 1]] <- list(
        id = k, j = j, x = l$x[j] * W, y = l$y[j] * H, other = l$image != image_name,
        label = if (is.na(sizes[j])) "?" else format_size(sizes[j]),
        sel = !is.null(sel) && sel$type == "mark" && sel$i == k && sel$j == j
      )
    }
  }
  # band marks of this image: plain arrows
  bands <- list()
  for (k in seq_along(state$bands)) {
    b <- state$bands[[k]]
    if (!identical(b$image, image_name)) next
    for (j in seq_along(b$y)) {
      bands[[length(bands) + 1]] <- list(
        id = k, j = j, x = b$x[j] * W, y = b$y[j] * H,
        sel = !is.null(sel) && sel$type == "band" && sel$i == k && sel$j == j
      )
    }
  }
  list(
    w = W, h = H, strips = strips, ghosts = ghosts, template = template, marks = marks, bands = bands,
    pending = if (!is.null(pending)) c(pending[1] * W, pending[2] * H)
  )
}

# A strip's box relative to its line: all lane borders (`edges`) as
# positions along it, `above` and `below` across it, both as fractions of
# the line's length. `drag` are the borders that can be dragged (0-based):
# the dividers between the ends of the line.
strip_geometry <- function(gel, st, image) {
  fr <- strip_frame(st, image)
  if (!is.finite(fr$len) || fr$len <= 0) return(NULL)
  hidden <- gel$removed
  list(
    edges = st$edges,
    drag = I(seq(st$span[1], length.out = st$span[2] - st$span[1])),
    above = fr$above / fr$len, below = fr$below / fr$len,
    hidden = I((fr$edges[hidden] + fr$edges[hidden + 1]) / 2 / fr$len),
    label = st$label
  )
}

# The lane divider of a strip near point p (image pixels), as list(i, k)
# with k the index of the border in the strip's edges, or NULL. Dividers can
# be grabbed anywhere across the strip's box.
find_divider <- function(gel, strips, image_name, p, near) {
  image <- gel$images[gel$images$id == image_name, ]
  built <- gadget_strips(gel, strips)
  best <- NULL
  best_d <- Inf
  for (i in seq_along(strips)) {
    if (strips[[i]]$image != image_name || is_locked(strips[[i]], "lane_borders")) next
    st <- built[[i]]
    if (st$span[2] == st$span[1]) next
    fr <- strip_frame(st, image)
    uv <- image_to_frame(fr, p[1], p[2])
    if (uv$v < -fr$above || uv$v > fr$below) next
    ks <- seq(st$span[1] + 1, st$span[2])
    d <- abs(uv$u - fr$edges[ks])
    tol <- min(near, 0.3 * min(diff(fr$edges)))
    j <- which.min(d)
    if (d[j] < tol && d[j] < best_d) {
      best <- list(i = i, k = ks[j])
      best_d <- d[j]
    }
  }
  best
}

# Move divider k of strip i to the point p (image pixels): projected onto
# the line, kept between its neighbours. The strip then gets its own
# borders.
move_divider <- function(gel, strips, i, k, p) {
  image <- gel$images[gel$images$id == strips[[i]]$image, ]
  st <- gadget_strips(gel, strips)[[i]]
  fr <- strip_frame(st, image)
  t <- image_to_frame(fr, p[1], p[2])$u / fr$len
  e <- st$edges
  eps <- 2 / fr$len
  e[k] <- min(max(t, e[k - 1] + eps), e[k + 1] - eps)
  a <- st$span[1]
  b <- st$span[2]
  strips[[i]]$args$borders <- round(e[(a + 1):b], 4)
  strips
}

# Shiny ---------------------------------------------------------------------------

# The images of a membrane as a row of buttons.
gadget_css <- "
.tg-images .shiny-options-group { display: flex; flex-wrap: wrap; gap: 4px; }
.tg-images .radio-inline { margin: 0 !important; padding: 0; }
.tg-images input[type=radio] { position: absolute; opacity: 0; }
.tg-images .radio-inline > span { display: inline-block; padding: 3px 10px; border: 1px solid #ccc;
  border-radius: 4px; background: #f7f7f7; cursor: pointer; }
.tg-images input[type=radio]:checked + span { background: #337ab7; border-color: #2e6da4; color: white; }
.tg-images:not(:has(.radio-inline + .radio-inline)) { display: none; }
.tg-status { color: #666; font-size: 12px; margin-top: 8px; }
.tg-caption { flex: none; padding: 2px 0 6px; font-size: 13px; color: #333; text-align: center;
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.tg-plot { flex: 1 1 auto; min-height: 0; }
.tg-range { position: relative; }
.tg-range #auto_range { position: absolute; top: 0; right: 0; }
"

# The membranes for the list: ids as values, names as labels.
membrane_choices <- function(gel) {
  ids <- unique(gel$images$membrane_id)
  stats::setNames(ids, membrane_name(ids))
}

# The images of a membrane as numbered buttons, numbered in the order of
# the images table; the full name is the tooltip.
image_choices <- function(gel, imgs) {
  list(
    choiceNames = lapply(seq_along(imgs), function(i) shiny::tags$span(title = image_label(gel, imgs[i]), i)),
    choiceValues = imgs
  )
}

# An image's file name, with the channel for a file with several images.
image_label <- function(gel, id) {
  ref <- image_ref(gel, id)
  if (is.null(ref$channel)) ref$file else paste0(ref$file, ", channel ", ref$channel)
}

gadget_ui <- function(gel, image) {
  img <- gel$images[gel$images$id == image, ]
  ladders <- vapply(ladder_catalog, `[[`, character(1), "name")
  miniUI::miniPage(
    miniUI::gadgetTitleBar(
      "Edit workspace: place strips, mark ladders and band labels",
      right = miniUI::miniTitleBarButton("done", "Copy code", primary = TRUE)
    ),
    miniUI::miniContentPanel(
      shiny::fillRow(
        flex = c(NA, 1),
        shiny::div(
          style = "width: 240px; padding-right: 16px; overflow-y: auto; height: 100%;",
          # a membrane, then one of its images (channels, white light)
          shiny::tags$style(shiny::HTML(gadget_css)),
          shiny::selectInput("membrane", "Membrane", membrane_choices(gel),
                             selected = gel$images$membrane_id[gel$images$id == image]),
          # numbered: the file name is shown above the image
          shiny::div(class = "tg-images", rlang::exec(
            shiny::radioButtons, "image", NULL, !!!image_choices(gel, membrane_images(gel, image)),
            selected = image, inline = TRUE
          )),
          # display range of the image shown, for the gadget only
          shiny::div(
            class = "tg-range",
            shiny::sliderInput("range", "Display range", min = 0, max = img$max_value,
                               value = c(0, img$max_value), step = 1, ticks = FALSE),
            shiny::actionButton("auto_range", "Auto", class = "btn-xs")
          ),
          shiny::radioButtons("tool", "Tool", c("Line" = "line", "Ladder" = "ladder", "Band labels" = "bands"),
                              inline = TRUE),
          # the key of the selected strip, to rename it
          shiny::conditionalPanel(
            "input.tool == 'line'",
            shiny::textInput("strip_key", "Strip key", placeholder = "select a line end")
          ),
          shiny::conditionalPanel(
            "input.tool == 'ladder'",
            shiny::selectInput("ladder", "Ladder", ladders),
            shiny::selectInput("anchor", "Size of the first band you mark", NULL)
          ),
          shiny::div(class = "tg-status", shiny::textOutput("status"))
        ),
        shiny::div(
          id = "tg_wrap", style = "height: 100%; position: relative; display: flex; flex-direction: column;",
          shiny::tags$script(shiny::HTML(gadget_js)),
          shiny::tags$style("#image_plot img { -webkit-user-drag: none; user-select: none; }"),
          shiny::div(class = "tg-caption", shiny::textOutput("caption", inline = TRUE)),
          shiny::div(class = "tg-plot", shiny::plotOutput("image_plot", click = "click", height = "100%"))
        )
      )
    )
  )
}

# Strips and marks are drawn in the browser, on an SVG over the plot (crisp
# at any screen resolution): R sends their geometry ("tidygels_overlay") each
# time it changes. Dragging happens in the browser too: the plot's click
# (which Shiny sends on mousedown) tells R what was grabbed, R names it
# ("tidygels_press"), the browser moves it with the mouse, and only the point
# where the button is released goes back to R ("drag_end"). While a line is
# started, its other end follows the mouse.
#
# The plot is drawn with no margins and asp = 1, so the image is centred in
# the plot and scaled to fit; that gives the mapping from screen to image
# pixels.
gadget_js <- r"---(
(function() {
  var ns = 'http://www.w3.org/2000/svg';
  var red = '#D7263D', blue = '#1B6CA8', green = '#1E8A4C';
  // ov: what R sent; press: the current mouse press; live: what the mouse
  // moves right now ({kind, id, end, j, x, y}, in image pixels).
  var ov = null, press = null, live = null, grabbed = null;

  function arr(v) { return v == null ? [] : [].concat(v); }
  function pt(v) { return Array.isArray(v) && v.length === 2 ? v : null; }
  function image() { return document.querySelector('#image_plot img'); }
  function geom() {
    var im = image(), wrap = document.getElementById('tg_wrap');
    if (!ov || !im || !wrap) return null;
    var r = im.getBoundingClientRect(), wr = wrap.getBoundingClientRect();
    if (!r.width || !r.height) return null;
    var s = Math.min(r.width / ov.w, r.height / ov.h);
    return { r: r, s: s, left: r.left - wr.left, top: r.top - wr.top,
             ox: (r.width - ov.w * s) / 2, oy: (r.height - ov.h * s) / 2 };
  }
  function toImage(g, e) {
    return { x: (e.clientX - g.r.left - g.ox) / g.s, y: (e.clientY - g.r.top - g.oy) / g.s };
  }
  function el(svg, name, attrs) {
    var e = document.createElementNS(ns, name);
    for (var k in attrs) e.setAttribute(k, attrs[k]);
    svg.appendChild(e);
    return e;
  }
  function tool() { return $('input[name=tool]:checked').val(); }

  // Position of point p (image pixels) along a strip's line, as a fraction
  // of its length, and across it.
  function project(s, p) {
    var dx = s.to[0] - s.from[0], dy = s.to[1] - s.from[1], l2 = dx * dx + dy * dy;
    return { t: ((p.x - s.from[0]) * dx + (p.y - s.from[1]) * dy) / l2,
             v: (-(p.x - s.from[0]) * dy + (p.y - s.from[1]) * dx) / l2, len: Math.sqrt(l2) };
  }
  // A strip's edges with divider k moved to p, kept between its neighbours.
  function moveDivider(s, k, p) {
    var e = arr(s.edges).slice(), q = project(s, p), eps = 2 / q.len;
    e[k] = Math.min(Math.max(q.t, e[k - 1] + eps), e[k + 1] - eps);
    return e;
  }
  // What is under the mouse, for the cursor: a line end or a lane divider.
  function hover(g, p) {
    var near = 8 / g.s;
    var hit = null;
    arr(ov.strips).forEach(function(s) {
      ['from', 'to'].forEach(function(end) {
        if (Math.hypot(p.x - s[end][0], p.y - s[end][1]) < near) hit = 'move';
      });
      if (hit) return;
      var q = project(s, p), e = arr(s.edges);
      if (q.v < -s.above || q.v > s.below) return;
      arr(s.drag).forEach(function(k) {
        var tol = Math.min(near / q.len, 0.3 * (e[k + 1] - e[k]), 0.3 * (e[k] - e[k - 1]));
        if (Math.abs(q.t - e[k]) < tol) hit = hit || 'ew-resize';
      });
    });
    return hit;
  }

  function render() {
    var wrap = document.getElementById('tg_wrap');
    if (!wrap) return;
    var svg = wrap.querySelector('svg.tg-overlay');
    if (!svg) {
      svg = document.createElementNS(ns, 'svg');
      svg.setAttribute('class', 'tg-overlay');
      wrap.appendChild(svg);
    }
    while (svg.firstChild) svg.removeChild(svg.firstChild);
    var g = geom();
    if (!g) return;
    svg.style.cssText = 'position:absolute;pointer-events:none;overflow:visible;z-index:25;left:' + g.left +
      'px;top:' + g.top + 'px;width:' + g.r.width + 'px;height:' + g.r.height + 'px;';
    function P(x, y) { return [g.ox + x * g.s, g.oy + y * g.s]; }
    function line(a, b, attrs) {
      attrs.x1 = a[0]; attrs.y1 = a[1]; attrs.x2 = b[0]; attrs.y2 = b[1];
      return el(svg, 'line', attrs);
    }
    // a line from c out to a and to b, full strength at c, fading out
    var defs = el(svg, 'defs', {}), nfade = 0;
    function fadeEdge(c, a, b, width, opacity, dash) {
      [a, b].forEach(function(e) {
        if (Math.hypot(e[0] - c[0], e[1] - c[1]) < 0.5) return;
        var id = 'tgfade' + (nfade++);
        var gr = document.createElementNS(ns, 'linearGradient');
        gr.setAttribute('id', id);
        gr.setAttribute('gradientUnits', 'userSpaceOnUse');
        gr.setAttribute('x1', c[0]); gr.setAttribute('y1', c[1]);
        gr.setAttribute('x2', e[0]); gr.setAttribute('y2', e[1]);
        [[0, opacity], [1, 0]].forEach(function(st) {
          var stop = document.createElementNS(ns, 'stop');
          stop.setAttribute('offset', st[0]);
          stop.setAttribute('stop-color', red);
          stop.setAttribute('stop-opacity', st[1]);
          gr.appendChild(stop);
        });
        defs.appendChild(gr);
        var attrs = { stroke: 'url(#' + id + ')', 'stroke-width': width };
        if (dash) attrs['stroke-dasharray'] = dash;
        line(c, e, attrs);
      });
    }

    var strips = arr(ov.strips).map(function(s) {
      var c = $.extend({}, s);
      if (live && live.kind === 'strip' && live.id === s.id) c[live.end] = [live.x, live.y];
      if (live && live.kind === 'divider' && live.id === s.id) c.edges = moveDivider(s, live.k, live);
      return c;
    });
    // strips on other images of the membrane: faint, not editable
    arr(ov.ghosts).forEach(function(s) {
      var dx = s.to[0] - s.from[0], dy = s.to[1] - s.from[1];
      if (!dx && !dy) return;
      function at(t, v) { return P(s.from[0] + t * dx - v * dy, s.from[1] + t * dy + v * dx); }
      var edges = arr(s.edges), t0 = edges[0], t1 = edges[edges.length - 1];
      var box = [at(t0, -s.above), at(t1, -s.above), at(t1, s.below), at(t0, s.below)];
      [t0, t1].forEach(function(t) { fadeEdge(at(t, 0), at(t, -s.above), at(t, s.below), 1, 0.45); });
      line(at(t0, 0), at(t1, 0), { stroke: red, 'stroke-width': 1, 'stroke-opacity': 0.45, 'stroke-dasharray': '4 3' });
      if (s.label) {
        var ang = Math.atan2(dy, dx) * 180 / Math.PI;
        var txt = el(svg, 'text', { x: 0, y: -5, fill: red, 'fill-opacity': 0.55, 'font-size': 11,
                                    'font-family': 'sans-serif',
                                    transform: 'translate(' + box[0][0] + ',' + box[0][1] + ') rotate(' + ang + ')' });
        txt.textContent = s.label;
      }
    });
    var pending = pt(ov.pending);
    if (live && live.kind === 'new' && pending && ov.template && ov.template.edges) {
      strips.push($.extend({}, ov.template, { from: pending, to: [live.x, live.y], label: '', sel: 'to', fresh: true }));
    }
    strips.forEach(function(s) {
      var dx = s.to[0] - s.from[0], dy = s.to[1] - s.from[1];
      if (!dx && !dy) return;
      // t along the line, v across it (both as fractions of its length)
      function at(t, v) { return P(s.from[0] + t * dx - v * dy, s.from[1] + t * dy + v * dx); }
      var edges = arr(s.edges), t0 = edges[0], t1 = edges[edges.length - 1];
      var box = [at(t0, -s.above), at(t1, -s.above), at(t1, s.below), at(t0, s.below)];
      // no top or bottom edge: the height is decided in the script, so the
      // side edges and dividers fade out upward and downward
      [t0, t1].forEach(function(t) { fadeEdge(at(t, 0), at(t, -s.above), at(t, s.below), 1.5, 1); });
      // lane dividers across the box: the ones that can be dragged solid,
      // those outside the line dotted
      var drag = arr(s.drag);
      edges.forEach(function(t, k) {
        if (k === 0 || k === edges.length - 1) return;
        var on = live && live.kind === 'divider' && live.id === s.id && live.k === k;
        var dash = drag.indexOf(k) >= 0 || t === 0 || t === 1 ? 'none' : '2 3';
        fadeEdge(at(t, 0), at(t, -s.above), at(t, s.below), on ? 2 : 1, drag.indexOf(k) >= 0 ? 0.9 : 0.5, dash);
      });
      arr(s.hidden).forEach(function(t) {
        var c = at(t, 0), d = 5;
        line([c[0] - d, c[1] - d], [c[0] + d, c[1] + d], { stroke: '#555', 'stroke-width': 2 });
        line([c[0] - d, c[1] + d], [c[0] + d, c[1] - d], { stroke: '#555', 'stroke-width': 2 });
      });
      var a = P(s.from[0], s.from[1]), b = P(s.to[0], s.to[1]);
      // a line set in add_strip(): shown, but without handles
      line(a, b, { stroke: red, 'stroke-width': 1.5, 'stroke-dasharray': '6 4',
                   'stroke-opacity': s.locked ? 0.5 : 1 });
      if (!s.locked) [['from', a], ['to', b]].forEach(function(q) {
        var on = s.sel === q[0];
        el(svg, 'circle', { cx: q[1][0], cy: q[1][1], r: on ? 6 : 5, fill: on ? red : 'white',
                            stroke: red, 'stroke-width': 1.5 });
      });
      if (s.label) {
        var ang = Math.atan2(dy, dx) * 180 / Math.PI;
        var txt = el(svg, 'text', { x: 0, y: -5, fill: red, 'fill-opacity': s.locked ? 0.6 : 1,
                                    'font-size': 12, 'font-family': 'sans-serif',
                                    transform: 'translate(' + box[0][0] + ',' + box[0][1] + ') rotate(' + ang + ')' });
        txt.textContent = s.label;
      }
    });
    if (pending && !(live && live.kind === 'new')) {
      var q = P(pending[0], pending[1]);
      el(svg, 'circle', { cx: q[0], cy: q[1], r: 6, fill: red, stroke: red, 'stroke-width': 1.5 });
    }

    arr(ov.marks).forEach(function(m) {
      var x = m.x, y = m.y;
      if (live && live.kind === 'mark' && live.id === m.id && live.j === m.j) { x = live.x; y = live.y; }
      var c = P(x, y), d = 8, mb = m.other ? '#7FA9CC' : blue;
      [['white', 5], [mb, 2]].forEach(function(st) {
        line([c[0] - d, c[1]], [c[0] + d, c[1]], { stroke: st[0], 'stroke-width': st[1] });
        line([c[0], c[1] - d], [c[0], c[1] + d], { stroke: st[0], 'stroke-width': st[1] });
      });
      if (m.sel) el(svg, 'circle', { cx: c[0], cy: c[1], r: 12, fill: 'none', stroke: mb, 'stroke-width': 2 });
      var txt = el(svg, 'text', { x: c[0] + 14, y: c[1], fill: mb, 'font-size': 13, 'font-weight': 'bold',
                                  'font-family': 'sans-serif', 'dominant-baseline': 'central',
                                  stroke: 'white', 'stroke-width': 3, 'paint-order': 'stroke',
                                  'stroke-linejoin': 'round' });
      txt.textContent = m.label;
    });

    // band marks: a plain arrow pointing left at the band
    arr(ov.bands).forEach(function(m) {
      var x = m.x, y = m.y;
      if (live && live.kind === 'band' && live.id === m.id && live.j === m.j) { x = live.x; y = live.y; }
      var c = P(x, y);
      [['white', 5], [green, 2]].forEach(function(st) {
        line([c[0], c[1]], [c[0] + 18, c[1]], { stroke: st[0], 'stroke-width': st[1] });
      });
      el(svg, 'polygon', { points: [c[0], c[1], c[0] + 8, c[1] - 5, c[0] + 8, c[1] + 5].join(','),
                           fill: green, stroke: 'white', 'stroke-width': 1 });
      if (m.sel) el(svg, 'circle', { cx: c[0], cy: c[1], r: 12, fill: 'none', stroke: green, 'stroke-width': 2 });
    });
  }

  $(document).on('shiny:connected', function() {
    Shiny.addCustomMessageHandler('tidygels_overlay', function(m) {
      ov = m;
      // keep what is being dragged until it is let go
      if (!press) live = null;
      render();
    });
    Shiny.addCustomMessageHandler('tidygels_focus_key', function(m) {
      var f = document.getElementById('strip_key');
      if (!f) return;
      f.value = m.value;
      f.focus();
      f.dataset.orig = m.value;
      f.select();
    });
    Shiny.addCustomMessageHandler('tidygels_press', function(m) {
      grabbed = m;
      if (press && press.moved && press.last) follow(press.last);
    });
  });
  // the image is drawn again when the image, its display range or the size changes
  $(document).on('shiny:value', function(e) { if (e.name === 'image_plot') setTimeout(render, 0); });
  $(window).on('resize', render);

  function follow(e) {
    var g = geom();
    if (!g || !grabbed) return;
    var p = toImage(g, e);
    live = { kind: grabbed.kind, id: grabbed.id, end: grabbed.end, j: grabbed.j, k: grabbed.k - 1, x: p.x, y: p.y };
    render();
  }

  // The key field: the key it started with is kept; leaving it (Enter, a
  // click elsewhere) commits the new one, unless Esc reverted it.
  $(document).on('focus', '#strip_key', function() {
    this.dataset.orig = this.value;
    this.dataset.revert = '';
  });
  $(document).on('blur', '#strip_key', function() {
    var from = this.dataset.orig || '';
    if (this.dataset.revert !== '1' && this.value !== from) {
      Shiny.setInputValue('strip_key_commit', { from: from, to: this.value, t: Date.now() }, { priority: 'event' });
    }
    this.dataset.revert = '';
  });

  // Caught before miniUI, which would take Esc as Cancel and lose the work.
  document.addEventListener('keydown', function(e) {
    var t = e.target, tag = (t.tagName || '').toLowerCase();
    // Enter in the key field commits the key, Esc reverts it (and would
    // otherwise cancel the gadget); both leave the field
    if (t.id === 'strip_key' && (e.key === 'Enter' || e.key === 'Escape')) {
      e.preventDefault();
      e.stopImmediatePropagation();
      if (e.key === 'Escape') { t.value = t.dataset.orig || ''; t.dataset.revert = '1'; }
      t.blur();
      return;
    }
    if (tag === 'input' && t.type !== 'radio' && t.type !== 'checkbox' || tag === 'textarea' || tag === 'select' ||
        t.isContentEditable) return;
    // 1 to 9 show the images of the membrane, by their number
    if (/^[1-9]$/.test(e.key) && !e.metaKey && !e.ctrlKey && !e.altKey) {
      var r = $('.tg-images input[type=radio]').get(+e.key - 1);
      if (r) { e.preventDefault(); r.click(); }
      return;
    }
    var keys = ['Backspace', 'Delete', 'Escape', 'ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 's', 'S'];
    if (keys.indexOf(e.key) < 0 || e.metaKey || e.ctrlKey || e.altKey) return;
    // arrows would also switch the image buttons or scroll the page
    e.preventDefault();
    e.stopImmediatePropagation();
    Shiny.setInputValue('key', { key: e.key, shift: e.shiftKey, t: Date.now() }, { priority: 'event' });
  }, true);

  $(document).on('mousedown', '#image_plot img', function(e) {
    if (e.button !== 0) return;
    e.preventDefault();
    // keys go to the image, not to the last button clicked
    if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
    press = { x0: e.clientX, y0: e.clientY, moved: false, last: null };
    grabbed = null;
  });
  $(document).on('mousemove', function(e) {
    if (press) {
      press.last = { clientX: e.clientX, clientY: e.clientY };
      if (!press.moved && Math.hypot(e.clientX - press.x0, e.clientY - press.y0) < 4) return;
      press.moved = true;
      follow(press.last);
    } else if (ov && !pt(ov.pending) && tool() === 'line') {
      var g0 = geom(), im = image();
      if (g0 && im) im.style.cursor = hover(g0, toImage(g0, e)) || 'crosshair';
    } else if (ov && pt(ov.pending) && tool() === 'line') {
      // a started line follows the mouse until its second click
      var g = geom();
      if (!g) return;
      var inside = e.clientX >= g.r.left && e.clientX <= g.r.right && e.clientY >= g.r.top && e.clientY <= g.r.bottom;
      var p = toImage(g, e);
      live = inside ? { kind: 'new', x: p.x, y: p.y } : null;
      render();
    } else {
      var im2 = image();
      if (im2) im2.style.cursor = 'crosshair';
    }
  });
  $(document).on('mouseup', function(e) {
    if (!press) return;
    var p = press, g = geom();
    press = null;
    if (!p.moved || !g || !grabbed) { live = null; render(); return; }
    var q = toImage(g, e);
    Shiny.setInputValue('drag_end', { x: q.x, y: q.y, t: Date.now() }, { priority: 'event' });
  });
})();
)---"

gadget_server <- function(gel, name = "my_workspace", existing = NULL, object = "gel") {
  function(input, output, session) {
    init <- gadget_state(gel)
    state <- shiny::reactiveValues(
      strips = init$strips, ladders = init$ladders, bands = init$bands, sel = NULL, pending = NULL,
      # the point grabbed with the current mouse press
      press = NULL,
      # the strip whose key the field shows and renames: the one selected,
      # or the one just drawn; focus_key puts the cursor in the field
      key_strip = NULL, focus_key = FALSE
    )

    # anchor to select once the anchor choices of a ladder are updated
    next_anchor <- shiny::reactiveVal(NULL)
    shiny::observeEvent(input$ladder, {
      sizes <- find_ladder(input$ladder)$sizes
      a <- next_anchor()
      selected <- if (!is.null(a) && a %in% sizes) a else if (isTRUE(as.numeric(input$anchor) %in% sizes)) input$anchor else sizes[1]
      next_anchor(NULL)
      shiny::updateSelectInput(session, "anchor", choices = sizes, selected = selected)
    })
    # switching the membrane shows the image of it seen last, or its first
    last_image <- new.env(parent = emptyenv())
    shiny::observeEvent(input$membrane, {
      imgs <- gel$images$id[gel$images$membrane_id == input$membrane]
      selected <- if (isTRUE(input$image %in% imgs)) input$image else last_image[[input$membrane]] %||% imgs[1]
      rlang::exec(shiny::updateRadioButtons, session, "image", !!!image_choices(gel, imgs),
                  selected = selected, inline = TRUE)
    })
    shiny::observeEvent(input$image, {
      last_image[[gel$images$membrane_id[gel$images$id == input$image]]] <- input$image
      gadget_memory$image <- input$image
    })

    # The key of the selected or just drawn strip, shown and renamed in the
    # field. After a line is drawn, the browser fills the field itself, puts
    # the cursor there and selects the text, so typing replaces the default.
    shiny::observeEvent(list(state$key_strip, state$strips, state$focus_key), {
      i <- state$key_strip
      key <- if (!is.null(i) && i <= length(state$strips)) state$strips[[i]]$name else ""
      if (isTRUE(state$focus_key)) {
        state$focus_key <- FALSE
        session$sendCustomMessage("tidygels_focus_key", list(value = key))
      } else if (!identical(shiny::isolate(input$strip_key), key)) {
        shiny::updateTextInput(session, "strip_key", value = key)
      }
    })
    # A key is committed with Enter or by leaving the field (Esc reverts it in
    # the browser). The browser sends the key the field started with, so the
    # rename reaches its strip whatever the click that left the field does.
    shiny::observeEvent(input$strip_key_commit, {
      cm <- input$strip_key_commit
      key <- trimws(cm$to %||% "")
      names <- vapply(state$strips, `[[`, character(1), "name")
      i <- match(cm$from, names)
      if (is.na(i) || identical(key, cm$from)) return()
      if (!nzchar(key) || key %in% names) {
        if (nzchar(key)) gadget_notify(paste0("A strip is already called \"", key, "\"; keys are unique."))
        # show the key again, if the field still shows this strip
        if (identical(state$key_strip, i)) shiny::updateTextInput(session, "strip_key", value = cm$from)
        return()
      }
      strips <- state$strips
      strips[[i]]$name <- key
      state$strips <- strips
    })
    shiny::observeEvent(list(input$image, input$tool), {
      state$sel <- NULL
      state$pending <- NULL
    })
    syncing <- new.env(parent = emptyenv())
    # show the ladder of the image, or of its membrane, if it has one
    shiny::observeEvent(input$image, {
      k <- ladder_index()
      if (is.na(k)) {
        m_id <- gel$images$membrane_id[gel$images$id == input$image]
        k <- which(vapply(state$ladders, function(l) identical(ladder_membrane(gel, l), m_id), logical(1)))[1]
      }
      if (is.na(k)) return()
      l <- state$ladders[[k]]
      if (is.null(l$ladder)) return()
      anchor <- l$anchor %||% l$sizes[1]
      if (identical(input$ladder, l$ladder) && identical(as.numeric(input$anchor), anchor)) return()
      # these changes come from here, not from the user: don't apply them
      syncing$target <- list(ladder = l$ladder, anchor = anchor)
      if (identical(input$ladder, l$ladder)) {
        shiny::updateSelectInput(session, "anchor", selected = anchor)
      } else {
        next_anchor(anchor)
        shiny::updateSelectInput(session, "ladder", selected = l$ladder)
      }
    })

    # Display range per image: each image keeps its own. Switching images
    # moves the slider to that image's range; those slider changes come
    # from here and are not stored again.
    ranges <- shiny::reactiveValues()
    range_sync <- new.env(parent = emptyenv())
    pixels <- shiny::reactive(gadget_pixels(image_info()))
    shiny::observeEvent(input$image, {
      im <- image_info()
      r <- ranges[[input$image]] %||% c(0, im$max_value)
      if (length(input$range) == 2 && all(abs(input$range - r) < 0.5)) {
        range_sync$target <- NULL
      } else {
        range_sync$target <- r
      }
      shiny::updateSliderInput(session, "range", min = 0, max = im$max_value, value = r)
    })
    range_input <- shiny::debounce(shiny::reactive(input$range), 150)
    shiny::observeEvent(range_input(), {
      r <- range_input()
      target <- range_sync$target
      if (!is.null(target)) {
        if (all(abs(r - target) < 0.5)) range_sync$target <- NULL
        return()
      }
      ranges[[shiny::isolate(input$image)]] <- r
    })
    shiny::observeEvent(input$auto_range, {
      r <- auto_range(pixels())
      range_sync$target <- NULL
      shiny::updateSliderInput(session, "range", value = r)
    })
    raster <- shiny::reactive({
      gadget_raster(image_info(), ranges[[input$image]], pixels())
    })

    # the file name of the image shown, above it
    output$caption <- shiny::renderText({
      shiny::req(input$image)
      image_label(gel, input$image)
    })

    output$image_plot <- shiny::renderPlot({
      shiny::req(input$image)
      gadget_plot(image_info(), raster())
    })

    send_overlay <- function() {
      session$sendCustomMessage("tidygels_overlay", gadget_overlay(
        gel, list(strips = state$strips, ladders = state$ladders, bands = state$bands), input$image,
        state$sel, state$pending, NULL
      ))
    }
    shiny::observe({
      shiny::req(input$image)
      send_overlay()
    })

    output$status <- shiny::renderText({
      sel <- state$sel
      if (!is.null(state$pending)) {
        "Click the last band. Esc cancels."
      } else if (!is.null(sel) && sel$type == "strip") {
        "Line end selected: click where it goes, or nudge it with the arrow keys. Backspace deletes the line, Esc deselects."
      } else if (!is.null(sel) && sel$type == "mark") {
        l <- state$ladders[[sel$i]]
        if (is.null(l$anchor)) {
          "Mark selected: arrow keys nudge it, Backspace deletes it."
        } else {
          "Mark selected: arrow keys nudge it, S skips a band, Shift+S undoes, Backspace deletes it."
        }
      } else if (!is.null(sel) && sel$type == "band") {
        "Band mark selected: arrow keys nudge it, Backspace deletes it."
      } else if (identical(input$tool, "ladder")) {
        "Click the ladder bands from top to bottom. Click a mark to select it."
      } else if (identical(input$tool, "bands")) {
        "Click on each band that gets a label. The texts come from add_strip(bands = ), top to bottom."
      } else {
        "Click or drag from the outer edge of the first band to the last. Drag line ends and lane dividers to fit."
      }
    })

    image_info <- function() gel$images[gel$images$id == input$image, ]
    ladder_index <- function() {
      which(vapply(state$ladders, function(l) identical(l$image, input$image), logical(1)))[1]
    }

    # a new line from the pending point to p
    add_line <- function(p) {
      im <- image_info()
      q <- state$pending
      state$pending <- NULL
      if (sqrt(((q[1] - p[1]) * im$width)^2 + ((q[2] - p[2]) * im$height)^2) < 1) return()
      args <- list()
      name <- unique_name(state$strips, input$image, gel)
      state$strips <- c(state$strips, list(list(
        name = name, image = input$image, from = q, to = p, args = args
      )))
      state$key_strip <- length(state$strips)
      state$focus_key <- TRUE
    }

    # Moves end `end` of strip i to p, unless the line would shrink to
    # (almost) a point: its ends must be farther apart than "near" (1.5 %
    # of the image width).
    move_end <- function(i, end, p) {
      im <- image_info()
      other <- state$strips[[i]][[setdiff(c("from", "to"), end)]]
      if (sqrt(((other[1] - p[1]) * im$width)^2 + ((other[2] - p[2]) * im$height)^2) < 0.015 * im$width) {
        gadget_notify("The ends of a line can't be moved onto each other.")
        return(invisible(FALSE))
      }
      strips <- state$strips
      strips[[i]][[end]] <- p
      state$strips <- strips
      invisible(TRUE)
    }

    # Dragging: a press on a point grabs it, and it follows the mouse (drawn
    # in the browser) until the button is released. A press on empty space
    # starts a line, which a drag finishes where the button is released (a
    # second click works too).
    grab <- function(pr) {
      state$press <- pr
      session$sendCustomMessage("tidygels_press", list(
        kind = pr$type, id = pr$i %||% 0, end = pr$end %||% "", j = pr$j %||% 0, k = pr$k %||% 0
      ))
    }

    shiny::observeEvent(input$drag_end, {
      pr <- state$press
      state$press <- NULL
      if (is.null(pr)) return(send_overlay())
      im <- image_info()
      p <- pmin(pmax(c(input$drag_end$x / im$width, input$drag_end$y / im$height), 0), 1)
      if (pr$type == "strip") {
        move_end(pr$i, pr$end, p)
      } else if (pr$type == "divider") {
        state$strips <- move_divider(gel, state$strips, pr$i, pr$k,
                                     c(input$drag_end$x, input$drag_end$y))
      } else if (pr$type == "mark") {
        ladders <- state$ladders
        ladders[[pr$i]]$x[pr$j] <- p[1]
        ladders[[pr$i]]$y[pr$j] <- p[2]
        ladders[[pr$i]] <- check_gadget_ladder(sort_ladder(ladders[[pr$i]]))
        state$ladders <- ladders
      } else if (pr$type == "band") {
        bands <- state$bands
        bands[[pr$i]]$x[pr$j] <- p[1]
        bands[[pr$i]]$y[pr$j] <- p[2]
        bands[[pr$i]] <- sort_bands(bands[[pr$i]])
        state$bands <- bands
      } else if (pr$type == "new" && !is.null(state$pending)) {
        add_line(p)
      }
      state$sel <- NULL
      # the browser keeps showing the drag until it hears back
      send_overlay()
    })

    shiny::observeEvent(input$click, {
      im <- image_info()
      p <- c(input$click$x / im$width, input$click$y / im$height)
      if (any(p < 0 | p > 1)) return()
      # distance in image pixels; "near" is 1.5 % of the image width
      near <- 0.015 * im$width
      dist <- function(q) sqrt(((q[1] - p[1]) * im$width)^2 + ((q[2] - p[2]) * im$height)^2)
      state$key_strip <- NULL
      if (input$tool == "line") {
        # a started line: this click ends it
        if (!is.null(state$pending)) {
          add_line(p)
          return()
        }
        sel <- state$sel
        if (!is.null(sel) && sel$type != "strip") sel <- NULL
        # a press on a line end selects it (and can drag it), also while
        # another end is selected; the selected end wins where ends are close
        hit <- NULL
        if (!is.null(sel) && dist(state$strips[[sel$i]][[sel$end]]) < near) hit <- sel
        for (i in seq_along(state$strips)) {
          if (!is.null(hit)) break
          s <- state$strips[[i]]
          if (s$image != input$image || is_locked(s, "line")) next
          for (end in c("from", "to")) {
            if (dist(s[[end]]) < near) {
              hit <- list(type = "strip", i = i, end = end)
              break
            }
          }
        }
        if (!is.null(hit)) {
          state$sel <- hit
          state$key_strip <- hit$i
          grab(hit)
          return()
        }
        div <- find_divider(gel, state$strips, input$image, p * c(im$width, im$height), near)
        if (!is.null(div)) {
          state$sel <- NULL
          grab(list(type = "divider", i = div$i, k = div$k))
          return()
        }
        # a click on empty space moves the selected end there
        if (!is.null(sel)) {
          move_end(sel$i, sel$end, p)
          state$sel <- NULL
          return()
        }
        state$pending <- p
        grab(list(type = "new"))
      } else if (input$tool == "bands") {
        bands <- state$bands
        k <- which(vapply(bands, function(b) identical(b$image, input$image), logical(1)))[1]
        if (!is.na(k)) {
          b <- bands[[k]]
          for (j in seq_along(b$y)) {
            if (dist(c(b$x[j], b$y[j])) < near) {
              state$sel <- list(type = "band", i = k, j = j)
              grab(list(type = "band", i = k, j = j))
              return()
            }
          }
        } else {
          bands <- c(bands, list(list(image = input$image, x = numeric(), y = numeric())))
          k <- length(bands)
        }
        bands[[k]]$x <- c(bands[[k]]$x, p[1])
        bands[[k]]$y <- c(bands[[k]]$y, p[2])
        bands[[k]] <- sort_bands(bands[[k]])
        state$bands <- bands
        state$sel <- NULL
      } else {
        k <- ladder_index()
        ladders <- state$ladders
        # marks of all images of the membrane can be picked and dragged
        m_id <- gel$images$membrane_id[gel$images$id == input$image]
        for (i in seq_along(ladders)) {
          l <- ladders[[i]]
          if (!identical(ladder_membrane(gel, l), m_id)) next
          for (j in seq_along(l$y)) {
            if (dist(c(l$x[j], l$y[j])) < near) {
              state$sel <- list(type = "mark", i = i, j = j)
              grab(list(type = "mark", i = i, j = j))
              return()
            }
          }
        }
        if (is.na(k)) {
          ladders <- c(ladders, list(list(
            image = input$image, x = numeric(), y = numeric(), sizes = NULL,
            ladder = input$ladder, anchor = as.numeric(input$anchor), skip = numeric(), args = list()
          )))
          k <- length(ladders)
        }
        l <- ladders[[k]]
        l$x <- c(l$x, p[1])
        l$y <- c(l$y, p[2])
        l$skip <- c(l$skip, 0)
        if (is.null(l$anchor)) l$sizes <- c(l$sizes, NA)
        ladders[[k]] <- check_gadget_ladder(sort_ladder(l))
        state$ladders <- ladders
        state$sel <- NULL
      }
    })

    change_mark <- function(f) {
      sel <- state$sel
      if (is.null(sel) || sel$type != "mark") return()
      ladders <- state$ladders
      ladders[[sel$i]] <- f(ladders[[sel$i]], sel$j)
      state$ladders <- ladders
    }

    # Keys (sent by the browser unless an input has the focus): Backspace and
    # Delete delete the selected line or mark, Esc cancels, the arrow keys
    # nudge the selected point by a pixel, S and Shift+S skip a band.
    shiny::observeEvent(input$key, {
      key <- input$key$key
      sel <- state$sel
      im <- image_info()
      if (key == "Escape") {
        state$sel <- NULL
        state$pending <- NULL
        state$key_strip <- NULL
      } else if (key %in% c("Backspace", "Delete") && !is.null(sel)) {
        if (sel$type == "strip") {
          state$strips <- state$strips[-sel$i]
          state$key_strip <- NULL
        } else if (sel$type == "band") {
          bands <- state$bands
          bands[[sel$i]]$x <- bands[[sel$i]]$x[-sel$j]
          bands[[sel$i]]$y <- bands[[sel$i]]$y[-sel$j]
          state$bands <- bands
        } else {
          change_mark(function(l, j) {
            l$x <- l$x[-j]
            l$y <- l$y[-j]
            l$skip <- l$skip[-j]
            if (is.null(l$anchor)) l$sizes <- l$sizes[-j]
            l
          })
        }
        state$sel <- NULL
      } else if (key %in% c("ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown") && !is.null(sel)) {
        d <- switch(key, ArrowLeft = c(-1, 0), ArrowRight = c(1, 0), ArrowUp = c(0, -1), ArrowDown = c(0, 1))
        d <- d / c(im$width, im$height)
        if (sel$type == "strip") {
          move_end(sel$i, sel$end, pmin(pmax(state$strips[[sel$i]][[sel$end]] + d, 0), 1))
        } else if (sel$type == "band") {
          bands <- state$bands
          b <- bands[[sel$i]]
          b$x[sel$j] <- min(max(b$x[sel$j] + d[1], 0), 1)
          b$y[sel$j] <- min(max(b$y[sel$j] + d[2], 0), 1)
          j <- match(sel$j, order(b$y))
          bands[[sel$i]] <- sort_bands(b)
          state$bands <- bands
          state$sel$j <- j
        } else {
          ladders <- state$ladders
          l <- ladders[[sel$i]]
          l$x[sel$j] <- min(max(l$x[sel$j] + d[1], 0), 1)
          l$y[sel$j] <- min(max(l$y[sel$j] + d[2], 0), 1)
          # the selection follows the mark if it changes places
          j <- match(sel$j, order(l$y))
          ladders[[sel$i]] <- sort_ladder(l)
          state$ladders <- ladders
          state$sel$j <- j
        }
      } else if (tolower(key) == "s" && !is.null(sel) && sel$type == "mark") {
        if (isTRUE(input$key$shift)) {
          change_mark(function(l, j) {
            if (j > 1 || !is.null(l$anchor)) l$skip[j] <- max(0, l$skip[j] - 1)
            l
          })
        } else {
          change_mark(function(l, j) {
            l$skip[j] <- l$skip[j] + 1
            check_gadget_ladder(l)
          })
        }
      }
    })

    # A new ladder or first band applies to the marks of the image shown.
    shiny::observeEvent(list(input$ladder, input$anchor), {
      anchor <- suppressWarnings(as.numeric(input$anchor))
      target <- syncing$target
      if (!is.null(target)) {
        if (identical(input$ladder, target$ladder) && identical(anchor, target$anchor)) syncing$target <- NULL
        return()
      }
      k <- ladder_index()
      if (is.na(k) || length(anchor) != 1 || !anchor %in% find_ladder(input$ladder)$sizes) return()
      l <- state$ladders[[k]]
      if (identical(l$ladder, input$ladder) && identical(l$anchor, anchor)) return()
      ladders <- state$ladders
      ladders[[k]]$ladder <- input$ladder
      ladders[[k]]$anchor <- anchor
      ladders[[k]]$skip <- ladders[[k]]$skip %||% rep(0, length(l$y))
      ladders[[k]] <- check_gadget_ladder(ladders[[k]])
      state$ladders <- ladders
    }, ignoreInit = TRUE)

    shiny::observeEvent(input$done, {
      result <- list(strips = state$strips, ladders = state$ladders, bands = state$bands)
      shiny::stopApp(gadget_done(gel, result, name, existing, object))
    })
    shiny::observeEvent(input$cancel, {
      code <- new_workspace_code(NULL, name)
      print(code)
      shiny::stopApp(code)
    })
  }
}

sort_bands <- function(b) {
  o <- order(b$y)
  b$x <- b$x[o]
  b$y <- b$y[o]
  b
}

gadget_notify <- function(msg) {
  if (requireNamespace("shiny", quietly = TRUE) && !is.null(shiny::getDefaultReactiveDomain())) {
    try(shiny::showNotification(msg, type = "warning"), silent = TRUE)
  }
  invisible()
}

# Marks past the last band of the ladder get no size; tell the user.
check_gadget_ladder <- function(l) {
  sizes <- ladder_sizes(l)
  if (!is.null(l$anchor) && anyNA(sizes) && requireNamespace("shiny", quietly = TRUE) &&
    !is.null(shiny::getDefaultReactiveDomain())) {
    shiny::showNotification("Some marks run past the last band of the ladder.", type = "warning")
  }
  l
}
