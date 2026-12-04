# tidygels design sketch

Status: design only, nothing is implemented. Written 2026-12-03 after
looking at the demo images (WB1–WB4). Function names are working names; check
them against the shared verb registry
(`tidygenerics/dev/verb-registry.md`) before exporting anything.

## Purpose and scope

tidygels compiles gel and blot images (Western, PCR, Northern, ...) into
publication figures, with the same pipeable verbs as tidyplots, tidymontage
and tidylayouts, and without masking their functions.

It is **a manual montage with guarantees**. The user places every strip by
hand; the package takes care of the rest:

- consistent layout: exact lane widths in mm, lane headers aligned with
  lanes, protein labels, kDa marks, fonts matching the other packages;
- journal rules: linear contrast only, applied to the whole strip; splice
  lines that can't be forgotten; a saturation warning; an uncropped
  source-data figure; a recipe for the methods section;
- re-running instead of redoing: another exposure, lane order or source-data
  request is a change of one line.

### Why no automation

Real blot data has few conventions to rely on. The demo images alone show
8-bit RGB exports with contrast already applied, clipped ladders, a scan
rotated by 180°, different crops of the same membrane, hand-cut strips at
different angles, palette TIFFs with 128 grey levels, resolutions that change
between images of the same strip, and file names that don't match. Automatic
lane detection, registration or kDa calibration would fail on most of it, so
v1 has none of it.

### Not in scope (v1)

- automatic detection of lanes, bands, strips or ladder bands;
- registration between images;
- quantification / densitometry;
- non-linear display changes (gamma, curves, local contrast);
- a live preview of the figure inside the gadget.

## Workflow

1. **Read the images** into a data frame with one row per image (name and
   lazy image column).
2. **Open the gadget** on the raw images. Draw a line across the bands for
   each strip and click the ladder bands. The gadget prints the matching code.
3. **Paste the code** into the script and add what the gadget doesn't own:
   strip height, protein labels, exposure, lane labels.
4. **Check with static previews** (strips on the raw images, the finished
   gel) and adjust numbers in the script.
5. **Export** the gel on its own, or place it in a tidylayouts figure, and
   export the source-data figure.

Sketch of the resulting script (illustrative, not a final API):

```r
images <- read_blots("WB4")

tidygel(images, lanes = c("M", "ctrl", "ctrl", "IFN", "IFN", ...)) |>
  add_ladder("Vinculin_white", ladder = "pageruler_plus", anchor = 70,
             x = c(...), y = c(...)) |>
  add_strip("pStat1", from = c(0.12, 0.43), to = c(0.88, 0.45),
            height = 0.15, label = "pStat1") |>
  add_strip("Vinculin", from = c(...), to = c(...),
            height = 0.12, label = "Vinculin") |>
  adjust_exposure(min = "p0.1", max = "p99.9") |>
  adjust_size(lane_width = 4) |>
  save_gel("fig2b.pdf")
```

## Data model

The script is the only record. There are no state files (unlike tidycyto's
workspace): everything the gadget produces is printed as code and lives in
the script, under git.

### Images

A data frame with one row per image: a `name` the other verbs refer to, a
`membrane`, the path, and a lazy image column. One image can feed several
strips (one membrane probed for two targets). Images with the same
`membrane` show the same membrane in the same position (the channels of a
fluorescent scan, white-light and signal images of a chemiluminescence
blot) and pool their ladder marks.

### Gel

`tidygel(images, lanes)` holds the images, the lane definition, and the
strips, ladder marks and settings added by the verbs. One gel is one column
of stacked strips with one shared set of lanes.

### Lanes

- `lanes = c(...)`: the simple case. Its length is the lane count, and every
  strip must match it (an error otherwise).
- A data frame for multi-level headers: one column per header level, so a
  group such as "siCtrl / siMAVS" spans several lanes.
- The ladder lane is a lane like the others, flagged as ladder (for example
  `NA`). It stays in the crop, gets no header and optionally a divider.

