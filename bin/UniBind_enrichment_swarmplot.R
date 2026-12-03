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
##
## Purpose : Generate beeswarm and ranked-scatter plots from a UniBind LOLA
##           enrichment table (allEnrichments.tsv).
##
## Inputs  : -t / --unibind_enrichment_table  TSV produced by lola.R
##           -o / --output_directory          Directory to write plots into
##
## Outputs : allEnrichments_swarm.pdf
##           allEnrichments_swarm.pdf.png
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

## Recreate the distributed hue swarms from the original Python implementation
static.tab <- enrichment.tab
static.tab$collection <- ifelse(static.tab$pValueLog < 2, "N.S.", static.tab$collection)
static.tab$collection <- ifelse(static.tab$collection %in% top.x.TFs,
                                static.tab$collection,
                                ifelse(static.tab$collection == "N.S.", "N.S.", "Other"))
static.tab$collection <- factor(static.tab$collection,
                                levels = c(top.x.TFs, "Other", "N.S."))

static.colors <- class.colors
names(static.colors)[names(static.colors) == "NS"] <- "N.S."

set.seed(42)
static.swarm <- ggplot(static.tab, aes(x = collection, y = pValueLog, colour = collection)) +
    ggrastr::rasterise(geom_jitter(size = 1.5,
                position = position_jitterdodge(jitter.width = 0.2, dodge.width = 0.8)), dpi = 300) +
    scale_colour_manual(values = static.colors, name = NULL) +
    scale_x_discrete(limits = c(top.x.TFs, "Other", "N.S.")) +
    theme_bw() +
    theme(legend.position = "none",
          axis.text.x = element_text(angle = 45, hjust = 1, size = 12)) +
    xlab("TFBS datasets") +
    ylab("-log10(p-value)")

ggsave(plot = static.swarm,
       filename = "allEnrichments_swarm.pdf",
       device = "pdf",
       width = 7,
       height = 4.5,
       units = "in",
       useDingbats = FALSE)
ggsave(plot = static.swarm,
       filename = "allEnrichments_swarm.pdf.png",
       device = ragg::agg_png,
       width = 7,
       height = 4.5,
       units = "in",
       dpi = 300)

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
