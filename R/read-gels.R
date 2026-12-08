#' Read gel and blot images
#'
#' Reads the header of each image and returns a tibble with one row per
#' image, which [tidygel()] takes as input. Pixels are only read when they are
#' needed, and are then kept in memory for the rest of the session.
#'
#' Supported are TIFF files (greyscale, RGB and palette images, as exported by
#' scanners and chemiluminescence imagers) and PNG files.
#'
#' * **Greyscale** images give one row.
#' * **RGB** images give one row if all three channels are equal (a greyscale
#'   image stored as RGB), otherwise one row per channel that is not empty,
#'   for example the red and green channels of a two-colour fluorescent scan.
#'   An alpha channel is ignored.
#' * **Palette** images give one row with the palette index as value. The
#'   palette itself only tells where its ramp ends, which is used to detect
#'   saturated pixels.
#'
#' The other verbs refer to an image by its file name, without the folder:
#' `place_strip("RFP", file = "RFP_10sec.tif", ...)`, plus `channel` for one
#' channel of a file with several. File names must therefore be unique;
#' rename raw files that repeat a name in another folder.
#'
#' @section Membranes: Images of the same membrane in the same position, for
#'   example the channels of a two-colour fluorescent scan or the signal and
#'   the white-light image of a chemiluminescence imager, share the column
#'   `membrane`. Ladder marks are pooled across the images of a membrane:
#'   bands marked on one of them (see [place_ladder()]) are shown on strips
#'   from all of them. `membrane` is `NA` by default: each file is its own
#'   membrane, and the channels of one file are one membrane. Give images
#'   the same `membrane` when the membrane has not moved between them,
#'   matching on the file names (not on the row order), for example with
#'   `mutate(membrane = str_extract(file, "RFP|Vinculin|Stat1"))`; files
#'   that match nothing stay `NA`, their own membrane. Their resolution may
#'   differ, since all positions are relative to the image.
#'
#'   The membrane also names the strips: a strip's title in the figure
#'   defaults to the `membrane` of its image (see [add_strip()]), and
#'   [edit_workspace()] proposes it as key for a new strip and lists the
#'   images by membrane.
#'
#' @param paths Paths to image files, or to folders, in which case all TIFF
#'   and PNG files in them are read.
#'
#' @returns A tibble with columns `filepath`, `file` (the file name, as
#'   the other verbs take it in `file =`; for reading only, images are found
#'   by `filepath`), `membrane` (see the section below), `channel`,
#'   `width`, `height` (in pixels) and `max_value` (the
#'   highest value the file can hold, see Details).
#' @examples
#' \dontrun{
#' library(dplyr)
#' library(stringr)
#' # the white-light images show the same membranes as the signal images
#' images <- read_gels("blots") |>
#'   mutate(membrane = str_extract(file, "pStat1|Stat1|Vinculin"))
#' }
#' @export
read_gels <- function(paths) {
  if (!is.character(paths) || length(paths) == 0 || anyNA(paths)) {
    cli::cli_abort("{.arg paths} must be a character vector of files or folders.")
  }
  files <- unlist(lapply(paths, function(p) {
    if (dir.exists(p)) {
      list.files(p, pattern = "\\.(tiff?|png)$", ignore.case = TRUE, full.names = TRUE)
    } else {
      p
    }
  }))
  missing <- files[!file.exists(files)]
  if (length(missing) > 0) {
    cli::cli_abort("File{?s} not found: {.file {missing}}.")
  }
  if (length(files) == 0) {
    cli::cli_abort("No TIFF or PNG files found in {.file {paths}}.")
  }
  files <- unique(normalizePath(files))
  rows <- lapply(files, blot_rows)
  out <- do.call(rbind, rows)
  warn_repeated_files(out$filepath)
  out
}

# Images are referred to by file name: a name in two folders can't be told
# apart.
warn_repeated_files <- function(filepath, call = rlang::caller_env()) {
  files <- unique(filepath)
  dup <- unique(basename(files)[duplicated(basename(files))])
  if (length(dup) > 0) {
    cli::cli_warn(c(
      "File name{?s} {.file {dup}} {?is/are} used in more than one folder.",
      "i" = "Images are referred to by file name; rename the raw files to tell them apart."
    ), call = call)
  }
}

