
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
  strips split into panels wherever lanes are left out; a warning for
  saturated pixels; the uncropped source images with the crop boxes
  marked;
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

1.  Read the images with `read_blots()`, give them names and say which
    show the same membrane.
2.  Start a gel with `tidygel()`, the number of lanes and a geometry
    folder, and label the lanes with `label_lanes()`.
3.  Draw the strips, fit the lane dividers and mark the ladders with the
    mouse in `draw_strips()`. It saves where you clicked in the geometry
    folder.
4.  Add the strips by name with `add_strip()`, adjust heights, labels
    and exposure in the code, and check the result with
    `preview_strips()` and by printing the gel.
5.  Save the gel with `save_gel()`, or place it in a tidylayouts figure,
    and save the source data with `save_source_data()`.

The examples below use one Western blot, cut into strips that were
probed for different proteins and imaged on a chemiluminescence imager.
The lane labels are placeholders.

### 1. Read the images

`read_blots()` takes files or folders of TIFF and PNG images and returns
one row per image. Pixels are read only when needed. Greyscale, RGB and
palette TIFFs (as written by chemiluminescence imagers) are supported. A
two-colour fluorescent scan gives one row per channel.

``` r
library(tidygels)

images <- read_blots("demo_images/WB4")
images[c("name", "channel", "width", "height", "max_value")]
#> # A tibble: 6 × 5
#>   name                                           channel width height max_value
#>   <chr>                                          <chr>   <int>  <int>     <dbl>
#> 1 20240116_Increment_RFP_10sed_HighR_Gel1_5      grey     3072   2048       127
#> 2 20240116_Increment_Vinculin_10sed_HighR_Gel1_3 grey     3072   2048       127
#> 3 20240116_Presision_pStat1_5min_Standard_Gel1   grey     1536   1024       127
#> 4 20240117_Increment_Stat1_10sec_HighR_Gel1_3    grey     3072   2048       127
#> 5 V_20240116_Increment_RFP_30sec_Standard_Gel1   grey     1536   1024       255
#> 6 V_20240116_Presision_pStat1_5min_Standard_Gel1 grey     1536   1024       255
```

`max_value` is the highest value the file can hold. These exports use
only 128 grey levels, so it is 127 for the signal images, not 255.
Saturated pixels are detected there.

File names of blot images are rarely meaningful, so give each image a
short name. The other verbs refer to images by this name.

``` r
images$name <- c("RFP", "Vinculin", "pStat1", "Stat1",
                 "RFP_white", "pStat1_white")
```

Images of the same membrane in the same position share the column
`membrane`. Their ladder marks are pooled: a band marked on one image
shows on strips from all of them. The channels of one file are one
membrane; separate files need to be joined by hand. Here the white-light
images of RFP and pStat1 show their membranes unmoved, so each joins its
signal image.

``` r
images$membrane <- c("RFP", "Vinculin", "pStat1", "Stat1",
                     "RFP", "pStat1")
```

### 2. Start a gel

A gel is one column of strips that share one set of lanes. Start it with
the number of lanes on the membrane, and label them with
`label_lanes()`: a character vector, or a data frame with one column per
header level. In all levels but the last, neighbouring lanes with the
same label are joined to one group label. A lane that is `NA` in all
levels is a ladder lane: it stays in the strips but gets no header.

This gel has 13 lanes: six samples, a ladder and six more samples. (The
membrane has one more ladder lane on the left, which the lines below
leave out.)

Where the strips and the ladder marks are on the images is kept in a
geometry folder, a few small CSV tables that `draw_strips()` writes. The
script names the folder; it doesn’t need to exist yet.

``` r
lanes <- data.frame(
  group  = c(rep("group A", 6), NA, rep("group B", 6)),
  sample = c(1:6, NA, 1:6)
)
gel <- tidygel(images, n_lanes = 13, geometry = "demo_images/WB4_geometry") |>
  label_lanes(lanes)
```

### 3. Draw the strips

``` r
gel <- draw_strips(gel)
```

The gadget shows the original images. Pick the membrane in the list at
the top and switch between its images (channels, white light) with the
buttons below it. There are two tools:

- **Line**: click the outer edge of the first band (on the left), then
  the outer edge of the last band (on the right). Each line becomes one
  strip. The box shows what will be cut out, divided into lanes. Lanes
  are rarely equally wide, so drag the dividers that don’t sit between
  the lanes. Later lines start with the first line’s dividers. You can
  also drag from one edge to the other. Drag the end of a line to move
  it.
- **Ladder**: choose the ladder and the size of the first band you mark,
  then click the ladder bands from top to bottom. The size of each mark
  is written next to it. Drag a mark to move it. Mark each band on the
  image where it is visible: images of one membrane show each other’s
  marks (lighter) and strips (faint).
- **Keys** act on the selected line end or mark: the arrow keys move it
  by a pixel, Backspace deletes it, Esc deselects. For a band that is
  faint, merged or cut off, select the mark below it and press S to skip
  a band.
