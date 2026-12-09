#' Mark the bands of a size marker
#'
#' Marks the bands of a ladder (molecular weight or DNA size marker) on an
#' image. The marks belong to the membrane, not to a strip: every strip cut
#' from an image of the same membrane shows the marks that fall inside it, as
#' ticks with sizes on its left side. Click the bands with the Ladder tool of
#' [gel_gadget()], which prints the `mark_ladder()` calls, or type
#' them. The marks are drawn with the strips; there is no `add_` verb for
#' them. Choose the sizes shown, or hide the marks, with [adjust_ladder()],
#' or leave them out of one strip with `add_strip(ladder = FALSE)`.
#'
#' Sizes are either given directly with `sizes`, or taken from a ladder of
#' the catalogue (see [gel_ladders()]): name the ladder and the size of the
#' first band given (`anchor`), and the following bands get the next sizes of
#' the ladder. With both `ladder` and `sizes`, the sizes are checked against
#' the ladder, which is how [gel_gadget()] writes the call: bands that
#' were skipped (faint, merged or cut off) are simply missing from `sizes`.
#'
#' @section Several images of a membrane: Images with the same `membrane`
#'   (see [read_gels()]) pool their ladder marks. Mark each band on the
#'   image where it is visible, with one `mark_ladder()` call per image: for
#'   example the coloured bands of a prestained ladder in the red and the
#'   green channel of a fluorescent scan, or the whole ladder on the
#'   white-light image of a chemiluminescence blot, whose signal image does
#'   not show it. Strips from any image of the membrane show all its marks.
#'   A size marked on several images is placed at the mean position.
#'
#'   When the gel is drawn, two ladders of one membrane from different
#'   catalogue entries are an error, and the same size marked far apart on
#'   two images of the membrane gives a warning: both usually mean a wrong
#'   `membrane`.
#'
#'   `membrane` links the marks to another membrane than the image's own,
#'   when the `membrane` column can't say it: `mark_ladder(file =
#'   "white.tif", membrane = "Bak", ...)` shows them on strips from images
#'   of membrane `"Bak"`. Images must show the same field of view: positions
#'   are relative to the image.
#'
#' @param data Data from [gel_data()].
#' @param file The image the bands were marked on, by file name (without
#'   folder).
#' @param x,y Positions of the bands, in relative coordinates of the image,
#'   one per band, usually from top to bottom.
#' @param sizes Sizes of the bands, one per position. `NA` for a band that
#'   is marked but not labelled.
#' @param ladder Name of a ladder in [gel_ladders()].
#' @param anchor Size of the first band, when `sizes` is not given.
#' @param channel The channel, for a file that holds several images.
#' @param membrane The membrane whose strips show the marks, as in the
#'   `membrane` column (or the file name without extension, for a file that
#'   is its own membrane). By default the membrane of `file`.
#'
#' @returns The data with the ladder marked. New marks for an image replace
#'   the earlier ones for that image; marks on other images of the membrane
#'   are kept.
#' @examples
#' \dontrun{
#' blots <-
#'   gel_data(images, lanes = lanes) |>
#'   mark_ladder(file = "pStat1_white.tif", ladder = "Precision Plus Protein",
#'                x = c(0.05, 0.05, 0.05), y = c(0.21, 0.34, 0.52),
#'                sizes = c(150, 100, 75))
#'
#' tidygel(blots) |>
#'   add_strip("pStat1") |>
#'   adjust_ladder(show = c(100, 75))
#' }
#' @export
mark_ladder <- function(data, file, x, y, sizes = NULL, ladder = NULL, anchor = NULL, channel = NULL,
                         membrane = NULL) {
  check_gel_data(data)
  image <- resolve_image(data, file, channel)
  membrane <- if (!is.null(membrane)) resolve_membrane(data, membrane)
  if (!is.null(membrane)) {
    im <- data$images
    r <- im$width / im$height
    target <- r[im$membrane_id == membrane]
    own <- r[im$id == image]
    if (max(abs(target / own - 1)) > 0.02) {
      cli::cli_warn(c(
        "{.file {file}} has another aspect ratio than the images of membrane {.val {membrane_name(membrane)}}.",
        "i" = "Ladder marks are shared by position relative to the image; check that they show the same field of view."
      ))
    }
  }
  if (!is.numeric(x) || !is.numeric(y) || length(x) != length(y) || length(x) < 1 || anyNA(x) || anyNA(y)) {
    cli::cli_abort("{.arg x} and {.arg y} must be numeric vectors of the same length, without missing values.")
  }
  if (any(c(x, y) < 0 | c(x, y) > 1)) {
    cli::cli_abort("{.arg x} and {.arg y} must be relative coordinates between 0 and 1.")
  }
  entry <- if (!is.null(ladder)) find_ladder(ladder) else NULL
  if (is.null(sizes)) {
    if (is.null(entry) || is.null(anchor)) {
      cli::cli_abort("Give the band sizes with {.arg sizes}, or a {.arg ladder} and its {.arg anchor} band.")
    }
    start <- match(anchor, entry$sizes)
    if (is.na(start)) {
      cli::cli_abort(c(
        "{.val {anchor}} is not a band of {.val {entry$name}}.",
        "i" = "Bands: {.val {entry$sizes}}."
      ))
    }
    if (start + length(x) - 1 > length(entry$sizes)) {
      cli::cli_abort("{length(x)} bands from {anchor} {entry$unit} run past the last band of {.val {entry$name}}.")
    }
    sizes <- entry$sizes[start + seq_along(x) - 1]
  } else {
    if (!is.null(anchor)) {
      cli::cli_abort("Give either {.arg sizes} or {.arg anchor}, not both.")
    }
    if (!(is.numeric(sizes) || all(is.na(sizes))) || length(sizes) != length(x)) {
      cli::cli_abort("{.arg sizes} must be numeric, with one size per position.")
    }
    if (!is.null(entry)) {
      wrong <- setdiff(sizes[!is.na(sizes)], entry$sizes)
      if (length(wrong) > 0) {
        cli::cli_abort(c(
          "Not bands of {.val {entry$name}}: {.val {wrong}}.",
          "i" = "Bands: {.val {entry$sizes}}."
        ))
      }
    }
  }
  unit <- if (is.null(entry)) "kDa" else entry$unit
  marks <- list(
    image = image, x = as.numeric(x), y = as.numeric(y), sizes = as.numeric(sizes),
    unit = unit, ladder = if (is.null(entry)) NULL else entry$name, membrane = membrane
  )
  # new marks for an image replace the earlier ones, in their place
  k <- match(image, vapply(data$ladders, `[[`, character(1), "image"))
  if (is.na(k)) k <- length(data$ladders) + 1
  data$ladders[[k]] <- marks
  units <- unique(vapply(data$ladders, `[[`, character(1), "unit"))
  if (length(units) > 1) {
    cli::cli_abort("All ladders of a data must use the same unit, not {.val {units}}.")
  }
  data
}

