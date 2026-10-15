# Power BI Report Specification

This document describes how to build the three-page Power BI report (plus a State Detail drill-through page) from the files in this folder. The finished report answers the same questions as the SQL analysis and the HTML dashboard in `dashboard/`.

Files used:

| File | Grain | Rows |
|---|---|---|
| `data/dim_date.csv` | one row per day, 2016-01-01 to 2018-12-31 | 1,096 |
| `data/dim_customer.csv` | one row per `customer_unique_id` | 96,096 |
| `data/dim_product.csv` | one row per product | 32,951 |
| `data/dim_seller.csv` | one row per seller | 3,095 |
| `data/dim_delay_band.csv` | one row per delivery delay band | 9 |
| `data/fact_orders.csv` | one row per order | 99,441 |
| `data/fact_order_items.csv` | one row per order item | 112,650 |
| `data/fact_payments.csv` | one row per payment record | 103,886 |
| `data/fact_reviews.csv` | one row per (review, order) pair | 99,224 |
| `data/customer_rfm.csv` | one row per customer with a delivered order | 93,350 |
| `data/cohort_retention.csv` | one row per cohort month and month offset | 210 |
| `measures.dax` | all DAX measures used below | 37 measures |

The CSV files are produced by `python src/export_powerbi.py`. Flags (`is_delivered`, `delivered_late`, `is_weekend`, `has_comment`, `is_latest_for_order`, `is_late`) are 0/1 integers.

## 1. Load and prepare the data (about 10 minutes)

1. Open Power BI Desktop and choose **Get data > Text/CSV**. Load each of the 11 CSV files in `powerbi/data/`.
2. In **Power Query**, check these column types (change with the type icon in the column header):
   - All `*_date` columns, `date_key`, `month_start`, `cohort_month`, `first_order_date`, `first_delivered_order_date`: **Date**.
   - `zip_code_prefix` (in `dim_customer` and `dim_seller`): **Text**, to keep leading zeros.
   - `order_value`, `items_value`, `freight_value`, `payment_value`, `price`, `monetary`, `delivery_days`, `retention_pct`: **Decimal number**.
   - All flags, scores, counts and `*_order` columns: **Whole number**.
3. Select `dim_date`, then **Table tools > Mark as date table** and choose `date_key`.
4. Sort-by-column settings (select the column, then **Column tools > Sort by column**):
   - `dim_date[month_name]` by `dim_date[month]`; `dim_date[day_name]` by `dim_date[day_of_week]`.
   - `dim_delay_band[delay_band]` by `dim_delay_band[delay_band_order]`.
   - `customer_rfm[segment]` by `customer_rfm[segment_order]`.
5. Create an empty measures table: **Home > Enter data**, name it `Measures`, load it, then add every measure from `measures.dax` with **New measure** (paste the measure name, the equals sign and the expression). Hide the default `Column1` column.
6. Set formats: GMV, AOV, Customer Revenue and Avg Customer Spend as currency (BRL); all rate and share measures as percentage with 2 decimals; review measures as decimal number with 2 decimals.

## 2. Data model relationships

Create the relationships in **Model view** (drag the column from the one side onto the many side, then edit the properties to match).

| From (one side) | To (many side) | Cardinality | Cross-filter direction | Active |
|---|---|---|---|---|
| `dim_date[date_key]` | `fact_orders[purchase_date]` | One to many | Single | Yes |
| `dim_customer[customer_unique_id]` | `fact_orders[customer_unique_id]` | One to many | Single | Yes |
| `dim_customer[customer_unique_id]` | `customer_rfm[customer_unique_id]` | One to one | Both (required for one to one) | Yes |
| `dim_delay_band[delay_band_order]` | `fact_orders[delay_band_order]` | One to many | Single | Yes |
| `fact_orders[order_id]` | `fact_order_items[order_id]` | One to many | Single | Yes |
| `fact_orders[order_id]` | `fact_payments[order_id]` | One to many | Single | Yes |
| `fact_orders[order_id]` | `fact_reviews[order_id]` | One to many | Single | Yes |
| `dim_product[product_id]` | `fact_order_items[product_id]` | One to many | Single | Yes |
| `dim_seller[seller_id]` | `fact_order_items[seller_id]` | One to many | Single | Yes |

`cohort_retention` stays disconnected. It is a pre-aggregated table (the output of `sql/analysis/13_cohort_retention_matrix.sql`) used only by the retention matrix and the retention measures.

Filter behaviour:

- Date, state, delay band and segment filters reach `fact_orders`, and through `order_id` they reach items, payments and reviews.
- The one-to-one relationship lets a slicer on `customer_rfm[segment]` filter `dim_customer` and therefore `fact_orders`, so every visual can be cut by segment.
- `customer_rfm` is a snapshot at 2018-08-30 and is not filtered by the date slicer. This is intended: RFM scores describe each customer over the full history.
- Product and seller filters reach `fact_order_items` only. Category and seller visuals therefore use item-level values (for example `SUM(fact_order_items[price])`).

