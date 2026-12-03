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

A data frame with one row per image: a `name` the other verbs refer to, the
path, and a lazy image column. One image can feed several strips (one
membrane probed for two targets, white-light and signal images of the same
strip).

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
- **Height** comes from code, in units of the line's length:
  `height = 0.2` is 20 % of the strip width. Since the final width is fixed
  in mm, the strip's shape in the figure doesn't depend on the scan's
  resolution or zoom. `above` / `below` instead of `height` for bands that
  are not centred in the region to show.
- **Explicit lane positions** (relative positions along the line) only if a
  membrane has unevenly spaced lanes. They belong to the strip, not to the
  gel.
- **`label`**: the protein / antibody name, on the right, vertically centred
  by default, with an optional offset. Arrows for several bands can come
  later.
- Lanes left out or reordered in a strip (relative to the gel's lanes) give
  **splice lines automatically**.

Relative coordinates make HighR and Standard exports of the same field of
view interchangeable (WB4: RFP signal and white light).

### Ladder marks

- Belong to an **image**, not to a strip. Each mark is a point clicked on a
  ladder band, in relative image coordinates.
- **Projected onto every strip cut from that image**: onto the strip's
  vertical axis. Marks outside the strip are dropped.
- An image can **borrow another image's marks** when both show the same field
  of view, for example the white-light image of a chemiluminescence blot
  where the marker is invisible in the signal (WB4: works for pStat1 and RFP,
  not for Vinculin, whose strip moved). This is explicit in code, never
  guessed.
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

## Open questions

1. Gadget name. `edit_*()` in tidycyto returns an edited copy, which this
   gadget doesn't, so another verb may fit better (`draw_strips()`,
   `pick_strips()`, ...).
2. Names: `tidygel()`, `add_strip()`, the ladder verb (`add_ladder()`?), the
   reader, `save_source_data()`. Check against the registry.
3. How the ladder call encodes skipped bands.
4. Which ladders go into the first catalogue, and where the values come from.
5. How a strip leaves out or reorders lanes (argument on `add_strip()`).
6. Whether exposure is set per strip only, or can be linked across strips
   from the same image.
7. Reuse of tidymontage's image layer vs a small dedicated implementation.
8. Arrows for strips with several bands.
