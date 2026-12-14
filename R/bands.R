#' Mark bands for labels
#'
#' Marks bands on an image, so that a strip can have several labels, each
#' pointing at its band: for example the phosphorylated and the total
#' protein, two isoforms, or a nonspecific band. Give the texts in
#' [add_strip()] as `bands`, from top to bottom as shown in the figure:
#' `add_strip("Stat1", bands = c("pSTAT1", "STAT1"))`. The marks only say
#' where the bands are; the texts are a decision about the figure.
#'
#' Click the bands with the "Bands" tool of [gel_gadget()], which
#' prints the `mark_bands()` calls, or type them. The marks are
#' drawn with every strip they fall in; there is no `add_` verb for them.
#'
#' Marks belong to the image they were clicked on (unlike ladder marks, they
#' are not shared by the images of a membrane: channels show different
#' proteins), and label every strip of that image whose box contains them.
#' Only the height of a mark counts, measured across the strip, so click on
#' the band itself: in a tilted strip, the height changes along the line.
#'
#' @param data Data from [gel_data()].
#' @param file The image the bands were marked on, by file name (without
#'   folder).
#' @param x,y Positions of the bands, in relative coordinates of the image.
#' @param channel The channel, for a file that holds several images.
#'
#' @returns The data with the bands marked. New marks for an image replace
#'   the earlier ones for that image.
#' @examples
#' \dontrun{
#' blots <-
#'   gel_data(images, lanes = lanes) |>
#'   mark_strip("Stat1", file = "Stat1.tif", from = c(0.1, 0.6), to = c(0.9, 0.6)) |>
#'   mark_bands(file = "Stat1.tif", x = c(0.3, 0.3), y = c(0.585, 0.605))
#'
#' tidygel(blots) |>
#'   add_strip("Stat1", bands = c("pSTAT1", "STAT1"))
#' }
#' @export
mark_bands <- function(data, file, x, y, channel = NULL) {
  check_gel_data(data)
  image <- resolve_image(data, file, channel)
  if (!is.numeric(x) || !is.numeric(y) || length(x) != length(y) || length(x) < 1 || anyNA(x) || anyNA(y)) {
    cli::cli_abort("{.arg x} and {.arg y} must be numeric vectors of the same length, without missing values.")
  }
  if (any(c(x, y) < 0 | c(x, y) > 1)) {
    cli::cli_abort("{.arg x} and {.arg y} must be relative coordinates between 0 and 1.")
  }
  o <- order(y)
  marks <- list(image = image, x = as.numeric(x)[o], y = as.numeric(y)[o])
  k <- match(image, vapply(data$bands, `[[`, character(1), "image"))
  if (is.na(k)) k <- length(data$bands) + 1
  data$bands[[k]] <- marks
  data
}

# Band marks of the strip's image that fall inside the strip's box, as
# positions from the top of the strip (0 = top edge, 1 = bottom edge),
# sorted from top to bottom. `strip` needs image, from, to, above, below,
# span and edges (as from add_strip() or gadget_strip()).
strip_bands <- function(gel, strip) {
  b <- Filter(function(b) identical(b$image, strip$image), gel$bands)
  if (length(b) == 0 || length(b[[1]]$y) == 0) {
    return(numeric())
  }
  b <- b[[1]]
  image <- gel$images[gel$images$id == strip$image, ]
  fr <- strip_frame(strip, image)
  p <- image_to_frame(fr, b$x * image$width, b$y * image$height)
  pos <- (p$v + fr$above) / (fr$above + fr$below)
  inside <- pos >= 0 & pos <= 1 & p$u >= min(fr$edges) & p$u <= max(fr$edges)
  sort(pos[inside])
}

