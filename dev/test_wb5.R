
library(dplyr)
library(stringr)

# WB4 -------------------------------------------------------------------------

images <-
  read_gels("demo_images/WB4") |>
  mutate(membrane = str_extract(file, "RFP|Vinculin|pStat1|Stat1"))

lanes <- data.frame(
  group  = c(rep("group A", 6), NA, rep("group B", 6)),
  sample = c(1:6, NA, 1:6)
)

# Data from gel_gadget(wb4)
wb4 <-
  gel_data(images, lanes = lanes) |>
  mark_strip("RFP", file = "20240116_Increment_RFP_10sed_HighR_Gel1_5.tif", from = c(0.1789, 0.6715), to = c(0.73, 0.608)) |>
  mark_strip("Vinculin", file = "20240116_Increment_Vinculin_10sed_HighR_Gel1_3.tif", from = c(0.2391, 0.6881), to = c(0.8321, 0.6807)) |>
  mark_strip("pStat1", file = "20240116_Presision_pStat1_5min_Standard_Gel1.tif", from = c(0.1826, 0.5022), to = c(0.7719, 0.4949)) |>
  mark_strip("Stat1", file = "20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif", from = c(0.1262, 0.6126), to = c(0.7216, 0.6016)) |>
  mark_ladder(file = "20240116_Presision_pStat1_5min_Standard_Gel1.tif", x = c(0.1544, 0.1556), y = c(0.4765, 0.5556), ladder = "PageRuler Plus Prestained", sizes = c(250, 130)) |>
  mark_bands(file = "20240117_Increment_Stat1_10sec_HighR_Gel1_3.tif", x = c(0.465, 0.5166), y = c(0.5777, 0.6062))

# gel_gadget(wb4)

tidygel(wb4) |>
  add_strip("RFP") |>
  add_strip("Vinculin", height = 0.7) |>
  add_strip("pStat1", height = 1.6) |>
  add_strip("Stat1", bands = c("STAT1α", "STAT1β"))


# WB5 -------------------------------------------------------------------------

images <-
  read_gels("demo_images/WB5") |>
  mutate(membrane = str_extract(file, "Bak|Bok|Mboat7|Vinculin"))

lanes <- data.frame(
  group  = c(NA, rep("guide", 3)),
  sample = c("NTC", "1", "2", "3")
)

# one data object for both figures: each Vinculin crop is the loading control
# of its figure; ladders are placed once per membrane

# Data from gel_gadget(wb5)
wb5 <-
  gel_data(images, lanes = lanes) |>
  mark_strip("Bak", file = "Bak_2sec_ed.tif", from = c(0.3651, 0.4638), to = c(0.6219, 0.4541), lane_borders = c(0.2799, 0.5225, 0.75)) |>
  mark_strip("Bok", file = "Bok_10sec_ed.tif", from = c(0.3392, 0.515), to = c(0.5925, 0.515)) |>
  mark_strip("Vinculin_Bak", file = "Vinculin_2sec_ed.tif", from = c(0.1955, 0.5186), to = c(0.4476, 0.5106), lane_borders = c(0.2835, 0.5125, 0.75)) |>
  mark_strip("Vinculin_Bok", file = "Vinculin_2sec_ed.tif", from = c(0.4841, 0.5106), to = c(0.7338, 0.5106), lane_borders = c(0.2799, 0.4623, 0.7217)) |>
  mark_ladder(file = "V_Bak_10sec_ed.tif", x = c(0.3428, 0.3404, 0.3421), y = c(0.4231, 0.4867, 0.583), ladder = "PageRuler Prestained", sizes = c(35, 25, 15)) |>
  mark_ladder(file = "V_Bok_10sec_ed.tif", x = c(0.6113, 0.6113, 0.616), y = c(0.4284, 0.4956, 0.5945), ladder = "PageRuler Prestained", sizes = c(35, 25, 15)) |>
  mark_ladder(file = "V_Vinculin_2sec_ed.tif", x = c(0.1826, 0.1814, 0.1814), y = c(0.4885, 0.5327, 0.6087), ladder = "PageRuler Prestained", sizes = c(130, 100, 70)) |>
  mark_bands(file = "Bok_10sec_ed.tif", x = c(0.5913, 0.5897), y = c(0.4991, 0.5198))

# gel_gadget(wb5)

tidygel(wb5) |>
  add_strip("Bak") |>
  add_strip("Vinculin_Bak") |>
  adjust_lane_labels(angle = 0) |>
  adjust_size(30)

tidygel(wb5) |>
  add_strip("Bok", bands = c("bla", "blub")) |>
  add_strip("Vinculin_Bok") |>
  adjust_lane_labels(angle = 0) |>
  adjust_size(30)