# The membrane id named by `membrane`: a value of the membrane column, or
# the stem of a file that is its own membrane.
resolve_membrane <- function(gel, membrane, call = rlang::caller_env()) {
  if (!rlang::is_string(membrane) || is.na(membrane)) {
    cli::cli_abort("{.arg membrane} must be a single string.", call = call)
  }
  ids <- unique(gel$images$membrane_id)
  hit <- ids[membrane_name(ids) == membrane]
  if (length(hit) == 0) {
    close <- closest(membrane, membrane_name(ids))
    cli::cli_abort(c(
      "{.val {membrane}} is not a membrane of the gel.",
      "i" = if (length(close) > 0) "Did you mean {.or {.val {close}}}?",
      "i" = "Membranes: {.val {membrane_name(ids)}}."
    ), call = call)
  }
  hit[1]
}

# The membrane (id) a ladder's marks belong to.
ladder_membrane <- function(gel, l) {
  l$membrane %||% gel$images$membrane_id[gel$images$id == l$image]
}

# The pooled marks of a membrane (of the image `image`), from all its
# images: x, y (relative), size and the image each was marked on. The sizes
# chosen with adjust_ladder() are kept; marks without size are dropped
# unless `all` is set.
membrane_marks <- function(gel, image, all = FALSE) {
  m_id <- gel$images$membrane_id[gel$images$id == image]
  show <- gel$ladder_show
  parts <- lapply(Filter(function(l) identical(ladder_membrane(gel, l), m_id), gel$ladders), function(l) {
    keep <- if (all) rep(TRUE, length(l$y)) else !is.na(l$sizes)
    if (!all && is.numeric(show)) keep <- keep & l$sizes %in% show
    if (!all && isFALSE(show)) keep[] <- FALSE
    data.frame(x = l$x[keep], y = l$y[keep], size = l$sizes[keep], image = rep(l$image, sum(keep)))
  })
  do.call(rbind, c(list(data.frame(x = numeric(), y = numeric(), size = numeric(), image = character())), parts))
}

