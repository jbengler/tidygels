# Set global defaults for gels

Sets defaults for the rest of the session, as `tidyplots_options()` and
`tidymontage_options()` do. Settings of a gel itself (for example from
[`adjust_size()`](https://jbengler.github.io/tidygels/reference/adjust_size.md))
take precedence. Each call sets all options; options not given are reset
to the package defaults.

## Usage

``` r
tidygels_options(
  lane_width = NULL,
  gap = NULL,
  fontsize = NULL,
  border = NULL,
  splice_gap = NULL
)
```

## Arguments

- lane_width:

  Width of one lane in mm. Package default: 4.

- gap:

  Vertical gap between strips in mm. Package default: 1.

- fontsize:

  Font size in points. Package default: 7.

- border:

  Draw a thin black line around each strip. Package default: `TRUE`.

- splice_gap:

  Width of the white gap between the panels of a spliced strip, in mm.
  With `0`, the panels' borders touch, which gives a single line (a
  black line marks the splice when `border = FALSE`). Package default:
  1.

## Value

The previous options, invisibly, as a list for
[`options()`](https://rdrr.io/r/base/options.html).
