
library(tidyverse)
library(tidygels)

images <-
  read_blots("demo_images/WB5") |>
  mutate(membrane = str_extract(name, "Bak|Bok|Mboat7|Vinculin"))

lanes

gel1 <- tidygel(images, n_lanes = 4) |>
  label_lanes(labels = data.frame(group = c(NA, rep("guide", 3)),
                                  sample = c("NTC","1","2","3")))
gel1 |>
  add_strip("Bak_2sec_ed", from = c(0.3651, 0.4638), to = c(0.6219, 0.4541), borders = c(0.2799, 0.5225, 0.75)) |>
  add_strip("Vinculin_2sec_ed", from = c(0.1955, 0.5186), to = c(0.4476, 0.5106), borders = c(0.2835, 0.5125, 0.75)) |>
  add_ladder("V_Bak_10sec_ed", x = c(0.3428, 0.3404, 0.3421), y = c(0.4231, 0.4867, 0.583), ladder = "PageRuler Prestained", sizes = c(35, 25, 15)) |>
  add_ladder("V_Vinculin_2sec_ed", x = c(0.1826, 0.1814, 0.1814), y = c(0.4885, 0.5327, 0.6087), ladder = "PageRuler Prestained", sizes = c(130, 100, 70)) |>
  adjust_lane_labels(angle = 0) |>
  adjust_size(30)

gel1 |>
  add_strip("Bok_10sec_ed", from = c(0.3392, 0.515), to = c(0.5925, 0.515), label = c("bla", "blub")) |>
  add_strip("Vinculin_2sec_ed", from = c(0.4841, 0.5106), to = c(0.7338, 0.5106), label = "Vinculin_2sec_ed 2", borders = c(0.2799, 0.4623, 0.7217)) |>
  add_ladder("V_Vinculin_2sec_ed", x = c(0.1826, 0.1814, 0.1814), y = c(0.4885, 0.5327, 0.6087), ladder = "PageRuler Prestained", sizes = c(130, 100, 70)) |>
  add_ladder("V_Bok_10sec_ed", x = c(0.6113, 0.6113, 0.616), y = c(0.4284, 0.4956, 0.5945), ladder = "PageRuler Prestained", sizes = c(35, 25, 15)) |>
  add_bands("Bok_10sec_ed", x = c(0.5913, 0.5897), y = c(0.4991, 0.5198)) |>
  adjust_lane_labels(angle = 0) |>
  adjust_size(30)

gel1 |>
  draw_strips()
