# Drawing a gel ---------------------------------------------------------------------
#
# A gel renders to a gtable with three columns: size markers, strips, labels.
# Rows are the header levels, then the strips with gaps between them. All
# tracks are in mm. The strips are named "panel-<i>", so tidylayouts aligns
# figures on them.

pt_to_mm <- 25.4 / 72.27

gel_gtable <- function(gel, call = rlang::caller_env()) {
  if (length(gel$strips) == 0) {
    cli::cli_abort("The gel has no strips yet. Add them with {.fn add_strip}.", call = call)
  }
  st <- gel_style(gel)
  fs <- st$fontsize
  gp_text <- grid::gpar(fontsize = fs)
  line_mm <- fs * pt_to_mm
  lwd <- 0.5
  lw <- st$lane_width
  runs <- lane_runs(gel)
  lp <- lane_positions(gel, lw, st$splice_gap)
  W <- lp$width
  # x of each run in the figure, as fractions of the strips' width
  run_x0 <- vapply(runs, function(r) lp$x0[match(r[1], lp$lane)], numeric(1)) / W
  run_x1 <- vapply(runs, function(r) lp$x1[match(r[length(r)], lp$lane)], numeric(1)) / W
  strips <- lapply(gel$strips, function(s) build_strip(gel, s, runs, lw))
  warn_strips(strips)
  warn_lanes(gel)
  check_membrane_ladders(gel, call = call)

  # columns: markers, strips, labels
  marks <- unlist(lapply(strips, function(b) if (!is.null(b$marks)) format_size(b$marks$size)))
  has_marks <- length(marks) > 0
  tick <- 1
  mark_w <- if (has_marks) max(text_mm(c(marks, ladder_unit(gel)), fs)) + tick + 0.8 else 0
  labels <- lapply(gel$strips, strip_labels, gel = gel, call = call)
  # a column for the pointers from the bands, the same for all strips
  pointer <- if (any(vapply(labels, function(l) any(!is.na(l$target)), logical(1)))) 3 else 0
  texts <- unlist(lapply(labels, `[[`, "text"))
  label_w <- if (length(texts) > 0 && any(nzchar(texts))) max(text_mm(texts, fs)) + max(pointer, 1.2) + 0.5 else 0
  warn_crowded_labels(gel, labels, vapply(strips, `[[`, numeric(1), "height"), fs)

  # header rows
  header <- header_rows(gel, lw, fs, st$lane_angle, lp)
  heights <- c(vapply(header, `[[`, numeric(1), "height"))
  strip_rows <- integer(0)
  for (i in seq_along(strips)) {
    if (i > 1) heights <- c(heights, st$gap)
    heights <- c(heights, strips[[i]]$height)
    strip_rows <- c(strip_rows, length(heights))
  }
  if (has_marks && length(header) == 0) {
    # room for the unit above the markers
    heights <- c(line_mm * 1.4, heights)
    strip_rows <- strip_rows + 1L
    header_offset <- 1L
  } else {
    header_offset <- 0L
  }
  gt <- gtable::gtable(
    widths = grid::unit(c(mark_w, W, label_w), "mm"),
    heights = grid::unit(heights, "mm"),
    name = "tidygel"
  )

  for (k in seq_along(header)) {
    gt <- gtable::gtable_add_grob(gt, header[[k]]$grob, t = k + header_offset, l = 2,
                                  name = paste0("header-", k), clip = "off")
  }
  if (has_marks) {
    unit_row <- if (length(header) > 0) header_offset + length(header) else 1
    gt <- gtable::gtable_add_grob(
      gt, grid::textGrob(ladder_unit(gel), x = grid::unit(1, "npc") - grid::unit(tick + 0.4, "mm"),
                         y = grid::unit(0.5, "mm"), hjust = 1, vjust = 0, gp = gp_text),
      t = unit_row, l = 1, name = "unit", clip = "off"
    )
  }

  for (i in seq_along(strips)) {
    b <- strips[[i]]
    row <- strip_rows[i]
    rasters <- lapply(seq_along(runs), function(k) {
      grid::rasterGrob(
        grDevices::as.raster(b$grey[, attr(b$grey, "run") == k, drop = FALSE]),
        x = run_x0[k], width = run_x1[k] - run_x0[k], hjust = 0,
        height = grid::unit(1, "npc"), interpolate = FALSE
      )
    })
    # Each run is its own panel, as facets in ggplot2: a splice is the white
    # gap between two panels. Without a gap or borders, a black line marks it.
    border <- if (st$border) {
      grid::rectGrob(x = run_x0, width = run_x1 - run_x0, hjust = 0,
                     gp = grid::gpar(fill = NA, col = "black", lwd = lwd))
    } else {
      grid::nullGrob()
    }
    splices <- if (length(runs) > 1 && !st$border && st$splice_gap == 0) {
      x <- run_x0[-1]
      grid::segmentsGrob(x0 = x, x1 = x, y0 = 0, y1 = 1, gp = grid::gpar(col = "black", lwd = lwd))
    } else {
      grid::nullGrob()
    }
    gt <- gtable::gtable_add_grob(gt, grid::gTree(children = do.call(grid::gList, c(rasters, list(splices, border)))),
                                  t = row, l = 2, name = paste0("panel-", i))
    if (!is.null(b$marks)) {
      y <- 1 - b$marks$pos
      g <- grid::gList(
        grid::segmentsGrob(
          x0 = grid::unit(1, "npc") - grid::unit(tick, "mm"), x1 = grid::unit(1, "npc"),
          y0 = y, y1 = y, gp = grid::gpar(lwd = lwd)
        ),
        grid::textGrob(
          format_size(b$marks$size), x = grid::unit(1, "npc") - grid::unit(tick + 0.4, "mm"),
          y = y, hjust = 1, gp = gp_text
        )
      )
      gt <- gtable::gtable_add_grob(gt, grid::gTree(children = g), t = row, l = 1,
                                    name = paste0("marks-", i), clip = "off")
    }
    lg <- label_grob(labels[[i]], b$height, fs, pointer, lwd)
    if (!is.null(lg)) {
      gt <- gtable::gtable_add_grob(gt, lg, t = row, l = 3, name = paste0("label-", i), clip = "off")
    }
  }
  gt
}