## 3. Report pages

Use one theme for all pages, matching `dashboard/olist_retention_dashboard.html`: teal `#0F8B75` for standard series, orange `#EB6834` only for late deliveries and for share of revenue, light grey `#C9D2CF` for reference values and de-emphasised bars. Page background `#F3F6F5`; place visuals on white with no border, no shadow and rounded corners. Cards have no border, no accent bar and no coloured edge: a 12 pt grey category label above a 28 pt semibold value. Use Segoe UI throughout and no italics. Gridlines solid and light, never dashed. Canvas 16:9. Put slicers in one row at the top of each page.

### Page 1: Executive Overview

Purpose: how big the business is, how it is trending and where revenue comes from.

Slicers:
- `dim_date[month_start]`, style **Between**, set to January 2017 to August 2018.
- `dim_customer[state]`, style **Dropdown**, multi-select.

| # | Visual | Fields | Notes |
|---|---|---|---|
| 1 | Card | `[GMV]` | Title "GMV (BRL)" |
| 2 | Card | `[Delivered Orders]` | |
| 3 | Card | `[AOV]` | Title "Average order value" |
| 4 | Card | `[Active Customers]` | |
| 5 | Card | `[Avg Review Score]` | |
| 6 | Card | `[Late Delivery Rate]` | Links to page 3 |
| 7 | Line chart | X: `dim_date[month_start]` (month level); Y: `[GMV]` | Tooltips: `[GMV MoM %]`, `[AOV]` |
| 8 | Clustered column chart | X: `dim_date[month_start]`; Y: `[Delivered Orders]` | Tooltips: `[Active Customers]`, `[Canceled Order Rate]` |
| 9 | Clustered bar chart | Y: `dim_customer[state]`; X: `[GMV]` | Top N filter: 10 by `[GMV]`. Drill-through source for State Detail |
| 10 | Clustered bar chart | Y: `dim_product[category_name]`; X: `SUM(fact_order_items[price])` renamed "Item revenue" | Top N filter: 10. Visual-level filter `fact_orders[is_delivered]` = 1 |
| 11 | Clustered bar chart | Y: `fact_payments[payment_type]`; X: `SUM(fact_payments[payment_value])` | Visual-level filter `fact_orders[is_delivered]` = 1 |

### Page 2: Customer Retention and RFM Segments

Purpose: how few customers return, which segments matter and where to aim a repeat-purchase campaign.

Slicers:
- `customer_rfm[segment]`, style **Tile**.
- `dim_customer[state]`, style **Dropdown**.

| # | Visual | Fields | Notes |
|---|---|---|---|
| 1 | Card | `[RFM Customers]` | Title "Customers with a delivered order" |
| 2 | Card | `[Single-Order Customer Rate]` | |
| 3 | Card | `[Repeat Customer Rate]` | |
| 4 | Card | `[Month 1 Retention %]` | |
| 5 | Matrix (cohort heatmap) | Rows: `cohort_retention[cohort_month]`; Columns: `cohort_retention[months_since_first]`; Values: `[Cohort Retention %]` | Visual filter `months_since_first` 1 to 12. Turn off row subtotals and keep column totals (weighted average per month offset). Conditional formatting: background color scale, white to dark teal `#085345` |
| 6 | Line chart | X: `cohort_retention[months_since_first]`; Y: `[Cohort Retention %]` | Visual filter months 1 to 12: the weighted average retention curve |
| 7 | Clustered bar chart | Y: `customer_rfm[segment]`; X: `[Segment Customer Share]` | Sorted by `segment_order` |
| 8 | Clustered bar chart | Y: `customer_rfm[segment]`; X: `[Segment Revenue Share]` | Same order as visual 7, placed beside it |
| 9 | Table | `customer_rfm[segment]`, `[RFM Customers]`, `[Avg Recency Days]`, `[Avg Customer Spend]`, `[Customer Revenue]`, `[Segment Revenue Share]` | Segment profile |
| 10 | Stacked column chart | X: `dim_date[month_start]`; Y: `[New Customers]`, `[Returning Customers]` | Tooltip: `[Returning Customer Share]` |

Add a text box with the segment rules: Loyal Repeat Buyers (2+ orders, R 3 to 5), At-Risk Repeat Buyers (2+ orders, R 1 to 2), Recent High Spenders (1 order, R 4 to 5, M 4 to 5), Recent Low Spenders (1 order, R 4 to 5, M 1 to 3), Lapsed High Spenders (1 order, R 1 to 3, M 4 to 5), Lapsed Low Spenders (1 order, R 1 to 3, M 1 to 3).

### Page 3: Delivery Performance and Customer Satisfaction

Purpose: how reliable delivery is, where it fails and what lateness costs in satisfaction.

Slicers:
- `dim_date[month_start]`, style **Between**.
- `dim_customer[state]`, style **Dropdown**.
- `dim_product[category_name]`, style **Dropdown** (affects item-level visuals only).

