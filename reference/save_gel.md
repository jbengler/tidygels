# Save or view a gel

`save_gel()` saves the gel at its exact physical size, which follows
from the lane width and the strip heights (see
[`adjust_size()`](https://jbengler.github.io/tidygels/reference/adjust_size.md)).
To place a gel in a figure with other panels, use it in a 'tidylayouts'
layout instead and save the layout.

## Usage

``` r
save_gel(gel, filename, dpi = 300)

view_gel(gel)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- filename:

  File to save to; the format follows from the extension (`pdf`, `png`,
  `tiff`, `jpg` or `svg`).

- dpi:

  Resolution of bitmap formats.

## Value

`save_gel()`: `gel`, visibly, so that it is drawn after saving and can
be piped on. `view_gel()`: `gel`, invisibly (it is drawn already).

## Details

`view_gel()` draws the gel in the plot window at that size, without
saving it: in the middle of a pipe, to look at a step before going on.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> save_gel("fig2b.pdf")

gel |>
  view_gel() |>
  adjust_size(lane_width = 3)
} # }
```
