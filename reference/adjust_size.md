# Adjust the size of a gel

The size of a gel follows from the width of its lanes: all strips are as
wide as the lanes shown times the lane width, and their heights are
given in lanes (see
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)).
Labels and markers are added around the strips.

## Usage

``` r
adjust_size(
  gel,
  width = NULL,
  height = NULL,
  units = c("mm", "cm", "in"),
  lane_width = NULL,
  gap = NULL,
  ...
)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- width:

  Width of the strips (all lanes shown, together, with the white gaps at
  splices). Sets the lane width to fit.

- height:

  Not supported for gels: their height follows from the strips. Must be
  `NULL`.

- units:

  Units of `width`, `lane_width` and `gap`: `"mm"`, `"cm"` or `"in"`.

- lane_width:

  Width of an average lane. Default: 4 mm (see
  [`tidygels_options()`](https://jbengler.github.io/tidygels/reference/tidygels_options.md)).

- gap:

  Vertical gap between strips. Default: 1 mm.

- ...:

  Not used; an error if anything is given.

## Value

The gel with the new size.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> adjust_size(lane_width = 5)
gel |> adjust_size(width = 60, gap = 1.5)
} # }
```