build_strip <- function(gel, strip, runs, lane_width) {
  image <- gel$images[gel$images$id == strip$image, ]
  d <- strip_display(strip, image, runs, ladder_lanes(gel), mirror = isTRUE(gel$flipped))
  list(
    id = strip_id(strip),
    grey = d$grey,
    height = (strip$above + strip$below) * lane_width,
    marks = strip_marks(gel, strip),
    saturated = d$saturated,
    outside = strip_outside(strip, image, kept_lanes(gel)),
    max_value = image$max_value
  )
}

# Strips whose lanes are off from the first strip's, which place the lane
# labels: by more than a quarter of a lane, compared within each strip's line.
warn_lanes <- function(gel, tol = 0.25) {
  if (length(gel$strips) < 2) {
    return(invisible())
  }
  first <- gel$strips[[1]]$edges
  off <- vapply(gel$strips[-1], function(s) {
    i <- s$span[1]:(s$span[2] + 1)
    ref <- strip_edges(n_lanes(gel), s$span, first = first)[i]
    max(abs(s$edges[i] - ref)) * (length(i) - 1)
  }, numeric(1))
  bad <- off > tol
  if (any(bad)) {
    ids <- vapply(gel$strips[-1][bad], strip_id, character(1))
    msg <- sprintf("%s: up to %s lane", ids, formatC(off[bad], digits = 2, format = "f"))
    cli::cli_warn(c(
      "{cli::qty(sum(bad))}Strip{?s} with lanes off from the first strip's (which place the lane labels):",
      stats::setNames(msg, rep("*", length(msg))),
      "i" = "Check the lane dividers with {.fn edit_workspace}."
    ), call = NULL)
  }
  invisible()
}

warn_strips <- function(strips) {
  sat <- Filter(function(b) b$saturated > 0, strips)
  if (length(sat) > 0) {
    msg <- vapply(sat, function(b) {
      sprintf("%s: %s of pixels", b$id, format_percent(b$saturated))
    }, character(1))
    cli::cli_warn(c(
      "{cli::qty(length(sat))}Strip{?s} with saturated pixels (at the end of the file's range):",
      stats::setNames(msg, rep("*", length(msg))),
      "i" = "Bands with saturated pixels can't be quantified; journals may ask for a shorter exposure."
    ), call = NULL)
  }
  out <- Filter(function(b) b$outside, strips)
  if (length(out) > 0) {
    ids <- vapply(out, `[[`, character(1), "id")
    cli::cli_warn(c(
      "Strip{?s} {.val {ids}} reach{?es/} beyond the image.",
      "i" = "The edge pixels are repeated there. Make the strip lower or move the line."
    ), call = NULL)
  }
}

format_percent <- function(x) {
  p <- x * 100
  if (p < 0.01) "<0.01%" else paste0(formatC(p, digits = 2, format = "fg"), "%")
}

format_size <- function(x) format(x, trim = TRUE, scientific = FALSE, drop0trailing = TRUE)

ladder_unit <- function(gel) {
  if (length(gel$ladders) == 0) "kDa" else gel$ladders[[1]]$unit
}

