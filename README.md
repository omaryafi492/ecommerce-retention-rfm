# E-Commerce Customer Retention and RFM Segmentation

An end-to-end retention analysis of the Olist Brazilian e-commerce marketplace: the public dataset (99,441 orders, 9 relational tables, September 2016 to October 2018) is loaded into PostgreSQL, modelled into a star schema, and analysed with 40 SQL queries covering cohort retention, RFM segmentation and delivery performance. Results are delivered as a Jupyter notebook, an offline interactive dashboard and a build kit for a three-page Power BI report.

**Stack:** PostgreSQL 17, SQL (CTEs, window functions), Python (pandas, SQLAlchemy, matplotlib, Plotly), Power BI (DAX, drill-through).

## Key results

- **97.00% of customers never ordered again.** Of 93,350 customers with a delivered order, 90,549 bought exactly once (96.88% of all 96,096 customers when every order status is counted). Month-1 cohort retention is 0.48%.
- **Late deliveries score 2.02 stars lower.** On-time orders average 4.29 stars and late orders 2.27; 62.42% of late orders get 1 or 2 stars against 9.27% of on-time orders.
- **A late first order makes a second order less likely.** 2.67% of customers whose first delivery was on time bought again, against 1.58% after a late first delivery.
- **Late deliveries are concentrated.** Orders the seller handed to the carrier after the shipping deadline were late 20.82% of the time (27.77% of all late orders); North-eastern states reach 15% to 21% late; the 100 sellers with the most late orders are linked to half of them.
- **Recommendation:** a delivery SLA programme (seller handover deadline, regional estimates, peak capacity) and a second-purchase campaign aimed at the 36,139 recent one-time buyers, with a win-back offer for 20,687 lapsed high spenders who hold 40.03% of customer revenue.

## Business questions

1. How are orders, GMV, average order value and active customers developing over time?
2. How many customers come back, how fast, and how does retention look by monthly cohort?
3. How can customers be segmented on Recency, Frequency and Monetary value when almost all of them have one order?
4. How reliable is delivery, where does it fail, and how much does lateness hurt review scores and repeat purchases?
5. Which categories, sellers, states and payment methods drive the business?
6. What should the business do first to improve retention?

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle, CC BY-NC-SA 4.0). Nine CSV files describe orders, customers, order items, payments, reviews, products, sellers, geolocation and a category translation table. Customer and seller identities are anonymised.

The raw files are not committed. Download them into `data/raw/` as described in [data/README.md](data/README.md).

## Approach

### 1. Load and model in PostgreSQL

`scripts/load_data.sh` creates a `staging` schema with one table per CSV (`sql/00_create_staging.sql`), bulk-loads the files with `psql \copy`, then builds the `analytics` star schema (`sql/01_build_star_schema.sql`) and the RFM table (`sql/02_build_customer_rfm.sql`).

| Table | Grain | Key | Notes |
|---|---|---|---|
| `dim_customer` | customer (`customer_unique_id`) | PK `customer_unique_id` | location of the most recent order, cohort month, order counts |
| `dim_product` | product | PK `product_id` | English category names |
| `dim_seller` | seller | PK `seller_id` | |
| `dim_date` | day | PK `date_key` | 2016-01-01 to 2018-12-31 |
| `dim_geolocation` | zip code prefix | PK `zip_code_prefix` | deduplicated coordinates, used for distances |
| `fact_orders` | order | PK `order_id`, FK customer and date | delivery timing (`delivery_days`, `delay_days`, `delivered_late`), value, payment and review fields, `delivered_order_seq` |
| `fact_order_items` | order item | PK (`order_id`, `order_item_id`), FK order, product, seller | price and freight |
| `fact_payments` | payment record | PK (`order_id`, `payment_sequential`), FK order | |
| `fact_reviews` | review per order | PK (`review_id`, `order_id`), FK order | `is_latest_for_order` flag |
| `customer_rfm` | customer | PK and FK `customer_unique_id` | R, F, M scores and segment |

All foreign keys are enforced, and indexes cover the join and filter columns.

### 2. Data quality and modelling decisions

Measured by `sql/analysis/03_data_quality_checks.sql`:

