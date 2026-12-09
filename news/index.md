# Changelog

## tidygels (development version)

- First version:
  [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md),
  [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md),
  [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md),
  `place_strip()`, `place_ladder()`, `place_band_labels()`,
  [`adjust_exposure()`](https://jbengler.github.io/tidygels/reference/adjust_exposure.md),
  [`adjust_ladder()`](https://jbengler.github.io/tidygels/reference/adjust_ladder.md),
  [`adjust_size()`](https://jbengler.github.io/tidygels/reference/adjust_size.md),
  [`adjust_lane_labels()`](https://jbengler.github.io/tidygels/reference/adjust_lane_labels.md),
  `label_lanes()`,
  [`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md),
  [`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md),
  [`flip_gel()`](https://jbengler.github.io/tidygels/reference/flip_gel.md),
  `edit_workspace()` (gadget),
  [`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md),
  `save_source_data()`,
  [`gel_ladders()`](https://jbengler.github.io/tidygels/reference/gel_ladders.md)
  and
  [`tidygels_options()`](https://jbengler.github.io/tidygels/reference/tidygels_options.md).
- PDFs are written with
  [`cairo_pdf()`](https://rdrr.io/r/grDevices/cairo.html) when
  available, so non-ASCII labels (e.g. α, β) keep their glyphs.
- Workspaces: `edit_workspace()` returns the placements as code, a
  function to paste into the script (replaces `draw_strips()`, placement
  files, `load_placement()` and `gel_recipe()`). Images are identified
  by file name (`file =`), strips by keys.
- API review (2026-12-08):
  - `tidygel(images, lanes = )` replaces `n_lanes`: a number of lanes,
    or their labels (a character vector or a data frame).
  - [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
    geometry (`file`, `from` and `to`, `span`, `lane_borders`) overrides
    the placement for that strip only and never changes it;
    `edit_workspace()` shows it locked and doesn’t print it.
  - A repeated `place_strip()` key updates the placement argument by
    argument; `place_strip()` takes `lane_borders` (was `borders`).
  - `add_strip(label = )` is the strip’s title, by default the
    `membrane` of its image, else the key; labels of single bands move
    to `bands =`. `add_strip(ladder = FALSE)` leaves out a strip’s
    ladder marks.
  - `add_ladder()` and `add_band_labels()` are gone: marks are drawn
    with their strips. `place_ladder(membrane = )` links marks to a
    membrane.
  - [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md)
    gives `membrane = NA` (each file its own membrane); the gadget
    proposes the membrane as key of a new strip (“RFP”, “RFP_2”).
  - `print(gel)` shows membranes, files, strips and the ladder sizes and
    band marks each strip found. Unknown keys, files and membranes
    suggest the closest ones.
  - The gadget’s function is `my_workspace()` by default (was
    `apply_workspace()`). Scripts start with an empty
    `my_workspace <- function(x) x`; the first “Copy code” on a gel says
    where the code goes, and warns before replacing another figure’s
    workspace (use `name =`, one per figure).
  - The printed workspace starts with
    `# Workspace from edit_workspace(gel, name = "my_workspace")`: the
    gel it belongs to and the command to open it again.
- Data and figure apart (2026-12-08):
  - `gel_data(images, lanes = )` holds the images, the lanes and the
    placements; `place_strip()`, `place_ladder()` and
    `place_band_labels()` work on it. `tidygel(data)` makes a figure
    from it, whose verbs only say how to show the data and never change
    it. One data object can feed several figures.
  - `edit_data(blots)` replaces `edit_workspace()`: it opens on the data
    and prints the whole assignment, `# Data from edit_data(blots)` then
    `blots <- gel_data(images, lanes = lanes) |> place_*()`, to paste
    over the old one. The workspace function, its template, the
    first-run hint and `name =` are gone.
  - [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
    takes no geometry (`file`, `channel`, `from`, `to`, `span`,
    `lane_borders`): place the strip in the data, under its own key
    where figures need different geometry. The gadget has no locked
    strips.
  - `label_lanes()` is gone: lane labels are given in
    `gel_data(lanes = )`.
- `place_strip()`, `place_ladder()` and `place_band_labels()` are
  renamed
  [`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md),
  [`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
  and
  [`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md):
  they say where things are on the images, which is data; `place_`
  sounded like a layout verb. The gadget’s “Band labels” tool is now
  “Bands”.
- `edit_data()` is renamed
  [`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md),
  a plain function instead of a generic: tidycyto’s gadget is
  `cyto_gadget()`, so the two packages no longer mask each other. The
  header line reads `# Data from gel_gadget(blots)`.
- [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
  with a key already in the figure is an error (was: updates the strip).
  Each strip appears once, in the order of the calls; to show a region
  twice, mark it under a second key.
- `save_source_data()` is renamed
  [`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md).
  [`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
  and
  [`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
  return the gel visibly, so it is drawn after saving, and both say what
  they wrote. New
  [`view_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
  and
  [`view_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
  draw without saving and return the gel invisibly.
- PDFs fall back to [`pdf()`](https://rdrr.io/r/grDevices/pdf.html) when
  R reports Cairo but can’t load it (macOS without XQuartz); before,
  [`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
  and
  [`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
  wrote no PDF there, and measuring labels closed the open graphics
  device.