blot_rows <- function(file) {
  info <- read_image_file(file)
  channels <- names(info$channels)
  tibble::tibble(
    filepath = file,
    file = basename(file),
    membrane = NA_character_,
    channel = channels,
    width = info$width,
    height = info$height,
    max_value = info$max_value
  )
}

# Pixels --------------------------------------------------------------------------
#
# Pixel values are kept as they are stored (integers: grey value, channel value
# or palette index). Files are read once per session and cached by path and
# modification time.

pixel_cache <- new.env(parent = emptyenv())

read_image_file <- function(file, call = rlang::caller_env()) {
  key <- paste(file, file.mtime(file), sep = "#")
  if (!is.null(pixel_cache[[key]])) {
    return(pixel_cache[[key]])
  }
  ext <- tolower(tools::file_ext(file))
  info <- switch(ext,
    tif = ,
    tiff = read_tiff_image(file),
    png = read_png_image(file),
    cli::cli_abort("Can't read {.file {file}}: only TIFF and PNG files are supported.", call = call)
  )
  # keep a few files only: a HighR chemiluminescence image is ~25 MB as integers
  keys <- ls(pixel_cache)
  if (length(keys) >= 12) rm(list = keys[1], envir = pixel_cache)
  pixel_cache[[key]] <- info
  info
}

read_tiff_image <- function(file) {
  head <- quiet_tiff(tiff::readTIFF(file, payload = FALSE))
  # without payload, `tiff` returns the header as a data frame
  bits <- head$bits.per.sample[1] %||% 8L
  if (identical(head$color.space[1], "palette")) {
    x <- quiet_tiff(tiff::readTIFF(file, indexed = TRUE))
    lum <- colSums(attr(x, "color.map")[1:3, , drop = FALSE] * c(0.299, 0.587, 0.114))
    m <- x - 1L
    attributes(m) <- list(dim = dim(x))
    storage.mode(m) <- "integer"
    return(list(
      channels = list(grey = m), width = ncol(m), height = nrow(m),
      max_value = palette_ramp_end(lum)
    ))
  }
  x <- quiet_tiff(tiff::readTIFF(file, as.is = TRUE))
  max_value <- 2^bits - 1
  if (is.double(x)) {
    # `tiff` ignores `as.is` for RGB images and scales them to 0-1
    x <- round(x * max_value)
  }
  split_channels(x, max_value)
}

read_png_image <- function(file) {
  rlang::check_installed("png", reason = "to read PNG files.")
  x <- png::readPNG(file)
  bits <- attr(x, "bit.depth") %||% 8L
  max_value <- 2^bits - 1
  split_channels(round(x * max_value), max_value)
}

split_channels <- function(x, max_value) {
  to_int <- function(m) {
    attributes(m) <- list(dim = dim(m))
    storage.mode(m) <- "integer"
    m
  }
  if (length(dim(x)) == 2) {
    channels <- list(grey = to_int(x))
  } else {
    n <- dim(x)[3]
    planes <- lapply(seq_len(min(n, if (n %in% c(2, 4)) n - 1 else n)), function(i) to_int(x[, , i]))
    if (length(planes) == 1) {
      channels <- list(grey = planes[[1]])
    } else if (length(planes) == 3 && identical(planes[[1]], planes[[2]]) && identical(planes[[1]], planes[[3]])) {
      channels <- list(grey = planes[[1]])
    } else {
      names(planes) <- c("red", "green", "blue")[seq_along(planes)]
      keep <- vapply(planes, function(m) any(m != m[1]), logical(1))
      if (!any(keep)) keep[1] <- TRUE
      channels <- planes[keep]
    }
  }
  list(
    channels = channels, width = ncol(channels[[1]]), height = nrow(channels[[1]]),
    max_value = max_value
  )
}

# Chemiluminescence imagers often use only part of a 256-entry palette (for
# example 128 levels, the rest all black). Saturated pixels pile up at the end
# of the ramp, not at 255.
palette_ramp_end <- function(lum) {
  last <- length(lum)
  while (last > 1 && lum[last - 1] == lum[last]) last <- last - 1
  last - 1L
}

image_pixels <- function(image) {
  read_image_file(image$filepath)$channels[[image$channel]]
}

quiet_tiff <- function(expr) {
  withCallingHandlers(
    expr,
    warning = function(w) {
      if (grepl("Unknown field|TIFFReadDirectory|TIFFFetchNormalTag", conditionMessage(w))) {
        invokeRestart("muffleWarning")
      }
    }
  )
}