- **Display range**: the two handles set the values shown as black and
  as white, to find faint bands or the ladder on a white-light image.
  “Auto” is a quick start. Each image keeps its own range. It only
  changes the display in the gadget and never reaches the figure.

When you click **Done**, the gadget writes the lines, the lane dividers
and the ladder marks to the geometry folder, and lists the strips to add
to the script:

``` r
#> ✔ Wrote 4 strips and 2 ladder marks to demo_images/WB4_geometry.
#> Add these strips to the script:
  add_strip("RFP") |>
  add_strip("Vinculin") |>
  add_strip("pStat1") |>
  add_strip("Stat1")
```

Each strip is named after its image; a second strip from the same image
becomes “RFP 2”. The folder holds measurements only, one row per line,
divider or mark, readable and editable by hand (see `?geometry_format`):

``` r
read.csv("demo_images/WB4_geometry/strips.csv")[c("strip", "from_x", "from_y", "to_x", "to_y")]
#>      strip from_x from_y   to_x   to_y
#> 1      RFP 0.1802 0.6714 0.7845 0.6069
#> 2 Vinculin 0.2403 0.6917 0.8316 0.6855
#> 3   pStat1 0.1837 0.5115 0.7750 0.5018
#> 4    Stat1 0.1249 0.5954 0.7244 0.5901
```

Everything the figure shows stays in the script: which strips and in
which order, heights, labels, lanes, exposure. To correct the lines
later, call `draw_strips()` on the finished gel: it shows the existing
lines and marks, and writes the folder again. Cancel writes nothing.

Without a geometry folder, the gadget prints the full calls instead,
with the points
(`add_strip("RFP", from = c(0.1802, 0.6714), to = ...)`), to paste into
the script. Points given in the code also win over the folder.

### 4. Adjust and check

A strip is defined by its line: the line sets the angle, the centre line
and the width of the strip. The strip spans exactly the line, and its
lane dividers divide it into lanes. The RFP strip below lies at an angle
of about 3 degrees in its image and comes out straight.

**Lanes come from the first strip.** Its dividers place the lane labels
and the group lines, and later strips take them over unless they have
their own `borders`. Here the ladder between the two groups sits in a
narrower gap, and the RFP strip’s dividers say so. Strips are never
stretched: each is scaled as a whole to the width of the figure, and a
warning tells you if a strip’s lanes are off from the first strip’s by
more than a quarter of a lane.

Click the outer edges of bands, not of empty lanes. Here the first lane
of the membrane is a ladder lane without a band in most strips, so the
gel starts at the first sample, and the lines run from the band in the
first sample lane to the band in the last. To keep such a lane, count it
in `n_lanes` and say which lanes the line runs between with `span`, for
example `add_strip("RFP", span = c(2, 14))`: lane 1 is then added on the
left, as wide as an average lane, and the span is saved in the geometry
folder the next time you draw. A line drawn from right to left rotates
the strip by 180 degrees, for a membrane that was scanned upside down.

The height is given in lanes: `height = 2` makes a strip twice as tall
as an average lane is wide. Use `above` and `below` when the bands are
not centred in the region you want to show. Every strip is labelled with
its image name on the right; change it with `label`. A thin black line
frames each strip; turn it off with `tidygels_options(border = FALSE)`.

The ladder marks were clicked on the pStat1 image, where the prestained
marker is visible. They come from the geometry folder and appear on
every strip cut from that image. (The sizes are for illustration.)

``` r
gel <- tidygel(images, n_lanes = 13, geometry = "demo_images/WB4_geometry") |>
  label_lanes(lanes) |>
  add_strip("RFP") |>
  add_strip("Vinculin", height = 0.7) |>
  add_strip("pStat1", height = 1.6) |>
  add_strip("Stat1")

gel
#> Warning: Strips with saturated pixels (at the end of the file's range):
#> • RFP: 1.9% of pixels
#> • Vinculin: 0.068% of pixels
#> • pStat1: <0.01% of pixels
#> • Stat1: 0.41% of pixels
#> ℹ Bands with saturated pixels can't be quantified; journals may ask for a shorter exposure.
```

<img src="man/figures/README-gel.png" alt="" width="514" />

The warning is real: these exposures have saturated bands. Bands with
saturated pixels can’t be quantified, and journals may ask for a shorter
exposure. Ladder lanes are not counted.

`preview_strips()` shows the lines, the lane borders and the crop boxes
on the original images.

``` r
gel |> preview_strips()
```

![](man/figures/README-preview-1.png)<!-- -->

The Vinculin strip takes over the RFP strip’s dividers. Its gap in the
middle is a little wider, so the lanes of the second group sit slightly
off the borders. Giving it its own `borders` would fit them, but it
stays as it is in the figure: strips are never stretched.

**Exposure.** The display range is linear and applies to the whole
strip. By default it runs from the 0.1st to the 99.9th percentile of the
strip’s pixels. Bands are always shown dark on a light background;
fluorescent scans are inverted automatically. Values can be percentiles
or numbers in the file’s units (as ImageJ / Fiji shows them).

