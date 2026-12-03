#' Draw strips and mark ladders with the mouse
#'
#' Opens the images of a gel in a Shiny gadget with two tools. When you are
#' done, it prints the matching [add_strip()] and [add_ladder()] calls, to
#' paste into your script. The script stays the only record of the figure:
#' the gadget only points.
#'
#' * **Line tool**: click the centre of the first lane, then the centre of
#'   the last lane. Each line becomes one strip; the box shows the region that
#'   will be cut out, with ticks at the lane centres. Click the end of a line
#'   to select it, then click where it should go. The height and all other
#'   settings of a strip stay in the code.
#' * **Ladder tool**: choose the ladder and the size of the first band you
#'   mark, then click the ladder bands from top to bottom. The size of each
#'   mark is written next to it. Click a mark to select it; "Skip a band"
#'   moves the sizes of the selected mark and all marks below it by one band,
#'   for a band that is faint, merged or cut off.
#' * **High contrast** only changes the display in the gadget, to find faint
#'   bands. It never reaches the figure.
#'
#' Calling `draw_strips()` on a gel that already has strips and ladders shows
#' them for editing. The printed calls keep all arguments you added yourself
#' (`height`, `label`, `show`, ...); only the points change. Paste them in
#' place of the earlier calls.
#'
#' @param gel A [tidygel()], with or without strips.
#' @param image Name of the image to show first.
#' @param clipboard Also copy the code to the clipboard (needs the 'clipr'
#'   package).
#' @param viewer Where to show the gadget, see [shiny::runGadget()].
#'
#' @returns The gel with the drawn strips and ladders, invisibly. The code is
#'   printed to the console.
#' @examples
#' \dontrun{
#' images <- read_blots("blots")
#' tidygel(images, lanes = c(NA, "ctrl", "ctrl", "IFN", "IFN")) |>
#'   draw_strips()
#' }
#' @export
draw_strips <- function(gel, image = NULL, clipboard = FALSE,
                        viewer = shiny::dialogViewer("tidygels: draw strips", width = 1300, height = 850)) {
  rlang::check_installed(c("shiny", "miniUI"), reason = "to draw strips interactively.")
  check_tidygel(gel)
  image <- image %||% (if (length(gel$strips) > 0) gel$strips[[1]]$image else gel$images$name[1])
  if (!rlang::is_string(image) || !image %in% gel$images$name) {
    cli::cli_abort("{.arg image} must be the name of one of the gel's images.")
  }
  result <- shiny::runGadget(gadget_ui(gel, image), gadget_server(gel), viewer = viewer, stopOnCancel = FALSE)
  if (is.null(result)) {
    cli::cli_inform("Cancelled; nothing changed.")
    return(invisible(gel))
  }
  code <- gadget_code(result$strips, result$ladders)
  cat(code, sep = "\n")
  if (isTRUE(clipboard)) {
    rlang::check_installed("clipr", reason = "to copy the code to the clipboard.")
    clipr::write_clip(code)
    cli::cli_inform("The code is also on the clipboard.")
  }
  invisible(gadget_gel(gel, result$strips, result$ladders))
}

# State --------------------------------------------------------------------------
#
# The gadget keeps strips as list(image, from, to, args) and ladders as
# list(image, x, y, sizes, ladder, anchor, skip, args), where args holds all
# other arguments of the call. Sizes of a ladder from the catalogue follow
# from the anchor and the skips; without a catalogue ladder, they are kept as
# given.

gadget_state <- function(gel) {
  strips <- lapply(gel$strips, function(s) {
    list(image = s$image, from = s$from, to = s$to, args = s$args[setdiff(names(s$args), c("image", "from", "to"))])
  })
  ladders <- lapply(gel$ladders, function(l) {
    o <- order(l$y)
    st <- list(image = l$image, x = l$x[o], y = l$y[o], sizes = l$sizes[o], ladder = l$ladder,
               anchor = NULL, skip = rep(0, length(o)),
               args = l$args[setdiff(names(l$args), c("image", "x", "y", "sizes", "ladder", "anchor"))])
    if (!is.null(l$ladder) && !anyNA(l$sizes)) {
      cat_sizes <- find_ladder(l$ladder)$sizes
      idx <- match(st$sizes, cat_sizes)
      st$anchor <- st$sizes[1]
      st$skip <- c(0, diff(idx) - 1)
    }
    st
  })
  list(strips = strips, ladders = ladders)
}

