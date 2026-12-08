# Adjust the lane labels

Adjust the lane labels

## Usage

``` r
adjust_lane_labels(gel, angle = NULL, fontsize = NULL)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- angle:

  Angle of the lane labels (the lowest header level) in degrees: `0`
  (horizontal), `45` or `90`. `NULL` chooses `0` if all labels fit their
  lane, otherwise `90`.

- fontsize:

  Font size of all text of the gel, in points. Default: 7.

## Value

The gel with the new settings.
