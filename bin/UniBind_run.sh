#!/usr/bin/env bash

# SPDX-FileCopyrightText: 2026 University of Oslo
# SPDX-FileContributor: Mounem Houf <mounemhf10@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Run oneSetBg with a previously downloaded reference database.
# This command validates inputs but never downloads reference data.
#
# Contributors:
# - UniBind contributors: original enrichment workflow
# - Mounem Houf: reference selection and input validation

set -euo pipefail
THISDIR=$(cd "$(dirname "$0")" && pwd)
ENV_DIR="$THISDIR/../.pixi/envs/default"
export PATH="$ENV_DIR/bin:$PATH"

usage() {
    echo "Usage: $0 oneSetBg [options] <query.bed> <background.bed> <output dir>"
    echo "Options:"
    echo "  --database NAME   Reference database (required: unibind)"
    echo "  --species NAME    Species (required)"
    echo "  --assembly NAME   Genome assembly (required)"
    echo "  --collection NAME Reference collection (required)"
}

validate_bed() {
    file=$1
    label=$2

    if [ ! -f "$file" ] || [ ! -r "$file" ]; then
        echo "$label: file is missing or not readable: $file" >&2
        return 1
    fi
    if [ ! -s "$file" ]; then
        echo "$label: file is empty: $file" >&2
        return 1
    fi

    awk -v label="$label" '
        /^[[:space:]]*$/ || /^#/ || /^track([[:space:]]|$)/ || /^browser([[:space:]]|$)/ { next }
        NF < 3 {
            print label ": line " FNR " has fewer than three columns" > "/dev/stderr"
            exit 1
        }
        $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9]+$/ {
            print label ": line " FNR " has non-integer coordinates" > "/dev/stderr"
            exit 1
        }
        $3 <= $2 {
            print label ": line " FNR " must have end greater than start" > "/dev/stderr"
            exit 1
        }
        { regions++ }
        END {
            if (regions == 0) {
                print label ": no valid BED regions found" > "/dev/stderr"
                exit 1
            }
        }
    ' "$file"
}

if [ "$#" -lt 1 ] || [ "$1" != oneSetBg ]; then
    usage >&2
    exit 1
fi
shift

DATABASE=${UNIBIND_DATABASE:-}
SPECIES=${UNIBIND_SPECIES:-}
ASSEMBLY=${UNIBIND_ASSEMBLY:-}
COLLECTION=${UNIBIND_COLLECTION:-}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --database|--species|--assembly|--collection)
            if [ "$#" -lt 2 ]; then
                echo "Missing value for $1" >&2
                exit 1
            fi
            case "$1" in
                --database) DATABASE=$2 ;;
                --species) SPECIES=$2 ;;
                --assembly) ASSEMBLY=$2 ;;
                --collection) COLLECTION=$2 ;;
            esac
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            break
            ;;
        --*)
            echo "Unknown analysis option: $1" >&2
            usage >&2
            exit 1
            ;;
        *)
            break
            ;;
    esac
done

if [ -z "$DATABASE" ] || [ -z "$SPECIES" ] || [ -z "$ASSEMBLY" ] || [ -z "$COLLECTION" ]; then
    echo "Choose --database, --species, --assembly and --collection explicitly." >&2
    usage >&2
    exit 1
fi

if [ "$#" -ne 3 ]; then
    usage >&2
    exit 1
fi

QUERY=$1
BACKGROUND=$2
OUTPUT=$3

if [ "$DATABASE" != unibind ]; then
    echo "Database '$DATABASE' is not available in this UniBind-only package." >&2
    exit 1
fi

DATA_DIR=${UNIBIND_DATA_DIR:-$THISDIR/../data}
case "$SPECIES:$ASSEMBLY:$COLLECTION" in
    human:hg38:robust)
        DB=${UNIBIND_DB:-$DATA_DIR/hg38_robust_UniBind_LOLA.RDS}
        ;;
    *)
        echo "The selected reference is not supported yet: $SPECIES, $ASSEMBLY, $COLLECTION." >&2
        echo "This package currently supports human hg38 robust UniBind data." >&2
        exit 1
        ;;
esac

validate_bed "$QUERY" "Query"
validate_bed "$BACKGROUND" "Background"

if [ ! -s "$DB" ]; then
    echo "Reference database not found: $DB" >&2
    echo "Download it before running the analysis:" >&2
    echo "  pixi run unibind-setup --species $SPECIES --assembly $ASSEMBLY --collection $COLLECTION --output-dir $(dirname "$DB")" >&2
    exit 1
fi

exec bash "$THISDIR/UniBind_enrich.sh" oneSetBg "$DB" "$QUERY" "$BACKGROUND" "$OUTPUT"
