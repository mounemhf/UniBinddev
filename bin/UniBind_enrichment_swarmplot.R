## UniBind_enrichment_swarmplot.R
## SPDX-FileCopyrightText: 2026 University of Oslo
## SPDX-FileContributor: UniBind contributors
## SPDX-FileContributor: Ieva Rauluseviciute
## SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
## SPDX-License-Identifier: GPL-3.0-or-later
##
## Changes:
## - Ascending beeswarm placement and removal of groupOnX
## - Static and interactive figures generated in R
## - Full-DPI output-size optimization and partial Plotly bundles
## - R port of the seaborn swarm plot from the original bin/swarm_plot.py
##
## Purpose : Generate swarm, beeswarm and ranked-scatter plots from a UniBind
##           LOLA enrichment table (allEnrichments.tsv).
##
## Inputs  : -t / --unibind_enrichment_table  TSV produced by lola.R
##           -o / --output_directory          Directory to write plots into
##
## Outputs : allEnrichments_swarm.pdf
##           allEnrichments_swarm.pdf.png
##           allEnrichments_interactive_swarm.html
##           all_enrichment_beeswarmplot.png
##           all_enrichment_beeswarmplot.pdf
##           all_enrichment_interactive_beeswarmplot.html
##           Unibind_enrichment_ranking.png
##           Unibind_enrichment_interactive_ranking.html

## 1. Load packages and read input

required.libraries <- c("data.table",
                        "dplyr",
                        "ggbeeswarm",
                        "ggplot2",
                        "htmlwidgets",
                        "optparse",
                        "RColorBrewer",
                        "plotly")
for (lib in required.libraries) {
    suppressPackageStartupMessages(library(lib, character.only = TRUE, quietly = TRUE))
}

options(stringsAsFactors = FALSE, scipen = 999)

## 2. Read arguments and prepare shared plotting data

option_list <- list(
    make_option(c("-t", "--unibind_enrichment_table"), type = "character", default = NULL,
                help = "Input UniBind enrichment table", metavar = "character"),
    make_option(c("-o", "--output_directory"), type = "character", default = NULL,
                help = "Output directory to export the plots", metavar = "character")
)
opt_parser <- OptionParser(option_list = option_list)
opt <- parse_args(opt_parser)

out.folder <- opt$output_directory
enrichment.tab.file <- opt$unibind_enrichment_table

enrichment.tab <- fread(enrichment.tab.file)
## Unsorted copy in table order for the seaborn-style swarm plot (section 4)
swarm.tab <- data.table::copy(enrichment.tab)

enrichment.tab <- enrichment.tab %>%
    dplyr::mutate(Significance = round(pValueLog, digits = 2)) %>%
    dplyr::arrange(desc(Significance))

top.x <- 10
top.x.TFs <- unique(enrichment.tab$collection)[1:top.x]

enrichment.tab$TF_name <- ifelse(enrichment.tab$collection %in% top.x.TFs,
                                 yes = enrichment.tab$collection,
                                 no = "Other")

enrichment.tab$TF_name <- ifelse(enrichment.tab$Significance < 3 & enrichment.tab$TF_name == "Other",
                                 yes = "NS",
                                 no = enrichment.tab$TF_name)

nb.seed.colors <- 12
class.colors <- colorRampPalette(brewer.pal(nb.seed.colors, "Paired"), space = "Lab")(top.x + 2)
names(class.colors) <- c(top.x.TFs, "NS", "Other")

cell.type.colors <- colorRampPalette(brewer.pal(9, "Pastel1"),
                                     space = "Lab")(length(unique(enrichment.tab$cellType)))
names(cell.type.colors) <- unique(enrichment.tab$cellType)

setwd(out.folder)

## 3. Generate static and interactive beeswarm plots

