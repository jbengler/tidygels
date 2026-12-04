#' Show the strips on the original images
#'
#' `preview_strips()` draws each image that strips or ladders were taken from,
#' with the lines, the lane borders, the crop boxes and the ladder marks, to
#' check the numbers in [add_strip()] and [place_ladder()]. Each image shows
#' the ladder marks of its whole membrane; marks made on another image of
#' the membrane are lighter.
#'
#' `save_source_data()` saves the same overview without the construction
#' lines, as journals request it with the source data of a blot: every
#' original image uncropped, with the crop box of every strip marked and
#' labelled. Images are shown with their full range (unchanged values), in
#' the same orientation as in the figure, with the ladder marks of the
#' membrane, including those marked on its white-light image. Lanes left
#' out with [remove_lanes()] are marked with a cross. When lanes are shown
#' in another order ([reorder_lanes()]), each lane of a crop box is
#' numbered by its position in the figure.
#'
#' @param gel A [tidygel()].
#' @param images Names of the images to show. By default all images that
#'   strips or ladders refer to.
#' @param width Width of the overview in mm.
#' @param ncol Number of columns. By default as square an arrangement as
#'   possible.
#'
#' @returns `preview_strips()` returns `gel` invisibly; it is called for
#'   the drawing. `save_source_data()` returns `gel` invisibly.
#' @examples
#' \dontrun{
#' gel |> preview_strips()
#' gel |> save_source_data("fig2b_source_data.pdf")
#' }
#' @export
preview_strips <- function(gel, images = NULL, width = 180, ncol = NULL) {
  check_tidygel(gel)
  gt <- overview_gtable(gel, images, width, ncol, construction = TRUE, max_px = 1200)
  draw_fixed(gt)
  invisible(gel)
}

#' @rdname preview_strips
#' @param filename File to save to; the format follows from the extension
#'   (`pdf`, `png`, `tiff`, `jpg` or `svg`).
#' @param dpi Resolution of bitmap formats.
#' @export
save_source_data <- function(gel, filename, images = NULL, width = 180, ncol = NULL, dpi = 300) {
  check_tidygel(gel)
  gt <- overview_gtable(gel, images, width, ncol, construction = FALSE, max_px = Inf)
  save_gtable(gt, filename, dpi)
  cli::cli_inform("Saved source data to {.file {filename}}.")
  invisible(gel)
}

used_images <- function(gel) {
  unique(c(
    vapply(gel$strips, `[[`, character(1), "image"),
    vapply(gel$ladders, `[[`, character(1), "image")
  ))
}

