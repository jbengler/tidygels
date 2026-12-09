# Mark bands for labels

Marks bands on an image, so that a strip can have several labels, each
pointing at its band: for example the phosphorylated and the total
protein, two isoforms, or a nonspecific band. Give the texts in
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
as `bands`, from top to bottom as shown in the figure:
`add_strip("Stat1", bands = c("pSTAT1", "STAT1"))`. The marks only say
where the bands are; the texts are a decision about the figure.

## Usage

``` r
mark_bands(data, file, x, y, channel = NULL)
```

## Arguments

- data:

  Data from
  [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md).

- file:

  The image the bands were marked on, by file name (without folder).

- x, y:

  Positions of the bands, in relative coordinates of the image.

- channel:

  The channel, for a file that holds several images.

## Value

The data with the bands marked. New marks for an image replace the
earlier ones for that image.

## Details

Click the bands with the "Bands" tool of
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md),
which prints the `mark_bands()` calls, or type them. The marks are drawn
with every strip they fall in; there is no `add_` verb for them.

Marks belong to the image they were clicked on (unlike ladder marks,
they are not shared by the images of a membrane: channels show different
proteins), and label every strip of that image whose box contains them.
Only the height of a mark counts, measured across the strip, so click on
the band itself: in a tilted strip, the height changes along the line.

## Examples

``` r
if (FALSE) { # \dontrun{
blots <-
  gel_data(images, lanes = lanes) |>
  mark_strip("Stat1", file = "Stat1.tif", from = c(0.1, 0.6), to = c(0.9, 0.6)) |>
  mark_bands(file = "Stat1.tif", x = c(0.3, 0.3), y = c(0.585, 0.605))

tidygel(blots) |>
  add_strip("Stat1", bands = c("pSTAT1", "STAT1"))
} # }
```