### Strip

One strip = one line drawn across the bands of one image, plus settings from
code.

- **`from` and `to`** are the centres of the first and the last lane, in
  relative coordinates (0–1) of the image. Band centres are easy to hit;
  edges of empty lanes are not.
- The line sets:
  - the **angle** of the crop;
  - the **horizontal centre line** of the crop;
  - the **width**: with n lanes the line covers n − 1 lane spacings, and the
    crop extends half a spacing beyond each end;
  - the **lane positions**: evenly spaced along the line.
- **The direction of the line sets the orientation.** Drawn left to right
  is normal; drawn right to left gives a strip rotated by 180° (this handles
  a membrane scanned upside down).
- **Height** comes from code, in lanes (changed during implementation from
  "units of the line's length"): `height = 2` is twice the lane spacing. Like
  the line length, it doesn't depend on the scan's resolution or zoom, but
  the same value also gives the same height for gels with different lane
  counts. In the figure, a strip is `height × lane_width` mm tall.
  `above` / `below` instead of `height` for bands that are not centred in
  the region to show.
- **Lane dividers** (`borders`, positions along the line) belong to the
  strip. Later strips take over the first strip's; see the decisions below.
- **`label`**: the protein / antibody name, on the right, vertically centred
  by default, with an optional offset. Arrows for several bands can come
  later.
- Lanes left out with `remove_lanes()` give **splice lines
  automatically**, the same in every strip. A splice splits the
  strip into panels, each framed, with a white gap between them, as facets
  in ggplot2 (`tidygels_options(splice_gap = )`, 1 mm by default; `0` lets
  the frames touch, a single line; without borders and gap a black line
  marks it) (decided 2026-12-04). The gap
  shifts the lane headers and group lines with it; `adjust_size(width = )`
  includes the gaps.

Relative coordinates make HighR and Standard exports of the same field of
view interchangeable (WB4: RFP signal and white light).

### Ladder marks

- Belong to an **image**, not to a strip. Each mark is a point clicked on a
  ladder band, in relative image coordinates.
- **Projected onto every strip cut from that image**: onto the strip's
  vertical axis. Marks outside the strip are dropped.
- **Pooled per membrane**: images with the same `membrane` share their
  marks, for example the white-light image of a chemiluminescence blot
  where the marker is invisible in the signal (WB4: works for pStat1 and RFP,
  not for Vinculin, whose strip moved), or a prestained ladder with some
  bands in the red and others in the green channel. This is explicit in the
  images table, never guessed (only channels of one file are grouped by
  default).
- By default only a few marks are shown, as journals prefer; `show =
  c(70, 55, 35)` picks them.

### Ladder catalogue

- The user names the ladder and the size of one band (the **anchor**); the
  sizes of the other clicked bands follow from the catalogue.
- The default anchor is the first band clicked, but any band can be the
  anchor. Coloured reference bands are what people recognise (orange 70 kDa
  in PageRuler Plus; pink 25 and 75 kDa in Precision Plus Dual Color), and
  top bands often run off or merge.
- **Missing bands are normal** (faint, merged, cut off). Bands can be skipped
  or reassigned; skipped bands show as missing sizes in the printed code.
- **Apparent sizes depend on the gel and buffer system** (Tris-glycine vs
  Bis-Tris MES / MOPS), so entries have buffer variants.
- Every entry records its source (manufacturer data sheet, version). Ladders
  get reformulated.
- Users can always pass their own sizes as a plain vector.
- DNA ladders (100 bp, 1 kb) use the same mechanism for PCR and Northern
  blots.

## Gadget

A Shiny gadget on the raw images. It is a **code generator**: it only points,
and prints code. Working name to be decided (see open questions).

### Tools

- **Line tool**: draw one or more lines per image across the bands, each
  from the centre of the first lane to the centre of the last. Each line
  becomes one `add_strip()` call. The lane grid along the line (lane count
  from `tidygel()`) shows at once if a wrong lane was clicked.
