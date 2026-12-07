# Placements of strips, ladder marks and bands on the images, written by
# tidygels::draw_strips(). Apply one with load_placement("name"); draw again
# to update it.

wb4 <- function(gel) {
  gel |>
    place_images(RFP = "20240116_Increment_RFP_10sed_HighR_Gel1_5.tif") |>
    place_strip("RFP", from = c(0.1767, 0.6705), to = c(0.7903, 0.6051))
}