unibind.top10.enriched.TFs <- enrichment.tab %>%
    dplyr::filter(TF_name != "NS") %>%
    dplyr::filter(TF_name != "Other") %>%
    ggplot(aes(x = TF_name,
               y = Significance,
               fill = TF_name,
               label = cellType,
               angle = treatment)) +
    geom_beeswarm(size = 3.5, dodge.width = 0.333, priority = "ascending") +
    scale_fill_manual(values = class.colors, labels = names(class.colors)) +
    theme_classic() +
    scale_x_discrete(limits = top.x.TFs) +
    xlab("Top 10 enriched TFs") +
    ylab("log10(P-value)") +
    theme(legend.position = "none",
          text = element_text(size = 15),
          axis.text.x = element_text(angle = 45, hjust = 1, size = 20),
          axis.text.y = element_text(hjust = 1, size = 20))

unibind.top10.enriched.TFs.2 <- unibind.top10.enriched.TFs +
    geom_beeswarm(aes(color = TF_name), size = 3.5,
                  dodge.width = 0.333, priority = "ascending") +
    scale_colour_manual(values = class.colors)

ggsave(plot = unibind.top10.enriched.TFs.2,
       filename = "all_enrichment_beeswarmplot.png",
       device = ragg::agg_png,
       dpi = 300)
ggsave(plot = unibind.top10.enriched.TFs.2,
       filename = "all_enrichment_beeswarmplot.pdf",
       device = "pdf",
       useDingbats = FALSE)

## 4. Generate the distributed swarm plot
##
## Port of the original bin/swarm_plot.py, which called
##   sns.swarmplot(y = pValueLog, hue = collection, x = [""] * n,
##                 palette = sns.color_palette("Paired", 12))
## That is one categorical position and one swarm whose points are coloured
## by collection (hue without dodge), not one column per collection.
##
## Seaborn places swarm points in display pixels, so the layout depends on
## the physical size of the axes. The swarm is therefore computed in the pixel
## geometry of the original figure: a default Matplotlib figure (6.4 x 4.8 in,
## 100 dpi for the PNG) with default subplot margins, i.e. an axes box of
## 496 x 369.6 px starting at (80, 52.8) px, and the ggplot panel is fixed to
## the same 4.96 x 3.696 in. The constants below reproduce Matplotlib's
## transforms bit for bit, so seaborn's floating-point near-ties are resolved
## the same way.

mpl.dpi <- 100
mpl.axes.x0 <- 0.125 * 640                          # 80 px
mpl.axes.width <- 0.9 * 640 - mpl.axes.x0           # 496 px
mpl.axes.y0 <- 0.10999999999999999 * 480            # Matplotlib's computed subplot bottom
mpl.axes.height <- 0.88 * 480 - mpl.axes.y0         # 369.6 px
swarm.panel.width.in <- mpl.axes.width / mpl.dpi    # 4.96 in
swarm.panel.height.in <- mpl.axes.height / mpl.dpi  # 3.696 in
swarm.marker.diameter.pt <- 5                       # seaborn size = 5, linewidth = 0
swarm.width <- 0.8                                  # seaborn: 0.8 * native category width
swarm.font.size <- 12 * 0.8                   # sns.set(font_scale = 0.8), notebook context
swarm.tick.font.size <- 11 * 0.8

#' Place points using Seaborn's beeswarm algorithm.
#'
#' Points are placed in order of increasing y using candidate positions that do
#' not overlap existing neighbours. Ties are resolved in input order.
#'
#' @param y.px Numeric vector of y positions in display pixels.
#' @param radius.px Point radius in display pixels.
#' @param midline Central x position in display pixels.
#' @return A numeric vector of x positions in the original input order.
#' @noRd
seaborn.beeswarm <- function(y.px, radius.px, midline = 0) {
    n <- length(y.px)
    x.out <- rep(midline, n)
    if (n < 2) return(x.out)
    sorter <- order(y.px)
    ys <- y.px[sorter]
    xs <- rep(midline, n)
    contact <- 2 * radius.px
    lo <- 1L
    for (i in 2:n) {
        yi <- ys[i]
        while (yi - ys[lo] >= contact) lo <- lo + 1L
        if (lo > i - 1L) {
            xs[i] <- midline
            next
        }
        nb <- lo:(i - 1L)                           # placement order, as in seaborn 0.13
        xj <- xs[nb]
        dy <- yi - ys[nb]
        half.gap <- sqrt(pmax(contact^2 - dy^2, 0))  # overlap iff |x - xj| < half.gap
        dx <- half.gap * 1.05
        left.first <- seq_along(nb) %% 2L == 1L
        first <- ifelse(left.first, xj - dx, xj + dx)
        second <- ifelse(left.first, xj + dx, xj - dx)
        candidates <- c(midline, as.vector(rbind(first, second)))
        candidates <- candidates[order(abs(candidates - midline))]
        starts <- xj - half.gap
        start.order <- order(starts)
        starts <- starts[start.order]
        max.end <- cummax((xj + half.gap)[start.order])
        n.started <- findInterval(candidates, starts, left.open = TRUE)
        blocked <- n.started > 0 & max.end[pmax(n.started, 1L)] > candidates
        xs[i] <- candidates[which.min(blocked)]
    }
    x.out[sorter] <- xs
    x.out
}

