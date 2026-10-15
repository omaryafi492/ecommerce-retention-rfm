#!/usr/bin/env bash
# Load the nine Olist CSV files into PostgreSQL and build the analytics schema.
#
# Steps:
#   1. sql/00_create_staging.sql       create schema "staging" (one table per CSV)
#   2. psql \copy                       bulk-load every CSV from data/raw/
#   3. sql/01_build_star_schema.sql     build schema "analytics" (dimensions and facts)
#   4. sql/02_build_customer_rfm.sql    build analytics.customer_rfm (RFM scores and segments)
#
# Connection settings come from the standard libpq environment variables:
#   PGHOST (default localhost), PGPORT (default 5432), PGUSER (default postgres),
#   PGDATABASE (default olist). PGPASSWORD is used if set.
# The target database must already exist, for example: createdb olist
#
# Usage:
#   ./scripts/load_data.sh
#   PGPORT=5433 ./scripts/load_data.sh
#   RAW_DIR=/path/to/csvs ./scripts/load_data.sh

set -euo pipefail

export PGHOST="${PGHOST:-localhost}"
export PGPORT="${PGPORT:-5432}"
export PGUSER="${PGUSER:-postgres}"
export PGDATABASE="${PGDATABASE:-olist}"

PSQL="${PSQL:-psql}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAW_DIR="${RAW_DIR:-$PROJECT_DIR/data/raw}"
SQL_DIR="$PROJECT_DIR/sql"

run_psql() {
    "$PSQL" --no-psqlrc --quiet --set ON_ERROR_STOP=1 "$@"
}

echo "Target: postgresql://$PGUSER@$PGHOST:$PGPORT/$PGDATABASE"

# CSV file name -> staging table
FILES=(
    "olist_customers_dataset.csv:staging.customers"
    "olist_geolocation_dataset.csv:staging.geolocation"
    "olist_order_items_dataset.csv:staging.order_items"
    "olist_order_payments_dataset.csv:staging.order_payments"
    "olist_order_reviews_dataset.csv:staging.order_reviews"
    "olist_orders_dataset.csv:staging.orders"
    "olist_products_dataset.csv:staging.products"
    "olist_sellers_dataset.csv:staging.sellers"
    "product_category_name_translation.csv:staging.product_category_name_translation"
)

for entry in "${FILES[@]}"; do
    file="${entry%%:*}"
    if [[ ! -f "$RAW_DIR/$file" ]]; then
        echo "Missing input file: $RAW_DIR/$file" >&2
        echo "Download the dataset first (see data/README.md)." >&2
        exit 1
    fi
done

echo "[1/4] Creating staging schema"
run_psql --file "$SQL_DIR/00_create_staging.sql"

echo "[2/4] Loading CSV files"
for entry in "${FILES[@]}"; do
    file="${entry%%:*}"
    table="${entry##*:}"
    # Reading from STDIN keeps the command independent of spaces in the path.
    run_psql --command "\copy $table FROM STDIN WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')" < "$RAW_DIR/$file"
    rows="$(run_psql --tuples-only --no-align --command "SELECT COUNT(*) FROM $table")"
    printf '      %-40s %10s rows\n' "$table" "$rows"
done

echo "[3/4] Building analytics star schema"
run_psql --file "$SQL_DIR/01_build_star_schema.sql"

echo "[4/4] Building customer RFM table"
run_psql --file "$SQL_DIR/02_build_customer_rfm.sql"

echo "Done."
