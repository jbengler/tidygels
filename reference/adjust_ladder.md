# Choose the ladder sizes shown

Strips show the ladder marks that fall inside them, as ticks with sizes
on their left side. Journals usually prefer a few, labelled sizes;
choose them here, or hide the marks. The marks themselves come from
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md),
usually printed by
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md).

## Usage

``` r
adjust_ladder(gel, show = TRUE)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- show:

  `TRUE` to show all marks with a size, `FALSE` to hide all marks, or
  the sizes to show, in the unit of the ladders, for all membranes of
  the gel.

## Value

The gel with the sizes chosen.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |> adjust_ladder(show = c(100, 75, 50))
gel |> adjust_ladder(show = FALSE)
} # }
```
