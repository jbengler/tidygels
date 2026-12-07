# tidygels (development version)

* First version: `read_gels()`, `tidygel()`, `add_strip()`, `place_strip()`,
  `place_ladder()`, `add_ladder()`, `place_band_labels()`,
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