# Sizes of a ladder's marks (sorted from top to bottom).
ladder_sizes <- function(l) {
  if (is.null(l$ladder) || is.null(l$anchor)) {
    return(l$sizes %||% rep(NA_real_, length(l$y)))
  }
  cat_sizes <- find_ladder(l$ladder)$sizes
  idx <- match(l$anchor, cat_sizes) + seq_along(l$y) - 1 + cumsum(l$skip)
  cat_sizes[idx]
}

sort_ladder <- function(l) {
  o <- order(l$y)
  l$x <- l$x[o]
  l$y <- l$y[o]
  l$skip <- l$skip[o]
  if (is.null(l$anchor)) l$sizes <- l$sizes[o]
  l
}

# Code ----------------------------------------------------------------------------

gadget_code <- function(strips, ladders) {
  calls <- c(
    vapply(strips, function(s) {
      format_call("add_strip", s$image, c(
        list(from = round(s$from, 4), to = round(s$to, 4)), s$args
      ))
    }, character(1)),
    vapply(Filter(function(l) length(l$y) > 0, ladders), function(l) {
      sizes <- ladder_sizes(l)
      format_call("add_ladder", l$image, c(
        list(x = round(l$x, 4), y = round(l$y, 4)),
        if (!is.null(l$ladder)) list(ladder = l$ladder),
        list(sizes = sizes),
        l$args
      ))
    }, character(1))
  )
  if (length(calls) == 0) {
    return("# no strips or ladders drawn")
  }
  paste0("  ", calls, c(rep(" |>", length(calls) - 1), ""))
}

format_call <- function(fn, image, args) {
  parts <- c(
    deparse1(image),
    vapply(names(args), function(n) paste(n, "=", deparse1(args[[n]])), character(1), USE.NAMES = FALSE)
  )
  paste0(fn, "(", paste(parts, collapse = ", "), ")")
}

# The gel with the gadget's strips and ladders, keeping display settings of
# strips that already existed.
gadget_gel <- function(gel, strips, ladders) {
  old <- gel$strips
  old_ids <- vapply(old, strip_id, character(1))
  out <- gel
  out$strips <- list()
  out$ladders <- list()
  for (s in strips) {
    out <- do.call(add_strip, c(list(out, s$image, from = s$from, to = s$to), s$args))
    new <- out$strips[[length(out$strips)]]
    i <- match(strip_id(new), old_ids)
    if (!is.na(i)) out$strips[[length(out$strips)]]$exposure <- old[[i]]$exposure
  }
  for (l in Filter(function(l) length(l$y) > 0, ladders)) {
    out <- do.call(add_ladder, c(
      list(out, l$image, x = l$x, y = l$y),
      if (!is.null(l$ladder)) list(ladder = l$ladder),
      list(sizes = ladder_sizes(l)), l$args
    ))
  }
  out
}

# A strip as add_strip() would build it, for drawing in the gadget.
gadget_strip <- function(gel, s) {
  a <- s$args
  height <- a$height %||% 2
  list(
    image = s$image, from = s$from, to = s$to,
    above = a$above %||% (height / 2), below = a$below %||% (height / 2),
    lanes = a$lanes %||% seq_len(n_lanes(gel)),
    n_lanes = a$n_lanes %||% max(a$lanes %||% seq_len(n_lanes(gel))),
    label = if ("label" %in% names(a)) a$label else s$image
  )
}

unique_label <- function(strips, image) {
  used <- vapply(strips, function(s) {
    if ("label" %in% names(s$args)) {
      if (is.na(s$args$label)) s$image else s$args$label
    } else {
      s$image
    }
  }, character(1))
  if (!image %in% used) {
    return(NULL)
  }
  k <- 2
  while (paste(image, k) %in% used) k <- k + 1
  paste(image, k)
}

# Display -------------------------------------------------------------------------

