#!/usr/bin/env bash

# SPDX-FileCopyrightText: 2026 University of Oslo
# SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Download or verify a UniBind LOLA database before running an analysis.
# Species, assembly and collection must be selected explicitly. Use --list for downloaded databases.
#
# Contributors:
# - UniBind contributors: original reference database and workflow
# - Mounem Houf: species-aware download, caching and validation
# - Ieva Rauluseviciute: review and setup recommendations

set -euo pipefail
THISDIR=$(cd "$(dirname "$0")" && pwd)

RECORD=4161027
SPECIES=${UNIBIND_SPECIES:-}
ASSEMBLY=${UNIBIND_ASSEMBLY:-}
COLLECTION=${UNIBIND_COLLECTION:-}
FILENAME=""
OUTPUT_DIR=${UNIBIND_DATA_DIR:-$THISDIR/../data}

usage() {
    echo "Usage: $0 --species NAME --assembly NAME --collection NAME [--output-dir PATH]"
    echo "--list shows downloaded databases; see the README table for supported selections"
}

list_downloaded() {
    local files=("$OUTPUT_DIR"/*_UniBind_LOLA.RDS)
    if [ ! -e "${files[0]}" ]; then
        echo "No UniBind databases downloaded in $OUTPUT_DIR"
        return 0
    fi
    printf '%s\n' "${files[@]##*/}" | sort
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --output-dir|--species|--assembly|--collection)
            if [ "$#" -lt 2 ]; then
                echo "Missing value for $1" >&2
                exit 1
            fi
            case "$1" in
                --output-dir) OUTPUT_DIR=$2 ;;
                --species) SPECIES=$2 ;;
                --assembly) ASSEMBLY=$2 ;;
                --collection) COLLECTION=$2 ;;
            esac
            shift 2
            ;;
        -l|--list)
            list_downloaded
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown setup option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

if [ -z "$SPECIES" ] || [ -z "$ASSEMBLY" ] || [ -z "$COLLECTION" ]; then
    echo "Choose --species, --assembly and --collection explicitly. See the README table for accepted values." >&2
    exit 1
fi

case "$SPECIES" in
    human) EXPECTED_ASSEMBLY=hg38 ;;
    mouse) EXPECTED_ASSEMBLY=mm10 ;;
    rat) EXPECTED_ASSEMBLY=Rnor_6.0 ;;
    zebrafish) EXPECTED_ASSEMBLY=GRCz11 ;;
    drosophila) EXPECTED_ASSEMBLY=dm6 ;;
    celegans) EXPECTED_ASSEMBLY=WBcel235 ;;
    arabidopsis) EXPECTED_ASSEMBLY=TAIR10 ;;
    scerevisiae) EXPECTED_ASSEMBLY=R64-1-1 ;;
    spombe) EXPECTED_ASSEMBLY=ASM294v2 ;;
    *)
        echo "Unknown species '$SPECIES'. See the README table for accepted species names." >&2
        exit 1
        ;;
esac

if [ "$ASSEMBLY" != "$EXPECTED_ASSEMBLY" ]; then
    echo "$SPECIES uses assembly $EXPECTED_ASSEMBLY in this UniBind release, not $ASSEMBLY." >&2
    exit 1
fi

case "$COLLECTION" in
    robust|permissive) ;;
    *)
        echo "Collection must be robust or permissive." >&2
        exit 1
        ;;
esac

if [ "$SPECIES" = spombe ] && [ "$COLLECTION" = robust ]; then
    echo "UniBind provides only the permissive database for spombe." >&2
    exit 1
fi

FILENAME="${ASSEMBLY}_${COLLECTION}_UniBind_LOLA.RDS"
mkdir -p "$OUTPUT_DIR"
python3 "$THISDIR/zenodo_fetch.py" "$RECORD" -f "$FILENAME" -o "$OUTPUT_DIR"
echo "UniBind database ready: $OUTPUT_DIR/$FILENAME"