# Marks that fall inside a strip, as positions from the top of the strip
# (0 = top edge, 1 = bottom edge). A size marked on several images of the
# membrane is placed at the mean position.
strip_marks <- function(gel, strip) {
  if (isFALSE(strip$ladder)) {
    return(NULL)
  }
  m <- membrane_marks(gel, strip$image)
  if (nrow(m) == 0) {
    return(NULL)
  }
  image <- gel$images[gel$images$id == strip$image, ]
  fr <- strip_frame(strip, image)
  p <- image_to_frame(fr, m$x * image$width, m$y * image$height)
  pos <- (p$v + fr$above) / (fr$above + fr$below)
  keep <- pos >= 0 & pos <= 1
  if (!any(keep)) {
    return(NULL)
  }
  out <- stats::aggregate(list(pos = pos[keep]), list(size = m$size[keep]), mean)
  out[order(out$pos), c("pos", "size")]
}

# Checks of the pooled marks of each membrane, when the gel is drawn:
# different catalogue ladders are an error, the same size marked far apart
# (by more than `tol` of the image height) on two images a warning.
check_membrane_ladders <- function(gel, tol = 0.05, call = rlang::caller_env()) {
  im <- gel$images
  for (m in unique(im$membrane_id)) {
    ls <- Filter(function(l) identical(ladder_membrane(gel, l), m), gel$ladders)
    if (length(ls) < 2) next
    named <- Filter(function(l) !is.null(l$ladder), ls)
    ladders <- unique(vapply(named, `[[`, character(1), "ladder"))
    if (length(ladders) > 1) {
      files <- vapply(named, `[[`, character(1), "image")
      cli::cli_abort(c(
        "The images of membrane {.val {membrane_name(m)}} name different ladders.",
        "x" = paste0("{.file ", files, "}: ", vapply(named, `[[`, character(1), "ladder")),
        "i" = "Check the {.field membrane} column: images of one membrane share their ladder marks."
      ), call = call)
    }
    for (i in seq_len(length(ls) - 1)) {
      for (j in seq(i + 1, length(ls))) {
        a <- ls[[i]]
        b <- ls[[j]]
        common <- intersect(a$sizes[!is.na(a$sizes)], b$sizes[!is.na(b$sizes)])
        for (size in common) {
          ya <- mean(a$y[a$sizes %in% size])
          yb <- mean(b$y[b$sizes %in% size])
          if (abs(ya - yb) > tol) {
            cli::cli_warn(c(
              "{format_size(size)} {a$unit %||% ''} is marked at {round(ya, 2)} on {.file {a$image}} and at {round(yb, 2)} on {.file {b$image}}, membrane {.val {membrane_name(m)}}.",
              "i" = "Images of one membrane share their ladder marks; check the {.field membrane} column."
            ), call = call)
          }
        }
      }
    }
  }
  invisible()
}

#' Choose the ladder sizes shown
#'
#' Strips show the ladder marks that fall inside them, as ticks with sizes
#' on their left side. Journals usually prefer a few, labelled sizes; choose
#' them here, or hide the marks. The marks themselves come from
#' [mark_ladder()], usually printed by [gel_gadget()].
#'
#' @param gel A [tidygel()].
#' @param show `TRUE` to show all marks with a size, `FALSE` to hide all
#'   marks, or the sizes to show, in the unit of the ladders, for all
#'   membranes of the gel.
#'
#' @returns The gel with the sizes chosen.
#' @examples
#' \dontrun{
#' gel |> adjust_ladder(show = c(100, 75, 50))
#' gel |> adjust_ladder(show = FALSE)
#' }
#' @export
adjust_ladder <- function(gel, show = TRUE) {
  check_tidygel(gel)
  ok <- rlang::is_bool(show) || (is.numeric(show) && length(show) > 0 && !anyNA(show))
  if (!ok) {
    cli::cli_abort("{.arg show} must be {.code TRUE}, {.code FALSE} or a numeric vector of sizes.")
  }
  gel$ladder_show <- show
  gel
}

