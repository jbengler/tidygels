# Make a gel figure from its data

A gel is one column of strips that share one set of lanes. It shows what
its data
([`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md))
holds: strips are added by their key with
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md),
which says how each is shown (height, title, band labels); ladder and
band marks are drawn with their strips. The gel is drawn when it is
printed, saved with
[`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
or placed in a 'tidylayouts' layout.

## Usage

``` r
tidygel(data)
```

## Arguments

- data:

  Data from
  [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md).

## Value

A `tidygel` object.

## Details

The figure never changes the data. A strip that isn't marked yet is
marked in the data
([`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
or
[`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md)),
and the figure is made again. One data object can feed several figures.

Where the lanes are comes from the strips: the first strip's lane
dividers place the lane labels (see
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)).

## Examples

``` r
if (FALSE) { # \dontrun{
# Data from gel_gadget(blots)
blots <-
  gel_data(images, lanes = lanes) |>
  mark_strip("pStat1", file = "pStat1.tif",
              from = c(0.12, 0.43), to = c(0.88, 0.45)) |>
  mark_strip("Stat1", file = "Stat1.tif",
              from = c(0.11, 0.61), to = c(0.87, 0.62))

tidygel(blots) |>
  add_strip("pStat1") |>
  add_strip("Stat1", height = 1.5)
} # }
```