| Issue | Rows affected | Handling |
|---|---|---|
| `customer_id` is generated per order | 99,441 ids for 96,096 people | all customer metrics use `customer_unique_id` |
| `review_id` attached to more than one order | 789 review ids | `fact_reviews` keyed on (`review_id`, `order_id`) |
| Orders with more than one review | 547 orders | the latest review is used for order-level scores |
| Orders without any review | 768 orders | excluded from review averages |
| Orders without items | 775 orders (mostly canceled or unavailable) | kept with `item_count = 0` and `order_value = 0` |
| Status delivered but no delivery date | 8 orders | not treated as delivered |
| Delivery date present but status not delivered | 6 orders | not treated as delivered |
| Exact duplicate geolocation rows | 261,831 rows | removed; one median coordinate per zip prefix |
| Geolocation points outside Brazil | 42 rows | excluded before taking the median |
| Products without a category | 610 products | category set to `uncategorized` |
| Categories missing from the translation file | 2 categories | English names added in the build script |
| Customers seen in more than one state | 39 customers | `dim_customer` keeps the state of the most recent order |

Definitions:

- **Delivered order:** status `delivered` with a customer delivery date (96,470 orders).
- **GMV:** item price plus freight of delivered orders, in BRL. **AOV** = GMV / delivered orders.
- **Late:** delivered on a later calendar day than the estimated delivery date. The estimate is a date without a time, so an order delivered on the estimated day counts as on time.
- **Cohort:** month of a customer's first delivered order. Retention in month N = share of the cohort with another delivered order N months later.
- Monthly trends use January 2017 to August 2018. Earlier and later months contain only a handful of orders.

### 3. Analysis queries

40 queries in `sql/analysis/`, one per file, each starting with the business question it answers. `src/run_analysis.py` runs all of them and writes each result to `data/processed/<query>.csv`. They use CTEs throughout and the window functions:

- `NTILE`: RFM recency and monetary scores (`sql/02_build_customer_rfm.sql`, re-checked in query 40), delivery-time quartiles (28), seller revenue deciles (34).
- `LAG`: month-over-month and year-over-year growth (05, 06), days between consecutive orders (10, 11), monthly change in late rate (25).
- `ROW_NUMBER`: order sequence per customer (10, 11 and `fact_orders.delivered_order_seq`), latest review per order and latest address per customer (star schema build), top-N rankings of states, categories and sellers (21, 22, 26, 31, 32, 33, 35, 38).

<details>
<summary>Query catalogue</summary>

