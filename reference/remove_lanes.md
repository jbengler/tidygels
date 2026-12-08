# Remove lanes from the figure

Leaves lanes out of all strips (to show them in another order, see
[`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md)).
Where lanes are left out between other lanes, the strips are spliced:
they are split into panels with a white gap between them, as facets in
ggplot2, which marks the place as journals ask for (set the gap's width
with `tidygels_options(splice_gap = )`). Lanes at the left or right end
are just cut off. The lanes keep their numbers: label all lanes in
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
and use the lane numbers of the membrane here. The uncropped gels
([`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md))
mark removed lanes with a cross.

## Usage

``` r
remove_lanes(gel, lanes)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- lanes:

  Numbers of the lanes to remove, counted from the left of the membrane.
  Removing lanes again adds to the lanes removed before.

## Value

The gel without these lanes.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> remove_lanes(6:8)
} # }
```
