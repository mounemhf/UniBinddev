#!/usr/bin/env bash

# Download or verify a UniBind LOLA database before running an analysis.
# Species, assembly and collection must be selected explicitly. Use --list for accepted values.

set -euo pipefail
THISDIR=$(cd "$(dirname "$0")" && pwd)

RECORD=${UNIBIND_ZENODO_RECORD:-4161027}
SPECIES=${UNIBIND_SPECIES:-}
ASSEMBLY=${UNIBIND_ASSEMBLY:-}
COLLECTION=${UNIBIND_COLLECTION:-}
FILENAME=${UNIBIND_DB_FILENAME:-}
OUTPUT_DIR=${UNIBIND_DATA_DIR:-$THISDIR/../data}

usage() {
    echo "Usage: $0 --species NAME --assembly NAME --collection NAME [--record ID] [--output-dir PATH]"
    echo "Advanced: --file NAME selects an exact RDS filename"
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
        --record|--file|--output-dir|--species|--assembly|--collection)
            if [ "$#" -lt 2 ]; then
                echo "Missing value for $1" >&2
                exit 1
            fi
            case "$1" in
                --record) RECORD=$2 ;;
                --file) FILENAME=$2 ;;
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

case "$RECORD" in
    ''|*[!0-9]*)
        echo "The Zenodo record identifier must contain only digits." >&2
        exit 1
        ;;
esac

if [ -z "$FILENAME" ]; then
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
            echo "Unknown species '$SPECIES'. See the README table for accepted names." >&2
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
fi

if [ -z "$FILENAME" ] || [ "$FILENAME" != "$(basename "$FILENAME")" ]; then
    echo "The database filename must not contain a directory path." >&2
    exit 1
fi

mkdir -p "$OUTPUT_DIR"
"$THISDIR/zenodo_fetch" "$RECORD" -f "$FILENAME" -o "$OUTPUT_DIR"
echo "UniBind database ready: $OUTPUT_DIR/$FILENAME"
