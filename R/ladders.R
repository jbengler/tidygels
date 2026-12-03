#' Add size markers from a ladder
#'
#' Marks the bands of a ladder (molecular weight or DNA size marker) on an
#' image. The marks belong to the image, not to a strip: every strip cut from
#' the image shows the marks that fall inside it, as ticks with sizes on its
#' left side. Use [draw_strips()] to click the bands; it prints the matching
#' `add_ladder()` call.
#'
#' Sizes are either given directly with `sizes`, or taken from a ladder of
#' the catalogue (see [gel_ladders()]): name the ladder and the size of the
#' first band given (`anchor`), and the following bands get the next sizes of
#' the ladder. With both `ladder` and `sizes`, the sizes are checked against
#' the ladder, which is how [draw_strips()] prints the call: bands that were
#' skipped (faint, merged or cut off) are simply missing from `sizes`.
#'
#' @section Several images: When the marker is only visible in another image
#'   of the same membrane, for example the white-light image of a
#'   chemiluminescence blot, give the names of all images that show the same
#'   field of view in `image`: the marks are then used for strips from all of
#'   them. This only works if the membrane has not moved between the images.
#'   Positions are relative, so images of the same field of view at
#'   different resolutions are fine.
#'
#' @param gel A [tidygel()].
#' @param image Name of the image the bands were marked on, and of other
#'   images showing the same field of view (see the section below).
#' @param x,y Positions of the bands, in relative coordinates of the image,
#'   one per band, usually from top to bottom.
#' @param sizes Sizes of the bands, one per position. `NA` for a band that
#'   is marked but not labelled.
#' @param ladder Name of a ladder in [gel_ladders()].
#' @param anchor Size of the first band, when `sizes` is not given.
#' @param show Sizes to show on the strips. By default all marks that fall
#'   inside a strip. Journals usually prefer a few.
#'
#' @returns The gel with the ladder added. A new ladder for an image replaces
#'   the earlier one.
#' @examples
#' \dontrun{
#' gel |>
#'   add_ladder(c("white", "pStat1"), ladder = "Precision Plus Protein",
#'              x = c(0.05, 0.05, 0.05), y = c(0.21, 0.34, 0.52),
#'              sizes = c(150, 100, 75), show = c(100, 75))
#' }
#' @export
add_ladder <- function(gel, image, x, y, sizes = NULL, ladder = NULL, anchor = NULL, show = NULL) {
  check_tidygel(gel)
  mc <- match.call()
  args <- strip_args(mc, environment())
  if (!is.character(image) || length(image) < 1 || !all(image %in% gel$images$name)) {
    cli::cli_abort(c(
      "{.arg image} must be names of the gel's images.",
      "i" = "Images: {.val {gel$images$name}}."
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
  if (!is.null(show) && !is.numeric(show)) {
    cli::cli_abort("{.arg show} must be a numeric vector of sizes.")
  }
  unit <- if (is.null(entry)) "kDa" else entry$unit
  marks <- list(
    image = image, x = as.numeric(x), y = as.numeric(y), sizes = as.numeric(sizes),
    unit = unit, show = show, ladder = if (is.null(entry)) NULL else entry$name, args = args
  )
  # a new ladder for an image replaces the earlier one
  gel$ladders <- Filter(function(l) !any(l$image %in% image), gel$ladders)
  gel$ladders[[length(gel$ladders) + 1]] <- marks
  units <- unique(vapply(gel$ladders, `[[`, character(1), "unit"))
  if (length(units) > 1) {
    cli::cli_abort("All ladders of a gel must use the same unit, not {.val {units}}.")
  }
  gel
}

# Marks that fall inside a strip, as positions from the top of the strip
# (0 = top edge, 1 = bottom edge).
strip_marks <- function(gel, strip) {
  ladder <- Find(function(l) strip$image %in% l$image, gel$ladders)
  if (is.null(ladder)) {
    return(NULL)
  }
  image <- gel$images[gel$images$name == strip$image, ]
  fr <- strip_frame(strip, image)
  p <- image_to_frame(fr, ladder$x * image$width, ladder$y * image$height)
  pos <- (p$v + fr$above) / (fr$above + fr$below)
  keep <- pos >= 0 & pos <= 1 & !is.na(ladder$sizes)
  if (!is.null(ladder$show)) keep <- keep & ladder$sizes %in% ladder$show
  if (!any(keep)) {
    return(NULL)
  }
  data.frame(pos = pos[keep], size = ladder$sizes[keep])
}

#' Ladders
#'
#' The catalogue of ladders (molecular weight and DNA size markers) that
#' [add_ladder()] and [draw_strips()] know. Use the name in `ladder`. Ladders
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
