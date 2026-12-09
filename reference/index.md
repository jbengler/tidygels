# Package index

## Read images

- [`read_gels()`](https://jbengler.github.io/tidygels/reference/read_gels.md)
  : Read gel and blot images

## Gel data

What is on the images: lanes, and where strips, ladders and bands are
marked. Mark them with the mouse in
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md),
which prints the code.

- [`gel_data()`](https://jbengler.github.io/tidygels/reference/gel_data.md)
  : The data of a gel figure
- [`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
  : Mark strips, ladders and bands with the mouse
- [`mark_bands()`](https://jbengler.github.io/tidygels/reference/mark_bands.md)
  : Mark bands for labels
- [`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
  : Mark the bands of a size marker
- [`mark_strip()`](https://jbengler.github.io/tidygels/reference/mark_strip.md)
  : Mark strips on the images

## Figure

How the data is shown. These verbs never change the data.

- [`tidygel()`](https://jbengler.github.io/tidygels/reference/tidygel.md)
  : Make a gel figure from its data
- [`add_strip()`](https://jbengler.github.io/tidygels/reference/add_strip.md)
  : Add a strip
- [`remove_lanes()`](https://jbengler.github.io/tidygels/reference/remove_lanes.md)
  : Remove lanes from the figure
- [`reorder_lanes()`](https://jbengler.github.io/tidygels/reference/reorder_lanes.md)
  : Reorder lanes
- [`flip_gel()`](https://jbengler.github.io/tidygels/reference/flip_gel.md)
  : Flip a gel left to right

## Adjust

- [`adjust_exposure()`](https://jbengler.github.io/tidygels/reference/adjust_exposure.md)
  : Adjust the exposure of strips
- [`adjust_ladder()`](https://jbengler.github.io/tidygels/reference/adjust_ladder.md)
  : Choose the ladder sizes shown
- [`adjust_lane_labels()`](https://jbengler.github.io/tidygels/reference/adjust_lane_labels.md)
  : Adjust the lane labels
- [`adjust_size()`](https://jbengler.github.io/tidygels/reference/adjust_size.md)
  : Adjust the size of a gel
- [`tidygels_options()`](https://jbengler.github.io/tidygels/reference/tidygels_options.md)
  : Set global defaults for gels

## Save and view

- [`save_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
  [`view_gel()`](https://jbengler.github.io/tidygels/reference/save_gel.md)
  : Save or view a gel
- [`save_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
  [`view_uncropped_gels()`](https://jbengler.github.io/tidygels/reference/save_uncropped_gels.md)
  : Save or view the uncropped gels

## Helpers

- [`gel_ladders()`](https://jbengler.github.io/tidygels/reference/gel_ladders.md)
  : Ladders
- [`is_gel_data()`](https://jbengler.github.io/tidygels/reference/is_gel_data.md)
  : Test if an object is gel data
- [`is_tidygel()`](https://jbengler.github.io/tidygels/reference/is_tidygel.md)
  : Test if an object is a gel
