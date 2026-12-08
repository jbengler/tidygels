# Mark strips, ladders and bands with the mouse

Opens the images of gel data
([`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md))
in a Shiny gadget, with its strips, ladder and band marks. When you
click "Copy code", it returns the data as code, the assignment that
builds it from
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md),
[`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md),
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
and
[`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)
calls,

## Usage

``` r
edit_data(x, ...)

# S3 method for class 'gel_data'
edit_data(
  x,
  ...,
  viewer = shiny::dialogViewer("tidygels: edit data", width = 1300, height = 850)
)
```

## Arguments

- x:

  Data from
  [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md),
  with or without marks.

- ...:

  Not used; an error if anything is given.

- viewer:

  Where to show the gadget, see
  [`shiny::runGadget()`](https://rdrr.io/pkg/shiny/man/runGadget.html).

## Value

The code, invisibly (it is printed already), as a `data_code` object (a
character vector that prints as code); empty after Cancel.

## Details

    # Data from edit_data(blots)
    blots <-
      gel_data(images, lanes = lanes) |>
      mark_strip("RFP", file = "RFP_10sec.tif", from = ..., to = ...) |>
      ...

printed at the console, copied to the clipboard and returned invisibly.
Paste it into the script over the old assignment, its first line
included: that line says which data it builds and how to open it again.
The gadget only marks; what a figure shows stays in the script, which
adds the strips by key
([`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md),
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)).
Cancel prints "No changes" and returns empty code. The data itself is
never changed, and no file is written.

- **Line tool**: click the outer edge of the first band (on the left),
  then the outer edge of the last band (on the right). Each line becomes
  one strip; the box shows the region that will be cut out, divided into
  lanes. Drag a lane divider where it doesn't sit between the lanes; the
  strip then gets `lane_borders`. Dividers of the first strip are taken
  over by later strips and place the lane labels, so fix them there
  first. Instead of two clicks, you can also drag from one edge to the
  other. Drag the end of a line to move it, or click it and then click
  where it should go. A line runs from the first to the last lane; if
  the outer lanes have no band to click on (ladder lanes, for example),
  give `span` in
  [`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md).
  The box is drawn two lanes high; the height and all other settings of
  a strip belong to the figure
  ([`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)).

- **Keys of strips**: a new line gets the `membrane` of its image as key
  (else the file name), then "RFP_2", "RFP_3": rename it to something
  meaningful, such as "Vinculin_Bok". Right after a line is drawn, the
  field "Strip key" has the cursor with the key selected: type to
  replace it and press Enter (or click elsewhere); Esc keeps the old
  key. Select a line end to rename its strip later. Keys are unique.
  Figures add strips by key, so their
  [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
  calls must follow a rename.

- **Ladder tool**: choose the ladder and the size of the first band you
  mark, then click the ladder bands from top to bottom. The size of each
  mark is written next to it. Drag a mark to move it, and click it to
  select it. Changing the ladder or the first size applies to the marks
  of the image shown.

- **Bands tool**: click on each band that gets its own label, for strips
  with several labels (see
  [`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)).
  The labels themselves are given in the figure, top to bottom
  (`add_strip(bands = )`). Drag a mark to move it, click it to select
  it.

- **Keys**, for the selected line end or mark: the arrow keys move it by
  one pixel, Backspace (or Delete) deletes the line or the mark, Esc
  deselects or cancels a started line. For a mark, S skips a band (the
  sizes of the mark and all marks below it move on by one band, for a
  band that is faint, merged or cut off), and Shift+S undoes it. The
  line under the controls says what can be done.

- **Membrane and image**: choose the membrane in the list, and its image
  (a channel, the white-light image) with the numbered buttons below it,
  or the keys 1 to 9. Images are numbered in the order of the images
  table; the file name of the image shown is written above it. Images of
  one membrane (the same `membrane`, see
  [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md))
  show each other's ladder marks, lighter, and strips, faint. Mark each
  band on the image where it is visible: the marks are pooled. The
  gadget opens on the image shown last in the session.

- **Display range**: the two handles set the values shown as black and
  as white, to find faint bands or the ladder on a white-light image;
  "Auto" sets them to the 0.5 % and 99.5 % percentiles of the image.
  Each image keeps its own range. It only changes the display in the
  gadget and never reaches the figure (see
  [`adjust_exposure()`](https://jbengler.github.io/tidygels/reference/adjust_exposure.md)
  for that).

## A script with gel data

A script has three parts: the inputs (`images`, `lanes`), the data, and
the figures.

    images <- read_gels("blots")
    lanes <- 13

    blots <- gel_data(images, lanes = lanes)
    # edit_data(blots)

    tidygel(blots) |>
      add_strip("RFP")

The first "Copy code" replaces the plain
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
line, and every later one the assignment before it. The pasted code
names the inputs as
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
was given them; when they were given as code
(`read_gels("blots") |> gel_data(lanes = 13)`), it uses `images` (or
`lanes`) and says so: define them above as variables.

`mark_*()` calls edited by hand are kept: the gadget reads the data, so
the next "Copy code" prints them back. Comments inside the assignment
are not.

Figures that need different lanes need their own data:
`edit_data(blots_2)` prints `blots_2 <- ...`.

## Examples

``` r
if (FALSE) { # \dontrun{
images <- read_gels("blots")
lanes <- c(NA, "ctrl", "ctrl", "IFN", "IFN")

# the script, the first time: data without marks
blots <- gel_data(images, lanes = lanes)

# "Copy code" prints `blots <- ...`: paste it over the line above, run
# it, and edit it again here whenever needed
# edit_data(blots)

tidygel(blots) |>
  add_strip("pStat1", height = 2)
} # }
```
