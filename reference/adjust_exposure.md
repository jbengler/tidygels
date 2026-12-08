# Adjust the exposure of strips

Sets the display range of strips: values at `min` are shown as
background and values at `max` as the darkest band (or the other way
round, see `invert`). The change is linear and applies to the whole
strip, as journals require. Display ranges are computed from the pixels
of each strip, not from the whole image, which often contains the edge
of the dish, halos or a lot of background.

## Usage

``` r
adjust_exposure(
  gel,
  min = "p0.1",
  max = "p99.9",
  invert = NA,
  strip = NULL,
  ...
)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- min, max:

  Lower and upper end of the display range: a number in the units of the
  file (as ImageJ / Fiji shows them), or a percentile of the strip's
  pixels as a string, such as `"p0.1"` or `"p99.9"`.

- invert:

  `TRUE` to show high values dark, `FALSE` to show them light, `NA` to
  decide from the strip's background.

- strip:

  Keys of the strips to adjust. By default all strips added so far.

- ...:

  Not used; an error if anything is given.

## Value

The gel with the new display ranges.

## Details

Bands are shown dark on a light background. With `invert = NA` (the
default) the orientation follows from the strip itself: the background
is the most common value, and the strip is inverted if the background is
dark, as in fluorescent scans. Chemiluminescence images stored with an
inverted palette are handled the same way.

A warning reports strips with saturated pixels: pixels at the end of the
file's range on the band side, that is at the detector's (or the
export's) maximum. These are bands whose real intensity is unknown.

## Examples

``` r
if (FALSE) { # \dontrun{
gel |>
  adjust_exposure(max = "p99.5") |>
  adjust_exposure(min = 2, max = 120, strip = "pStat1")
} # }
```