gadget_raster <- function(image, contrast, max_px = 1400) {
  m <- image_pixels(image)
  step <- max(1, ceiling(max(dim(m)) / max_px))
  if (step > 1) m <- m[seq(1, nrow(m), by = step), seq(1, ncol(m), by = step), drop = FALSE]
  bg <- stats::median(m)
  # bands are on the side of the range away from the background
  bands_high <- bg < image$max_value / 2
  if (contrast) {
    # stretch from the background to the strongest bands, with a gamma that
    # lifts faint bands
    if (bands_high) {
      hi <- stats::quantile(m, 0.999, names = FALSE)
      s <- (m - bg) / max(hi - bg, 1)
    } else {
      lo <- stats::quantile(m, 0.001, names = FALSE)
      s <- (bg - m) / max(bg - lo, 1)
    }
    g <- 1 - sqrt(pmin(pmax(s, 0), 1))
  } else {
    g <- pmin(m / image$max_value, 1)
    if (bands_high) g <- 1 - g
  }
  dim(g) <- dim(m)
  grDevices::as.raster(g)
}

gadget_plot <- function(gel, state, image_name, raster, sel, pending) {
  image <- gel$images[gel$images$name == image_name, ]
  W <- image$width
  H <- image$height
  op <- graphics::par(mar = c(0, 0, 0, 0))
  on.exit(graphics::par(op))
  graphics::plot.new()
  graphics::plot.window(c(0, W), c(H, 0), xaxs = "i", yaxs = "i", asp = 1)
  graphics::rasterImage(raster, 0, H, W, 0, interpolate = FALSE)
  col <- "#D7263D"
  for (i in seq_along(state$strips)) {
    s <- state$strips[[i]]
    if (s$image != image_name) next
    st <- gadget_strip(gel, s)
    cr <- strip_corners(st, image)
    graphics::polygon(cr$x, cr$y, border = col, lwd = 1.5)
    fr <- strip_frame(st, image)
    u <- (seq_len(st$n_lanes) - 1) * fr$spacing
    t <- fr$spacing * 0.25
    a <- frame_to_image(fr, u, -t)
    b <- frame_to_image(fr, u, t)
    graphics::segments(a$x, a$y, b$x, b$y, col = ifelse(seq_len(st$n_lanes) %in% st$lanes, col, "grey50"), lwd = 1.5)
    p0 <- c(s$from[1] * W, s$from[2] * H)
    p1 <- c(s$to[1] * W, s$to[2] * H)
    graphics::segments(p0[1], p0[2], p1[1], p1[2], col = col, lwd = 1.5, lty = 2)
    graphics::points(c(p0[1], p1[1]), c(p0[2], p1[2]), pch = 21, bg = "white", col = col, cex = 1.4)
    if (!is.null(sel) && sel$type == "strip" && sel$i == i) {
      p <- if (sel$end == "from") p0 else p1
      graphics::points(p[1], p[2], pch = 21, bg = col, col = col, cex = 2)
    }
    lab <- if (is.na(st$label)) s$image else st$label
    graphics::text(cr$x[1], cr$y[1], lab, adj = c(0, -0.4), col = col, srt = fr$angle, cex = 0.9)
  }
  if (!is.null(pending)) {
    graphics::points(pending[1] * W, pending[2] * H, pch = 21, bg = col, col = col, cex = 1.6)
  }
  blue <- "#1B6CA8"
  for (k in seq_along(state$ladders)) {
    l <- state$ladders[[k]]
    if (!image_name %in% l$image || length(l$y) == 0) next
    sizes <- ladder_sizes(l)
    labs <- ifelse(is.na(sizes), "?", format_size(sizes))
    graphics::points(l$x * W, l$y * H, pch = 3, col = "white", cex = 1.8, lwd = 5)
    graphics::points(l$x * W, l$y * H, pch = 3, col = blue, cex = 1.8, lwd = 2)
    # labels with a white halo, readable on dark bands
    off <- W * 0.0015
    for (d in list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1))) {
      graphics::text(l$x * W + 0.02 * W + d[1] * off, l$y * H + d[2] * off, labs, adj = c(0, 0.5),
                     col = "white", cex = 1, font = 2)
    }
    graphics::text(l$x * W + 0.02 * W, l$y * H, labs, adj = c(0, 0.5), col = blue, cex = 1, font = 2)
    if (!is.null(sel) && sel$type == "mark" && sel$i == k) {
      graphics::points(l$x[sel$j] * W, l$y[sel$j] * H, pch = 1, col = blue, cex = 2.6, lwd = 2)
    }
  }
}

# Shiny ---------------------------------------------------------------------------

