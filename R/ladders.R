#' Place size markers from a ladder
#'
#' Marks the bands of a ladder (molecular weight or DNA size marker) on an
#' image. The marks belong to the membrane, not to a strip: every strip cut
#' from an image of the same membrane shows the marks that fall inside it, as
#' ticks with sizes on its left side. Use [draw_strips()] to click the bands;
#' it writes the `place_ladder()` calls into a placement function (see
#' [load_placement()]). Choose the sizes shown with [adjust_ladder()].
#'
#' Sizes are either given directly with `sizes`, or taken from a ladder of
#' the catalogue (see [gel_ladders()]): name the ladder and the size of the
#' first band given (`anchor`), and the following bands get the next sizes of
#' the ladder. With both `ladder` and `sizes`, the sizes are checked against
#' the ladder, which is how [draw_strips()] writes the call: bands that were
#' skipped (faint, merged or cut off) are simply missing from `sizes`.
#'
#' @section Several images of a membrane: Images with the same `membrane`
#'   (see [read_blots()]) pool their ladder marks. Mark each band on the
#'   image where it is visible, with one `place_ladder()` call per image: for
#'   example the coloured bands of a prestained ladder in the red and the
#'   green channel of a fluorescent scan, or the whole ladder on the
#'   white-light image of a chemiluminescence blot, whose signal image does
#'   not show it. Strips from any image of the membrane show all its marks.
#'   A size marked on several images is placed at the mean position.
#'
#' @param gel A [tidygel()].
#' @param image Name of the image the bands were marked on.
#' @param x,y Positions of the bands, in relative coordinates of the image,
#'   one per band, usually from top to bottom.
#' @param sizes Sizes of the bands, one per position. `NA` for a band that
#'   is marked but not labelled.
#' @param ladder Name of a ladder in [gel_ladders()].
#' @param anchor Size of the first band, when `sizes` is not given.
#'
#' @returns The gel with the ladder placed. A new ladder for an image
#'   replaces the earlier one for that image; ladders on other images of the
#'   membrane are kept.
#' @examples
#' \dontrun{
#' gel |>
#'   place_ladder("pStat1_white", ladder = "Precision Plus Protein",
#'                x = c(0.05, 0.05, 0.05), y = c(0.21, 0.34, 0.52),
#'                sizes = c(150, 100, 75)) |>
#'   adjust_ladder(show = c(100, 75))
#' }
#' @export
place_ladder <- function(gel, image, x, y, sizes = NULL, ladder = NULL, anchor = NULL) {
  check_tidygel(gel)
  gel <- record_call(gel, "place_ladder", match.call(), environment())
  mc <- match.call()
  args <- strip_args(mc, environment())
  if (!rlang::is_string(image) || !image %in% gel$images$name) {
    cli::cli_abort(c(
      "{.arg image} must be the name of one of the gel's images.",
      "i" = "Images: {.val {gel$images$name}}.",
      "i" = if (is.character(image) && length(image) > 1)
        "To share marks between images, give them the same {.field membrane} and mark each band where it is visible."
    ))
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
    if (!is.numeric(sizes) || length(sizes) != length(x)) {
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
    unit = unit, ladder = if (is.null(entry)) NULL else entry$name, args = args
  )
  # a new ladder for an image replaces the earlier one
  gel$ladders <- Filter(function(l) l$image != image, gel$ladders)
  gel$ladders[[length(gel$ladders) + 1]] <- marks
  units <- unique(vapply(gel$ladders, `[[`, character(1), "unit"))
  if (length(units) > 1) {
    cli::cli_abort("All ladders of a gel must use the same unit, not {.val {units}}.")
  }
  gel
}

# The pooled marks of a membrane (of the image `image`), from all its
# images: x, y (relative), size and the image each was marked on. The sizes
# chosen with adjust_ladder() are kept; marks without size are dropped
# unless `all` is set.
membrane_marks <- function(gel, image, all = FALSE) {
  imgs <- membrane_images(gel, image)
  parts <- lapply(Filter(function(l) l$image %in% imgs, gel$ladders), function(l) {
    keep <- if (all) rep(TRUE, length(l$y)) else !is.na(l$sizes)
    if (!all && !is.null(gel$ladder_show)) keep <- keep & l$sizes %in% gel$ladder_show
    data.frame(x = l$x[keep], y = l$y[keep], size = l$sizes[keep], image = rep(l$image, sum(keep)))
  })
  do.call(rbind, c(list(data.frame(x = numeric(), y = numeric(), size = numeric(), image = character())), parts))
}

# Marks that fall inside a strip, as positions from the top of the strip
# (0 = top edge, 1 = bottom edge). A size marked on several images of the
# membrane is placed at the mean position.
strip_marks <- function(gel, strip) {
  m <- membrane_marks(gel, strip$image)
  if (nrow(m) == 0) {
    return(NULL)
  }
  image <- gel$images[gel$images$name == strip$image, ]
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

#' Choose the ladder sizes shown
#'
#' Strips show the ladder marks that fall inside them, as ticks with sizes
#' on their left side. Journals usually prefer a few, labelled sizes; choose
#' them here. The marks themselves come from [place_ladder()], usually in a
#' placement (see [load_placement()]).
#'
#' @param gel A [tidygel()].
#' @param show Sizes to show on the strips, in the unit of the ladders, for
#'   all membranes of the gel. `NULL` shows all marks with a size.
#'
#' @returns The gel with the sizes chosen.
#' @examples
#' \dontrun{
#' gel |> adjust_ladder(show = c(100, 75, 50))
#' }
#' @export
adjust_ladder <- function(gel, show = NULL) {
  check_tidygel(gel)
  gel <- record_call(gel, "adjust_ladder", match.call(), environment())
  if (!is.null(show) && (!is.numeric(show) || length(show) == 0 || anyNA(show))) {
    cli::cli_abort("{.arg show} must be a numeric vector of sizes, or {.code NULL} for all.")
  }
  gel$ladder_show <- show
  gel
}

#' Ladders
#'
#' The catalogue of ladders (molecular weight and DNA size markers) that
#' [place_ladder()] and [draw_strips()] know. Use the name in `ladder`. Ladders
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
