# Flip a gel left to right

Mirrors the whole gel: every strip is shown mirrored, so the last lane
of the membrane comes first, and the bands within each lane are mirrored
too. Lanes keep their labels and the header follows them. Lanes that are
neighbours on the membrane stay neighbours, so no splices appear (unlike
reversing the lanes with
[`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md)).
Use it for a membrane that was loaded or imaged the other way round.

## Usage

``` r
flip_gel(gel, flip = TRUE)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- flip:

  `TRUE` to flip the gel, `FALSE` to show it as it is on the membrane
  again.

## Value

The gel, flipped.

## Details

The flip is applied last, after
[`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md)
and
[`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md),
which still use the lane numbers of the membrane. Lines are drawn on the
original images as before
([`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)),
and the uncropped gels
([`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md))
show the original images, with the lanes of every crop box numbered by
their position in the figure. Say in the figure legend that the gel is
shown mirrored.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> flip_gel()
} # }
```