| # | Query | Business question |
|---|---|---|
| 01 | [`01_table_row_counts.sql`](sql/analysis/01_table_row_counts.sql) | Did every source row load into staging, and how many rows does each modelled table hold? |
| 02 | [`02_order_status_breakdown.sql`](sql/analysis/02_order_status_breakdown.sql) | How are all orders distributed across order statuses? |
| 03 | [`03_data_quality_checks.sql`](sql/analysis/03_data_quality_checks.sql) | How large is each known data quality issue in the raw files, and how is it handled? |
| 04 | [`04_monthly_kpis.sql`](sql/analysis/04_monthly_kpis.sql) | How did orders, GMV, average order value and active customers develop month by month? |
| 05 | [`05_monthly_growth.sql`](sql/analysis/05_monthly_growth.sql) | What was the month-over-month and year-over-year growth in delivered orders and GMV? |
| 06 | [`06_year_to_date_comparison.sql`](sql/analysis/06_year_to_date_comparison.sql) | How did January to August 2018 compare with January to August 2017? |
| 07 | [`07_orders_by_weekday_hour.sql`](sql/analysis/07_orders_by_weekday_hour.sql) | On which weekdays and at what hours do customers place their orders? |
| 08 | [`08_customer_order_frequency.sql`](sql/analysis/08_customer_order_frequency.sql) | How many delivered orders does each customer place over the whole period? |
| 09 | [`09_repeat_purchase_rate.sql`](sql/analysis/09_repeat_purchase_rate.sql) | What share of customers buy more than once, and how much revenue do repeat buyers generate? |
| 10 | [`10_time_to_second_order.sql`](sql/analysis/10_time_to_second_order.sql) | How long do repeat customers take to place their second delivered order? |
| 11 | [`11_time_to_second_order_summary.sql`](sql/analysis/11_time_to_second_order_summary.sql) | What is the typical gap between first and second order, with and without same-day repeat orders? |
| 12 | [`12_cohort_sizes.sql`](sql/analysis/12_cohort_sizes.sql) | How many new customers did each monthly cohort bring in, and what did they spend on their first order? |
| 13 | [`13_cohort_retention_matrix.sql`](sql/analysis/13_cohort_retention_matrix.sql) | What share of each monthly cohort buys again in each month after its first order? |
| 14 | [`14_average_retention_curve.sql`](sql/analysis/14_average_retention_curve.sql) | On average, what share of a cohort is active again N months after its first order? |
| 15 | [`15_new_vs_returning_monthly.sql`](sql/analysis/15_new_vs_returning_monthly.sql) | Each month, how many active customers were new versus returning, and what share of GMV came from returning customers? |
| 16 | [`16_repurchase_by_first_order_delivery.sql`](sql/analysis/16_repurchase_by_first_order_delivery.sql) | Are customers whose first order arrived late less likely to buy again? |
| 17 | [`17_repurchase_by_first_review_score.sql`](sql/analysis/17_repurchase_by_first_review_score.sql) | Does the review score a customer gave on the first order predict whether they buy again? |
| 18 | [`18_rfm_score_thresholds.sql`](sql/analysis/18_rfm_score_thresholds.sql) | What recency, frequency and spend ranges does each RFM score cover? |
| 19 | [`19_rfm_segment_summary.sql`](sql/analysis/19_rfm_segment_summary.sql) | How large is each RFM segment, how does it behave, and how much revenue does it represent? |
| 20 | [`20_rfm_recency_monetary_grid.sql`](sql/analysis/20_rfm_recency_monetary_grid.sql) | How are single-order customers spread across recency and monetary scores? |
| 21 | [`21_rfm_segment_by_state.sql`](sql/analysis/21_rfm_segment_by_state.sql) | How does the segment mix differ across the ten largest customer states? |
| 22 | [`22_rfm_segment_top_categories.sql`](sql/analysis/22_rfm_segment_top_categories.sql) | Which product categories generate the most revenue within each RFM segment? |
| 23 | [`23_delivery_overview.sql`](sql/analysis/23_delivery_overview.sql) | How fast and how reliable is delivery overall? |
| 24 | [`24_delay_distribution_and_reviews.sql`](sql/analysis/24_delay_distribution_and_reviews.sql) | How are delivered orders distributed by days early or late against the estimate, and how does each band review? |
| 25 | [`25_delivery_by_month.sql`](sql/analysis/25_delivery_by_month.sql) | How did the late-delivery rate, delivery time and review score change month by month? |
| 26 | [`26_delivery_by_state.sql`](sql/analysis/26_delivery_by_state.sql) | Which customer states have the slowest and least reliable deliveries? |
| 27 | [`27_review_score_late_vs_on_time.sql`](sql/analysis/27_review_score_late_vs_on_time.sql) | How much lower do customers rate late deliveries than on-time deliveries? |
| 28 | [`28_delivery_time_quartiles_reviews.sql`](sql/analysis/28_delivery_time_quartiles_reviews.sql) | Do longer delivery times lower review scores even when the order arrives on time? |
| 29 | [`29_distance_vs_delivery.sql`](sql/analysis/29_distance_vs_delivery.sql) | How does the distance between seller and customer relate to delivery time and lateness? |
| 30 | [`30_seller_handover_vs_late.sql`](sql/analysis/30_seller_handover_vs_late.sql) | Are late deliveries linked to sellers missing the carrier handover deadline? |
| 31 | [`31_seller_late_concentration.sql`](sql/analysis/31_seller_late_concentration.sql) | Do a small number of sellers account for a large share of late deliveries? |
| 32 | [`32_category_performance.sql`](sql/analysis/32_category_performance.sql) | Which product categories drive revenue, and how do they score on delivery and satisfaction? |
| 33 | [`33_top_categories_by_quarter.sql`](sql/analysis/33_top_categories_by_quarter.sql) | Which three categories led revenue in each full quarter? |
| 34 | [`34_seller_revenue_deciles.sql`](sql/analysis/34_seller_revenue_deciles.sql) | How concentrated is revenue among sellers? |
| 35 | [`35_top_seller_scorecard.sql`](sql/analysis/35_top_seller_scorecard.sql) | How do the 20 highest-revenue sellers perform on delivery and reviews? |
| 36 | [`36_payment_mix.sql`](sql/analysis/36_payment_mix.sql) | Which payment methods do customers use, and how much value does each carry? |
| 37 | [`37_installments_vs_order_value.sql`](sql/analysis/37_installments_vs_order_value.sql) | How does the number of credit card installments relate to order value? |
| 38 | [`38_state_summary.sql`](sql/analysis/38_state_summary.sql) | How do customer states compare on customers, revenue, order value, freight, repeat rate and delivery? |
| 39 | [`39_headline_kpis.sql`](sql/analysis/39_headline_kpis.sql) | What are the headline KPIs for the whole dataset? |
| 40 | [`40_rfm_score_validation.sql`](sql/analysis/40_rfm_score_validation.sql) | Do the stored RFM scores match a fresh NTILE scoring of delivered orders, and is every customer in exactly one segment? |

