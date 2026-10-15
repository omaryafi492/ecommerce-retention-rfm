# Data

## Source

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle, released under the CC BY-NC-SA 4.0 licence. It contains about 100,000 anonymised orders placed on the Olist marketplace in Brazil between September 2016 and October 2018.

The raw files are not committed to this repository. Download them before running the pipeline.

## Download

Option 1, browser: open the Kaggle page above, click **Download**, and unzip the archive into `data/raw/`.

Option 2, Kaggle CLI (requires a Kaggle API token in `~/.kaggle/kaggle.json`):

```bash
kaggle datasets download -d olistbr/brazilian-ecommerce -p data/raw --unzip
```

## Expected files in `data/raw/`

| File | Rows (excluding header) | Content |
|---|---|---|
| `olist_customers_dataset.csv` | 99,441 | customer key per order, `customer_unique_id`, zip prefix, city, state |
| `olist_geolocation_dataset.csv` | 1,000,163 | zip prefix coordinates (contains duplicates) |
| `olist_order_items_dataset.csv` | 112,650 | items per order with product, seller, price and freight |
| `olist_order_payments_dataset.csv` | 103,886 | payment records per order |
| `olist_order_reviews_dataset.csv` | 99,224 | review score and comments per order |
| `olist_orders_dataset.csv` | 99,441 | order status and purchase, approval, carrier, delivery and estimated dates |
| `olist_products_dataset.csv` | 32,951 | product category and dimensions |
| `olist_sellers_dataset.csv` | 3,095 | seller zip prefix, city and state |
| `product_category_name_translation.csv` | 71 | Portuguese to English category names |

`scripts/load_data.sh` checks that all nine files exist before loading.

## Generated data

- `data/processed/`: one CSV per query in `sql/analysis/` plus `query_index.csv`, written by `src/run_analysis.py`.
- `powerbi/data/`: star schema tables for Power BI, written by `src/export_powerbi.py`.