- **Ladder tool** (its own colour): click ladder bands. Choose the ladder and
  the anchor; the assigned size is written next to each mark, so a shift is
  visible at once. Skip and reassign bands. Becomes one ladder call per image.
- **High-contrast toggle**: display only. It can be as aggressive as needed
  (percentile stretch, log, histogram equalisation) because it never reaches
  the figure.

### Behaviour

- Like tidycyto: the browser only points and reports values; R checks them
  and draws everything.
- Large images (3072 × 2048) are sent to the browser downsampled; R crops
  from the full image.
- **Re-editing**: the gadget accepts an existing gel and shows its lines and
  ladder marks. After adjusting, it prints the updated calls.
- **Reprinted calls keep the user's own arguments** (`height`, `label`, ...);
  only the points change.
- Output goes to the console; optionally inserted at the cursor or copied to
  the clipboard (rstudioapi / clipr as optional dependencies).
- Relative coordinates are rounded to 4 decimals (about 0.3 px on 3072 px).
- The package works without the gadget: numbers can be typed by hand and
  checked with the static previews. Tests run this way.

## Display

- **Linear only, applied to the whole strip**: `adjust_exposure(min, max)`
  with the same meaning as in tidymontage, including percentile strings such
  as `"p99.9"`. Percentiles are computed from the strip area, not the whole
  image (which contains dish edges, halos, background).
- **Inversion**: dark bands on white. Chemiluminescence palette TIFFs are
  already inverted (palette index 0 = white); the reader handles the palette,
  and display inversion is a setting.
- **Saturation warning**: clipped pixels are detected as a pile-up at the
  file's real maximum (127 in the WB4 palette TIFFs, not 255), inside the
  strip.

## Size

- `adjust_size()` (shared name, see registry): `width`, `height`, unit, then
  gel-specific `lane_width`.
- Physical size comes from the lane width, not from the scan's dpi (the WB4
  TIFFs carry a placeholder of 72 dpi).

## Exports

- **The gel**: `save_gel()` on its own. In a figure, tidylayouts places it
  through an `as_layout_gtable()` method (lazily registered, as in
  tidymontage), aligned on the panel track.
- **Source-data figure** (working name `save_source_data()`): one panel per
  original image, uncropped, with the same linear display range as in the
  figure. Each strip's rotated crop box is drawn and labelled with the strip
  name; ladder marks are shown. Images with several strips show several
  boxes. It needs no input beyond the gel itself.
- **Recipe**: a printed summary of files, crops, rotation and display ranges,
  for the methods section.

## Reading images

- Formats seen: 8-bit RGB(A) TIFF composites (red/green fluorescent scans,
  greyscale stored as R = G = B) and 8-bit palette TIFFs from
  chemiluminescence imagers (inverted palette, 128 levels used).
- A gel-specific reader (working name `read_blots()`, earlier `read_scans()`)
  handles palette TIFFs and channel selection. **Don't export
  `read_images()`** (tidymontage has it).
- File names are unreliable; the user names images in the data frame.

## Relation to the other packages

- **tidymontage**: reuse its image layer where it fits (lazy image column,
  rotated crops, linear exposure with percentiles, physical size) rather than
  copying it. Decide once the gadget's needs are clear.
- **tidylayouts**: `as_layout_gtable()` method, so a gel sits next to
  tidyplots and montages in a multi-level figure.
- **tidycyto**: the gadget follows `edit_workspace()` (R draws, the browser
  points), but prints code instead of returning state.
- **tidygenerics**: not wired. `adjust_size()` and `adjust_exposure()` use the
  shared names and argument meanings; the save verb follows the per-package
  pattern until the shared save generic is decided.

## Decisions taken in the first implementation (2026-12-03)