#' Choose tick positions using Matplotlib's default locator behaviour.
#'
#' @param limits Numeric vector containing the lower and upper axis limits.
#' @param nbins Maximum number of intervals used to choose the tick step.
#' @param steps Allowed tick-step multipliers.
#' @return A numeric vector of tick positions inside the supplied limits.
#' @noRd
mpl.breaks <- function(limits, nbins = 9, steps = c(1, 2, 2.5, 5, 10)) {
    raw.step <- diff(limits) / nbins
    scale <- 10^floor(log10(raw.step))
    step <- min(steps[steps * scale >= raw.step - 1e-12]) * scale
    breaks <- seq(floor(limits[1] / step) * step, ceiling(limits[2] / step) * step, by = step)
    breaks[breaks >= limits[1] - 1e-9 & breaks <= limits[2] + 1e-9]
}

swarm.tab <- swarm.tab[swarm.tab$userSet == 1 & !is.na(swarm.tab$pValueLog), ]
## Keep the real collection name for the interactive tooltips
swarm.tab$tf.collection <- swarm.tab$collection
swarm.tab$collection <- ifelse(swarm.tab$pValueLog < 2, "N.S.", swarm.tab$collection)

## Top 10 collections in table order, ignoring N.S. datasets
swarm.TFs <- head(unique(swarm.tab$collection[swarm.tab$collection != "N.S."]), 10)
swarm.tab$collection <- ifelse(swarm.tab$collection %in% swarm.TFs | swarm.tab$collection == "N.S.",
                               swarm.tab$collection,
                               "Other")

## Seaborn orders hue levels by first appearance and assigns Paired colours
## in that order.
swarm.levels <- unique(swarm.tab$collection)
swarm.colors <- setNames(brewer.pal(12, "Paired")[seq_along(swarm.levels)], swarm.levels)
swarm.tab$collection <- factor(swarm.tab$collection, levels = swarm.levels)

## Matplotlib autoscaling: 5% margin on both sides of the y data range
y.range <- range(swarm.tab$pValueLog)
y.span <- diff(y.range)
if (y.span == 0) y.span <- max(abs(y.range[1]) * 0.02, 1)
y.limits <- y.range + c(-0.05, 0.05) * y.span

## Data -> display pixels, composed as Matplotlib's transData (x limits -0.5..0.5)
y.scale <- mpl.axes.height * (1 / diff(y.limits))
y.px <- y.scale * swarm.tab$pValueLog + (mpl.axes.height * (-y.limits[1] * (1 / diff(y.limits))) + mpl.axes.y0)
midline.px <- mpl.axes.width * 0.5 + mpl.axes.x0    # x = 0 -> 328 px
x.px <- seaborn.beeswarm(y.px, radius.px = swarm.marker.diameter.pt / 2 * mpl.dpi / 72,
                         midline = midline.px)
x.data <- (x.px - midline.px) / mpl.axes.width

