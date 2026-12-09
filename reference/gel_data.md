# The data of a gel figure

Holds what is decided by looking at the images: the images, the lanes,
and where strips, ladders and bands are marked
([`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md),
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md),
[`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)).
[`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md)
makes a figure from it, which only says how to show what the data holds:
one data object can feed several figures.

## Usage

``` r
gel_data(images, lanes)
```

## Arguments

- images:

  A data frame of images from
  [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md).
  Images are referred to by their file name. Images with the same
  `membrane` share their ladder marks (see
  [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md));
  without this column, every file is its own membrane.

- lanes:

  The lanes of the membranes, counting all lanes the strips run across,
  including ladder lanes and lanes to be left out of the figure with
  [`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md).
  One of:

  - a number: that many lanes, without labels;

  - a character vector: one label per lane;

  - a data frame: one row per lane and one column per header level, from
    top to bottom. In all levels but the last, neighbouring lanes with
    the same label are joined to one group label with a line underneath,
    for example the treatment above the individual samples.

  A lane whose labels are all `NA` is a ladder lane (or a spacer): it
  gets no header, and saturated pixels in it are not counted. Use `""`
  for a lane without a label.
  [`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
  draws the lane dividers from the number of lanes.

## Value

A `gel_data` object.

## Details

The usual way to mark them is
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md):
its "Copy code" prints the whole assignment, `gel_data()` and the
`mark_*()` calls, to paste over the old one. Define `images` and `lanes`
above it as variables: the printed code repeats the names it was given,
and can't write back the code that made them.

## Examples

``` r
if (FALSE) { # \dontrun{
images <- read_gels("blots")
lanes <- c(NA, "ctrl", "ctrl", "IFN", "IFN")

# Data from gel_gadget(blots)
blots <-
  gel_data(images, lanes = lanes) |>
  mark_strip("pStat1", file = "pStat1.tif",
              from = c(0.12, 0.43), to = c(0.88, 0.45))

# gel_gadget(blots)

tidygel(blots) |>
  add_strip("pStat1")
} # }
```