- **Names** (working names, checked against the registry; only
  `adjust_size()` clashes, with tidyplots, as planned): `read_blots()`,
  `tidygel()`, `add_strip()`, `add_ladder()`, `adjust_exposure()`,
  `adjust_size()`, `adjust_lane_labels()`, `tidygels_options()`,
  `draw_strips()` (the gadget), `preview_strips()`, `save_gel()`,
  `save_source_data()`, `gel_ladders()`, `is_tidygel()`.
- **Shared verbs forward**: `adjust_size()` and `adjust_exposure()` pass
  tidyplots and tidymontage objects on to those packages' own functions, so
  loading tidygels last doesn't break them until tidygenerics exists.
- **Skipped ladder bands**: the gadget prints explicit `sizes` together with
  `ladder`; skipped bands are simply missing from `sizes`, and the sizes are
  checked against the catalogue. `anchor` is the short form for hand-written
  calls.
- **Leaving out lanes** (changed on 2026-12-04): `remove_lanes(gel, 5:6)`
  for the whole gel instead of per-strip `lanes` / `n_lanes`. Splicing is a
  decision about the figure: every strip loses the same lanes, and a splice
  line marks each gap between kept lanes (removing an outer lane just trims
  it). Lanes keep their numbers and labels. Per-strip lane maps (another
  loading order, an extra lane on one membrane) are not supported.
- **Reordering lanes** (2026-12-04): `reorder_lanes(gel, lanes)` takes all
  kept lanes once, by membrane number, in figure order; it replaces an
  earlier order and does not remove lanes (that stays with
  `remove_lanes()`), nor show a lane twice. Figure lanes are the order
  minus the removed lanes; runs are stretches of membrane neighbours, so
  splice lines follow as for removed lanes and can't be turned off. Labels
  stay in membrane order, headers follow the figure (groups join in the new
  order). The source data numbers each lane of a crop box by its figure
  position. Sorting by label columns (`arrange_lanes()`) and a white gap
  instead of splice lines are left for later.
- **Own image layer**, not tidymontage's: its crop and pixel code is internal,
  and a gel needs only a reader, bilinear sampling along a rotated grid and a
  cache. The bilinear function and `s3_register()` are copied (same author,
  MIT).
- **Orientation** of a strip is decided from its own background (median)
  unless `invert` is given. Saturation is counted at the band end of the
  file's range, excluding ladder lanes.
- **Source data** are shown with the file's full range, unchanged values.
- **High contrast** in the gadget: stretch from the background to the
  strongest bands with a square-root gamma.

- **Line ends at the outer band edges** (changed on 2026-12-03 after the
  first real figure): `from` is the outer edge of the first band, `to` of
  the last; the strip spans exactly the line, and the lanes divide it
  equally. Lane centres were harder to hit and shifted the lane labels.
  When an outer lane has no band (a ladder lane), either leave it out of the
  gel's lanes or keep it and give `span = c(first, last)`, the lanes the
  line runs between.
- **Lane dividers per strip** (changed on 2026-12-04, replacing the gel's
  relative `widths`): `add_strip(borders = )` holds the dividers between
  the lanes of the line, as fractions of it. Without them a strip takes over
  the first strip's dividers (mapped onto its own span), and the first strip
  divides its line equally. In the gadget the dividers are dragged across
  the box; only the dragged strip gets `borders` in its code. The first
  strip's dividers place the lane labels, group lines and splice gaps.
  Strips are never stretched: each run of kept lanes is cut straight and
  scaled as a whole to its slot; a strip whose lanes are off from the first
  strip's by more than a quarter of a lane gets a warning. The dividers also
  prepare quantification (one box per lane).
- **`tidygel(images, n_lanes)`** (2026-12-04): the lane count is structure
  and is required; labels come from `label_lanes()`, for all lanes, removed
  ones included. Heights are in average lanes of the line.