overview_gtable <- function(gel, images, width, ncol, construction, max_px, call = rlang::caller_env()) {
  images <- images %||% used_images(gel)
  if (length(images) == 0) {
    cli::cli_abort("The gel has no strips or ladders yet.", call = call)
  }
  unknown <- setdiff(images, gel$images$name)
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
  rows <- split(seq_len(n), ceiling(seq_len(n) / ncol))
  row_h <- vapply(rows, function(idx) {
    max(vapply(images[idx], function(nm) {
      im <- gel$images[gel$images$name == nm, ]
      pw * im$height / im$width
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
    im <- gel$images[gel$images$name == images[i], ]
    title <- grid::textGrob(
      paste0(im$name, "  (", basename(im$file), if (im$channel != "grey") paste0(", ", im$channel), ")"),
      x = 0, hjust = 0, y = grid::unit(0.8, "mm"), vjust = 0, gp = grid::gpar(fontsize = fs)
    )
    gt <- gtable::gtable_add_grob(gt, title, t = 3 * r - 2, l = 2 * c - 1, clip = "off",
                                  name = paste0("title-", i))
    h <- pw * im$height / im$width
    panel <- grid::gTree(
      children = image_overview_grobs(gel, im, construction, max_px, fs),
      vp = grid::viewport(y = 1, just = "top", height = grid::unit(h, "mm"))
    )
    gt <- gtable::gtable_add_grob(gt, panel, t = 3 * r - 1, l = 2 * c - 1, clip = "off",
                                  name = paste0("image-", i))
  }
  gt
}

# One image with its crop boxes (and lines, lanes and ladder marks), in npc.
image_overview_grobs <- function(gel, image, construction, max_px, fs) {
  m <- image_pixels(image)
  step <- max(1, ceiling(max(dim(m)) / max_px))
  if (step > 1) m <- m[seq(1, nrow(m), by = step), seq(1, ncol(m), by = step), drop = FALSE]
  bg <- stats::median(m)
  g <- m / image$max_value
  g[g > 1] <- 1
  if (bg < image$max_value / 2) g <- 1 - g
  W <- image$width
  H <- image$height
  npc_x <- function(x) x / W
  npc_y <- function(y) 1 - y / H
  out <- list(
    grid::rasterGrob(grDevices::as.raster(g), width = 1, height = 1, interpolate = step > 1),
    grid::rectGrob(gp = grid::gpar(fill = NA, col = "grey60", lwd = 0.5))
  )
  col <- "#D7263D"
  gp_text <- grid::gpar(fontsize = fs, col = col)
  for (s in gel$strips) {
    if (s$image != image$name) next
    cr <- strip_corners(s, image)
    out <- c(out, list(grid::polygonGrob(
      x = npc_x(cr$x), y = npc_y(cr$y), gp = grid::gpar(col = col, fill = NA, lwd = 1)
    )))
    out <- c(out, list(grid::textGrob(
      strip_id(s), x = npc_x(cr$x[1]), y = npc_y(cr$y[1]), hjust = 0, vjust = -0.4,
      rot = strip_frame(s, image)$angle, gp = gp_text
    )))
    if (construction) {
      fr <- strip_frame(s, image)
      p0 <- frame_to_image(fr, 0, 0)
      p1 <- frame_to_image(fr, fr$len, 0)
      out <- c(out, list(grid::segmentsGrob(
        npc_x(p0$x), npc_y(p0$y), npc_x(p1$x), npc_y(p1$y),
        gp = grid::gpar(col = col, lwd = 0.7, lty = 2)
      )))
      # lane borders
      u <- lane_left(fr, seq_len(fr$n_lanes + 1))
      t <- min(fr$above, fr$below, fr$spacing) * 0.4
      a <- frame_to_image(fr, u, -t)
      b <- frame_to_image(fr, u, t)
      out <- c(out, list(grid::segmentsGrob(
        npc_x(a$x), npc_y(a$y), npc_x(b$x), npc_y(b$y), gp = grid::gpar(col = col, lwd = 0.7)
      )))
    }
    # removed lanes, also in the source data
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
  # the membrane's ladder marks, also those marked on its other images
  # (lighter)
  m <- membrane_marks(gel, image$name, all = TRUE)
  if (nrow(m) > 0) {
    col_l <- ifelse(m$image == image$name, "#1B6CA8", "#7FA9CC")
    out <- c(out, list(
      grid::pointsGrob(m$x, 1 - m$y, pch = 3, size = grid::unit(1.5, "mm"), gp = grid::gpar(col = col_l, lwd = 0.7)),
      grid::textGrob(
        ifelse(is.na(m$size), "", format_size(m$size)), x = grid::unit(m$x, "npc") + grid::unit(1.2, "mm"),
        y = 1 - m$y, hjust = 0, gp = grid::gpar(fontsize = fs * 0.8, col = col_l)
      )
    ))
  }
  do.call(grid::gList, out)
}

#' Save a gel
#'
#' Saves the gel at its exact physical size, which follows from the lane
#' width and the strip heights (see [adjust_size()]). To place a gel in a
#' figure with other panels, use it in a 'tidylayouts' layout instead and
#' save the layout.
#'
#' @param gel A [tidygel()].
#' @param filename File to save to; the format follows from the extension
#'   (`pdf`, `png`, `tiff`, `jpg` or `svg`).
#' @param dpi Resolution of bitmap formats.
#'
#' @returns `gel`, invisibly.
#' @examples
#' \dontrun{
#' gel |> save_gel("fig2b.pdf")
#' }
#' @export
save_gel <- function(gel, filename, dpi = 300) {
  check_tidygel(gel)
  save_gtable(gel_gtable(gel), filename, dpi)
  invisible(gel)
}

save_gtable <- function(gt, filename, dpi, call = rlang::caller_env()) {
  if (!rlang::is_string(filename)) {
    cli::cli_abort("{.arg filename} must be a single file name.", call = call)
  }
  size <- gtable_size(gt) / 25.4
  ext <- tolower(tools::file_ext(filename))
  open <- switch(ext,
    pdf = function() grDevices::pdf(filename, width = size[1], height = size[2], useDingbats = FALSE),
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
