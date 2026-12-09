# tidygels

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
anything. You mark every strip by hand, with one line drawn across the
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

1.  Read the images with
    [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md)
    and say which show the same membrane.
2.  Make the gel’s data with
    [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md):
    the images and the lanes, their number or their labels.
3.  Mark the strips, fit the lane dividers and mark the ladders with the
    mouse in
    [`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md).
    It returns the data as code, which you paste into the script.
4.  Make a figure from the data with
    [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md),
    add the strips by key with
    [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md),
    adjust heights, labels and exposure in the code, and check the
    result by printing the gel.
5.  Save the gel with
    [`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md),
    or place it in a tidylayouts figure, and save the uncropped gels for
    the source data with
    [`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md).

Data and figure are kept apart: the data says what is on the images, the
figure only how to show it. The script is the record: raw images in,
figure out, every decision in between written as code.

The examples below use one Western blot, cut into strips that were
probed for different proteins and imaged on a chemiluminescence imager.
The lane labels are placeholders.

### 1. Read the images

[`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md)
takes files or folders of TIFF and PNG images and returns one row per
image. Pixels are read only when needed. Greyscale, RGB and palette
TIFFs (as written by chemiluminescence imagers) are supported. A
two-colour fluorescent scan gives one row per channel.

``` r

library(tidygels)

images <- read_gels("demo_images/WB4")
images[c("file", "channel", "width", "height", "max_value")]
#> # A tibble: 6 x 5
#>   file                                               channel width height max_value
#>   <chr>                                              <chr>   <int>  <int>     <dbl>
#> 1 20240116_Increment_RFP_10sed_HighR_Gel1_5.tif      grey     3072   2048       127
#> 2 20240116_Increment_Vinculin_10sed_HighR_Gel1_3.tif grey     3072   2048       127
#> 3 20240116_Presision_pStat1_5min_Standard_Gel1.tif   grey     1536   1024       127
#> 4 20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif    grey     3072   2048       127
#> 5 V_20240116_Increment_RFP_30sec_Standard_Gel1.tif   grey     1536   1024       255
#> 6 V_20240116_Presision_pStat1_5min_Standard_Gel1.tif grey     1536   1024       255
```

`max_value` is the highest value the file can hold. These exports use
only 128 grey levels, so it is 127 for the signal images, not 255.
Saturated pixels are detected there.

The other verbs refer to an image by its file name, without the folder
(`file = "...tif"`), so the files can move. File names must be unique:
rename raw files that repeat a name in another folder.

Images of the same membrane in the same position share the column
`membrane`. Their ladder marks are pooled: a band marked on one image
shows on strips from all of them. `membrane` is `NA` by default: each
file is its own membrane, and the channels of one file are one membrane.
Separate files are joined by matching on their names (never on the row
order). Here the white-light images (`V_...`) of RFP and pStat1 show
their membranes unmoved, so each joins its signal image:

``` r

images$membrane <- regmatches(images$file, regexpr("RFP|Vinculin|pStat1|Stat1", images$file))
images[c("file", "membrane")]
#> # A tibble: 6 x 2
#>   file                                               membrane
#>   <chr>                                              <chr>   
#> 1 20240116_Increment_RFP_10sed_HighR_Gel1_5.tif      RFP     
#> 2 20240116_Increment_Vinculin_10sed_HighR_Gel1_3.tif Vinculin
#> 3 20240116_Presision_pStat1_5min_Standard_Gel1.tif   pStat1  
#> 4 20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif    Stat1   
#> 5 V_20240116_Increment_RFP_30sec_Standard_Gel1.tif   RFP     
#> 6 V_20240116_Presision_pStat1_5min_Standard_Gel1.tif pStat1
```

(With stringr:
`mutate(images, membrane = str_extract(file, "RFP|Vinculin|pStat1|Stat1"))`;
a file that matches nothing stays `NA`, its own membrane.) The membrane
also names the strips: it is the default title of a strip in the figure,
and the gadget proposes it as the key of a new strip.

### 2. Make the gel’s data

