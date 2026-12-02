## lola.R
## Original source: https://bitbucket.org/CBGR/unibind_enrichment/src/master/bin/lola.R
##
## Purpose : Run LOLA enrichment for one query set and a background universe.
## Inputs  : 1. UniBind LOLA database in RDS format
##           2. Query BED file prepared by UniBind_enrich.sh
##           3. Background BED file prepared by UniBind_enrich.sh
##           4. Output directory
## Outputs : allEnrichments.tsv, per-TF TSV files and lolaLocResults.RDS
##
## Contributors:
## - UniBind contributors: original enrichment workflow
## - Mounem Houf: use the official LOLA package through Pixi

args = commandArgs(trailingOnly=T)
loladb = args[1]
inputbed = args[2]
universebed = args[3]
outputfolder = args[4]

library(LOLA)
library(GenomicRanges)

regionDB = readRDS(loladb)
regions = readBed(inputbed)
universe = readBed(universebed)
locresults = runLOLA(regions, universe, regionDB)
writeCombinedEnrichment(locresults, outFolder=outputfolder,
                        includeSplits=TRUE)
saveRDS(locresults, file=paste0(outputfolder, "/lolaLocResults.RDS"))
