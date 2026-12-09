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
4. **Check the finished gel** by printing it, and adjust numbers in the
   script.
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
  checked in the printed gel. Tests run this way.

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

## Workspaces (concept, 2026-12-07; to replace placement files)

A shared concept for tidygels, tidycyto and tidymontage: the decisions
made by hand that are tied to specific inputs and tedious to type (strip
lines, ladder and band marks; gates, channels, compensation; crops, zooms,
arrows). **A gadget helps to write them as code, and the code lives in the
script.** None of the packages is published yet: the pattern is fixed now,
the same in all three.

The day began with workspace files (`workspaces/wb4.R`, applied by the
constructor, rewritten by the gadget). Most of the design work then went
into keeping three copies in sync: the script, the file and the object in
R, each of which users can change. It was dropped the same day for the
simplest idea, the first one: the gadget returns code, and the script
carries all the responsibility (see Rejected).

### Name

**Workspace.** Aspirational on purpose: every package may add to it later.
FlowJo users know it as "what I decided by hand for this analysis", and
tidycyto already uses it. Here it names the function of hand-made
decisions that the gadget prints. Rejected: *analysis* (too broad),
*settings* (sounds like global preferences), *setup* (sounds like a step
done once).

### State, not recipe

- Reproducibility comes from **raw data + script**: the script is the
  recipe, including its workspace functions. Objects don't record their
  own recipe (no call recording, no replay, no `gel_recipe()`).
- Objects hold their current state; computing is cheap, the clicking is
  not, and the clicking is kept as readable code.

### In a script

```r
# pasted from edit_workspace(gel), 2026-12-07
apply_workspace <- function(x) {
  x |>
    place_strip("RFP", file = "RFP_10sec.tif",
                from = c(0.1802, 0.6714), to = c(0.7845, 0.6069),
                borders = c(0.0791, 0.1581, 0.2372, 0.3162, 0.3953, 0.4743)) |>
    place_strip("Stat1", file = "Stat1_10sec.tif",
                from = c(0.1249, 0.5954), to = c(0.7244, 0.5901)) |>
    place_strip("Stat1 long", file = "Stat1_10sec.tif",
                from = c(0.1249, 0.7012), to = c(0.7244, 0.6957)) |>
    place_ladder(file = "pStat1_5min.tif", x = c(0.162, 0.162), y = c(0.474, 0.562),
                 ladder = "Precision Plus Protein", sizes = c(75, 50)) |>
    place_band_labels(file = "Stat1_10sec.tif", x = c(0.3, 0.3), y = c(0.595, 0.615))
}

gel <- read_gels("images") |>
  tidygel(n_lanes = 13) |>
  apply_workspace() |>
  label_lanes(lanes) |>
  add_strip("RFP", height = 2) |>
  add_strip("Stat1", label = c("STAT1α", "STAT1β"))

# edit_workspace(gel)    # "Copy code" prints apply_workspace(); paste it over the old one
```

- **The gadget returns code; the user pastes it.** The function lives at
  the top of the script, or in a file of its own that the script
  `source()`s: the user's choice, ordinary R, no loader.
- **A function, not loose lines**: the replacement unit is obvious (from
  `{` to `}`), the pipe stays readable (fifty lines of gates become one
  call), and variants are swapped by one word (`wsp1()` → `wsp2()`; a key
  that `wsp2` lacks is an error on the `add_strip()` line that uses it).
- **First time**: no function yet; the edit line runs on the plain
  object, "Copy code" prints a new `apply_workspace()`, the user pastes it and
  adds `apply_workspace() |>` to the pipe.
- **After an edit**, the `gel` in memory is unchanged until the pasted
  code runs: the ordinary case of a stale result.
- Users run everything from the script, not the console: the edit line
  stays in the script, commented, and is run by selecting it.

### Functions

| Function | Does | Returns |
|---|---|---|
| `edit_workspace(x, name = "apply_workspace", ..., viewer)` | Opens the gadget on the object's inputs and its current placements (strips, ladder and band marks). The button "Copy code" prints a function `name <- function(x) { x \|> ... }` that rebuilds them (a `workspace_code` object, printed by its print method), copies it to the clipboard and says so, and returns it invisibly; Cancel prints "No changes" and returns an empty `workspace_code`. `x` is never changed, no file is written. Errors when not interactive. | `workspace_code`, invisibly (printed) |

- **`name`**: the function's name, so the edit line states it and
  re-running it prints the same name. The default is a verb, so the pipe
  reads `gel |> apply_workspace()`; variants get their own (`name =
  "wsp1"`). `apply_` is not a package verb family: no package exports an
  `apply_*()`, it only names the user's own function.
- **The gadget reads the object, not the script.** It shows every
  placement the object holds, whether it came from `apply_workspace()` or
  from `place_*()` calls elsewhere in the pipe, and "Copy code" prints all of them
  in one function. A placement the script overrides with
  `add_strip("RFP", from = ...)` comes back as the overridden geometry:
  what you see is what you get. Code added by hand inside the function is
  not part of the state and is not printed; the user, pasting over it,
  sees that.
