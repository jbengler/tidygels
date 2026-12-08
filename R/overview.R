#' Save or view the uncropped gels
#'
#' Saves an overview of the original images, as journals request it with
#' the source data of a blot: every original image that strips or ladders
#' were taken from, uncropped, with the crop box of every strip marked and
#' labelled with its key. Images are shown with their full range (unchanged
#' values), in the same orientation as in the figure. The ladder sizes of
#' the membrane, including those marked on its other images (lighter, for
#' example on a white-light image), are given as ticks in the margin left of
#' the image, at the height of their band, so the image itself shows the
#' marker bands unobscured. Lanes left out with [remove_lanes()]
#' are marked with a cross. When lanes are shown in another order
#' ([reorder_lanes()]), each lane of a crop box is numbered by its position
#' in the figure.
#'
#' `view_uncropped_gels()` draws the same overview in the plot window,
#' without saving it, to check it before saving.
#'
#' @param gel A [tidygel()].
#' @param filename File to save to; the format follows from the extension
#'   (`pdf`, `png`, `tiff`, `jpg` or `svg`).
#' @param images File names of the images to show (`"scan.tif:red"` for a
#'   channel of a file with several). By default all images that strips or
#'   ladders refer to.
#' @param width Width of the overview in mm.
#' @param ncol Number of columns. By default as square an arrangement as
#'   possible.
#' @param dpi Resolution of bitmap formats.
#'
#' @returns `save_uncropped_gels()`: `gel`, visibly, so that it is drawn
#'   after saving and can be piped on. `view_uncropped_gels()`: `gel`,
#'   invisibly (the overview is drawn already).
#' @examples
#' \dontrun{
#' gel |> view_uncropped_gels()
#' gel |> save_uncropped_gels("fig2b_uncropped.pdf")
#' }
#' @export
save_uncropped_gels <- function(gel, filename, images = NULL, width = 180, ncol = NULL, dpi = 300) {
  check_tidygel(gel)
  gt <- overview_gtable(gel, images, width, ncol)
  save_gtable(gt, filename, dpi)
  cli::cli_inform("Saved the uncropped gels to {.file {filename}}.")
  gel
}

#' @rdname save_uncropped_gels
#' @export
view_uncropped_gels <- function(gel, images = NULL, width = 180, ncol = NULL) {
  check_tidygel(gel)
  draw_fixed(overview_gtable(gel, images, width, ncol))
  invisible(gel)
}

used_images <- function(gel) {
  unique(c(
    vapply(gel$strips, `[[`, character(1), "image"),
    vapply(gel$ladders, `[[`, character(1), "image")
  ))
}

overview_gtable <- function(gel, images, width, ncol, call = rlang::caller_env()) {
  images <- images %||% used_images(gel)
  if (length(images) == 0) {
    cli::cli_abort("The gel has no strips or ladders yet.", call = call)
  }
  unknown <- setdiff(images, gel$images$id)
  if (length(unknown) > 0) {
    cli::cli_abort("Unknown image{?s}: {.val {unknown}}.", call = call)
  }
  n <- length(images)
  ncol <- ncol %||% ceiling(sqrt(n))
  nrow <- ceiling(n / ncol)
  fs <- gel_style(gel)$fontsize
  gap <- 3
  title_h <- fs * pt_to_mm * 1.6
  pw <- (width - gap * (ncol - 1)) / ncol
  # a margin left of each image for the ladder sizes, the same for all
  sizes <- unlist(lapply(gel$ladders, `[[`, "sizes"))
  sizes <- sizes[!is.na(sizes)]
  unit <- ladder_unit(gel)
  tick <- 1
  margin <- if (length(sizes) > 0) max(text_mm(c(format_size(sizes), unit), fs * 0.8)) + tick + 0.8 else 0
  iw <- pw - margin
  rows <- split(seq_len(n), ceiling(seq_len(n) / ncol))
  row_h <- vapply(rows, function(idx) {
    max(vapply(images[idx], function(nm) {
      im <- gel$images[gel$images$id == nm, ]
      iw * im$height / im$width
    }, numeric(1)))
  }, numeric(1))
  heights <- as.vector(rbind(title_h, row_h, gap))
  heights <- heights[-length(heights)]
  gt <- gtable::gtable(
    widths = grid::unit(as.vector(rbind(rep(pw, ncol), gap))[-2 * ncol], "mm"),
    heights = grid::unit(heights, "mm"),
    name = "tidygel_overview"
  )
  for (i in seq_len(n)) {
    r <- ceiling(i / ncol)
    c <- (i - 1) %% ncol + 1
    im <- gel$images[gel$images$id == images[i], ]
    # the title over the image, the unit of the ladder sizes over the margin
    title <- grid::gList(
      grid::textGrob(
        paste0(im$id, "  (membrane ", membrane_name(im$membrane_id), ")"),
        x = grid::unit(margin, "mm"), hjust = 0, y = grid::unit(0.8, "mm"), vjust = 0,
        gp = grid::gpar(fontsize = fs)
      ),
      if (nrow(margin_marks(gel, im)) > 0) {
        grid::textGrob(
          unit, x = grid::unit(margin - tick - 0.4, "mm"), hjust = 1, y = grid::unit(0.8, "mm"), vjust = 0,
          gp = grid::gpar(fontsize = fs * 0.8)
        )
      }
    )
    gt <- gtable::gtable_add_grob(gt, grid::gTree(children = title), t = 3 * r - 2, l = 2 * c - 1,
                                  clip = "off", name = paste0("title-", i))
    h <- iw * im$height / im$width
    panel <- grid::gTree(
      children = image_overview_grobs(gel, im, fs, tick),
      vp = grid::viewport(x = grid::unit(margin, "mm"), y = 1, just = c("left", "top"),
                          width = grid::unit(iw, "mm"), height = grid::unit(h, "mm"))
    )
    gt <- gtable::gtable_add_grob(gt, panel, t = 3 * r - 1, l = 2 * c - 1, clip = "off",
                                  name = paste0("image-", i))
  }
  gt
}