</details>

### 4. RFM scoring design

A standard 5 x 5 x 5 RFM grid fails here: with 97% of customers on one order, a frequency quintile cannot separate anyone. The scheme therefore scores:

- **R** with `NTILE(5)` on days since the last delivered order (5 = most recent), snapshot date 2018-08-30;
- **F** as 1 (one delivered order) or 2 (two or more);
- **M** with `NTILE(5)` on lifetime spend (5 = highest).

Six segments follow from two decisions a marketing team can act on: has the customer bought more than once, and did they buy recently (R 4 to 5 covers roughly the last 178 days before the snapshot)? Single-order customers are then split by spend (M 4 to 5 = top 40%, lifetime spend of about BRL 132.64 or more).

| Segment | Rule | Customers | Share of customers | Share of revenue | Action |
|---|---|---|---|---|---|
| Loyal Repeat Buyers | F = 2, R 3 to 5 | 1,809 | 1.94% | 3.71% | retain, early access |
| At-Risk Repeat Buyers | F = 2, R 1 to 2 | 992 | 1.06% | 1.90% | reactivate |
| Recent High Spenders | F = 1, R 4 to 5, M 4 to 5 | 14,414 | 15.44% | 28.24% | second-purchase campaign, priority |
| Recent Low Spenders | F = 1, R 4 to 5, M 1 to 3 | 21,725 | 23.27% | 10.27% | second-purchase campaign, low-cost channel |
| Lapsed High Spenders | F = 1, R 1 to 3, M 4 to 5 | 20,687 | 22.16% | 40.03% | win-back offer |
| Lapsed Low Spenders | F = 1, R 1 to 3, M 1 to 3 | 33,723 | 36.13% | 15.85% | low-cost reminders only |

Query 40 rescores every customer with `NTILE` and confirms 0 mismatches against the stored table and exactly one segment per customer.

## Key findings

### Growth came from acquisition, not retention

![Monthly GMV and orders](reports/figures/01_monthly_gmv_orders.png)

- 96,470 delivered orders worth BRL 15.42M, AOV BRL 159.83, average review 4.16.
- GMV for January to August 2018 was 143.34% above the same months of 2017. The peak month was November 2017 (Black Friday) at BRL 1.15M.

![Orders per customer](reports/figures/02_customer_order_frequency.png)

- 97.00% of customers with a delivered order bought once; 2,801 repeat customers (3.00%) generated 5.60% of GMV.
- 29.60% of second orders were placed on the same day as the first (split baskets). Excluding them, the median gap to a second order is 75 days, and 54.72% of return purchases happen within 90 days.

![Cohort retention](reports/figures/04_cohort_retention_heatmap.png)

- Weighted by cohort size, 0.48% of a cohort buys again in month 1 and between 0.16% and 0.34% in each month from 2 to 12. No cohort reaches 1% in any month. Returning customers made up at most 3.02% of a month's active customers.

![RFM segments](reports/figures/05_rfm_segments.png)

- Lapsed High Spenders are 22.16% of customers but 40.03% of customer revenue. The two Recent segments (38.71% of customers) are the realistic audience for a second purchase.

### Late delivery drives low reviews and lost repeat business

![Review score by delay band](reports/figures/07_review_by_delay_band.png)