- **Drawing and dragging in the gadget**: R draws only the image. Boxes,
  lines, lane borders, hidden lanes and ladder marks are drawn in the browser
  on an SVG over the plot (as tidycyto's gating gadget does), so they are
  crisp on high-resolution screens and editing never redraws the image. R
  sends their geometry in image pixels; a box's lane borders and height are
  given relative to its line, so the browser moves the whole box while a
  line end is dragged. R only learns what was grabbed (Shiny's plot click
  fires on mousedown) and the point where the button is released. The plot
  has no margins and asp = 1, which gives the screen-to-image mapping in
  JavaScript. A started line follows the mouse until its second click.
- **Strip border**: a thin black line around each strip, on by default
  (`tidygels_options(border = FALSE)` turns it off).
- **Membranes** (2026-12-04, replacing several image names in
  `add_ladder(image)`): a `membrane` column in the images table, set by
  `read_blots()` to one membrane per file. `add_ladder()` takes one image;
  the ladders of all images of a membrane are pooled for its strips (one
  size marked twice: mean position). The gadget shows the membrane's marks
  from other images lighter and editable, and its strips on other images
  faintly; the source data shows the pooled marks on every image. Images of
  a membrane may differ in resolution (positions are relative), but a
  different aspect ratio gives a warning. Copying a strip to another image
  of the membrane is left out: the same `from` and `to` already do it.
- **Lean gadget sidebar** (2026-12-04): membrane list, image buttons, tool,
  display range, and ladder and first size for the ladder tool; nothing
  else. Keys act on the selection: arrows nudge by a pixel, Backspace or
  Delete deletes, Esc deselects (caught before miniUI, which would take it
  as Cancel), S and Shift+S skip a band and undo. A status line says what
  can be done. `span` for new lines is left to the code; changing the
  ladder or the first size applies at once to the shown image's marks; the
  live code box is gone (the code is printed on Done).

- **Display range in the gadget** (2026-12-04, replacing a "high contrast"
  switch that stretched from the median to the extremes and failed on
  white-light images, whose extremes are reflections and the dish rim): one
  slider with two handles in the image's own values (as in
  `adjust_exposure()`), per image, starting at the full range; "Auto" sets
  the 0.5 % and 99.5 % percentiles. The orientation comes from the full
  range (inverted if the median is in the lower half), so the image doesn't
  flip while dragging. Display only for now; printing an
  `adjust_exposure()` call from it is possible later. Gamma and local
  contrast are left out.

## Placement files (implemented, 2026-12-04; replaces the geometry folder)

The gadget delivers only code, so the whole workflow is a reproducible
recipe. Measurements move from the CSV geometry folder to R functions in an
`.R` file; decisions stay in the script.

- **One default file** (decided): `placements.R` next to the script.
  Flexibility comes from function names within that file (`fig2b()`,
  `fig2b_v2()`, one per gel or version), not from several files. `file =`
  is still an argument everywhere.
- **Placement only** (decided): the generated function holds only
  `place_images()`, `place_strip()`, `place_ladder()` and `place_bands()`
  calls. `add_ladder()` / `add_bands()` were renamed to `place_ladder()` /
  `place_bands()`: they only record positions. Which strips, their order,
  `height`, `label` etc. stay in the script: `add_strip("RFP", height = 2)`
  takes its line from `gel$placed`. Points / `span` / `borders` given in
  `add_strip()` win.
- **Loading** (decided): no `source()`. `load_placement(gel, name, file =
  "placements.R")` parses the file with srcrefs, finds `name <-
  function(gel)`, walks its body and allows only `{`, `(`, `c`, `-`, the
  `place_*()` verbs, the argument and constants; evaluates only that
  definition in an environment under the package namespace, applies it,
  and remembers name and file on the gel. The rest of the file never runs.
- **Checks** carry over: strip added but not placed is an error (with a
  hint); placed but unused gets a message with the `add_strip()` line when
  the gel is drawn; `place_images()` warns when an image name points to
  another file or channel; strips of images not in the gel are left out
  with a warning.