A gel is one column of strips that share one set of lanes. Its data
holds the images and the lanes: their number, or their labels as a
character vector or a data frame with one column per header level. In
all levels but the last, neighbouring lanes with the same label are
joined to one group label. A lane that is `NA` in all levels is a ladder
lane: it stays in the strips but gets no header.

This gel has 13 lanes: six samples, a ladder and six more samples. (The
membrane has one more ladder lane on the left, which the lines below
leave out.)

``` r

lanes <- data.frame(
  group  = c(rep("group A", 6), NA, rep("group B", 6)),
  sample = c(1:6, NA, 1:6)
)
```

``` r

blots <- gel_data(images, lanes = lanes)
```

### 3. Mark the strips

Where the strips, the ladder marks and the band marks are on the images
is data too: decisions made by looking at the images. Open the gadget on
the data:

``` r

gel_gadget(blots)
```

The gadget shows the original images. Pick the membrane in the list at
the top and switch between its images (channels, white light) with the
numbered buttons below it, or the keys 1 to 9; the file name of the
image shown is written above it. There are three tools:

- **Line**: click the outer edge of the first band (on the left), then
  the outer edge of the last band (on the right). Each line becomes one
  strip. The box shows the lanes that will be cut out; its height
  belongs to the figure, so the box is open at the top and bottom. Lanes
  are rarely equally wide, so drag the dividers that don’t sit between
  the lanes. Later lines start with the first line’s dividers. You can
  also drag from one edge to the other. Drag the end of a line to move
  it.
- **Ladder**: choose the ladder and the size of the first band you mark,
  then click the ladder bands from top to bottom. The size of each mark
  is written next to it. Drag a mark to move it. Mark each band on the
  image where it is visible: images of one membrane show each other’s
  marks (lighter) and strips (faint).
- **Bands**: click on each band that gets its own label, for a strip
  that shows two proteins (phospho and total, two isoforms). The texts
  come from the figure (see below).
- **Strip keys**: a new strip gets the membrane of its image as its key
  (else the file name), then “RFP_2” for a second one. Right after
  drawing, the key is selected in the field “Strip key”: type a
  meaningful one (such as “Vinculin_Bok”) and press Enter; Esc keeps the
  old one. To rename a strip later, select a line end. Figures add
  strips by key.
- **Keys** act on the selected line end or mark: the arrow keys move it
  by a pixel, Backspace deletes it, Esc deselects. For a band that is
  faint, merged or cut off, select the mark below it and press S to skip
  a band.
- **Display range**: the two handles set the values shown as black and
  as white, to find faint bands or the ladder on a white-light image.
  “Auto” is a quick start. Each image keeps its own range. It only
  changes the display in the gadget and never reaches the figure.

When you click **Copy code**, the gadget prints the code that builds the
data and copies it to the clipboard:

``` r

#> ✔ Copied the code for `blots` to the clipboard: paste it over the old assignment.
```

Paste it over the `blots <- gel_data(...)` line:

``` r

# Data from gel_gadget(blots)
blots <-
  gel_data(images, lanes = lanes) |>
  mark_strip("RFP", file = "20240116_Increment_RFP_10sed_HighR_Gel1_5.tif",
              from = c(0.1802, 0.6714), to = c(0.7845, 0.6069),
              lane_borders = c(0.0791, 0.1581, 0.2372, 0.3162, 0.3953, 0.4743, 0.5257,
                               0.6047, 0.6838, 0.7628, 0.8419, 0.9209)) |>
  mark_strip("Vinculin", file = "20240116_Increment_Vinculin_10sed_HighR_Gel1_3.tif",
              from = c(0.2403, 0.6917), to = c(0.8316, 0.6855)) |>
  mark_strip("pStat1", file = "20240116_Presision_pStat1_5min_Standard_Gel1.tif",
              from = c(0.1837, 0.5115), to = c(0.775, 0.5018)) |>
  mark_strip("Stat1", file = "20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif",
              from = c(0.1249, 0.5954), to = c(0.7244, 0.5901)) |>
  mark_ladder(file = "20240116_Presision_pStat1_5min_Standard_Gel1.tif",
               x = c(0.162, 0.162), y = c(0.474, 0.562),
               ladder = "Precision Plus Protein", sizes = c(75, 50)) |>
  mark_bands(file = "20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif",
                    x = c(0.3, 0.3), y = c(0.595, 0.615))

# gel_gadget(blots)
```