# The labels of a strip, matched to its band marks: list(text, target) with
# target the band's position from the top (0 to 1), or NA for one label
# centred on a strip without marks. Errors if they don't match.
strip_labels <- function(gel, strip, call = rlang::caller_env()) {
  label <- strip$bands %||% strip$label
  pos <- strip_bands(gel, strip)
  if (length(pos) == 0) {
    if (length(label) > 1) {
      cli::cli_abort(c(
        "Strip {.val {strip$name}} has {length(label)} {.arg bands}, but no band marks.",
        "i" = "Mark its bands with the Bands tool of {.fn gel_gadget} (or {.fn mark_bands}), one per label."
      ), call = call)
    }
    if (is.na(label)) {
      return(list(text = character(), target = numeric()))
    }
    return(list(text = label, target = NA_real_))
  }
  if (length(label) != length(pos)) {
    all_marks <- Filter(function(b) identical(b$image, strip$image), gel$bands)
    outside <- if (length(all_marks) > 0) length(all_marks[[1]]$y) - length(pos) else 0
    cli::cli_abort(c(
      "Strip {.val {strip$name}} has {length(label)} label{?s} in {.arg bands}, but {length(pos)} band mark{?s}.",
      "i" = "Give one label per marked band, from top to bottom as shown in the figure ({.code NA} for a band without a label).",
      "i" = if (outside > 0) "{outside} mark{?s} of its image lie{?s/} outside the strip; increase {.arg height} (or {.arg above}, {.arg below}) to include {?it/them}."
    ), call = call)
  }
  keep <- !is.na(label)
  list(text = label[keep], target = pos[keep])
}

# Text positions for labels at targets t (mm from the top of a strip of
# height H, sorted): as close to their targets as possible, at least h
# apart, inside the strip. Moving labels as little as possible (least
# squares) under the spacing is an isotonic regression; the strip's edges
# are then enforced by pushing labels in from both ends. Labels that need
# more room than the strip has are spread evenly around its middle.
spread_labels <- function(t, h, H) {
  n <- length(t)
  if (n == 0) {
    return(numeric())
  }
  if (n * h > H) {
    return(H / 2 + (seq_len(n) - (n + 1) / 2) * h)
  }
  k <- seq_len(n) - 1
  d <- if (n > 1) stats::isoreg(t - k * h)$yf + k * h else t
  d[1] <- max(d[1], h / 2)
  if (n > 1) for (i in 2:n) d[i] <- max(d[i], d[i - 1] + h)
  d[n] <- min(d[n], H - h / 2)
  if (n > 1) for (i in (n - 1):1) d[i] <- min(d[i], d[i + 1] - h)
  d
}

# The label column of one strip: texts, and pointers from the bands when
# there are marks. `pointer` is the width of the pointer column in mm (0
# when no strip of the gel has band marks), `H` the strip's height in mm.
label_grob <- function(lab, H, fs, pointer, lwd, call = rlang::caller_env()) {
  gp <- grid::gpar(fontsize = fs)
  n <- length(lab$text)
  if (n == 0) {
    return(NULL)
  }
  x_text <- grid::unit(if (pointer > 0) pointer else 1.2, "mm")
  if (n == 1 && is.na(lab$target)) {
    return(grid::textGrob(lab$text, x = x_text, hjust = 0, gp = gp))
  }
  h <- fs * pt_to_mm * 1.15
  t <- lab$target * H
  d <- spread_labels(t, h, H)
  y <- function(v) grid::unit(1, "npc") - grid::unit(v, "mm")
  end <- pointer - 0.4
  bend <- c(0.2, 0.8) * end
  moved <- abs(d - t) > 0.05
  # where a label had to move: out from the band, diagonally across to the
  # label's height, and into it; otherwise a straight line
  xs <- unlist(lapply(seq_len(n), function(i) if (moved[i]) c(0, bend, end) else c(0, end)))
  ys <- unlist(lapply(seq_len(n), function(i) if (moved[i]) c(t[i], t[i], d[i], d[i]) else c(t[i], t[i])))
  id <- rep(seq_len(n), ifelse(moved, 4, 2))
  grid::gTree(children = grid::gList(
    grid::polylineGrob(x = grid::unit(xs, "mm"), y = y(ys), id = id,
                       gp = grid::gpar(lwd = lwd, lineend = "butt", linejoin = "round")),
    grid::textGrob(lab$text, x = x_text, y = y(d), hjust = 0, gp = gp)
  ))
}

warn_crowded_labels <- function(gel, labels, heights, fs) {
  h <- fs * pt_to_mm * 1.15
  crowded <- vapply(seq_along(labels), function(i) length(labels[[i]]$text) * h > heights[i], logical(1))
  if (any(crowded)) {
    ids <- vapply(gel$strips[crowded], `[[`, character(1), "name")
    cli::cli_warn(c(
      "The labels of strip{?s} {.val {ids}} need more height than the strip has; they reach beyond it.",
      "i" = "Make the strip taller, the font smaller, or leave out a label."
    ))
  }
}