- **Writing**: Done replaces the function of that name in the file (by its
  srcref lines; comments and other functions survive) or appends it; a new
  file gets a header. Values rounded to 4 decimals. `draw_strips(gel, name
  = )` defaults to the loaded placement's name; without one it errors
  before opening ("Name the placement"). The print-the-code mode (no
  folder) is gone: there is one mechanism.
- **Recipe**: every verb records its call with evaluated arguments
  (`gel$recipe`, tagged with the placement it came from); `gel_recipe()`
  prints the image table and the flattened pipeline, the placement's calls
  indented under a `# load_placement(...)` comment. Done rebuilds the gel by
  replaying the recipe with the new placement (`replay_recipe()`), skipping
  `add_strip()` for strips deleted in the gadget (with a warning), and
  appends the new strips.
- **No code strings, no function factories**: the function is the text; a
  plain `function(gel) gel |> place_...()` is the most readable form.

## Band labels (implemented, 2026-12-04)

Several labels per strip, pointing at bands (phospho and total protein, an
isoform, a nonspecific band).

- **Gadget**: a third tool, "Bands", next to Line and Ladder. Click on the
  band itself; the point is projected onto the strip's vertical axis, so
  tilted strips work. Marks belong to the image they were clicked on (not
  pooled per membrane: channels show different proteins) and show on every
  strip of that image whose box contains them.
- **Geometry folder**: a fourth table, `bands.csv` (`image`, `x`, `y`).
- **Text in code** (decided 2026-12-04): `label` becomes a vector, top to
  bottom: `add_strip("RFP", label = c("pStat1", "Stat1"))`. No numbered
  marks (they shift silently when one is deleted). One label without marks
  is centred as now; otherwise the number of labels must equal the number of
  marks inside the strip, or it is an error naming both counts.
- **Layout**: a tick at the band, then a `_|‾` staircase pointer to the
  text. Text positions are moved apart as little as possible, at least one
  line height apart (1D, exact, stable; not ggrepel), kept within the
  strip's height where possible, else spread into the gaps with a warning.
  The dogleg is drawn only when a label has moved. The pointers get a fixed
  column for the whole gel, so labels stay left-aligned. The same spacing
  can later fix crowded ladder sizes.
- **Implementation notes** (`R/bands.R`): `place_bands(gel, image, x, y)`
  (first `add_bands()`) replaces the image's earlier marks, like
  `place_ladder()`. A strip with a
  label vector is referred to by its name. `NA` in the vector leaves a band
  unlabelled. Spacing: least squares under the minimum distance
  (isotonic regression), then pushed inside the strip from both ends; if
  the labels need more height than the strip, they are spread evenly around
  its middle with a warning. The pointer column is 3 mm; the gadget writes
  each label next to its mark once the counts match, numbers them before.
  Marks label every strip of their image that contains them, so a second
  strip over the same bands needs the same number of labels.

## Flipping a gel (2026-12-04)

`flip_gel()` mirrors the whole gel left to right: the figure shows the lanes
in reverse order and every run of lanes is mirrored, so neighbours stay
neighbours and no splices appear (unlike `reorder_lanes(n:1)`). It is a gel
verb, not a membrane verb: all strips must stay in sync with one set of lane
labels, so they can only be flipped together. A per-membrane flip (one image
taken the other way round) was discussed and left out. The flip is applied
after `remove_lanes()` / `reorder_lanes()`, which keep membrane numbers.
Lines and placements stay in original image coordinates; the source
data shows the original images with figure positions numbered in the crop
boxes. Inverting brightness stays per strip (`adjust_exposure(invert = )`,
automatic by default); no `add_strip(inverted = )`.

## Geometry file (implemented, then replaced by placement files, 2026-12-04)