# One image with its crop boxes and ladder marks, in npc, at full
# resolution.
image_overview_grobs <- function(gel, image, fs, tick = 1) {
  m <- image_pixels(image)
  bg <- stats::median(m)
  g <- m / image$max_value
  g[g > 1] <- 1
  if (bg < image$max_value / 2) g <- 1 - g
  W <- image$width
  H <- image$height
  npc_x <- function(x) x / W
  npc_y <- function(y) 1 - y / H
  out <- list(
    grid::rasterGrob(grDevices::as.raster(g), width = 1, height = 1, interpolate = FALSE),
    grid::rectGrob(gp = grid::gpar(fill = NA, col = "grey60", lwd = 0.5))
  )
  col <- "#D7263D"
  gp_text <- grid::gpar(fontsize = fs, col = col)
  for (s in gel$strips) {
    if (s$image != image$id) next
    cr <- strip_corners(s, image)
    out <- c(out, list(grid::polygonGrob(
      x = npc_x(cr$x), y = npc_y(cr$y), gp = grid::gpar(col = col, fill = NA, lwd = 1)
    )))
    out <- c(out, list(grid::textGrob(
      s$name, x = npc_x(cr$x[1]), y = npc_y(cr$y[1]), hjust = 0, vjust = -0.4,
      rot = strip_frame(s, image)$angle, gp = gp_text
    )))
    # removed lanes
    hidden <- gel$removed
    if (length(hidden) > 0) {
      fr <- strip_frame(s, image)
      c0 <- frame_to_image(fr, (lane_left(fr, hidden) + lane_left(fr, hidden + 1)) / 2, 0)
      out <- c(out, list(grid::pointsGrob(
        npc_x(c0$x), npc_y(c0$y), pch = 4, size = grid::unit(1.5, "mm"), gp = grid::gpar(col = "grey40", lwd = 0.7)
      )))
    }
    # reordered lanes: their position in the figure, to trace them back
    if (is_reordered(gel)) {
      fr <- strip_frame(s, image)
      k <- kept_lanes(gel)
      c1 <- frame_to_image(fr, (lane_left(fr, k) + lane_left(fr, k + 1)) / 2, -fr$above * 0.6)
      out <- c(out, list(grid::textGrob(
        seq_along(k), x = npc_x(c1$x), y = npc_y(c1$y), rot = fr$angle,
        gp = grid::gpar(fontsize = fs * 0.7, col = col, fontface = "bold")
      )))
    }
  }
  # the membrane's ladder sizes, as ticks in the margin left of the image,
  # at the height of their band (lighter if marked on another image only)
  m <- margin_marks(gel, image)
  if (nrow(m) > 0) {
    col_l <- ifelse(m$own, "#1B6CA8", "#7FA9CC")
    y <- grid::unit(1 - m$y, "npc")
    out <- c(out, list(
      grid::segmentsGrob(
        x0 = grid::unit(0, "npc") - grid::unit(tick, "mm"), x1 = grid::unit(0, "npc"), y0 = y, y1 = y,
        gp = grid::gpar(col = col_l, lwd = 0.7)
      ),
      grid::textGrob(
        format_size(m$size), x = grid::unit(0, "npc") - grid::unit(tick + 0.4, "mm"), y = y,
        hjust = 1, gp = grid::gpar(fontsize = fs * 0.8, col = col_l)
      )
    ))
  }
  do.call(grid::gList, out)
}