#' Ladders
#'
#' The catalogue of ladders (molecular weight and DNA size markers) that
#' [mark_ladder()] and [gel_gadget()] know. Use the name in `ladder`. Ladders
#' that are not in the catalogue can always be used by giving the sizes
#' directly.
#'
#' Sizes are the apparent sizes given by the manufacturers for the standard
#' gel system named in `gel`. Ladders run differently in other systems (for
#' example Bis-Tris gels with MES or MOPS buffer), and manufacturers publish
#' separate charts for them. Check the chart for your gel system and the lot
#' you use: ladders get reformulated.
#'
#' @returns A tibble with one row per ladder: `name`, `vendor`, `catalog`
#'   (catalogue number), `type` (`"protein"` or `"DNA"`), `unit`, `gel`
#'   (gel system the sizes refer to) and `sizes` (a list column, from the
#'   largest band to the smallest).
#' @examples
#' gel_ladders()
#' @export
gel_ladders <- function() {
  tibble::tibble(
    name = vapply(ladder_catalog, `[[`, character(1), "name"),
    vendor = vapply(ladder_catalog, `[[`, character(1), "vendor"),
    catalog = vapply(ladder_catalog, `[[`, character(1), "catalog"),
    type = vapply(ladder_catalog, `[[`, character(1), "type"),
    unit = vapply(ladder_catalog, `[[`, character(1), "unit"),
    gel = vapply(ladder_catalog, `[[`, character(1), "gel"),
    sizes = lapply(ladder_catalog, `[[`, "sizes")
  )
}

find_ladder <- function(ladder, call = rlang::caller_env()) {
  names <- vapply(ladder_catalog, `[[`, character(1), "name")
  i <- match(tolower(ladder), tolower(names))
  if (!rlang::is_string(ladder) || is.na(i)) {
    cli::cli_abort(c(
      "Unknown ladder {.val {ladder}}.",
      "i" = "See {.fn gel_ladders} for the known ladders, or give the sizes with {.arg sizes}."
    ), call = call)
  }
  ladder_catalog[[i]]
}

# Sizes from the manufacturers' charts for the standard gel system. To be
# checked against the current data sheets before a release.
ladder_catalog <- list(
  list(
    name = "PageRuler Plus Prestained", vendor = "Thermo Fisher", catalog = "26619",
    type = "protein", unit = "kDa", gel = "Tris-glycine",
    sizes = c(250, 130, 100, 70, 55, 35, 25, 15, 10)
  ),
  list(
    name = "PageRuler Prestained", vendor = "Thermo Fisher", catalog = "26616",
    type = "protein", unit = "kDa", gel = "Tris-glycine",
    sizes = c(180, 130, 100, 70, 55, 40, 35, 25, 15, 10)
  ),
  list(
    name = "Spectra Multicolor Broad Range", vendor = "Thermo Fisher", catalog = "26634",
    type = "protein", unit = "kDa", gel = "Tris-glycine",
    sizes = c(260, 140, 100, 70, 50, 40, 35, 25, 15, 10)
  ),
  list(
    name = "Precision Plus Protein", vendor = "Bio-Rad",
    catalog = "1610374 (Dual Color), 1610373 (All Blue), 1610375 (Kaleidoscope)",
    type = "protein", unit = "kDa", gel = "Tris-glycine",
    sizes = c(250, 150, 100, 75, 50, 37, 25, 20, 15, 10)
  ),
  list(
    name = "GeneRuler 1 kb", vendor = "Thermo Fisher", catalog = "SM0311",
    type = "DNA", unit = "bp", gel = "agarose",
    sizes = c(10000, 8000, 6000, 5000, 4000, 3500, 3000, 2500, 2000, 1500, 1000, 750, 500, 250)
  ),
  list(
    name = "GeneRuler 100 bp Plus", vendor = "Thermo Fisher", catalog = "SM0321",
    type = "DNA", unit = "bp", gel = "agarose",
    sizes = c(3000, 2000, 1500, 1200, 1000, 900, 800, 700, 600, 500, 400, 300, 200, 100)
  ),
  list(
    name = "NEB 1 kb", vendor = "New England Biolabs", catalog = "N3232",
    type = "DNA", unit = "bp", gel = "agarose",
    sizes = c(10000, 8000, 6000, 5000, 4000, 3000, 2000, 1500, 1000, 500)
  )
)