## Seaborn gutters: points that do not fit in the category width are drawn
## on its edge.
swarm.tab$swarm.x <- pmin(pmax(x.data, -swarm.width / 2), swarm.width / 2)
gutter.share <- mean(abs(x.data) > swarm.width / 2)
if (gutter.share > 0.05) {
    message(sprintf(paste("%.1f%% of the swarm points cannot be placed;",
                          "they are drawn on the swarm edges, as in seaborn."),
                    100 * gutter.share))
}

## Matplotlib's default font, when installed (it is part of the Pixi environment)
swarm.font <- if (grepl("DejaVuSans", basename(systemfonts::match_fonts("DejaVu Sans")$path[1]))) {
    "DejaVu Sans"
} else {
    "sans"
}
## ggplot point size giving a 5 pt filled circle (pch 16 diameter = 0.75 x fontsize)
swarm.point.size <- swarm.marker.diameter.pt / 0.75 / .pt

#' Build a static swarm plot with a selectable legend position.
#'
#' @param legend.xy Normalized x and y coordinates of the legend origin.
#' @param legend.just Normalized legend justification.
#' @return A ggplot object containing the static swarm plot.
#' @noRd
swarm.plot <- function(legend.xy = c(1, 1), legend.just = c(1, 1)) {
    ggplot(swarm.tab, aes(x = swarm.x, y = pValueLog, colour = collection)) +
        ggrastr::rasterise(geom_point(size = swarm.point.size, shape = 16, stroke = 0), dpi = 300) +
        scale_colour_manual(values = swarm.colors, name = "collection", drop = FALSE) +
        scale_x_continuous(limits = c(-0.5, 0.5), expand = c(0, 0), breaks = 0, labels = "") +
        scale_y_continuous(limits = y.limits, expand = c(0, 0), breaks = mpl.breaks(y.limits)) +
        guides(colour = guide_legend(override.aes = list(size = swarm.point.size))) +
        labs(x = NULL, y = expression("-log"[10] * "(p-value)")) +
        theme_grey(base_size = swarm.font.size, base_family = swarm.font) +
        theme(panel.widths = unit(swarm.panel.width.in, "in"),
              panel.heights = unit(swarm.panel.height.in, "in"),
              panel.background = element_rect(fill = "#EAEAF2", colour = NA),
              panel.grid.major.y = element_line(colour = "white", linewidth = (96 / 72) / .pt),
              panel.grid.major.x = element_blank(),
              panel.grid.minor = element_blank(),
              axis.ticks = element_blank(),
              axis.text = element_text(size = swarm.tick.font.size, colour = "#262626"),
              axis.text.y = element_text(margin = margin(r = 3.5 + 2.4)),
              axis.title.y = element_text(size = swarm.font.size, colour = "#262626",
                                          margin = margin(r = 4)),
              axis.text.x = element_blank(),
              axis.title.x = element_blank(),
              legend.position = "inside",
              legend.position.inside = legend.xy,
              legend.justification.inside = legend.just,
              legend.background = element_rect(fill = alpha("#EAEAF2", 0.8),
                                               colour = "#CCCCCC", linewidth = (96 / 72) / .pt),
              legend.margin = margin(3.5, 3.5, 3.5, 3.5),
              legend.title = element_text(size = swarm.font.size, colour = "#262626", hjust = 0.5),
              legend.text = element_text(size = swarm.tick.font.size, colour = "#262626",
                                         margin = margin(l = 0.8 * swarm.tick.font.size)),
              legend.key = element_blank(),
              legend.key.width = unit(2 * swarm.tick.font.size, "pt"),
              legend.key.height = unit(swarm.tick.font.size, "pt"),
              legend.key.spacing.y = unit(swarm.tick.font.size * 0.5 - 1.5, "pt"),
              plot.background = element_rect(fill = "white", colour = NA),
              plot.margin = margin(0.1, 0.1, 0.1, 0.1, "in"))
}