``` r
gel |>
  adjust_exposure(max = "p95", strip = "Vinculin") |>
  adjust_exposure(min = 0, max = 127, strip = "RFP")
```

<img src="man/figures/README-exposure.png" alt="" width="514" />

**Size and labels.** An average lane is 4 mm wide by default. Lane
labels are horizontal if they fit their lane, otherwise vertical, or at
the angle you choose.

``` r
gel |>
  adjust_size(lane_width = 3) |>
  adjust_lane_labels(angle = 45, fontsize = 6)
```

<img src="man/figures/README-size.png" alt="" width="402" />

**Removing lanes.** `remove_lanes()` leaves lanes out of all strips.
Where lanes are left out between others, the strips are split into
panels with a white gap between them, as facets in ggplot2 (set the gap
with `tidygels_options(splice_gap = )`); the source data figure marks
them with a cross. Lanes keep their numbers and labels.

``` r
# samples 5 and 6 of group A are left out
gel |> remove_lanes(5:6)
```

<img src="man/figures/README-splice.png" alt="" width="460" />

``` r
# middle ladder left out
gel |> remove_lanes(7)
```

<img src="man/figures/README-splice2.png" alt="" width="501" />

**Reordering lanes.** `reorder_lanes()` shows the lanes in another
order, given by their numbers on the membrane, for example to group
samples that were loaded alternately. Wherever lanes that are not
neighbours on the membrane meet, the strips are split into panels there,
and the source data numbers every lane of a crop box by its position in
the figure. State the rearrangement in the figure legend.

``` r
# group B first
gel |> reorder_lanes(c(8:13, 7, 1:6))
```

<img src="man/figures/README-reorder.png" alt="" width="529" />

**Flipping.** `flip_gel()` mirrors the whole gel left to right, for a
membrane loaded or imaged the other way round. Lanes keep their labels,
and neighbours stay neighbours, so there are no splices. State it in the
figure legend.

``` r
gel |> flip_gel()
```

<img src="man/figures/README-flip.png" alt="" width="514" />

### 5. Save

``` r
gel |> save_gel("fig2b.pdf")
gel |> save_source_data("fig2b_source_data.pdf")
```

`save_source_data()` saves every original image uncropped, with its full
range of values, and the crop box of every strip marked and labelled, as
journals request with the source data of blots:

<img src="man/figures/README-source-data.png" alt="" width="680" />

In a figure with other panels, use the gel like a plot in
[tidylayouts](https://github.com/jbengler/tidylayouts). It is aligned on
its strips. Here, a placeholder stands in for a plot:

``` r
library(tidylayouts)

new_row(gel, dummy(name = "plot", color = "#0072B2")) |>
  layout_tags()
```

<img src="man/figures/README-layout.png" alt="" width="770" />

## Size markers

Ladder marks belong to the membrane: every strip cut from one of its
images shows the marks that fall inside it. Mark each band where it is
visible. A prestained ladder may show some bands in the red and others
in the green channel of a fluorescent scan, and the marker of a
chemiluminescence blot is often only visible in the white-light image.
The gadget saves the marks in the geometry folder; without one, it
prints an `add_ladder()` call per image (positions for illustration):

``` r
gel |>
  add_ladder("RFP_white", x = c(0.17, 0.17), y = c(0.55, 0.71),
             ladder = "Precision Plus Protein", sizes = c(75, 50))
```

Journals usually prefer a few labelled sizes; choose them with
`adjust_ladder()`:

``` r
gel |> adjust_ladder(show = c(75, 50))
```

Positions are relative, so the images may have different resolutions,
but the membrane must not have moved between them. The source data
(`save_source_data()`) shows the pooled marks on every image of the
membrane.

`gel_ladders()` lists the ladders tidygels knows. Check the sizes
against the data sheet for your gel system: ladders run differently in
different buffer systems. Any other ladder works by giving the sizes
directly.

``` r
gel_ladders()
#> # A tibble: 7 × 7
#>   name                           vendor              catalog                 type  unit  gel   sizes
#>   <chr>                          <chr>               <chr>                   <chr> <chr> <chr> <lis>
#> 1 PageRuler Plus Prestained      Thermo Fisher       26619                   prot… kDa   Tris… <dbl>
#> 2 PageRuler Prestained           Thermo Fisher       26616                   prot… kDa   Tris… <dbl>
#> 3 Spectra Multicolor Broad Range Thermo Fisher       26634                   prot… kDa   Tris… <dbl>
#> 4 Precision Plus Protein         Bio-Rad             1610374 (Dual Color), … prot… kDa   Tris… <dbl>
#> 5 GeneRuler 1 kb                 Thermo Fisher       SM0311                  DNA   bp    agar… <dbl>
#> 6 GeneRuler 100 bp Plus          Thermo Fisher       SM0321                  DNA   bp    agar… <dbl>
#> 7 NEB 1 kb                       New England Biolabs N3232                   DNA   bp    agar… <dbl>
```

## Current limits

- Strips are cut along a straight line: lanes that smile can only be
  fitted along the line, not up and down.
- No arrows for strips with several bands.
- No printed recipe for the methods section yet.
