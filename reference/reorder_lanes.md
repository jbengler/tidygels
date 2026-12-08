# Reorder lanes

Shows the lanes in another order than on the membrane, the same in all
strips: for example samples loaded alternately, shown grouped. Lanes
keep their labels, their width and whether they are ladder lanes;
neighbouring lanes with the same group label are joined in the new
order.

## Usage

``` r
reorder_lanes(gel, lanes)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- lanes:

  All lanes shown in the figure, by their number on the membrane
  (counted from the left), in the order they should appear. Lanes
  removed with
  [`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md)
  are left out; every other lane is given exactly once. Reordering again
  replaces the earlier order.

## Value

The gel with the lanes reordered.

## Details

Wherever lanes that are not neighbours on the membrane come next to each
other, the strips are spliced: they are split into panels with a white
gap between them, which marks the place as journals ask for. State the
rearrangement in the figure legend. The uncropped gels
([`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md))
number the lanes of every crop box by their position in the figure, so
each lane can be traced back to the original image.

## Examples

``` r
if (FALSE) { # \dontrun{
# samples loaded ctrl, IFN, ctrl, IFN after a ladder
gel |> reorder_lanes(c(1, 2, 4, 3, 5))
} # }
```