gadget_ui <- function(gel, image) {
  ladders <- vapply(ladder_catalog, `[[`, character(1), "name")
  miniUI::miniPage(
    miniUI::gadgetTitleBar("Draw strips and mark ladders"),
    miniUI::miniContentPanel(
      shiny::fillRow(
        flex = c(NA, 1),
        shiny::div(
          style = "width: 240px; padding-right: 16px; overflow-y: auto; height: 100%;",
          shiny::selectInput("image", "Image", gel$images$name, selected = image),
          shiny::radioButtons("tool", "Tool", c("Line" = "line", "Ladder" = "ladder"), inline = TRUE),
          shiny::checkboxInput("contrast", "High contrast (display only)", FALSE),
          shiny::conditionalPanel(
            "input.tool == 'line'",
            shiny::helpText("Click the centre of the first lane, then of the last lane.",
                            "Click the end of a line to move it."),
            shiny::actionButton("delete_strip", "Delete selected line")
          ),
          shiny::conditionalPanel(
            "input.tool == 'ladder'",
            shiny::selectInput("ladder", "Ladder", ladders),
            shiny::selectInput("anchor", "Size of the first band you mark", NULL),
            shiny::helpText("Click the bands from top to bottom. Click a mark to select it."),
            shiny::actionButton("skip", "Skip a band"),
            shiny::actionButton("unskip", "Undo skip"),
            shiny::actionButton("delete_mark", "Delete mark"),
            shiny::actionButton("apply_ladder", "Use ladder and size for this image")
          ),
          shiny::hr(),
          shiny::tags$style("#code { white-space: pre-wrap; word-break: break-all; font-size: 11px; }"),
          shiny::verbatimTextOutput("code", placeholder = TRUE)
        ),
        shiny::plotOutput("image_plot", click = "click", height = "100%")
      )
    )
  )
}

