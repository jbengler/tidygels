
<!-- README.md is generated from README.Rmd. Please edit that file -->

# tidygels

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
<!-- badges: end -->

tidygels compiles images of Western blots, PCR gels, Northern blots and
similar into publication figures. It is a sibling of
[tidyplots](https://github.com/jbengler/tidyplots) and
[tidymontage](https://github.com/jbengler/tidymontage): images go in,
strips and labels are added with pipeable verbs, and a figure of exact
physical size comes out, ready to be placed next to tidyplots with
[tidylayouts](https://github.com/jbengler/tidylayouts).

Real blot images have few conventions to rely on: hand-cut strips at
different angles, exports at different resolutions, contrast already
applied, file names that don’t match. So tidygels doesn’t try to detect
anything. You place every strip by hand, with one line drawn across the
bands, and tidygels takes care of the rest:

- **consistent layout**: exact lane widths in mm, lane headers aligned
  with the lanes, protein labels and size markers;
- **journal rules**: linear contrast only, applied to whole strips;
  splice lines wherever lanes are left out; a warning for saturated
  pixels; the uncropped source images with the crop boxes marked;
- **re-running instead of redoing**: a different exposure, lane order or
  strip height is a change of one number in your script.

## Installation

You can install the development version of tidygels from
[GitHub](https://github.com/jbengler/tidygels) with:

``` r
# install.packages("pak")
pak::pak("jbengler/tidygels")
```

tidygels is experimental: functions and arguments may still change. The
gadget needs the shiny and miniUI packages.

## The workflow

1.  Read the images with `read_blots()` and give them names.
2.  Start a gel with `tidygel()` and its lanes.
3.  Draw the strips and mark the ladders with the mouse in
    `draw_strips()`. It prints the code; paste it into your script.
4.  Adjust heights, labels and exposure in the code, and check the
    result with `preview_strips()` and by printing the gel.
5.  Save the gel with `save_gel()`, or place it in a tidylayouts figure,
    and save the source data with `save_source_data()`.

### 1. Read the images

`read_blots()` takes files or folders of TIFF and PNG images and returns
one row per image. Pixels are read only when needed. Greyscale, RGB and
palette TIFFs (as written by chemiluminescence imagers) are supported. A
two-colour fluorescent scan gives one row per channel.

``` r
library(tidygels)

images <- read_blots("blots/2024-01-16")
images
#> # A tibble: 4 x 6
#>   name                                       file  channel width height max_value
#>   <chr>                                      <chr> <chr>   <int>  <int>     <dbl>
#> 1 20240116_Increment_RFP_10sed_HighR_Gel1_5  /...  grey     3072   2048       127
#> ...
```

File names of blot images are rarely meaningful, so give each image a
short name. The other verbs refer to images by this name.

``` r
images$name <- c("RFP", "Vinculin", "pStat1", "Stat1")
```

### 2. Start a gel

A gel is one column of strips that share one set of lanes. Give the
lanes as a character vector, or as a data frame with one column per
header level. In all levels but the last, neighbouring lanes with the
same label are joined to one group label. A lane that is `NA` in all
levels is a ladder lane: it stays in the strips but gets no header.

``` r
lanes <- data.frame(
  treatment = c(NA, "ctrl", "ctrl", "ctrl", "IFN", "IFN", "IFN"),
  time      = c(NA, "0 h", "1 h", "6 h", "0 h", "1 h", "6 h")
)

gel <- tidygel(images, lanes)
```

### 3. Draw the strips

``` r
gel <- draw_strips(gel)
```

The gadget shows the original images with two tools:

- **Line**: click the centre of the first lane, then the centre of the
  last lane. Each line becomes one strip. The box shows what will be cut
  out, with ticks at the lane centres, so you see at once if you clicked
  the wrong lane. Click the end of a line to select it, then click where
  it should go.
- **Ladder**: choose the ladder and the size of the first band you mark,
  then click the ladder bands from top to bottom. The size of each mark
  is written next to it. If a band is faint, merged or cut off, select
  the mark below it and click “Skip a band”.
- **High contrast** only changes the display, to find faint bands. It
  never reaches the figure.

When you click **Done**, the gadget prints the code, for example:

``` r
  add_strip("pStat1", from = c(0.162, 0.405), to = c(0.737, 0.4)) |>
  add_strip("Vinculin", from = c(0.225, 0.69), to = c(0.82, 0.682)) |>
  add_ladder("pStat1", x = c(0.162, 0.162), y = c(0.474, 0.562),
             ladder = "Precision Plus Protein", sizes = c(75, 50))
```

Paste it into your script after `tidygel()`. The script is the only
record of the figure. To correct the lines later, call `draw_strips()`
on the finished gel: it shows the existing lines and marks, and prints
the calls again with the new points, keeping all arguments you added
yourself.

### 4. Adjust and check

A strip is defined by its line: the line sets the angle, the centre line
and the width of the strip. Lanes are spaced evenly along it, and the
strip extends half a lane beyond each end. If you draw the line from
right to left, the strip is rotated by 180 degrees, for a membrane that
was scanned upside down.

The height is given in lanes: `height = 2` makes a strip twice as tall
as a lane is wide. Use `above` and `below` when the bands are not
centred in the region you want to show. Every strip is labelled with its
image name on the right; change it with `label`.

``` r
gel <- tidygel(images, lanes) |>
  add_strip("pStat1", from = c(0.162, 0.405), to = c(0.737, 0.4),
            above = 0.4, below = 2.6, label = "pStat1 (Y701)") |>
  add_strip("Vinculin", from = c(0.225, 0.69), to = c(0.82, 0.682), height = 1.4) |>
  add_ladder("pStat1", x = c(0.162, 0.162), y = c(0.474, 0.562),
             ladder = "Precision Plus Protein", sizes = c(75, 50))

gel                   # draws the gel
gel |> preview_strips()   # lines, lanes and crop boxes on the original images
```

**Exposure.** The display range is linear and applies to the whole
strip. By default it runs from the 0.1st to the 99.9th percentile of the
strip’s pixels. Bands are always shown dark on a light background;
fluorescent scans are inverted automatically.

``` r
gel |>
  adjust_exposure(max = "p99.5") |>                      # all strips
  adjust_exposure(min = 2, max = 120, strip = "Vinculin")  # one strip, in file units
```

If a strip contains saturated pixels (at the end of the file’s range,
for example 127 in many chemiluminescence exports), you get a warning
with the share of saturated pixels. Ladder lanes are not counted.

**Size.** All lanes have the same width, 4 mm by default:

``` r
gel |> adjust_size(lane_width = 5)
gel |> adjust_size(width = 60)   # all lanes together
```

**Splicing.** To leave out lanes of a membrane, say which lanes along
the line to show. Gaps and reordering are marked with splice lines.

``` r
# the line spans 14 lanes; lanes 6 to 8 are left out
add_strip("Stat1", from = c(0.15, 0.5), to = c(0.85, 0.5), n_lanes = 14,
          lanes = c(1:5, 9:14))
```

### 5. Save

``` r
gel |> save_gel("fig2b.pdf")
gel |> save_source_data("fig2b_source_data.pdf")
```

`save_source_data()` saves every original image uncropped, with its full
range of values, and the crop box of every strip marked and labelled, as
journals request with the source data of blots.

In a figure with other panels, use the gel like a plot in tidylayouts.
It is aligned on its strips:

``` r
library(tidylayouts)
new_row(my_tidyplot, gel) |> save_layout("fig2.pdf")
```

## Size markers

`add_ladder()` marks the bands of a ladder on an image. The marks belong
to the image: every strip cut from it shows the marks that fall inside
it. When the marker is only visible in another image of the same
membrane, for example the white-light image of a chemiluminescence blot,
give both image names, as long as the membrane hasn’t moved between the
two images:

``` r
add_ladder(c("pStat1_white", "pStat1"), x = ..., y = ...,
           ladder = "Precision Plus Protein", sizes = c(100, 75, 50), show = c(75, 50))
```

`gel_ladders()` lists the ladders tidygels knows. Check the sizes
against the data sheet for your gel system: ladders run differently in
different buffer systems. Any other ladder works by giving the sizes
directly.

## Current limits

- Lanes are spaced evenly along the line; uneven lanes can’t be placed
  yet.
- No arrows for strips with several bands.
- No printed recipe for the methods section yet.