- 6.77% of delivered orders (6,534) arrived late. Orders took 12.56 days on average against a promised window of 24.37 days, and late orders missed the estimate by 10.62 days on average.
- Late orders average 2.27 stars against 4.29 on time, a gap of **2.02 stars**. Scores fall from 4.03 when the order arrives on the estimated day to 3.29 at 1 to 3 days late and 1.67 at 8 to 14 days late.
- Sensitivity: comparing timestamps instead of calendar dates (so a delivery during the estimated day counts as late, as in several public analyses) gives an 8.11% late rate and a 1.73-star gap.
- Even on-time orders score lower when slow: 4.06 stars in the slowest delivery-time quartile against 4.42 in the fastest.

![Late rate by month](reports/figures/06_late_rate_by_month.png)

- The late rate jumped to 12.40% in November 2017 and to 14.13% and 18.96% in February and March 2018, and the average review dropped to 3.81 in March 2018.

![Late rate by state](reports/figures/08_late_rate_by_state.png)

- Alagoas (21.41%), Maranhao (17.36%), Sergipe (15.18%), Piaui (13.87%) and Ceara (13.74%) have the highest late rates. Rio de Janeiro combines a 12.11% late rate with 12,351 orders. Sao Paulo, with 40,499 orders, is at 4.49%.
- Lateness rises with distance, from 4.45% for seller-to-customer distances under 100 km to 12.02% beyond 2,000 km.
- 9.03% of orders were handed to the carrier after the seller's shipping deadline; their late rate was 20.82% against 5.38%, and they account for 27.77% of late orders.
- The 100 sellers with the most late orders (3.37% of sellers) are linked to 50.45% of late orders.

![Repurchase by first order](reports/figures/09_repurchase_by_first_order.png)

- Among customers whose first order was placed by February 2018, 2.67% bought again after an on-time first delivery and 1.58% after a late one. Repurchase also rises with the first review score, from 1.91% (1 star) to 2.85% (5 stars). This is an observed association: late first orders cluster in particular months and regions.

### Other findings

- Health and beauty (9.33%), watches and gifts (8.82%) and bed, bath and table (7.74%) lead item revenue; bed, bath and table is the top category for both repeat-buyer segments.
- The top 10% of sellers generate 67.12% of item revenue.
- Credit cards carry 78.46% of payment value (3.5 installments on average); boleto carries 17.96%.

## Recommendations

**Delivery SLA fixes**

1. **Enforce the seller handover deadline.** Track handover against `shipping_limit_date` daily, alert sellers before the deadline, and put the 100 sellers linked to half of all late orders on a scorecard with a target late rate. Missed handovers are late 20.82% of the time against 5.38%.
2. **Recalibrate estimates and carriers by region.** Review estimated delivery dates and carrier performance for AL, MA, SE, PI, CE, BA and RJ (12% to 21% late) and for routes over 2,000 km (12.02% late). Missing a promise costs about 2 stars; a slightly longer but reliable promise costs little.
3. **Plan peak capacity.** Add carrier capacity and tighten seller handover monitoring before Black Friday and February to March, when the late rate reached 12.40% to 18.96%.
4. **Recover late first orders.** Send a proactive delay notice and a voucher when a first order is running late, to close part of the 2.67% versus 1.58% repurchase gap.

**Repeat-purchase campaign**

1. **Second-purchase journey for the 36,139 Recent High and Recent Low Spenders**, triggered 30 to 90 days after the first delivery (the median genuine return gap is 75 days), with cross-sell from the categories these segments already buy.
2. **Win-back offer for the 20,687 Lapsed High Spenders**, who hold 40.03% of customer revenue.
3. **Measure with a hold-out group** and track repeat customer rate, month-1 retention and GMV from returning customers in the dashboard. As an illustration of scale, converting 2% of the 36,139 recent customers into a second order at the current AOV of BRL 159.83 would add about 723 orders and BRL 116K of GMV.

## Dashboard

### Interactive HTML dashboard

[dashboard/olist_retention_dashboard.html](dashboard/olist_retention_dashboard.html) is a self-contained Plotly dashboard (plotly.js embedded, works offline). Download the file and open it in a browser. It has the same three pages as the Power BI report, and a state selector that mirrors the State Detail drill-through.