Pasting the gadget's code into the script is the weak spot of the workflow.
Measurements (where was clicked) and decisions (what the figure shows) are
split: measurements go to a plain-text geometry folder that the gadget
writes and the script names; decisions stay in code. Same idea as
tidycyto's workspaces (gates as CSV tables, decisions in code); no `.rds`
state.

- **Folder** `fig2b_geometry/`, one per gel, three CSV tables, specified on
  one help page (`?geometry_format`). Coordinates with 5 decimals, `NA` for
  missing.
- **`strips.csv`**, one row per line: `strip` (the name the code uses,
  unique; default the image name, then "RFP 2"), `image`, `file` and
  `channel` (only to check that the image name still points to the same
  file: a warning otherwise), `from_x`, `from_y`, `to_x`, `to_y` (relative
  to the image), `span_first`, `span_last` (`NA` = first and last lane).
- **`dividers.csv`**, one row per lane divider set: `strip`, `divider`
  (from 1, inside the span), `position` (0 at `from`, 1 at `to`). A strip
  without rows takes over the first strip's dividers.
- **`marks.csv`**, one row per ladder mark: `image`, `x`, `y`, `size` (`NA`
  = marked, not labelled), `ladder` (catalogue name or `NA`), `unit`. Pooled
  per membrane as now; no ladder table.
- **In code**: images, names and membranes; `n_lanes`, `label_lanes()`,
  `remove_lanes()`, `reorder_lanes()`; which strips appear and in which order
  (`add_strip("RFP")`); `height`, `above`, `below`, `label`; exposure; size;
  which ladder sizes are shown, with a new verb `adjust_ladder(show = )`
  (decided 2026-12-04; `show` leaves `add_ladder()`).
- **Script**: `tidygel(images, n_lanes = 13, geometry = "fig2b_geometry")`.
  `add_strip("RFP")` takes its line from the file; `from` / `to` given in
  code still work and win. `draw_strips(gel)` writes the folder on Done
  only (nothing on Cancel).
- **Checks**: a strip named in code but not in the file is an error; a
  strip in the file that the code doesn't use gets a message with the
  `add_strip()` line to add; file/channel mismatch warns; divider count must
  fit `n_lanes` and the span.
- **Left open**: `above` / `below` move to `strips.csv` only if the gadget
  gets box handles; marks shared across gels of the same images (one folder
  per gel for now).
- **Implementation notes** (`R/geometry.R`):
  - `add_strip()`'s first argument is now `strip`, the strip's name: a
    strip of the folder, or (with `from` / `to`) an image. A strip keeps
    `name` apart from `label`; `label` defaults to the name.
  - Without a geometry folder nothing changes: the gadget prints the calls
    as before.
  - The gadget also shows the folder's strips that the code doesn't add, so
    they can be edited. Done writes all strips, prints the `add_strip()`
    lines for strips the script doesn't add yet, warns for strips whose
    points / `span` / `borders` are in the code (they win), and for strips
    deleted in the gadget that the script still adds.
  - Unused strips get a message whenever the gel is drawn (`gel_gtable()`).
  - Strips and marks of images that are not in the gel are dropped with a
    warning at `tidygel()` (an image may have been left out on purpose);
    everything else that doesn't fit is an error.
  - `adjust_ladder(show = )` applies to the whole gel (`gel$ladder_show`);
    a membrane only shows the sizes it has anyway.
  - Marks of the folder become one ladder per image; `add_ladder()` in code
    replaces the folder's marks of that image.

## Open questions

1. Explicit, uneven lane positions on a strip. Needed sooner than expected:
   the WB4 Vinculin strip doesn't fit even spacing well.
2. Ladder catalogue: check every entry against the current data sheets, and
   add buffer variants (Bis-Tris MES / MOPS).
3. Whether exposure is set per strip only, or can be linked across strips
   from the same image.
4. Arrows for strips with several bands.
5. A printed recipe for the methods section (not implemented yet).
6. Group labels wider than their lanes overlap neighbours (seen with a
   single-lane group); wrap or warn.