## Measure the fixed-panel figure and its legend (needs a device with the
## same font metrics as the outputs).
measure.file <- tempfile(fileext = ".png")
ragg::agg_png(measure.file, width = 10, height = 10, units = "in", res = 72)
swarm.gtable <- ggplotGrob(swarm.plot())
swarm.fig.width <- grid::convertWidth(sum(swarm.gtable$widths), "in", valueOnly = TRUE)
swarm.fig.height <- grid::convertHeight(sum(swarm.gtable$heights), "in", valueOnly = TRUE)
legend.grob <- swarm.gtable$grobs[[which(swarm.gtable$layout$name == "guide-box-inside")]]
legend.width.pt <- grid::convertWidth(grid::grobWidth(legend.grob), "pt", valueOnly = TRUE)
legend.height.pt <- grid::convertHeight(grid::grobHeight(legend.grob), "pt", valueOnly = TRUE)
invisible(dev.off())
unlink(measure.file)

## Matplotlib legend loc = "best": the first of its standard locations that
## covers the fewest data points.
legend.pad.pt <- 0.5 * swarm.tick.font.size
panel.width.pt <- swarm.panel.width.in * 72
panel.height.pt <- swarm.panel.height.in * 72
point.x.pt <- (swarm.tab$swarm.x + 0.5) * panel.width.pt
y.pt <- (y.px - mpl.axes.y0) * 72 / mpl.dpi
lx <- c(right = panel.width.pt - legend.pad.pt - legend.width.pt,
        left = legend.pad.pt,
        centre = (panel.width.pt - legend.width.pt) / 2)
ly <- c(upper = panel.height.pt - legend.pad.pt - legend.height.pt,
        lower = legend.pad.pt,
        centre = (panel.height.pt - legend.height.pt) / 2)
legend.locations <- list(c("right", "upper"), c("left", "upper"), c("left", "lower"),
                         c("right", "lower"), c("right", "centre"), c("left", "centre"),
                         c("right", "centre"), c("centre", "lower"), c("centre", "upper"),
                         c("centre", "centre"))
legend.badness <- vapply(legend.locations, function(loc) {
    x0 <- lx[[loc[1]]]
    y0 <- ly[[loc[2]]]
    sum(point.x.pt > x0 & point.x.pt < x0 + legend.width.pt &
        y.pt > y0 & y.pt < y0 + legend.height.pt)
}, numeric(1))
best <- legend.locations[[which.min(legend.badness)]]
legend.origin <- c(lx[[best[1]]] / panel.width.pt, ly[[best[2]]] / panel.height.pt)
static.swarm <- swarm.plot(legend.xy = legend.origin, legend.just = c(0, 0))

swarm.pdf.device <- if (capabilities("cairo")) grDevices::cairo_pdf else grDevices::pdf
ggsave(plot = static.swarm,
       filename = "allEnrichments_swarm.pdf",
       device = swarm.pdf.device,
       width = swarm.fig.width,
       height = swarm.fig.height,
       units = "in")
ggsave(plot = static.swarm,
       filename = "allEnrichments_swarm.pdf.png",
       device = ragg::agg_png,
       width = swarm.fig.width,
       height = swarm.fig.height,
       units = "in",
       dpi = 300)

## Interactive swarm plot: the same point positions as the static swarm. The
## plot area keeps the static panel's aspect ratio and the marker size keeps
## its ratio to the panel (scaled 1.5x for screens), so the swarm stays
## non-overlapping. Points on the swarm edges are stacked, as in the static
## figure; zoom in to separate them. The legend sits outside the plot area so
## it covers no points; click a legend entry to hide or show a collection.
interactive.scale <- 1.5
css.px.per.in <- 96
swarm.plot.width.px <- swarm.panel.width.in * css.px.per.in * interactive.scale
swarm.plot.height.px <- swarm.panel.height.in * css.px.per.in * interactive.scale
swarm.marker.px <- swarm.marker.diameter.pt / 72 * css.px.per.in * interactive.scale
swarm.margins <- list(l = 75, r = 150, t = 25, b = 25, pad = 0)