The first line says which data the code builds and how to open it again.
To correct the lines later, run `gel_gadget(blots)` again: “Copy code”
prints the whole assignment again, to paste over the old one. `mark_*()`
calls typed by hand are kept, comments inside the assignment are not.
Cancel prints “No changes”. The gadget never changes the data and writes
no file.

The code names `images` and `lanes` as
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
was given them, so define them above it. When they were given as code
(`read_gels("blots") |> gel_data(lanes = 13)`), “Copy code” can’t write
that back: it writes `images` and says to define it.

Printing the data lists its membranes, files and marks:

``` r

blots
#> <gel_data> 6 images, 13 lanes
#> Membrane RFP:
#>   20240116_Increment_RFP_10sed_HighR_Gel1_5.tif: strip RFP
#> Membrane Vinculin:
#>   20240116_Increment_Vinculin_10sed_HighR_Gel1_3.tif: strip Vinculin
#> Membrane pStat1:
#>   20240116_Presision_pStat1_5min_Standard_Gel1.tif: strip pStat1, ladder marks (2)
#> Membrane Stat1:
#>   20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif: strip Stat1, band marks (2)
```

### 4. Adjust and check

A strip is defined by its line: the line sets the angle, the centre line
and the width of the strip. The strip spans exactly the line, and its
lane dividers divide it into lanes. The RFP strip below lies at an angle
of about 3 degrees in its image and comes out straight.

**Lanes come from the first strip.** Its dividers place the lane labels
and the group lines, and later strips take them over unless they have
their own `lane_borders`. Here the ladder between the two groups sits in
a narrower gap, and the RFP strip’s dividers say so. Strips are never
stretched: each is scaled as a whole to the width of the figure, and a
warning tells you if a strip’s lanes are off from the first strip’s by
more than a quarter of a lane.

Click the outer edges of bands, not of empty lanes. Here the first lane
of the membrane is a ladder lane without a band in most strips, so the
gel starts at the first sample, and the lines run from the band in the
first sample lane to the band in the last. To keep such a lane, count it
in `lanes` and say which lanes the line runs between with `span`, for
example `mark_strip("RFP", span = c(2, 14))`: lane 1 is then added on
the left, as wide as an average lane, and the span is printed with the
strip the next time you edit the data. A line drawn from right to left
rotates the strip by 180 degrees, for a membrane that was scanned upside
down.

The height is given in lanes: `height = 2` makes a strip twice as tall
as an average lane is wide. Use `above` and `below` when the bands are
not centred in the region you want to show. Every strip is labelled on
the right with the membrane of its image, else its key; change it with
`label`. A thin black line frames each strip; turn it off with
`tidygels_options(border = FALSE)`.

**Several labels per strip.** The Stat1 antibody detects two isoforms, a
doublet in every lane. Both bands were marked with the Bands tool, and
the labels are given in `bands`, from top to bottom. Each label points
at its band; bands this close get a stepped pointer, so the labels don’t
overlap. The number of labels must match the marked bands in the strip.

The ladder marks were clicked on the pStat1 image, where the prestained
marker is visible. They come from the data and appear on every strip cut
from that membrane; `add_strip(ladder = FALSE)` leaves them out of one
strip. (The sizes are for illustration.)