# Header levels, from top to bottom. All but the last join neighbouring lanes
# with the same label and underline them; the last labels single lanes.
# Where the lanes of the figure are, in mm from the left edge of the strips,
# in the figure's order: lanes are `lw` wide on average, and a splice adds a
# white gap of `gap` mm.
lane_positions <- function(gel, lw, gap) {
  keep <- kept_lanes(gel)
  w <- figure_widths(gel)[keep] * lw
  # a gap before the first lane of every run but the first
  starts <- cumsum(lengths(lane_runs(gel)))
  splice <- as.numeric(seq_along(keep) %in% (starts[-length(starts)] + 1))
  x0 <- cumsum(c(0, w[-length(w)])) + cumsum(splice) * gap
  list(lane = keep, x0 = x0, x1 = x0 + w, width = x0[length(x0)] + w[length(w)])
}

header_rows <- function(gel, lw, fs, angle, lp = lane_positions(gel, lw, 0)) {
  keep <- kept_lanes(gel)
  lanes <- as.data.frame(gel$lanes)[keep, , drop = FALSE]
  gw <- figure_widths(gel)[keep]
  tot <- lp$width
  gp <- grid::gpar(fontsize = fs)
  line_mm <- fs * pt_to_mm
  rows <- list()
  L <- ncol(lanes)
  for (k in seq_len(L)) {
    labs <- lanes[[k]]
    if (all(is.na(labs) | !nzchar(labs))) next
    if (k < L) {
      r <- rle_na(labs)
      grobs <- list()
      for (j in seq_along(r$values)) {
        if (is.na(r$values[j]) || !nzchar(r$values[j])) next
        x0 <- lp$x0[r$start[j]] / tot
        x1 <- lp$x1[r$end[j]] / tot
        inset <- 0.4 / tot
        grobs <- c(grobs, list(
          grid::textGrob(r$values[j], x = (x0 + x1) / 2, y = grid::unit(1.2, "mm"), vjust = 0, gp = gp),
          grid::segmentsGrob(x0 = x0 + inset, x1 = x1 - inset, y0 = grid::unit(0.6, "mm"),
                             y1 = grid::unit(0.6, "mm"), gp = grid::gpar(lwd = 0.5))
        ))
      }
      rows[[length(rows) + 1]] <- list(
        grob = grid::gTree(children = do.call(grid::gList, grobs)),
        height = line_mm * 1.2 + 1.4
      )
    } else {
      show <- !is.na(labs) & nzchar(labs)
      widths <- text_mm(labs[show], fs)
      a <- angle %||% (if (any(widths > lw * gw[show] * 0.95)) 90 else 0)
      x <- (lp$x0[show] + lp$x1[show]) / 2 / tot
      y <- grid::unit(0.8, "mm")
      g <- if (a == 0) {
        grid::textGrob(labs[show], x = x, y = y, vjust = 0, gp = gp)
      } else {
        grid::textGrob(labs[show], x = x, y = y, hjust = 0, vjust = 0.5, rot = a, gp = gp)
      }
      h <- if (a == 0) line_mm * 1.2 else max(widths) * sin(a * pi / 180) + line_mm * cos(a * pi / 180)
      rows[[length(rows) + 1]] <- list(grob = g, height = h + 1)
    }
  }
  rows
}

rle_na <- function(x) {
  key <- ifelse(is.na(x), "\r", x)
  r <- rle(key)
  end <- cumsum(r$lengths)
  values <- ifelse(r$values == "\r", NA_character_, r$values)
  list(values = values, start = end - r$lengths + 1, end = end)
}

# Width of text in mm, measured on an off-screen device.
text_mm <- function(labels, fontsize) {
  if (length(labels) == 0) {
    return(0)
  }
  old <- grDevices::dev.cur()
  # measured with the device PDFs are saved with (see pdf_device())
  if (capabilities("cairo")) {
    f <- tempfile(fileext = ".pdf")
    grDevices::cairo_pdf(f)
    on.exit(unlink(f), add = TRUE)
  } else {
    grDevices::pdf(NULL)
  }
  on.exit({
    grDevices::dev.off()
    if (old > 1) grDevices::dev.set(old)
  }, add = TRUE, after = FALSE)
  vapply(labels, function(l) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(l, gp = grid::gpar(fontsize = fontsize))), "mm", valueOnly = TRUE)
  }, numeric(1), USE.NAMES = FALSE)
}

# tidylayouts integration -----------------------------------------------------------
#
# tidylayouts (in Suggests) places any object with an `as_layout_gtable()`
# method. The method is registered when tidylayouts is loaded, so neither
# package depends on the other.

as_layout_gtable.tidygel <- function(x, ...) {
  gel_gtable(x)
}