| # | Visual | Fields | Notes |
|---|---|---|---|
| 1 | Card | `[Late Delivery Rate]` | |
| 2 | Card | `[Avg Delivery Days]` | |
| 3 | Card | `[Avg Estimated Days]` | Title "Avg promised window (days)" |
| 4 | Card | `[Avg Review On Time]` | |
| 5 | Card | `[Avg Review Late]` | |
| 6 | Card | `[Review Gap Late vs On Time]` | |
| 7 | Line chart | X: `dim_date[month_start]`; Y: `[Late Delivery Rate]` | Tooltips: `[Avg Delivery Days]`, `[Avg Review Score]` |
| 8 | Line chart | X: `dim_date[month_start]`; Y: `[Avg Review Score]` | Y axis 3.5 to 4.5, placed under visual 7 |
| 9 | Clustered column chart | X: `dim_delay_band[delay_band]`; Y: `[Avg Review Score]` | Conditional color by `dim_delay_band[is_late]` (teal for 0, orange for 1). Tooltips: `[Delivered Orders]`, `[Low Review Rate]` |
| 10 | Clustered bar chart | Y: `dim_customer[state]`; X: `[Late Delivery Rate]` | Sort descending. Add a constant line at the overall rate from the Analytics pane. Drill-through source |
| 11 | Scatter chart | Values: `dim_customer[state]`; X: `[Late Delivery Rate]`; Y: `[Avg Review Score]`; Size: `[Delivered Orders]` | States with more late orders score lower |
| 12 | Table | `dim_seller[seller_id]`, `dim_seller[state]`, `[Delivered Orders]`, `[Late Orders]`, `[Late Delivery Rate]`, `[Avg Review Score]` | Top N filter: 20 by `[Late Orders]`. Seller follow-up list |

### Drill-through page: State Detail

1. Add a fourth page named **State Detail**.
2. In the **Visualizations > Drill through** well, add `dim_customer[state]` and leave **Keep all filters** on so date selections carry over. Power BI adds a back button automatically; keep it in the top-left corner.
3. Visuals:
   - Card bound to `[Selected State Title]` as the page title.
   - Cards: `[GMV]`, `[Delivered Orders]`, `[AOV]`, `[Repeat Customer Rate]`, `[Late Delivery Rate]`, `[Avg Delivery Days]`, `[Avg Review Score]`, `[Freight Share of GMV]`.
   - Line chart: X `dim_date[month_start]`, Y `[Late Delivery Rate]`.
   - Clustered column chart: X `dim_delay_band[delay_band]`, Y `[Delivered Orders]`.
   - Clustered bar chart: Y `customer_rfm[segment]`, X `[RFM Customers]`.
   - Table: top 10 `dim_product[category_name]` by `SUM(fact_order_items[price])`, with `[Late Delivery Rate]` and `[Avg Review Score]`.
4. Hide the page from navigation (right-click the page tab, then **Hide page**).
5. Test it: on page 1 (visual 9) or page 3 (visual 10), right-click a state bar and choose **Drill through > State Detail**.

## 4. Validation checklist

With no slicers applied, the report must show the same values as the SQL analysis in `data/processed/`:

| Measure | Expected value | SQL output |
|---|---|---|
| Total Orders | 99,441 | `39_headline_kpis.csv` |
| Delivered Orders | 96,470 | `39_headline_kpis.csv` |
| GMV | 15,418,394.83 | `39_headline_kpis.csv` |
| AOV | 159.83 | `39_headline_kpis.csv` |
| Active Customers | 93,350 | `09_repeat_purchase_rate.csv` |
| Repeat Customer Rate | 3.00% | `09_repeat_purchase_rate.csv` |
| Single-Order Customer Rate | 97.00% | `09_repeat_purchase_rate.csv` |
| Late Orders | 6,534 | `23_delivery_overview.csv` |
| Late Delivery Rate | 6.77% | `23_delivery_overview.csv` |
| Avg Delivery Days | 12.56 | `23_delivery_overview.csv` |
| Avg Review Score | 4.16 | `39_headline_kpis.csv` |
| Avg Review On Time | 4.29 | `27_review_score_late_vs_on_time.csv` |
| Avg Review Late | 2.27 | `27_review_score_late_vs_on_time.csv` |
| Review Gap Late vs On Time | -2.02 | `27_review_score_late_vs_on_time.csv` |
| Month 1 Retention % | 0.48% | `14_average_retention_curve.csv` |
| RFM Customers by segment | 1,809 / 992 / 14,414 / 21,725 / 20,687 / 33,723 | `19_rfm_segment_summary.csv` |
| GMV with state SP selected | 5,770,757.78 | `38_state_summary.csv` |

If GMV or delivered orders differ, check that `is_delivered` was loaded as a whole number. If segment shares do not add up to 100%, check that `[Segment Customer Share]` removes filters from both `segment` and `segment_order`.