# The ladder sizes shown in the margin of an image: the marks with a size
# of its whole membrane, one per size at the mean height (as in the figure);
# `own` says whether the size was marked on this image.
margin_marks <- function(gel, image) {
  m <- membrane_marks(gel, image$id, all = TRUE)
  m <- m[!is.na(m$size), , drop = FALSE]
  if (nrow(m) == 0) {
    return(data.frame(size = numeric(), y = numeric(), own = logical()))
  }
  out <- stats::aggregate(list(y = m$y), list(size = m$size), mean)
  out$own <- out$size %in% m$size[m$image == image$id]
  out[order(out$y), ]
}

#' Save or view a gel
#'
#' `save_gel()` saves the gel at its exact physical size, which follows from
#' the lane width and the strip heights (see [adjust_size()]). To place a
#' gel in a figure with other panels, use it in a 'tidylayouts' layout
#' instead and save the layout.
#'
#' `view_gel()` draws the gel in the plot window at that size, without
#' saving it: in the middle of a pipe, to look at a step before going on.
#'
#' @param gel A [tidygel()].
#' @param filename File to save to; the format follows from the extension
#'   (`pdf`, `png`, `tiff`, `jpg` or `svg`).
#' @param dpi Resolution of bitmap formats.
#'
#' @returns `save_gel()`: `gel`, visibly, so that it is drawn after saving
#'   and can be piped on. `view_gel()`: `gel`, invisibly (it is drawn
#'   already).
#' @examples
#' \dontrun{
#' gel |> save_gel("fig2b.pdf")
#'
#' gel |>
#'   view_gel() |>
#'   adjust_size(lane_width = 3)
#' }
#' @export
save_gel <- function(gel, filename, dpi = 300) {
  check_tidygel(gel)
  save_gtable(gel_gtable(gel), filename, dpi)
  cli::cli_inform("Saved the gel to {.file {filename}}.")
  gel
}

#' @rdname save_gel
#' @export
view_gel <- function(gel) {
  check_tidygel(gel)
  draw_fixed(gel_gtable(gel))
  invisible(gel)
}

save_gtable <- function(gt, filename, dpi, call = rlang::caller_env()) {
  if (!rlang::is_string(filename)) {
    cli::cli_abort("{.arg filename} must be a single file name.", call = call)
  }
  size <- gtable_size(gt) / 25.4
  ext <- tolower(tools::file_ext(filename))
  open <- switch(ext,
    pdf = function() pdf_device(filename, size[1], size[2]),
    svg = function() grDevices::svg(filename, width = size[1], height = size[2]),
    png = bitmap_device("png", filename, size, dpi),
    tif = ,
    tiff = bitmap_device("tiff", filename, size, dpi),
    jpg = ,
    jpeg = bitmap_device("jpeg", filename, size, dpi),
    cli::cli_abort("Can't save as {.val {ext}}: use pdf, png, tiff, jpg or svg.", call = call)
  )
  open()
  on.exit(grDevices::dev.off())
  grid::grid.newpage()
  grid::grid.draw(gt)
  invisible()
}

# PDFs with embedded fonts via Cairo, which writes any Unicode text (the
# plain pdf() device turns letters such as α into dots). R can report Cairo
# as available while its library fails to load (macOS without XQuartz):
# cairo_pdf() then only warns and opens no device, so check that one was
# opened, and fall back to pdf() otherwise.
pdf_device <- function(filename, width = 7, height = 7) {
  if (capabilities("cairo")) {
    n <- length(grDevices::dev.list())
    opened <- tryCatch({
      suppressWarnings(grDevices::cairo_pdf(filename, width = width, height = height))
      length(grDevices::dev.list()) > n
    }, error = function(e) FALSE)
    if (opened) {
      return(invisible("cairo"))
    }
  }
  grDevices::pdf(filename, width = width, height = height, useDingbats = FALSE)
  invisible("pdf")
}

bitmap_device <- function(type, filename, size, dpi) {
  function() {
    if (requireNamespace("ragg", quietly = TRUE)) {
      f <- switch(type, png = ragg::agg_png, tiff = ragg::agg_tiff, jpeg = ragg::agg_jpeg)
      f(filename, width = size[1], height = size[2], units = "in", res = dpi)
    } else {
      f <- switch(type, png = grDevices::png, tiff = grDevices::tiff, jpeg = grDevices::jpeg)
      f(filename, width = size[1], height = size[2], units = "in", res = dpi)
    }
  }
}