#' Convert missing or empty values to printable hover text.
#'
#' @param x A vector of values used in interactive point labels.
#' @return A character vector where missing and empty values are "NA".
#' @noRd
na.text <- function(x) ifelse(is.na(x) | x == "", "NA", as.character(x))
swarm.tab$hover <- sprintf(paste0("Collection: %s<br>Group: %s<br>-log10(p-value): %.3f<br>",
                                  "Odds ratio: %.2f<br>Support: %s<br>Cell type: %s<br>",
                                  "Treatment: %s<br>Dataset: dbSet %s"),
                           na.text(swarm.tab$tf.collection), swarm.tab$collection,
                           swarm.tab$pValueLog, swarm.tab$oddsRatio, na.text(swarm.tab$support),
                           na.text(swarm.tab$cellType), na.text(swarm.tab$treatment),
                           na.text(swarm.tab$dbSet))

swarm.interactive <- plot_ly(swarm.tab,
                             x = ~swarm.x,
                             y = ~pValueLog,
                             color = ~collection,
                             colors = unname(swarm.colors),
                             type = "scatter",
                             mode = "markers",
                             marker = list(size = swarm.marker.px, opacity = 1,
                                           line = list(width = 0)),
                             text = ~hover,
                             width = swarm.plot.width.px + swarm.margins$l + swarm.margins$r,
                             height = swarm.plot.height.px + swarm.margins$t + swarm.margins$b) %>%
    plotly::layout(xaxis = list(range = c(-0.5, 0.5), title = "", showticklabels = FALSE,
                                showgrid = FALSE, zeroline = FALSE),
                   yaxis = list(range = y.limits, title = "-log<sub>10</sub>(p-value)",
                                tickvals = mpl.breaks(y.limits), gridcolor = "white",
                                zeroline = FALSE),
                   plot_bgcolor = "#EAEAF2",
                   paper_bgcolor = "white",
                   font = list(family = "DejaVu Sans, Verdana, sans-serif", color = "#262626",
                               size = 12),
                   legend = list(title = list(text = "collection"), x = 1.02, y = 1,
                                 xanchor = "left", yanchor = "top", itemsizing = "constant"),
                   hovermode = "closest",
                   margin = swarm.margins) %>%
    plotly::config(toImageButtonOptions = list(format = "png", scale = 3)) %>%
    plotly::style(hovertemplate = "%{text}<extra></extra>")
htmlwidgets::saveWidget(widget = plotly::partial_bundle(swarm.interactive),
                        file = "allEnrichments_interactive_swarm.html")

unibind.enrichment.plot <- plotly::partial_bundle(ggplotly(unibind.top10.enriched.TFs,
                                    tooltip = c("x", "y", "cellType", "treatment")))
htmlwidgets::saveWidget(widget = unibind.enrichment.plot,
                        file = "all_enrichment_interactive_beeswarmplot.html")

## 5. Generate static and interactive ranking plots

enrichment.tab$TF <- enrichment.tab$collection
enrichment.tab$TF_name <- factor(enrichment.tab$TF_name, levels = c(top.x.TFs, "Other", "NS"))

ranked.TF.datasets <- enrichment.tab %>%
    ggplot(aes(group = TF,
               x = rnkPV,
               y = Significance,
               colour = TF_name,
               label = cellType,
               angle = treatment)) +
    ggrastr::rasterise(geom_point(size = 2), dpi = 300) +
    scale_colour_manual(values = class.colors, name = "TF") +
    theme_bw() +
    theme(text = element_text(size = 15),
          axis.text.x = element_text(angle = 45, hjust = 1, size = 15),
          axis.text.y = element_text(hjust = 1, size = 15)) +
    xlab("Ranks") +
    ylab("log10(P-value)")

ggsave(plot = ranked.TF.datasets,
       filename = "Unibind_enrichment_ranking.png",
       device = ragg::agg_png,
       dpi = 300)

ranked.TF.datasets.plot <- plotly::partial_bundle(ggplotly(ranked.TF.datasets,
                                    tooltip = c("TF", "y", "cellType", "treatment")))
htmlwidgets::saveWidget(ranked.TF.datasets.plot,
                        "Unibind_enrichment_interactive_ranking.html")
