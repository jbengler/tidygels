# Mark strips on the images

Records in the data where a strip's line is on its image.
[`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md)
makes a figure from the data, and
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
adds the strip there by its key, with its height, title and other
settings. `mark_strip()` calls are printed by
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md),
as part of the code that builds the data, together with
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
and
[`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)
calls; they can also be typed.

## Usage

``` r
mark_strip(
  data,
  strip,
  file = NULL,
  from = NULL,
  to = NULL,
  span = NULL,
  lane_borders = NULL,
  channel = NULL
)
```

## Arguments

- data:

  Data from
  [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md).

- strip:

  Key of the strip, used by
  [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
  and the other verbs. Unique in the data.

- file:

  The image the strip is cut from, by file name (without folder). Needed
  for a new key.

- from, to:

  Outer edges of the first and the last lane of the span, as `c(x, y)`
  in relative coordinates of the image (`0` is the left or top edge, `1`
  the right or bottom edge). Needed for a new key.

- span:

  The lanes at the ends of the line, as `c(first, last)`. By default all
  lanes. Use it when the outer lanes have no band to click on, for
  example ladder lanes: with `span = c(2, 14)`, lane 1 is added on the
  left, as wide as an average lane of the line.

- lane_borders:

  Dividers between the lanes of the span, as positions along the line
  (`0` is `from`, `1` is `to`, not image coordinates): one less than the
  lanes in `span`, increasing. By default the first strip's dividers, or
  equal lanes for the first strip.

- channel:

  The channel, for a file that holds several images.

## Value

The data with the strip marked.

## Details

A strip's marks hold what is decided by looking at the image: the file,
the line, the lanes it spans and where the lanes are. What is decided by
looking at the figure (height, labels) belongs to
[`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md).

The line runs from the outer edge of the band in the first lane of
`span` (on the left) to the outer edge of the band in the last lane (on
the right). Its direction sets the strip's orientation: drawn from right
to left, the strip is shown rotated by 180 degrees.

Lanes are rarely equally wide. By default, the first strip divides its
line into equal lanes, and later strips take over the first strip's
dividers; give `lane_borders` (or drag the dividers in
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md))
where they don't fit.

Marking a strip again with the same key updates it, argument by
argument: `mark_strip("RFP", lane_borders = ...)` keeps the file and the
line. `from` and `to` are only given together.

## Examples

``` r
if (FALSE) { # \dontrun{
blots <-
  gel_data(images, lanes = 13) |>
  mark_strip("RFP", file = "RFP_10sec.tif",
              from = c(0.1802, 0.6714), to = c(0.7845, 0.6069)) |>
  mark_strip("RFP_long", file = "RFP_10sec.tif",
              from = c(0.18, 0.81), to = c(0.78, 0.76),
              lane_borders = c(0.08, 0.16, 0.25, 0.33, 0.42, 0.5,
                               0.58, 0.67, 0.75, 0.83, 0.92, 0.96))

tidygel(blots) |>
  add_strip("RFP", height = 2)
} # }
```
