# Save or view the uncropped gels

Saves an overview of the original images, as journals request it with
the source data of a blot: every original image that strips or ladders
were taken from, uncropped, with the crop box of every strip marked and
labelled with its key. Images are shown with their full range (unchanged
values), in the same orientation as in the figure. The ladder sizes of
the membrane, including those marked on its other images (lighter, for
example on a white-light image), are given as ticks in the margin left
of the image, at the height of their band, so the image itself shows the
marker bands unobscured. Lanes left out with
[`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md)
are marked with a cross. When lanes are shown in another order
([`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md)),
each lane of a crop box is numbered by its position in the figure.

## Usage

``` r
save_uncropped_gels(
  gel,
  filename,
  images = NULL,
  width = 180,
  ncol = NULL,
  dpi = 300
)

view_uncropped_gels(gel, images = NULL, width = 180, ncol = NULL)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- filename:

  File to save to; the format follows from the extension (`pdf`, `png`,
  `tiff`, `jpg` or `svg`).

- images:

  File names of the images to show (`"scan.tif:red"` for a channel of a
  file with several). By default all images that strips or ladders refer
  to.

- width:

  Width of the overview in mm.

- ncol:

  Number of columns. By default as square an arrangement as possible.

- dpi:

  Resolution of bitmap formats.

## Value

`save_uncropped_gels()`: `gel`, visibly, so that it is drawn after
saving and can be piped on. `view_uncropped_gels()`: `gel`, invisibly
(the overview is drawn already).

## Details

`view_uncropped_gels()` draws the same overview in the plot window,
without saving it, to check it before saving.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> view_uncropped_gels()
gel |> save_uncropped_gels("fig2b_uncropped.pdf")
} # }
```
