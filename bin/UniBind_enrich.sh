#!/bin/sh

# SPDX-FileCopyrightText: 2019-2026 University of Oslo
# SPDX-FileContributor: Paul Boddie <paul.boddie@ncmm.uio.no>
# SPDX-FileContributor: jaimicore <jcastro@lcg.unam.mx>
# SPDX-FileContributor: Anthony Mathelier <anthony.mathelier@ncmm.uio.no>
# SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

# Prepare BED inputs, run oneSetBg enrichment, and create result summaries.
# Usage: UniBind_enrich.sh oneSetBg <loladb> <bed file> <background bed> <output dir>

PROGNAME=$(basename "$0")
THISDIR=$(cd "$(dirname "$0")" && pwd)
R_EXEC=${UNIBIND_R:-R}
CellColNum=16

usage() {
    echo "Usage: $PROGNAME oneSetBg <loladb> <bed file> <universe/background bed> <output dir>"
}

cell_summary() {
    tail -n +2 "$1/allEnrichments.tsv" | cut -f "$CellColNum" | sort -u > "$1/cell_summary"
}

plot() {
    "$R_EXEC" --silent --slave --vanilla -f "$THISDIR/UniBind_enrichment_swarmplot.R" \
        --args -t "$1/allEnrichments.tsv" -o "$1"
}

case ${1:-} in
    "" | "-h" | "--help")
        usage
        exit 0
        ;;
    oneSetBg)
        ;;
    *)
        echo "Error: '$1' is not a supported subcommand." >&2
        usage >&2
        exit 1
        ;;
esac

if [ "$#" -ne 5 ]; then
    usage >&2
    exit 1
fi

LOLA_DB=$2
INPUT_BED=$3
BACKGROUND_BED=$4
OUTPUT_DIR=$5
mkdir -p "$OUTPUT_DIR"

echo "Running 'oneSetBg' analysis"
tmpin=$(mktemp)
tmpbg=$(mktemp)
bedtools sort -i "$INPUT_BED" | bedtools merge -i stdin > "$tmpin"
bedtools sort -i "$BACKGROUND_BED" | bedtools merge -i stdin > "$tmpbg"

if "$R_EXEC" --silent --slave --vanilla -f "$THISDIR/lola.R" \
     --args --loladb "$LOLA_DB" --inputbed "$tmpin" --universebed "$tmpbg" --outputfolder "$OUTPUT_DIR"; then
    plot "$OUTPUT_DIR"
    cell_summary "$OUTPUT_DIR"
    STATUS=0
else
    STATUS=$?
fi

rm -f "$tmpin" "$tmpbg"

if [ "$STATUS" -eq 0 ]; then
    touch "$OUTPUT_DIR/success"
else
    touch "$OUTPUT_DIR/failed"
fi

exit "$STATUS"