**Executive Overview**

![Executive Overview](reports/figures/dashboard_overview.png)

**Customer Retention and RFM Segments**

![Customer Retention and RFM Segments](reports/figures/dashboard_retention.png)

**Delivery Performance and Customer Satisfaction**

![Delivery Performance and Customer Satisfaction](reports/figures/dashboard_delivery.png)

### Power BI report

The `powerbi/` folder contains everything needed to build the report in Power BI Desktop:

- `powerbi/data/`: the star schema tables as CSV (11 files, each under 20 MB).
- `powerbi/measures.dax`: 37 DAX measures (GMV, AOV, Active Customers, Repeat Customer Rate, Late Delivery Rate, review score late versus on time, cohort retention, segment shares and more).
- `powerbi/REPORT_SPEC.md`: relationships with cardinality and filter direction, a visual-by-visual specification of the three pages and the State Detail drill-through page, build steps and a validation checklist of expected values.

## Project structure

```
ecommerce-retention-rfm/
├── README.md
├── requirements.txt
├── data/
│   ├── README.md                  download instructions and expected files
│   ├── raw/                       Olist CSV files (not committed)
│   └── processed/                 one CSV per analysis query, plus query_index.csv
├── sql/
│   ├── 00_create_staging.sql      staging tables mirroring the 9 CSV files
│   ├── 01_build_star_schema.sql   analytics schema: dimensions, facts, keys, indexes
│   ├── 02_build_customer_rfm.sql  RFM scores and 6 segments
│   └── analysis/                  40 numbered analysis queries
├── scripts/
│   ├── load_data.sh               create staging, \copy CSVs, build analytics schema
│   └── run_pipeline.sh            full rebuild: load, queries, figures, exports, dashboard, notebook
├── src/
│   ├── db.py                      connection settings and query helpers
│   ├── run_analysis.py            runs every query in sql/analysis/ and exports CSVs
│   ├── charts.py                  matplotlib chart functions (notebook and README figures)
│   ├── make_figures.py            writes reports/figures/*.png
│   ├── export_powerbi.py          writes powerbi/data/*.csv
│   └── build_dashboard.py         writes dashboard/olist_retention_dashboard.html
├── notebooks/
│   └── olist_retention_rfm_analysis.ipynb
├── reports/
│   └── figures/                   charts and dashboard screenshots used in this README
├── dashboard/
│   └── olist_retention_dashboard.html
└── powerbi/
    ├── REPORT_SPEC.md
    ├── measures.dax
    └── data/                      star schema CSV files for Power BI
```

## How to reproduce

Requirements: PostgreSQL 14 or later with `psql` on the PATH, Python 3.11 or later.

```bash
# 1. Python environment
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# 2. Raw data: download the Kaggle archive and unzip it into data/raw/ (see data/README.md)

# 3. Database (connection settings use the standard PG* variables;
#    defaults are localhost:5432, user postgres, database olist)
createdb olist
./scripts/load_data.sh

# 4. Analysis outputs
python src/run_analysis.py         # 40 queries -> data/processed/
python src/make_figures.py         # README charts -> reports/figures/
python src/export_powerbi.py       # Power BI tables -> powerbi/data/
python src/build_dashboard.py      # dashboard/olist_retention_dashboard.html

# 5. Notebook
jupyter nbconvert --to notebook --execute --inplace notebooks/olist_retention_rfm_analysis.ipynb
```

Steps 3 to 5 can also be run with one command: `./scripts/run_pipeline.sh`. For a server on another port or host, set the variables first, for example `PGPORT=5433 ./scripts/run_pipeline.sh`. If the database needs a password, set `PGPASSWORD`.

The load is idempotent: `00_create_staging.sql` and `01_build_star_schema.sql` drop and recreate their schemas, so the whole pipeline can be rerun from scratch.

## Limitations

- The data covers 25 months of one marketplace and ends in October 2018, so recent cohorts have short follow-up.
- Reviews are left by customers who chose to review (99.33% of delivered orders have one); the score is a proxy for satisfaction.
- The repurchase comparison between late and on-time first orders is observational. A controlled test is needed to measure how much of the gap a delivery fix would recover.
- Distances use zip-prefix centroids and the first item's seller, so they are approximate for multi-seller orders.
