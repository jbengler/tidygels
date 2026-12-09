# Add a strip

Adds a marked strip, by its key, to the bottom of the gel, and says how
it is shown: its height, title, band labels and ladder. Where the strip
is (its image, its line across the bands, its lanes) is data: it comes
from the strip's marks in
[`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md),
made with
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
or
[`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md).
`add_strip()` never changes it; to show a strip elsewhere, or with other
lanes, mark it under another key (`"Vinculin_Bak"`, `"Vinculin_Bok"`).

## Usage

``` r
add_strip(
  gel,
  strip,
  height = 2,
  above = NULL,
  below = NULL,
  label = NULL,
  bands = NULL,
  ladder = TRUE
)
```

## Arguments

- gel:

  A
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md).

- strip:

  Key of the strip, as marked with
  [`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md).
  Other verbs refer to the strip by its key.

- height:

  Height of the strip, in lanes, centred on the line.

- above, below:

  Height above and below the line, in lanes, for bands that are not
  centred in the region to show. Each defaults to half of `height`.

- label:

  Title on the right of the strip, usually the protein or antibody.
  Defaults to the `membrane` of the strip's image (see
  [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md)),
  else the key; `NA` for none. Not shown when the strip has `bands`.

- bands:

  Labels of single bands, each pointing at its band, from top to bottom
  as shown in the figure: for example the phosphorylated and the total
  protein, or two isoforms. Mark the bands with the "Bands" tool of
  [`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
  (see
  [`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)):
  one label per marked band, `NA` for a band without one.

- ladder:

  `FALSE` to leave out the ladder marks of this strip. To hide them in
  all strips, or choose the sizes shown, see
  [`adjust_ladder()`](https://jbengler.github.io/tidygels/reference/adjust_ladder.md).

## Value

The gel with the strip added.

## Details

Each strip appears once in a figure, and strips are shown in the order
of the `add_strip()` calls: a key added a second time is an error. To
change a strip's settings, edit its `add_strip()` call; to show the same
region twice, for example at two heights, mark it again under a second
key, so that both crop boxes are visible in the uncropped gels
([`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)).

The strip spans its line, which runs from the outer edge of the band in
the first lane of its span to the outer edge of the band in the last
lane. The first strip's lane dividers place the lane labels. The strip
itself is never stretched: other strips are scaled as a whole to the
width of the figure, and a warning tells you if their lanes are off from
the first strip's. A line drawn from right to left shows the strip
rotated by 180 degrees, for a membrane scanned upside down.

Heights are given in lanes: `height = 2` makes the strip twice as tall
as an average lane is wide, whatever the resolution of the image.

Ladder marks
([`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md))
of the strip's membrane and band marks
([`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md))
of its image are drawn with the strip; they have no `add_` verb of their
own.

## Examples

``` r
if (FALSE) { # \dontrun{
tidygel(blots) |>
  add_strip("pStat1", height = 2) |>
  add_strip("Stat1", bands = c("STAT1\u03b1", "STAT1\u03b2")) |>
  add_strip("Vinculin_Bok", above = 1, below = 0.5, ladder = FALSE)
} # }
```