- **The result is a value, printed by its print method** (tidyverse
  design guide, side-effect soup). `edit_workspace()` returns the code as
  a `workspace_code` object (a character vector with a class), so it can
  be assigned and tested; Cancel returns an empty one, which prints "No
  changes" (one return type). **The gadget calls the print method itself
  and returns the code invisibly** (changed 2026-12-07 after trying it in
  tidygels): autoprinting the visible result was lost in RStudio after the
  gadget closed, for example when run from an R Markdown chunk, whose
  output goes below the chunk.
- **The button is "Copy code"**, not "Done": it says what happens (the
  code is printed and copied). Not "Copy to clipboard": without clipr
  there is no clipboard, and the code is printed too.
- **The clipboard write is advertised** (spooky action: a change outside
  the package's own tree is acceptable when said): "Copy code" reports "✔
  Copied `apply_workspace()` to the clipboard". There is no session store and
  no other global state: results depend only on the script and the raw
  data (make inputs explicit). If clipboard and console are both lost,
  reopening `edit_workspace()` and pressing "Copy code" prints it again: the
  gadget reads the object.
- **Round-trip tests for every entry kind** (decided 2026-12-07). Turning
  state back into code is the one piece of machinery, and it must stay in
  step with the verbs' signatures. Each entry kind gets a test: build an
  object, take its `workspace_code`, evaluate it on a fresh object, and
  check the state is identical. Old pasted code is plain R calls, so
  changed verbs are handled by ordinary lifecycle deprecation, not by a
  format version.
- **"Copy code" prints the function only**, no `add_strip()` lines; the gel's
  print method lists which strips are placed but not added.
- **No arguments for where the gadget opens**: it remembers the last
  image for the session. Dropped from `draw_strips()`: `name` and `file`
  of placement files, `image`, `clipboard` (now always).

### Identity: files and keys

- **Inputs are identified by their file name**: every entry that belongs
  to an image names it, `file = "pStat1_5min.tif"` (not the path, so
  folders can move), plus `channel =` only where one file holds several
  gel images. Repeated file names (the same name in two folders) are an
  error in the gadget: rename the raw files to use it. A renamed raw file
  is an error in the script, on the line that names it: the script
  carries the responsibility.
- **Entities have keys, chosen in the gadget**, as tidycyto's gates always
  were: strips (and zoom views, gates and populations in the siblings),
  the things the script picks by key. The gadget asks for a key when a
  strip is drawn; the default is the file stem, and a second strip on the
  same file gets " 2" proposed; keys are unique, which the gadget
  enforces, and can be renamed there. In code the key is simply the first
  argument.
- **Marks have no keys**: ladder marks belong to their file; band labels
  are matched by position, top to bottom, to the strip's `label =`.
- **No `name` column.** It mixed three things (which input, which entity,
  what text to show); now the file says which input, the key which
  entity, and `label =` what is shown. Metadata (`membrane`, ...) are
  ordinary columns, added with dplyr and matched on like `filepath`.
- **Ladder marks are recorded per file, pooled per membrane when drawn.**
  `place_ladder(file = )` records the marks on the image where each band
  was visible; every strip cut from an image of the same `membrane` shows
  them all (a size marked twice: mean position), as the code does today
  (`membrane_marks()`). `membrane` defaults to the file stem and is set
  with dplyr by matching on file names (`mutate(membrane =
  str_remove(membrane, "_white$"))`), never by position. The gadget sees
  it, so it keeps showing the membrane's marks from other images lighter
  and editable. Two checks when the gel is drawn:
  - **Conflicting ladders**: two files of one membrane naming different
    ladders (catalogue or sizes) are an error naming both files.
  - **Implausible pooling**: the same size marked far apart on two images
    of one membrane gives a warning ("150 kDa marked at 0.31 on
    Vinculin_white.tif and 0.48 on Vinculin.tif, membrane Vinculin"),
    which catches a typo in `membrane`.

### Rules

- **The workspace places geometry; the script decides what's shown**
  (figure packages). The gadget writes `place_*()` calls: where something
  is on an image, not whether, how large or in which order it appears.
  `place_*()` are ordinary exported verbs, usable anywhere in a pipe.
- **Every `place_x()` has an `add_x()` that takes the full geometry**, so
  everything can also be typed in code, and `add_x()` arguments overwrite
  a placement by pipe order. The default differs:

  | | Placed | In the script |
  |---|---|---|
  | **Selections** (strips) | not shown until `add_x()` | `add_x()` shows them, in the script's order and size |
  | **Marks** (ladder, band labels) | shown with their strip | `add_x()` adds or replaces; `adjust_x()` hides or styles |

  tidygels: `place_strip()` → `add_strip("RFP", height =, label =)`;
  `place_ladder()` → shown with the strips it falls in, hidden with
  `adjust_ladder(show = FALSE)`, `add_ladder()` in code;
  `place_band_labels()` → positions for the strip's `label` vector. **No
  `add_band_labels()`**: band positions are only ever clicked; in code a
  strip has one label, centred, and several labels need band marks (the
  error says so).
- **The key of an `add_*()` call is what it adds, never an image.** Values
  per image go in a table argument with a `filepath` column or other
  columns to match on.
- **Keys link, labels display.** The key links `add_strip("RFP")` to
  `place_strip("RFP", ...)`; the text shown is `label =`, defaulting to
  the key. Renaming a key in the gadget means the script's `add_strip()`
  lines must follow.
- **Keys are resolved when a verb is called**: `add_strip("RFP")` looks up
  the placement right away, so an unknown key is an error on that line,
  naming the keys that exist.
- **Keyed**: calling a verb again on the same key updates it, argument by
  argument, so pasting a new `apply_workspace()` next to an old one still
  gives the new geometry.
- **Pipe order decides**, nothing else.
- **The print method lists the keys** and what the script did with them:

  ```r
  gel
  #> <tidygel> 4 images, 13 lanes
  #> Strips: RFP, Stat1 (added); Stat1 long (placed, not added)
  #> Ladder marks: pStat1_5min.tif (2)
  #> Overridden in the script: RFP (line)
  ```

### The gadget

- **It sees the object's inputs and placements**: images, membranes and
  lanes (`n_lanes`), and the strip lines, ladder and band marks. Verbs
  like `remove_lanes()`, `reorder_lanes()` or `flip_gel()` change what the
  figure shows, not what the gadget places on; the gadget always works on
  the full original images.
- **Boxes have no top or bottom edge.** The line and the side edges are
  drawn at full strength; side edges and lane dividers fade out upward and
  downward, since the height is decided in the script. The figure shows
  what each strip cuts out, and the source data (`save_source_data()`) the
  full boxes with the real heights on the original images.
- **Band marks are plain arrows**, drawn with the tool "Band labels"
  (written as `place_band_labels()`): no numbers, no label texts. They
  belong to the image they were clicked on (not pooled per membrane like
  ladder marks: channels show different proteins). When the gel is drawn,
  each strip takes the marks inside its height, top to bottom, and matches
  them to its `label` vector; a count mismatch is an error naming both
  counts. `x` stays: in a tilted strip it changes the height across the
  strip.
- The browser only points; R computes and draws.

### Per package

- **tidygels**: placement files (`placements.R`, `load_placement()`,
  `draw_strips()`) become `edit_workspace()` printing `apply_workspace()`.
  Drop call recording, replay and `gel_recipe()`; `add_strip()` updates on
  a repeated key; the gadget draws open boxes and plain arrows.
  `preview_strips()` goes (decided 2026-12-07: the gadget shows the
  lines, dividers and marks, the figure what is cut out, and the source
  data the real boxes on the original images; only the on-screen view of
  the boxes in context was its own, rarely needed);
  `place_ladder()` stays; `place_bands()` becomes `place_band_labels()`
  (gadget tool "Band labels"); `place_images()` goes; placements get
  `file =`, strips keys typed in the gadget; `adjust_ladder(show =)` is
  added, `add_ladder()` comes back for marks typed in code. `read_blots()`
  becomes `read_gels()`, its column `file` becomes `filepath`, and the
  `name` column goes; `membrane` defaults to the file stem. This changes
  the data model above ("a `name` the other verbs refer to").
- **tidycyto**: the gadget prints `apply_workspace()` with
  `adjust_compensation(<tribble>)`, `adjust_channel()`, `add_gate()` with
  vertices as tribbles, `adjust_gate(file = )` and `add_population()`
  (analysis package: a gate always counts, so no `place_`). The workspace
  object, the CSV folder, `new_` / `read_` / `write_` / `set_` /
  `check_workspace()` go; `edit_workspace(x, ..., controls, max_events,
  viewer)` returns code instead of the object. tidycyto gets a constructor,
  `tidycyto()`; the `sample` column goes (samples identified by file).
  FACSDiva repeats file names across experiments: those raw files must be
  renamed before the gadget can work on them together.
- **tidymontage**: no gadget yet. Crops, zooms and arrows are placed, one
  call per image: `place_crop(file =, center =, angle =)` (one crop per
  image), `place_zoom("zoom 1", file =, center =)` (keyed by zoom view and
  file), `place_arrows(file =, x =, y =)` (replaced as a set); `series =`
  for multi-series files. In the script:
  - **Crops and zoom views are all or nothing.** `add_crop(width = 40)`
    has no image key and crops every image at one size (one
    magnification); centres come from the placements, and `center =` takes
    a table as today (`x`, `y`, optional `angle`, `filepath` or other
    columns to match on) whose rows override them. An image with no centre
    is an error naming it. `add_zoom("zoom 1", width = 8, label =
    "Synapse")` likewise; the default label is the zoom's position among
    the script's `add_zoom()` calls, not its key.
  - **Arrows are marks**: shown on their image wherever their tip falls
    (main panels, crops, zooms). `add_arrows(at =)` holds only positions
    and replaces the arrows of the images it matches;
    `adjust_arrows(show =, size =, color =)` styles them.
  - The gadget shows a crop's centre, its size only as a faint default,
    and which images still lack a centre for the crop and each zoom view.

### Rejected along the way

- **Workspace files** (decided and dropped 2026-12-07): one plain-text
  file per workspace, `workspaces/wb4.R`, applied by the constructor
  (`tidygel(workspace = )`), rewritten whole by the gadget on Done, with a
  loader that whitelisted the package's verbs, a header with the version,
  and `expect_inputs()` recording each name's file. Users can change the
  script, the file and the object in R, so most of the design went into
  keeping them in sync, and every fix moved the weak spot: names shifted
  when a file was added, and a gadget rewriting `expect_inputs()` would
  have approved the shift; a gadget opened on a subset deleted the other
  inputs' entries; kept entries for missing inputs never went away;
  renamed or repeated file names broke the link. Code in the script has
  one copy, and R does the loading.
- **Copy-paste of loose lines**: no clear unit to replace; the function is.
- **A `name` column as the identifier**: names assigned by position shift
  when a file is added; one name can't serve an image with two strips; it
  mixed input, entity and label.
- **Content hashes as identity**: survive renaming but break on every
  re-export, are slow for large files and unreadable.
- **Path suffixes for repeated file names** (`"day2/Specimen_001.fcs"`):
  more rules for a case solved by renaming the raw files.
- **Entity keys numbered from the file** (`pStat1_5min_2`): long, and the
  script has to use them.
- **`read_*()` taking a sample table**: one input form is simpler.
- **Done listing `add_*()` lines**: the print method lists placed but
  unadded keys.
- **A placement function in a shared `placements.R`, parsed and written
  by the gadget** (built): the same idea with machinery; now the gadget
  only prints and R loads.
- **A lazy object** that reruns a file whenever drawn: the same variable
  would draw differently tomorrow without any code having run.
- **A gadget that changes and returns the object**: too much in the
  background.
- **A `place_` prefix in tidycyto** (`place_gate()`): a gate always counts.
- **`stage_` / `draw_`** instead of `place_` / `add_`: `draw_` suggests the
  gadget or rendering, and a stage is the microscope's.
- **`place_bands()`, `place_labels()`**: `place_band_labels()` says what
  the marks are for.
- **Band marks owned by strips, or numbered**: marks per image, matched
  when drawn, are simpler.
- **`add_crop("ctrl_01", center = ...)`**, keyed by image: a crop belongs
  to the whole montage.

### Precedents

ggThemeAssist / esquisse (gadgets that insert code into the script),
CytoExploreR (gates drawn interactively into a CSV gating template;
scripts end up in two versions, draw and apply), flowWorkspace / CytoML
(binary GatingSets, FlowJo and GatingML XML), ggplot2 (`theme()` merges
per element). The tidyverse design guide (checked 2026-12-07): make
inputs explicit (no hidden file or session state behind results);
side-effect soup (the code is the result, printing its print method);
spooky action (advertise the clipboard write); type stability (Cancel
returns an empty `workspace_code`).

### Open

- `edit_workspace()` is registered in the tidygenerics verb registry,
  section 6. **It must be a generic before any of the three packages is
  released**: attached together, one package's export masks the other's,
  and `edit_workspace(gel)` would call tidycyto's version and fail.
- **tidygenerics owns what is shared** (decided 2026-12-07): the
  `edit_workspace()` generic (each package provides the method, its
  gadget), and the `workspace_code` class with its constructor and print
  method, so there is one print method instead of three competing ones;
  optionally the formatter that turns a list of calls into the `name <-
  function(x) { x |> ... }` text, used both for printing and by the
  round-trip tests. The packages turn their own state into calls and hand
  them over. This makes tidygenerics a dependency at release; until it is
  wired, each package keeps internal, unexported copies.
- **`last_workspace()`** (decided, then dropped 2026-12-07): clipboard
  plus console is enough; it needed a session store (global state), and
  without an argument it couldn't be a generic, so three packages'
  copies would have masked each other.
- The cross-package conventions are in `tidygenerics/dev/conventions.md`.

## API review (2026-12-08; implemented 2026-12-08)

A review of two analysis scripts (WB4 with `apply_workspace()`, WB5 with
all geometry typed in `add_strip()`) after the workspace redesign. Where
it changes the Workspaces section above, it says so; the remaining
conflicts are listed at the end.

Partly replaced by **Data object** below (2026-12-08): the workspace
function and geometry in `add_strip()` go; that section lists what
changes.

### One rule for `place_` and `add_`

**Decided by looking at the image → `place_`. Decided by looking at the
figure → `add_`.** `place_*()` only stores and never draws.

- **Both stay.** No one is forced to write `place_` then `add_`: users
  without the gadget write one `add_strip("RFP", file =, from =, to =)`.
- **`add_` writes to the figure, never to the placements.** Geometry in
  `add_*()` is a local override, like a layer's `aes()` over the plot's in
  ggplot2: `add_strip()` stores the strip it draws (placement plus
  overrides, which rendering and `save_source_data()` use), but the stored
  placement stays as it was. Changes "pipe order decides" and "`add_x()`
  arguments overwrite a placement by pipe order" above (settled
  2026-12-08). Several figures can share one `apply_workspace()` without
  changing each other's placements; `print(gel)` still lists overrides by
  comparing drawn strips with their placements.
- **Merged per argument, some arguments only together**: `lane_borders`
  alone overrides cleanly; `from` without `to` is an error.
- **No message on an override** (ggplot2 gives none either).
- **Marks are drawn with their parent and have no `add_`.** Ladder and
  band marks belong to a strip's image or membrane and are drawn when the
  strip is added; a strip can drop its ladder with `add_strip(ladder =
  FALSE)`, next to the gel-wide `adjust_ladder(show = FALSE)`. Since
  `place_ladder()` and `place_band_labels()` already show their marks, an
  `add_` would save no call, and storing typed marks would break the rule
  above: **`add_ladder()` and `add_band_labels()` are dropped** (back to
  "No `add_band_labels()`" above; replaces "every `place_x()` has an
  `add_x()`" and "`add_ladder()` comes back for marks typed in code").
  Users without the gadget type `place_ladder()` directly.
- **In the gadget, geometry from `add_` is shown but locked.** The gadget
  edits placements; `add_` owns its own arguments; each sees but never
  changes the other's.
  - Drawn faintly with a lock and the note "set in `add_strip()`; remove
    it there to edit here". Editing it would be undone on the next run,
    since `add_strip()` runs after `apply_workspace()`; hiding it would
    leave a WB5-style script with an empty gadget and lose the first
    strip's dividers that later strips inherit.
  - Locked per argument, along the merge groups: with only `lane_borders`
    in `add_strip()`, the line stays editable and only the dividers are
    locked.
  - **Not printed by "Copy code"**: it is not a placement, and printing
    it would make one that `add_strip()` always overrides. Replaces "A
    placement the script overrides … comes back as the overridden
    geometry: what you see is what you get" above.
  - Its key counts as taken, so the gadget can't make a second strip with
    that key that would never be drawn.
  - Moving to the gadget: delete the geometry from `add_strip()` and draw
    the line. No "convert to placement" button unless asked for.
- **When to split at all** (for all packages): `place_` / `add_` only when
  (a) the geometry comes from a gadget or is reused across figures and
  (b) showing it is a real per-figure choice. Only (a): `place_` it and
  let the parent draw it. Neither: `add_` only. tidycyto's gates stay
  `add_gate()` only (a gate is analysis; hide one with a display argument,
  never a `place_gate()`). tidymontage: crop and zoom centres are drawn by
  their panel and need no `add_` of their own.

### Which arguments go where (tidygels)

| `place_strip()` (image) | `add_strip()` (figure) |
|---|---|
| `file`, `channel`, `from`, `to`, `span`, `lane_borders` | `height`, `above`, `below`, `label`, `bands`, `ladder`, other display settings |

`height` and friends set what is cut out too, but they are in mm on the
figure and judged there; the gadget draws no top or bottom edge for that
reason. The gadget's "Copy code" writes geometry only (already the case).

### Linking marks: file for band labels, membrane for ladders

| Element | Belongs to | Found by |
|---|---|---|
| Strip | a crop of one image | its key |
| Band marks | the signal in one image | file |
| Ladder marks | the membrane (all its images, the white-light one too) | membrane |

- Not by strip key: WB5 crops one Vinculin image twice, and both crops
  share its ladder and band marks.
- Ladder marks are already pooled per membrane (`membrane_marks()`); new:
  `place_ladder(membrane = )` overrides the lookup when the column is
  missing or wrong. **No size check** (settled 2026-12-08): positions are
  relative to the image, so resolutions may differ; what matters is the
  field of view, and images of one membrane whose aspect ratios differ by
  more than 2 % give a warning, as before, also for `place_ladder(membrane
  = )`. A reprobe imaged on another day may be shifted, which can't be
  detected: say so in the docs.
- `print(gel)` shows the tree: membrane → files → strips, with the ladder
  and band marks each strip found.

### Files and the `membrane` column

- Placements keep `file =`: one membrane has several images (exposures,
  white light), so the file is needed anyway, and file names are exact,
  greppable and readable. No partial matching; **a missing file's error
  names the closest file names** (fuzzy match), for renamed raw files.
- `membrane` is an optional column with a fixed name (no argument), a
  character or factor; missing or `NA` means each file is its own
  membrane (the file stem, as now). It is used for the ladder lookup,
  default keys in the gadget, grouping in the image picker and the print
  tree; no figure needs it.
- Examples build it with `str_extract(file, "RFP|Vinculin|pStat1|Stat1")`,
  not `sub(".*_(...)_.*", "\\1", file)`, which returns the whole file name
  when nothing matches. No parser in `read_gels()`.

### Keys and titles

- **A repeated `place_strip()` key updates the placement**, argument by
  argument, as decided above ("Keyed"): a new `apply_workspace()` pasted
  next to an old one still gives the new geometry. The same groups as for
  overrides apply (`from` and `to` together). `add_strip()` with one key
  twice in a figure is allowed: it stores nothing.
- **The gadget proposes the membrane value as key**, then `_2` (was: the
  file stem, then " 2"); the field stays editable, and the docs encourage
  meaningful keys (`Vinculin_Bak`, `Vinculin_Bok`).
- **Key and title are separate.** The key is the handle in
  `add_strip("Vinculin_Bok")`; the title is shown next to the strip and
  defaults to the strip's `membrane`, then the key, so `Vinculin_Bok`
  shows "Vinculin".
- **`label =` becomes the strip's title; the band-label texts move to
  `bands =`** (`add_strip("Stat1", bands = c("pSTAT1", "STAT1"))`). This
  matches the split: band positions from `place_band_labels()`, texts a
  figure decision.
- An unknown key in `add_strip()` is an error naming the keys that exist
  and the closest one (a rename in the gadget costs one clear error).

### Coordinates

- **One object → named points; repeated objects → parallel vectors.** A
  strip is one directed segment: `from = c(x, y), to = c(x, y)` (`from` =
  lane-1 end). Ladder and band marks are sets: `x`, `y` (and `sizes`)
  line up index by index.
- Across the packages, one system for image-anchored geometry: fractions
  of width and height, origin top left, y downwards; documented once and
  linked from every `place_` help page. tidymontage: a single centre is
  `center = c(x, y)`; repeated arrows are parallel vectors. tidycyto's
  gates stay in data units.
- **`borders` becomes `lane_borders`**: positions along the strip (0 =
  `from`, 1 = `to`), the inner borders, so n_lanes − 1 of them (or one
  less than the lanes in `span`); checked for length, increasing, inside
  (0, 1).
- Four decimals in generated code (about 0.4 px on a 4000 px image).

### Lanes

- **`tidygel(images, lanes = )` replaces `n_lanes`**, taking
  - a number: that many unlabelled lanes (as now);
  - a data frame: `nrow()` lanes, labelled, one label row per column, top
    to bottom;
  - a character vector: one label row.

  The lane count is still fixed when the gel is made, so the gadget can
  draw the dividers. No `n_lanes` alias (nothing is released).
- **`label_lanes()` stays** (name checked: content, next to
  `adjust_lane_labels()` for the look), for replacing labels; it can't
  change the count and errors on a mismatch, as now.
- Document that an all-`NA` row (a spacer lane, WB4) is a blank lane and
  counts.

### Workspace name and the first run (decided and implemented 2026-12-08)

- **The default name is `my_workspace`** (was `apply_workspace`): `my_`
  says the function belongs to the user; `apply_` sounded like a package
  verb. The same name in all three packages: clashes come from several
  figures in one script, not from packages, and are handled by `name =`
  (`edit_workspace(gel2, name = "my_workspace_2")`).
- **Scripts start from a template**: `my_workspace <- function(x) x` at the
  top, `my_workspace() |>` right after `tidygel()`, and `#
  edit_workspace(gel)` below the pipe, on the finished gel. The first run
  then works like every later one: each paste replaces the function before
  it, the empty one included. Shown in the help page, the README, and by
  `print()` of a gel without placements.
- **No exported placeholder**: a package `my_workspace()` would be masked by
  the pasted one, but a missing definition would then fail silently (an
  empty workspace, then "No strip placed"), the `my_` name would lie, and
  the script wouldn't read on its own.
- **First-run hint**: "Copy code" on a gel without placements says where
  the code goes and how the pipe calls it. If the calling environment
  already has a `my_workspace()` (by `name`) that is not the empty
  template, it warns that pasting would replace another figure's
  workspace and suggests `my_workspace_2`.
- Rejected: a workspace *object* applied by a package
  `apply_workspace(gel, wsp)` (type checks, reuse across gels, data to
  compute on), for costs that outweigh what the scripts need: a class and
  shared generic again, less readable hand-typed placements, two objects
  to keep track of, and the same first-run bump. If it ever comes back,
  as `workspace() |> place_*()`, with the verbs working on both classes.

- **One header line above the printed function** (decided and implemented
  2026-12-08): `# Workspace from edit_workspace(gel2, name =
  "my_workspace_2")`, with the variable the gadget was opened on (`gel`
  for an expression) and always `name =`. It says which gel the function
  belongs to and is the command to reopen it. No "do not edit" (hand-edited
  `place_*()` calls survive: the gadget reads the gel), no end marker (the
  closing brace ends it; markers drift when pasted over partly), no date or
  version (an unchanged workspace gives the same code). What survives a
  re-paste is in the help page.

### Unchanged after review

- Workspace round trip (`edit_workspace()`, `apply_workspace()`, paste
  over the old function), including the default name `apply_workspace`.
- Band marks: sorted top to bottom, count mismatch an error, `NA` skips a
  band; plain arrows in the gadget, no numbers.
- `sizes` typed by hand are not checked against the catalogue; no global
  size option.

### Conflicts with the Workspaces section, to settle

1. ~~**Repeated key**~~: settled 2026-12-08, the earlier rule stands (a
   repeated key updates; see Keys and titles).
2. ~~**Override scope**~~: settled 2026-12-08, `add_` never changes the
   placements; geometry from `add_` is locked in the gadget (see One rule).
3. ~~**tidymontage arrows**~~: settled 2026-12-08, the earlier design
   stands: arrows are marks, placed with `place_arrows()` and shown
   wherever their tip falls (main panels, crops, zooms), styled or hidden
   with `adjust_arrows(show =, size =, color =)`. It follows "marks are
   drawn with their parent" (the image). By the same reasoning as for
   `add_ladder()`, **`add_arrows(at =)` goes too**: it stored positions,
   which an `add_` no longer does, and `place_arrows()` already shows them.

## Data object (decided and implemented 2026-12-08)

Data (images, lanes, placements) gets its own object, apart from the
plot. Replaces the workspace function, and changes several decisions of
the API review above (listed at the end). The review's other decisions
hold: what is image and what is figure, linking marks, files and the
`membrane` column, keys and titles, coordinates.

### The split

- **`gel_data(images, lanes = )` holds the data**: the images (with
  `membrane`), the lanes, and the placements of strips, ladders and band
  marks. `place_*()` work on it and only on it.
- **`tidygel(blots)` makes the plot from it.** `add_*()` and `adjust_*()`
  only say how to show what is in the data; they never change it and take
  no geometry. A missing strip is an error at `add_strip("X")`: place it
  in the data (`edit_data()` or `place_strip()`), then plot again.
- **Why**: it ends the loop of opening the editor on a finished plot
  whose `add_` calls may have changed the data. The gadget shows exactly
  the data, and "Copy code" prints exactly the data. One data object can
  feed several figures (WB5).
- **Costs, accepted**:
  - Without the gadget, a strip is two calls: `place_strip()`, then
    `add_strip()`. That order is honest, and the gadget writes the first
    call.
  - Geometry that differs per figure needs its own key (`Vinculin_Bak`,
    `Vinculin_Bok`), as WB5 already does.
  - Different lanes per figure need two data objects.

### Data or display

The rule stays: **decided by looking at the image → data; by looking at
the figure → display.**

| Data (`gel_data()`, `place_*()`) | Display (`tidygel()`, `add_*()`, `adjust_*()`) |
|---|---|
| images, `membrane`, files, channels | `height`, `above`, `below` |
| lanes: count and labels | strip title (`label`) |
| strip `file`, `from`, `to`, `span`, `lane_borders` | band-label texts (`bands`) |
| ladder marks, sizes, ladder name | `ladder = FALSE`, `adjust_ladder(show =)` |
| band-mark positions | exposure, `adjust_*()` (look of lane labels and the rest) |

- **Lane labels are data**: they describe the samples. Display verbs only
  change how they look. A figure that needs other wording uses another
  data object. **`label_lanes()` is dropped** (settled in the
  implementation): `gel_data(lanes =)` takes the labels, and a
  `label_lanes()` piped onto the data would be lost on the next paste,
  since the gadget writes only `gel_data()` and `place_*()` calls.
- `height` and friends set what is cut out too, but are judged on the
  figure (mm); unchanged from the review.

### The pasted code builds the data

`edit_data(blots)` opens the gadget on the data. "Copy code" prints the
whole assignment, which is pasted over the old one:

```r
images <- read_gels("WB5") |> mutate(membrane = str_extract(file, "Bak|Bok|Vinculin"))
lanes  <- data.frame(group = ..., sample = ...)

# Data from edit_data(blots)
blots <-
  gel_data(images, lanes = lanes) |>
  place_strip("Bak", file = ..., from = ..., to = ...) |>
  place_ladder(...)

# edit_data(blots)

tidygel(blots) |> add_strip("Bak") |> add_strip("Vinculin_Bak")
tidygel(blots) |> add_strip("Bok", bands = c(...)) |> add_strip("Vinculin_Bok")
```

- **No first-run bump**: the script starts with `blots <- gel_data(images,
  lanes = lanes)`; the first paste replaces that line like every later
  one. No template, no empty function, no first-run hint, no clash
  warning, no `name =`.
- **The inputs are named, never written out.** The gadget can't rebuild
  `read_gels() |> mutate(...)` or a `data.frame()`, so `gel_data()`
  records the expressions of its `images` and `lanes` arguments when it
  is made, and the printed call repeats them. A plain name comes back as
  written. For anything longer, "Copy code" asks to define it above as a
  variable, rather than writing the code back without its comments and
  formatting. The docs say to define `images` and `lanes` first.
- `gel_data()` takes only `images` and `lanes`, so a hand edit of that
  line (other variables) survives a paste and no argument is lost.
- **Header line**: `# Data from edit_data(blots)`, with the variable the
  gadget was opened on; no date or version, as before. Hand-typed
  `place_*()` calls survive as data; comments inside the block are lost
  on the next paste, as before.
- The script reads in three blocks: inputs, data (pasted), figures.

### Rejected

- **Workspace function as an argument, `gel_data(images, lanes,
  workspace = my_workspace)`**: keeps the function and its template, and
  adds a second way to do the same.
- **Writing the inputs' code back into the pasted block**: formatting and
  comments lost, and the block would no longer be the gadget's alone.

### Changes to earlier decisions

- **Workspace function, `my_workspace`, template, first-run hint, clash
  warning, `name =`** (Workspace name and the first run): dropped; just
  implemented, to be removed.
- **Geometry in `add_strip()`** (`file`, `channel`, `from`, `to`, `span`,
  `lane_borders`) and **overrides merged per argument** (One rule): dropped.
  So are locked strips in the gadget, `overridden` groups, the merge in
  `strip_placements()`, and an added strip following a later
  `place_strip()`.
- **"Both stay. No one is forced to write `place_` then `add_`"** (One
  rule): reversed; place first, then show.
- **`tidygel(images, lanes =)`** (Lanes): becomes `gel_data(images, lanes
  =)`; `tidygel()` takes the data object.
- **`edit_workspace(gel)`** becomes `edit_data(blots)`, on the data
  object. Taking a finished plot would still be possible (it carries the
  data unchanged), but is not documented.
- **`print()`**: the tree of membranes, files, placed strips, ladder and
  band marks moves to the data object; a plot prints which strips it
  shows.

### Settled in the implementation

- **Piped names are names**: the native pipe rewrites `images |>
  gel_data(lanes = 5)` to `gel_data(images, lanes = 5)`, so it comes back
  as written. Only code such as `read_gels("x") |> gel_data()` gets the
  hint.
- **Constants come back as written**: a number, a string, `NA`, or `c()`
  of these (`lanes = 5`, `lanes = c(NA, "a")`); anything else is code.
- **The assigned name** is the variable `edit_data()` was opened on, else
  `blots`. The code is a `data_code` object (was `workspace_code`).
- **`edit_data()` on a figure** is an error that says to open the data:
  the figure can't know the data's variable name, which the code assigns
  to.
- **The gadget draws every box two lanes high** (the default height), and
  shows all lanes: height and removed lanes belong to the figure.
- **`tidygel()` copies the data's fields** (images, lanes, placements,
  ladders, band marks) into the figure, so rendering and the source data
  read them as before; the figure never writes them back.

### `mark_` instead of `place_` (decided and implemented 2026-12-08)

`place_strip()`, `place_ladder()` and `place_band_labels()` become
`mark_strip()`, `mark_ladder()` and `mark_bands()`.

- With data and figure apart, `place_` read like a layout verb ("place the
  strip in the figure"), which is `tidygel()`'s job. `mark_` says what the
  user does: mark where something is on an image, by mouse or by typing.
- It matches the gadget ("mark strips, ladders and bands") and the docs'
  "ladder marks" and "band marks". The gadget's "Band labels" tool becomes
  "Bands".
- **`mark_bands()`**, not `mark_band_labels()`: the data marks the bands,
  the figure labels them (`add_strip(bands = )`). The earlier rename
  `place_bands()` → `place_band_labels()` was against mixing up marks and
  texts; with the texts only in the figure, that is no longer a risk.
- User-facing words follow: "marked" and "marks" for "placed" and
  "placements" in messages, docs and print output ("RFP (marked, not
  added)"). Internal names (`gel$placed`, `gel_placements()`,
  `R/placement.R`) stay.
- Rejected: `setup_` (vague), `make_` (sounds like it builds an object),
  `define_` (awkward for marks, long), `locate_` (suggests detection),
  `set_` (options), `annotate_` (display in ggplot2), `register_` (image
  registration), `draw_` (rendering).
- For tidymontage, the same would give `mark_crop()`, `mark_zoom()`,
  `mark_arrows()` (registry updated, not decided there).

### A key added twice is an error (decided and implemented 2026-12-08)

`add_strip("RFP")` a second time in one figure is an error (was: updates
the strip argument by argument and keeps its place). Replaces "`add_strip()`
with one key twice in a figure is allowed" in the API review.

- **Not a second strip**: the same pixels twice in one gel is what journal
  checks flag as duplicated bands, and keys must stay unique in a figure
  (`adjust_exposure(strip =)`, messages). No real use case: other
  exposures are other files, other keys, and a gel has one set of lanes.
  To show a region twice (two heights), mark it again under a second key:
  deliberate, and both crop boxes show in the source data.
- **Not a silent update**: the per-argument merge kept earlier settings
  unnoticed, hid copy-paste mistakes, and kept the old position, so call
  order and strip order differed. Its one use, tweaking a finished gel,
  is rare; edit the original call instead.
- **Not warn and replace** (as ggplot2 does for a second scale): a scale is
  a setting, a strip is content; a message that is usually noise gets
  ignored.
- The order of the `add_strip()` calls is the order of the strips. If
  tweaking a finished gel turns out to be needed, an `adjust_strip(strip,
  height =, label = ...)` would sit next to `adjust_exposure(strip =)`; not
  added until asked for.
- `mark_strip()` keeps updating on a repeated key: data, not a figure
  (see Keys and titles).

### Saving and viewing (decided and implemented 2026-12-08)

- **`save_source_data()` becomes `save_uncropped_gels()`**: it says what
  the file shows (the original images, uncropped, with the crop boxes),
  in the words journals use ("uncropped blots"); "source data" is the
  journal's folder for it, not its content. Rejected: `save_raw_gels()`
  ("raw" suggests unprocessed files, which the user already has),
  `save_source_gels()`.
- **Both `save_` return the gel visibly**, so a figure's last line
  `gel |> save_gel("fig.pdf")` saves and draws it, and the pipe can go on.
  Both say what they wrote ("Saved the gel to ..."). Departs from the
  family convention "functions that write return their first argument
  invisibly" (tidygenerics conventions, section 7); noted there.
- **Each `save_` has a `view_` companion** with the same arguments but
  `filename` and `dpi`: `view_gel()`, `view_uncropped_gels()`. They draw at
  the fixed size and return the gel invisibly (visibly, it would be drawn
  twice at the console). `view_gel()` is for the middle of a pipe;
  printing the gel does the same at the end.

### Open

- **The names.** Decided 2026-12-08: the gadget is `gel_gadget()`, a
  plain function, not a shared `edit_data()` generic. tidycyto exported
  its own `edit_data()` generic too, and attached together each masked the
  other's methods; per-package names (`gel_gadget()`, `cyto_gadget()`)
  pair with the constructors and need no tidygenerics. `_helper()` was
  rejected as too vague, `edit_gel()` as reading like editing the figure.
- tidycyto and tidymontage: what their data objects hold (gates; crops,
  zoom centres, arrows).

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
