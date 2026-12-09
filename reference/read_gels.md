# Read gel and blot images

Reads the header of each image and returns a tibble with one row per
image, which
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
takes as input. Pixels are only read when they are needed, and are then
kept in memory for the rest of the session.

## Usage

``` r
read_gels(paths)
```

## Arguments

- paths:

  Paths to image files, or to folders, in which case all TIFF and PNG
  files in them are read.

## Value

A tibble with columns `filepath`, `file` (the file name, as the other
verbs take it in `file =`; for reading only, images are found by
`filepath`), `membrane` (see the section below), `channel`, `width`,
`height` (in pixels) and `max_value` (the highest value the file can
hold, see Details).

## Details

Supported are TIFF files (greyscale, RGB and palette images, as exported
by scanners and chemiluminescence imagers) and PNG files.

- **Greyscale** images give one row.

- **RGB** images give one row if all three channels are equal (a
  greyscale image stored as RGB), otherwise one row per channel that is
  not empty, for example the red and green channels of a two-colour
  fluorescent scan. An alpha channel is ignored.

- **Palette** images give one row with the palette index as value. The
  palette itself only tells where its ramp ends, which is used to detect
  saturated pixels.

The other verbs refer to an image by its file name, without the folder:
`mark_strip("RFP", file = "RFP_10sec.tif", ...)`, plus `channel` for one
channel of a file with several. File names must therefore be unique;
rename raw files that repeat a name in another folder.

## Membranes

Images of the same membrane in the same position, for example the
channels of a two-colour fluorescent scan or the signal and the
white-light image of a chemiluminescence imager, share the column
`membrane`. Ladder marks are pooled across the images of a membrane:
bands marked on one of them (see
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md))
are shown on strips from all of them. `membrane` is `NA` by default:
each file is its own membrane, and the channels of one file are one
membrane. Give images the same `membrane` when the membrane has not
moved between them, matching on the file names (not on the row order),
for example with
`mutate(membrane = str_extract(file, "RFP|Vinculin|Stat1"))`; files that
match nothing stay `NA`, their own membrane. Their resolution may
differ, since all positions are relative to the image.

The membrane also names the strips: a strip's title in the figure
defaults to the `membrane` of its image (see
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)),
and
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
proposes it as key for a new strip and lists the images by membrane.

## Examples

``` r
if (FALSE) { # \dontrun{
library(dplyr)
library(stringr)
# the white-light images show the same membranes as the signal images
images <- read_gels("blots") |>
  mutate(membrane = str_extract(file, "pStat1|Stat1|Vinculin"))
} # }
```
