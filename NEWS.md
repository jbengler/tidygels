# tidygels (development version)

* First version: `read_gels()`, `tidygel()`, `add_strip()`, `place_strip()`,
  `place_ladder()`, `place_band_labels()`,
  `adjust_exposure()`, `adjust_ladder()`, `adjust_size()`,
  `adjust_lane_labels()`, `label_lanes()`, `remove_lanes()`,
  `reorder_lanes()`, `flip_gel()`, `edit_workspace()` (gadget),
  `save_gel()`, `save_source_data()`, `gel_ladders()` and
  `tidygels_options()`.
* PDFs are written with `cairo_pdf()` when available, so non-ASCII labels
  (e.g. α, β) keep their glyphs.
* Workspaces: `edit_workspace()` returns the placements as code, a function
  to paste into the script (replaces `draw_strips()`, placement files,
  `load_placement()` and `gel_recipe()`). Images are identified by file
  name (`file =`), strips by keys.
* API review (2026-12-08):
  * `tidygel(images, lanes = )` replaces `n_lanes`: a number of lanes, or
    their labels (a character vector or a data frame).
  * `add_strip()` geometry (`file`, `from` and `to`, `span`,
    `lane_borders`) overrides the placement for that strip only and never
    changes it; `edit_workspace()` shows it locked and doesn't print it.
  * A repeated `place_strip()` key updates the placement argument by
    argument; `place_strip()` takes `lane_borders` (was `borders`).
  * `add_strip(label = )` is the strip's title, by default the `membrane`
    of its image, else the key; labels of single bands move to `bands =`.
    `add_strip(ladder = FALSE)` leaves out a strip's ladder marks.
  * `add_ladder()` and `add_band_labels()` are gone: marks are drawn with
    their strips. `place_ladder(membrane = )` links marks to a membrane.
  * `read_gels()` gives `membrane = NA` (each file its own membrane); the
    gadget proposes the membrane as key of a new strip ("RFP", "RFP_2").
  * `print(gel)` shows membranes, files, strips and the ladder sizes and
    band marks each strip found. Unknown keys, files and membranes suggest
    the closest ones.
  * The gadget's function is `my_workspace()` by default (was
    `apply_workspace()`). Scripts start with an empty
    `my_workspace <- function(x) x`; the first "Copy code" on a gel says
    where the code goes, and warns before replacing another figure's
    workspace (use `name =`, one per figure).
  * The printed workspace starts with
    `# Workspace from edit_workspace(gel, name = "my_workspace")`: the gel
    it belongs to and the command to open it again.