[`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md)
makes a figure from the data. Its verbs only say how to show what the
data holds: which strips and in which order, heights, labels, exposure.
They never change the data; a strip that is missing is marked in the
data, and the figure made again. One data object can feed several
figures. Printing the gel lists which strips are added and which only
marked, and the ladder sizes and band marks each added strip found.

``` r

gel <- tidygel(blots) |>
  add_strip("RFP") |>
  add_strip("Vinculin", height = 0.7) |>
  add_strip("pStat1", height = 1.6) |>
  add_strip("Stat1", bands = c("STAT1α", "STAT1β"))

gel
#> Warning: Strips with saturated pixels (at the end of the file's range):
#> * RFP: 1.9% of pixels
#> * Vinculin: 0.068% of pixels
#> * pStat1: <0.01% of pixels
#> * Stat1: 0.41% of pixels
#> i Bands with saturated pixels can't be quantified; journals may ask for a shorter exposure.
#> Warning: The labels of strip "Vinculin" need more height than the strip has; they reach beyond it.
#> i Make the strip taller, the font smaller, or leave out a label.
#> Saved the gel to 'man/figures/README-gel.png'.
```

![](reference/figures/README-gel.png)

The warning is real: these exposures have saturated bands. Bands with
saturated pixels can’t be quantified, and journals may ask for a shorter
exposure. Ladder lanes are not counted.

The Vinculin strip takes over the RFP strip’s dividers. Its gap in the
middle is a little wider, so in the gadget the lanes of the second group
sit slightly off the dividers. Giving it its own `lane_borders` would
fit them, but it stays as it is in the figure: strips are never
stretched.

**Exposure.** The display range is linear and applies to the whole
strip. By default it runs from the 0.1st to the 99.9th percentile of the
strip’s pixels. Bands are always shown dark on a light background;
fluorescent scans are inverted automatically. Values can be percentiles
or numbers in the file’s units (as ImageJ / Fiji shows them).

``` r

gel |>
  adjust_exposure(max = "p95", strip = "Vinculin") |>
  adjust_exposure(min = 0, max = 127, strip = "RFP")
#> Saved the gel to 'man/figures/README-exposure.png'.
```

![](reference/figures/README-exposure.png)

**Size and labels.** An average lane is 4 mm wide by default. Lane
labels are horizontal if they fit their lane, otherwise vertical, or at
the angle you choose.

``` r

gel |>
  adjust_size(lane_width = 3) |>
  adjust_lane_labels(angle = 45, fontsize = 6)
#> Saved the gel to 'man/figures/README-size.png'.
```

![](reference/figures/README-size.png)

**Removing lanes.**
[`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md)
leaves lanes out of all strips. Where lanes are left out between others,
the strips are split into panels with a white gap between them, as
facets in ggplot2 (set the gap with `tidygels_options(splice_gap = )`);
the source data figure marks them with a cross. Lanes keep their numbers
and labels.

``` r

# samples 5 and 6 of group A are left out
gel |> remove_lanes(5:6)
#> Saved the gel to 'man/figures/README-splice.png'.
```

![](reference/figures/README-splice.png)

``` r

# middle ladder left out
gel |> remove_lanes(7)
#> Saved the gel to 'man/figures/README-splice2.png'.
```

![](reference/figures/README-splice2.png)

