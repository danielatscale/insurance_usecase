#!/usr/bin/env bash
# load.sh — aig_commercial_kpi
# Runs the four Snowflake scripts via Snow CLI, one step at a time with progress, so you
# can see each stage. NOTE: step [3/4] PUTs a ~37 MB fact CSV (244K rows) and COPYs it —
# that step can take 1-3 minutes with no output. It is NOT hung; let it finish.
#
# Prereqs:
#   - Snow CLI installed (`brew install snowflake-cli`)
#   - A connection in ~/.snowflake/connections.toml (default name "demo").
#     The first step triggers your browser SSO once; the token is reused for the rest.
#
# Usage:
#   ./load.sh                                   # defaults: SE_DEMO_LIBRARY.AIG_POT, conn demo
#   ./load.sh --connection mycon
#   ./load.sh --database MY_DB --schema MY_SCH
#   ./load.sh --skip-setup | --skip-load | --skip-validate

set -euo pipefail

CONN="${SNOW_CONNECTION:-demo}"
DB="${AIG_COMMERCIAL_KPI_DB:-SE_DEMO_LIBRARY}"
SCHEMA="${AIG_COMMERCIAL_KPI_SCHEMA:-AIG_POT}"

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
DATA_PATH="${AIG_COMMERCIAL_KPI_DATA:-$SCRIPT_DIR/data}"
SQL_DIR="$SCRIPT_DIR/snowflake"

SKIP_SETUP=0
SKIP_LOAD=0
SKIP_VALIDATE=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --connection) CONN="$2"; shift 2 ;;
        --database)   DB="$2";   shift 2 ;;
        --schema)     SCHEMA="$2"; shift 2 ;;
        --data-path)  DATA_PATH="$2"; shift 2 ;;
        --skip-setup)    SKIP_SETUP=1;    shift ;;
        --skip-load)     SKIP_LOAD=1;     shift ;;
        --skip-validate) SKIP_VALIDATE=1; shift ;;
        -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
        *) echo "Unknown flag: $1" >&2; exit 1 ;;
    esac
done

if ! command -v snow >/dev/null 2>&1; then
    echo "ERROR: Snow CLI not found on PATH. Install it ('brew install snowflake-cli')" >&2
    echo "and configure a connection named '$CONN'." >&2
    exit 1
fi

echo "=================================================="
echo " aig_commercial_kpi — Snowflake load"
echo "=================================================="
echo " Connection: $CONN"
echo " Database:   $DB"
echo " Schema:     $SCHEMA"
echo " Data path:  $DATA_PATH"
echo "=================================================="
echo

# --enable-templating STANDARD resolves only the <% %> syntax (silences the legacy
# &{ } deprecation warning).
VARS=(--enable-templating STANDARD --variable "database=$DB" --variable "schema=$SCHEMA")

if [[ $SKIP_SETUP -eq 0 ]]; then
    echo "[1/4] 01_setup.sql  (first step opens your browser SSO once)"
    snow sql -c "$CONN" -f "$SQL_DIR/01_setup.sql" "${VARS[@]}"
fi

echo "[2/4] 02_ddl.sql"
snow sql -c "$CONN" -f "$SQL_DIR/02_ddl.sql" "${VARS[@]}"

if [[ $SKIP_LOAD -eq 0 ]]; then
    echo "[3/4] 03_load.sql  (uploading ~37 MB of CSVs — can take 1-3 min, not hung)"
    snow sql -c "$CONN" -f "$SQL_DIR/03_load.sql" "${VARS[@]}" --variable "data_path=$DATA_PATH"
fi

if [[ $SKIP_VALIDATE -eq 0 ]]; then
    echo "[4/4] 04_validate.sql"
    snow sql -c "$CONN" -f "$SQL_DIR/04_validate.sql" "${VARS[@]}"
fi

echo
echo "Done."