gadget_server <- function(gel) {
  function(input, output, session) {
    init <- gadget_state(gel)
    state <- shiny::reactiveValues(strips = init$strips, ladders = init$ladders, sel = NULL, pending = NULL)

    # anchor to select once the anchor choices of a ladder are updated
    next_anchor <- shiny::reactiveVal(NULL)
    shiny::observeEvent(input$ladder, {
      sizes <- find_ladder(input$ladder)$sizes
      a <- next_anchor()
      selected <- if (!is.null(a) && a %in% sizes) a else sizes[1]
      next_anchor(NULL)
      shiny::updateSelectInput(session, "anchor", choices = sizes, selected = selected)
    })
    shiny::observeEvent(list(input$image, input$tool), {
      state$sel <- NULL
      state$pending <- NULL
    })
    # show the ladder of the image, if it has one
    shiny::observeEvent(input$image, {
      k <- ladder_index()
      if (is.na(k)) return()
      l <- state$ladders[[k]]
      if (is.null(l$ladder)) return()
      anchor <- l$anchor %||% l$sizes[1]
      if (identical(input$ladder, l$ladder)) {
        shiny::updateSelectInput(session, "anchor", selected = anchor)
      } else {
        next_anchor(anchor)
        shiny::updateSelectInput(session, "ladder", selected = l$ladder)
      }
    })

    raster <- shiny::reactive({
      gadget_raster(gel$images[gel$images$name == input$image, ], isTRUE(input$contrast))
    })

    output$image_plot <- shiny::renderPlot({
      shiny::req(input$image)
      gadget_plot(gel, list(strips = state$strips, ladders = state$ladders), input$image, raster(),
                  state$sel, state$pending)
    })

    output$code <- shiny::renderText({
      paste(gadget_code(state$strips, state$ladders), collapse = "\n")
    })

    image_info <- function() gel$images[gel$images$name == input$image, ]
    ladder_index <- function() {
      which(vapply(state$ladders, function(l) input$image %in% l$image, logical(1)))[1]
    }

    shiny::observeEvent(input$click, {
      im <- image_info()
      p <- c(input$click$x / im$width, input$click$y / im$height)
      if (any(p < 0 | p > 1)) return()
      # distance in image pixels; "near" is 1.5 % of the image width
      near <- 0.015 * im$width
      dist <- function(q) sqrt(((q[1] - p[1]) * im$width)^2 + ((q[2] - p[2]) * im$height)^2)
      if (input$tool == "line") {
        sel <- state$sel
        if (!is.null(sel) && sel$type == "strip") {
          strips <- state$strips
          strips[[sel$i]][[sel$end]] <- p
          state$strips <- strips
          state$sel <- NULL
          return()
        }
        if (is.null(state$pending)) {
          for (i in seq_along(state$strips)) {
            s <- state$strips[[i]]
            if (s$image != input$image) next
            for (end in c("from", "to")) {
              if (dist(s[[end]]) < near) {
                state$sel <- list(type = "strip", i = i, end = end)
                return()
              }
            }
          }
          state$pending <- p
        } else {
          if (dist(state$pending) < 1) return()
          args <- list()
          label <- unique_label(state$strips, input$image)
          if (!is.null(label)) args$label <- label
          state$strips <- c(state$strips, list(list(image = input$image, from = state$pending, to = p, args = args)))
          state$pending <- NULL
        }
      } else {
        k <- ladder_index()
        ladders <- state$ladders
        if (!is.na(k)) {
          l <- ladders[[k]]
          for (j in seq_along(l$y)) {
            if (dist(c(l$x[j], l$y[j])) < near) {
              state$sel <- list(type = "mark", i = k, j = j)
              return()
            }
          }
        }
        if (is.na(k)) {
          ladders <- c(ladders, list(list(
            image = input$image, x = numeric(), y = numeric(), sizes = NULL,
            ladder = input$ladder, anchor = as.numeric(input$anchor), skip = numeric(), args = list()
          )))
          k <- length(ladders)
        }
        l <- ladders[[k]]
        l$x <- c(l$x, p[1])
        l$y <- c(l$y, p[2])
        l$skip <- c(l$skip, 0)
        if (is.null(l$anchor)) l$sizes <- c(l$sizes, NA)
        ladders[[k]] <- check_gadget_ladder(sort_ladder(l))
        state$ladders <- ladders
        state$sel <- NULL
      }
    })

    shiny::observeEvent(input$delete_strip, {
      sel <- state$sel
      if (!is.null(sel) && sel$type == "strip") {
        state$strips <- state$strips[-sel$i]
        state$sel <- NULL
      }
    })

    change_mark <- function(f) {
      sel <- state$sel
      if (is.null(sel) || sel$type != "mark") return()
      ladders <- state$ladders
      ladders[[sel$i]] <- f(ladders[[sel$i]], sel$j)
      state$ladders <- ladders
    }
    shiny::observeEvent(input$skip, change_mark(function(l, j) {
      l$skip[j] <- l$skip[j] + 1
      check_gadget_ladder(l)
    }))
    shiny::observeEvent(input$unskip, change_mark(function(l, j) {
      if (j > 1 || !is.null(l$anchor)) l$skip[j] <- max(0, l$skip[j] - 1)
      l
    }))
    shiny::observeEvent(input$delete_mark, {
      change_mark(function(l, j) {
        l$x <- l$x[-j]
        l$y <- l$y[-j]
        l$skip <- l$skip[-j]
        if (is.null(l$anchor)) l$sizes <- l$sizes[-j]
        l
      })
      state$sel <- NULL
    })
    shiny::observeEvent(input$apply_ladder, {
      k <- ladder_index()
      if (is.na(k)) return()
      ladders <- state$ladders
      ladders[[k]]$ladder <- input$ladder
      ladders[[k]]$anchor <- as.numeric(input$anchor)
      ladders[[k]]$skip <- rep(0, length(ladders[[k]]$y))
      ladders[[k]] <- check_gadget_ladder(ladders[[k]])
      state$ladders <- ladders
    })

    shiny::observeEvent(input$done, {
      shiny::stopApp(list(strips = state$strips, ladders = state$ladders))
    })
    shiny::observeEvent(input$cancel, shiny::stopApp(NULL))
  }
}

# Marks past the last band of the ladder get no size; tell the user.
check_gadget_ladder <- function(l) {
  sizes <- ladder_sizes(l)
  if (!is.null(l$anchor) && anyNA(sizes) && requireNamespace("shiny", quietly = TRUE) &&
    !is.null(shiny::getDefaultReactiveDomain())) {
    shiny::showNotification("Some marks run past the last band of the ladder.", type = "warning")
  }
  l
}
