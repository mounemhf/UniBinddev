## lola.R
## SPDX-FileCopyrightText: 2026 University of Oslo
## SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
## SPDX-License-Identifier: GPL-3.0-or-later
##
## Purpose : Run LOLA enrichment for one query set and a background universe.
## Inputs  : --loladb        UniBind LOLA database in RDS format
##           --inputbed      Query BED file prepared by UniBind_enrich.sh
##           --universebed   Background BED file prepared by UniBind_enrich.sh
##           --outputfolder  Output directory
## Outputs : allEnrichments.tsv, per-TF TSV files and lolaLocResults.RDS
##
## Contributors:
## - UniBind contributors: original enrichment workflow
## - Mounem Houf: official LOLA integration and documented command-line arguments

## 1. Read and validate arguments

suppressPackageStartupMessages(library(optparse))

option_list <- list(
    make_option(c("-d", "--loladb"), type = "character", default = NULL,
                help = "UniBind LOLA database in RDS format", metavar = "character"),
    make_option(c("-i", "--inputbed"), type = "character", default = NULL,
                help = "Query BED file", metavar = "character"),
    make_option(c("-u", "--universebed"), type = "character", default = NULL,
                help = "Background universe BED file", metavar = "character"),
    make_option(c("-o", "--outputfolder"), type = "character", default = NULL,
                help = "Output directory", metavar = "character")
)

opt_parser <- OptionParser(
    option_list = option_list,
    description = "Run LOLA enrichment for one query set and a background universe."
)
opt <- parse_args(opt_parser)

required_args <- c("loladb", "inputbed", "universebed", "outputfolder")
missing_args <- required_args[vapply(required_args, function(name) is.null(opt[[name]]), logical(1))]
if (length(missing_args) > 0) {
    stop("Missing required arguments: ", paste(missing_args, collapse = ", "))
}

for (argument in c("loladb", "inputbed", "universebed")) {
    path <- opt[[argument]]
    if (!file.exists(path) || file.access(path, mode = 4) != 0) {
        stop("Input file is missing or not readable: ", path)
    }
    if (file.size(path) == 0) {
        stop("Input file is empty: ", path)
    }
}

if (!dir.exists(opt$outputfolder)) {
    dir.create(opt$outputfolder, recursive = TRUE, showWarnings = FALSE)
}
if (!dir.exists(opt$outputfolder)) {
    stop("Output directory could not be created: ", opt$outputfolder)
}

## 2. Run enrichment

library(LOLA)
library(GenomicRanges)

regionDB <- readRDS(opt$loladb)
regions <- readBed(opt$inputbed)
universe <- readBed(opt$universebed)
locresults <- runLOLA(regions, universe, regionDB)

## 3. Write enrichment results

writeCombinedEnrichment(locresults, outFolder = opt$outputfolder,
                        includeSplits = TRUE)
saveRDS(locresults, file = paste0(opt$outputfolder, "/lolaLocResults.RDS"))
