# Mark the bands of a size marker

Marks the bands of a ladder (molecular weight or DNA size marker) on an
image. The marks belong to the membrane, not to a strip: every strip cut
from an image of the same membrane shows the marks that fall inside it,
as ticks with sizes on its left side. Click the bands with the Ladder
tool of
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md),
which prints the `mark_ladder()` calls, or type them. The marks are
drawn with the strips; there is no `add_` verb for them. Choose the
sizes shown, or hide the marks, with
[`adjust_ladder()`](https://jbengler.github.io/tidygels/reference/adjust_ladder.md),
or leave them out of one strip with `add_strip(ladder = FALSE)`.

## Usage

``` r
mark_ladder(
  data,
  file,
  x,
  y,
  sizes = NULL,
  ladder = NULL,
  anchor = NULL,
  channel = NULL,
  membrane = NULL
)
```

## Arguments

- data:

  Data from
  [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md).

- file:

  The image the bands were marked on, by file name (without folder).

- x, y:

  Positions of the bands, in relative coordinates of the image, one per
  band, usually from top to bottom.

- sizes:

  Sizes of the bands, one per position. `NA` for a band that is marked
  but not labelled.

- ladder:

  Name of a ladder in
  [`gel_ladders()`](https://jbengler.github.io/tidygels/reference/gel_ladders.md).

- anchor:

  Size of the first band, when `sizes` is not given.

- channel:

  The channel, for a file that holds several images.

- membrane:

  The membrane whose strips show the marks, as in the `membrane` column
  (or the file name without extension, for a file that is its own
  membrane). By default the membrane of `file`.

## Value

The data with the ladder marked. New marks for an image replace the
earlier ones for that image; marks on other images of the membrane are
kept.

## Details

Sizes are either given directly with `sizes`, or taken from a ladder of
the catalogue (see
[`gel_ladders()`](https://jbengler.github.io/tidygels/reference/gel_ladders.md)):
name the ladder and the size of the first band given (`anchor`), and the
following bands get the next sizes of the ladder. With both `ladder` and
`sizes`, the sizes are checked against the ladder, which is how
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
writes the call: bands that were skipped (faint, merged or cut off) are
simply missing from `sizes`.

## Several images of a membrane

Images with the same `membrane` (see
[`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md))
pool their ladder marks. Mark each band on the image where it is
visible, with one `mark_ladder()` call per image: for example the
coloured bands of a prestained ladder in the red and the green channel
of a fluorescent scan, or the whole ladder on the white-light image of a
chemiluminescence blot, whose signal image does not show it. Strips from
any image of the membrane show all its marks. A size marked on several
images is placed at the mean position.

When the gel is drawn, two ladders of one membrane from different
catalogue entries are an error, and the same size marked far apart on
two images of the membrane gives a warning: both usually mean a wrong
`membrane`.

`membrane` links the marks to another membrane than the image's own,
when the `membrane` column can't say it:
`mark_ladder(file = "white.tif", membrane = "Bak", ...)` shows them on
strips from images of membrane `"Bak"`. Images must show the same field
of view: positions are relative to the image.

## Examples

``` r
if (FALSE) { # \dontrun{
blots <-
  gel_data(images, lanes = lanes) |>
  mark_ladder(file = "pStat1_white.tif", ladder = "Precision Plus Protein",
               x = c(0.05, 0.05, 0.05), y = c(0.21, 0.34, 0.52),
               sizes = c(150, 100, 75))

tidygel(blots) |>
  add_strip("pStat1") |>
  adjust_ladder(show = c(100, 75))
} # }
```