**Reordering lanes.**
[`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md)
shows the lanes in another order, given by their numbers on the
membrane, for example to group samples that were loaded alternately.
Wherever lanes that are not neighbours on the membrane meet, the strips
are split into panels there, and the uncropped gels number every lane of
a crop box by its position in the figure. State the rearrangement in the
figure legend.

``` r

# group B first
gel |> reorder_lanes(c(8:13, 7, 1:6))
#> Saved the gel to 'man/figures/README-reorder.png'.
```

![](reference/figures/README-reorder.png)

``` r

# group B first
gel |> reorder_lanes(c(3,5,4,2,1,7,6,8,9,12,11,13,10)) |> 
  remove_lanes(7)
#> Saved the gel to 'man/figures/README-reorder2.png'.
```

![](reference/figures/README-reorder2.png)

**Flipping.**
[`flip_gel()`](https://jbengler.github.io/tidygels/reference/flip_gel.md)
mirrors the whole gel left to right, for a membrane loaded or imaged the
other way round. Lanes keep their labels, and neighbours stay
neighbours, so there are no splices. State it in the figure legend.

``` r

gel |> flip_gel()
#> Saved the gel to 'man/figures/README-flip.png'.
```

![](reference/figures/README-flip.png)

### 5. Save

``` r

gel |> save_gel("fig2b.pdf")
gel |> save_uncropped_gels("fig2b_uncropped.pdf")
```

Both return the gel, so it is drawn after saving and the pipe can go on.
Each has a `view_` companion that only draws:
[`view_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
(the gel at its size, also in the middle of a pipe) and
[`view_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
(the overview below, to check it before saving).

[`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
saves every original image uncropped, with its full range of values, and
the crop box of every strip marked and labelled, as journals request
with the source data of blots. The ladder sizes are given as ticks in
the margin, at the height of their bands, so the marker bands themselves
stay visible:

![](reference/figures/README-source-data.png)

In a figure with other panels, use the gel like a plot in
[tidylayouts](https://github.com/jbengler/tidylayouts). It is aligned on
its strips. Here, a placeholder stands in for a plot:

``` r

library(tidylayouts)

new_row(gel, dummy(name = "plot", color = "#0072B2")) |>
  layout_tags()
```

![](reference/figures/README-layout.png)

## Size markers

Ladder marks belong to the membrane: every strip cut from one of its
images shows the marks that fall inside it. Mark each band where it is
visible. A prestained ladder may show some bands in the red and others
in the green channel of a fluorescent scan, and the marker of a
chemiluminescence blot is often only visible in the white-light image.
The gadget prints a
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
call per image (positions for illustration), or type them; marks have no
`add_` verb, they are drawn with the strips. When the `membrane` column
can’t link an image to a membrane, `mark_ladder(membrane = )` does:

``` r

blots |>
  mark_ladder(file = "V_20240116_Increment_RFP_30sec_Standard_Gel1.tif",
               x = c(0.17, 0.17), y = c(0.55, 0.71),
               ladder = "Precision Plus Protein", sizes = c(75, 50))
```

When the gel is drawn, two images of one membrane naming different
ladders are an error, and the same size marked far apart on two of its
images a warning: both usually mean a wrong `membrane`.

Journals usually prefer a few labelled sizes; choose them with
[`adjust_ladder()`](https://jbengler.github.io/tidygels/reference/adjust_ladder.md),
or hide the marks with `show = FALSE`:

``` r

gel |> adjust_ladder(show = c(75, 50))
```

Positions are relative, so the images may have different resolutions,
but the membrane must not have moved between them. The uncropped gels
([`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md))
give the pooled sizes next to every image of the membrane.

[`gel_ladders()`](https://jbengler.github.io/tidygels/reference/gel_ladders.md)
lists the ladders tidygels knows. Check the sizes against the data sheet
for your gel system: ladders run differently in different buffer
systems. Any other ladder works by giving the sizes directly.

``` r

gel_ladders()
#> # A tibble: 7 x 7
#>   name                           vendor              catalog                 type  unit  gel   sizes
#>   <chr>                          <chr>               <chr>                   <chr> <chr> <chr> <lis>
#> 1 PageRuler Plus Prestained      Thermo Fisher       26619                   prot~ kDa   Tris~ <dbl>
#> 2 PageRuler Prestained           Thermo Fisher       26616                   prot~ kDa   Tris~ <dbl>
#> 3 Spectra Multicolor Broad Range Thermo Fisher       26634                   prot~ kDa   Tris~ <dbl>
#> 4 Precision Plus Protein         Bio-Rad             1610374 (Dual Color), ~ prot~ kDa   Tris~ <dbl>
#> 5 GeneRuler 1 kb                 Thermo Fisher       SM0311                  DNA   bp    agar~ <dbl>
#> 6 GeneRuler 100 bp Plus          Thermo Fisher       SM0321                  DNA   bp    agar~ <dbl>
#> 7 NEB 1 kb                       New England Biolabs N3232                   DNA   bp    agar~ <dbl>
```

## Current limits

- Strips are cut along a straight line: lanes that smile can only be
  fitted along the line, not up and down.
