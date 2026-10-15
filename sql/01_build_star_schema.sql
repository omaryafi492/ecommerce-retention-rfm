-- Build the analytics star schema from the staging tables.
--
-- Dimensions: dim_date, dim_customer, dim_product, dim_seller, dim_geolocation
-- Facts:      fact_orders (one row per order), fact_order_items, fact_payments, fact_reviews
--
-- Data quirks handled here (see README, section "Data quality and modelling decisions"):
--   1. customer_id is generated per order; the real person is customer_unique_id.
--   2. Some review_id values are attached to several orders, and some orders have several reviews.
--   3. 775 orders have no order items (mostly canceled or unavailable).
--   4. 8 orders have status "delivered" but no delivery date.
--   5. The geolocation file has about 1M rows for about 19K zip prefixes, including exact duplicates
--      and coordinates outside Brazil.
--   6. 610 products have no category, and 2 categories have no English translation.
--
-- Definitions:
--   is_delivered   = order_status = 'delivered' AND a customer delivery date exists
--   delay_days     = delivered date minus estimated delivery date, in calendar days
--   delivered_late = delivered on a later calendar day than the estimated delivery date

SET client_min_messages = warning;

DROP SCHEMA IF EXISTS analytics CASCADE;
CREATE SCHEMA analytics;

-- ---------------------------------------------------------------------------
-- dim_date: one row per calendar day covering the full order history
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_date AS
SELECT
    d::DATE                                   AS date_key,
    EXTRACT(YEAR FROM d)::INT                 AS year,
    EXTRACT(QUARTER FROM d)::INT              AS quarter,
    EXTRACT(MONTH FROM d)::INT                AS month,
    TO_CHAR(d, 'FMMonth')                     AS month_name,
    TO_CHAR(d, 'YYYY-MM')                     AS year_month,
    DATE_TRUNC('month', d)::DATE              AS month_start,
    EXTRACT(DAY FROM d)::INT                  AS day_of_month,
    EXTRACT(ISODOW FROM d)::INT               AS day_of_week,
    TO_CHAR(d, 'FMDay')                       AS day_name,
    EXTRACT(ISODOW FROM d) IN (6, 7)          AS is_weekend,
    EXTRACT(WEEK FROM d)::INT                 AS iso_week
FROM GENERATE_SERIES(DATE '2016-01-01', DATE '2018-12-31', INTERVAL '1 day') AS g(d);

ALTER TABLE analytics.dim_date ADD PRIMARY KEY (date_key);

-- ---------------------------------------------------------------------------
-- dim_geolocation: one row per zip code prefix
-- Exact duplicate rows and points outside Brazil's bounding box are removed,
-- then the median coordinate and the most frequent city/state are kept.
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_geolocation AS
WITH distinct_points AS (
    SELECT DISTINCT
        geolocation_zip_code_prefix AS zip_code_prefix,
        geolocation_lat             AS lat,
        geolocation_lng             AS lng,
        geolocation_city            AS city,
        geolocation_state           AS state
    FROM staging.geolocation
    WHERE geolocation_lat BETWEEN -34.0 AND 5.5
      AND geolocation_lng BETWEEN -74.0 AND -34.0
)
SELECT
    zip_code_prefix,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lat) AS lat,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY lng) AS lng,
    MODE() WITHIN GROUP (ORDER BY city)              AS city,
    MODE() WITHIN GROUP (ORDER BY state)             AS state,
    COUNT(*)                                         AS distinct_points
FROM distinct_points
GROUP BY zip_code_prefix;

ALTER TABLE analytics.dim_geolocation ADD PRIMARY KEY (zip_code_prefix);

-- ---------------------------------------------------------------------------
-- dim_product: English category names, with fallbacks for gaps in the
-- translation file and for products without a category
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_product AS
WITH translation AS (
    SELECT product_category_name, product_category_name_english
    FROM staging.product_category_name_translation
    UNION ALL
    -- Categories that appear in products but not in the translation file
    SELECT v.product_category_name, v.product_category_name_english
    FROM (VALUES
        ('pc_gamer', 'pc_gamer'),
        ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_food_preparers')
    ) AS v(product_category_name, product_category_name_english)
    WHERE NOT EXISTS (
        SELECT 1 FROM staging.product_category_name_translation t
        WHERE t.product_category_name = v.product_category_name
    )
)
SELECT
    p.product_id,
    COALESCE(p.product_category_name, 'uncategorized')                      AS category_name_pt,
    COALESCE(t.product_category_name_english, p.product_category_name,
             'uncategorized')                                               AS category_name,
    p.product_name_lenght        AS name_length,
    p.product_description_lenght AS description_length,
    p.product_photos_qty         AS photos_qty,
    p.product_weight_g           AS weight_g,
    p.product_length_cm          AS length_cm,
    p.product_height_cm          AS height_cm,
    p.product_width_cm           AS width_cm
FROM staging.products p
LEFT JOIN translation t USING (product_category_name);

ALTER TABLE analytics.dim_product ADD PRIMARY KEY (product_id);
CREATE INDEX ix_dim_product_category ON analytics.dim_product (category_name);

-- ---------------------------------------------------------------------------
-- dim_seller
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_seller AS
SELECT
    seller_id,
    seller_zip_code_prefix AS zip_code_prefix,
    seller_city            AS city,
    seller_state           AS state
FROM staging.sellers;

ALTER TABLE analytics.dim_seller ADD PRIMARY KEY (seller_id);

-- ---------------------------------------------------------------------------
-- fact_orders: one row per order with delivery timing, value and review fields
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_orders AS
WITH items AS (
    SELECT
        order_id,
        COUNT(*)                    AS item_count,
        COUNT(DISTINCT seller_id)   AS seller_count,
        SUM(price)                  AS items_value,
        SUM(freight_value)          AS freight_value
    FROM staging.order_items
    GROUP BY order_id
),
payments_ranked AS (
    SELECT
        order_id,
        payment_type,
        payment_value,
        payment_installments,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY payment_value DESC, payment_sequential
        ) AS rn
    FROM staging.order_payments
),
payments AS (
    SELECT
        order_id,
        SUM(payment_value)                         AS payment_value,
        MAX(payment_installments)                  AS payment_installments,
        COUNT(*)                                   AS payment_count,
        MAX(payment_type) FILTER (WHERE rn = 1)    AS main_payment_type
    FROM payments_ranked
    GROUP BY order_id
),
reviews_ranked AS (
    -- When an order has several reviews, keep the most recent one
    SELECT
        order_id,
        review_score,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY review_answer_timestamp DESC, review_creation_date DESC, review_id
        ) AS rn
    FROM staging.order_reviews
),
base AS (
    SELECT
        o.order_id,
        o.customer_id,
        c.customer_unique_id,
        o.order_status,
        o.order_purchase_timestamp                       AS purchase_ts,
        o.order_purchase_timestamp::DATE                 AS purchase_date,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS purchase_month,
        o.order_approved_at                              AS approved_ts,
        o.order_delivered_carrier_date                   AS delivered_carrier_ts,
        o.order_delivered_customer_date                  AS delivered_customer_ts,
        o.order_delivered_customer_date::DATE            AS delivered_date,
        o.order_estimated_delivery_date::DATE            AS estimated_delivery_date,
        (o.order_status = 'delivered'
            AND o.order_delivered_customer_date IS NOT NULL) AS is_delivered
    FROM staging.orders o
    JOIN staging.customers c ON c.customer_id = o.customer_id
)
SELECT
    b.order_id,
    b.customer_id,
    b.customer_unique_id,
    b.order_status,
    b.purchase_ts,
    b.purchase_date,
    b.purchase_month,
    b.approved_ts,
    b.delivered_carrier_ts,
    b.delivered_customer_ts,
    b.delivered_date,
    b.estimated_delivery_date,
    b.is_delivered,
    CASE WHEN b.is_delivered THEN
        ROUND((EXTRACT(EPOCH FROM (b.delivered_customer_ts - b.purchase_ts)) / 86400.0)::NUMERIC, 2)
    END                                                         AS delivery_days,
    (b.estimated_delivery_date - b.purchase_date)               AS estimated_days,
    CASE WHEN b.is_delivered THEN b.delivered_date - b.estimated_delivery_date END AS delay_days,
    CASE WHEN b.is_delivered THEN b.delivered_date > b.estimated_delivery_date END AS delivered_late,
    CASE WHEN b.is_delivered THEN
        ROW_NUMBER() OVER (
            PARTITION BY b.customer_unique_id, b.is_delivered
            ORDER BY b.purchase_ts, b.order_id
        )
    END                                                         AS delivered_order_seq,
    COALESCE(i.item_count, 0)                                   AS item_count,
    COALESCE(i.seller_count, 0)                                 AS seller_count,
    COALESCE(i.items_value, 0)                                  AS items_value,
    COALESCE(i.freight_value, 0)                                AS freight_value,
    COALESCE(i.items_value, 0) + COALESCE(i.freight_value, 0)   AS order_value,
    p.payment_value,
    p.payment_installments,
    p.payment_count,
    p.main_payment_type,
    r.review_score
FROM base b
LEFT JOIN items i            ON i.order_id = b.order_id
LEFT JOIN payments p         ON p.order_id = b.order_id
LEFT JOIN reviews_ranked r   ON r.order_id = b.order_id AND r.rn = 1;

-- ---------------------------------------------------------------------------
-- dim_customer: one row per real customer (customer_unique_id).
-- Location is taken from the customer's most recent order.
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_customer AS
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp DESC, o.order_id DESC
        ) AS recency_rank
    FROM staging.customers c
    JOIN staging.orders o ON o.customer_id = c.customer_id
),
order_stats AS (
    SELECT
        customer_unique_id,
        COUNT(*)                                       AS total_orders,
        COUNT(*) FILTER (WHERE is_delivered)           AS delivered_orders,
        MIN(purchase_date)                             AS first_order_date,
        MIN(purchase_date) FILTER (WHERE is_delivered) AS first_delivered_order_date
    FROM analytics.fact_orders
    GROUP BY customer_unique_id
)
SELECT
    co.customer_unique_id,
    co.customer_zip_code_prefix                         AS zip_code_prefix,
    co.customer_city                                    AS city,
    co.customer_state                                   AS state,
    s.first_order_date,
    s.first_delivered_order_date,
    DATE_TRUNC('month', s.first_delivered_order_date)::DATE AS cohort_month,
    s.total_orders,
    s.delivered_orders
FROM customer_orders co
JOIN order_stats s USING (customer_unique_id)
WHERE co.recency_rank = 1;

ALTER TABLE analytics.dim_customer ADD PRIMARY KEY (customer_unique_id);
CREATE INDEX ix_dim_customer_state  ON analytics.dim_customer (state);
CREATE INDEX ix_dim_customer_cohort ON analytics.dim_customer (cohort_month);

ALTER TABLE analytics.fact_orders ADD PRIMARY KEY (order_id);
ALTER TABLE analytics.fact_orders
    ADD CONSTRAINT fk_orders_customer FOREIGN KEY (customer_unique_id)
        REFERENCES analytics.dim_customer (customer_unique_id),
    ADD CONSTRAINT fk_orders_purchase_date FOREIGN KEY (purchase_date)
        REFERENCES analytics.dim_date (date_key);
CREATE INDEX ix_fact_orders_customer      ON analytics.fact_orders (customer_unique_id);
CREATE INDEX ix_fact_orders_purchase_date ON analytics.fact_orders (purchase_date);
CREATE INDEX ix_fact_orders_status        ON analytics.fact_orders (order_status);

-- ---------------------------------------------------------------------------
-- fact_order_items: one row per item line
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_order_items AS
SELECT
    order_id,
    order_item_id,
    product_id,
    seller_id,
    shipping_limit_date AS shipping_limit_ts,
    price,
    freight_value
FROM staging.order_items;

ALTER TABLE analytics.fact_order_items ADD PRIMARY KEY (order_id, order_item_id);
ALTER TABLE analytics.fact_order_items
    ADD CONSTRAINT fk_items_order   FOREIGN KEY (order_id)   REFERENCES analytics.fact_orders (order_id),
    ADD CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES analytics.dim_product (product_id),
    ADD CONSTRAINT fk_items_seller  FOREIGN KEY (seller_id)  REFERENCES analytics.dim_seller (seller_id);
CREATE INDEX ix_fact_items_product ON analytics.fact_order_items (product_id);
CREATE INDEX ix_fact_items_seller  ON analytics.fact_order_items (seller_id);

-- ---------------------------------------------------------------------------
-- fact_payments: one row per payment record of an order
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_payments AS
SELECT
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    payment_value
FROM staging.order_payments;

ALTER TABLE analytics.fact_payments ADD PRIMARY KEY (order_id, payment_sequential);
ALTER TABLE analytics.fact_payments
    ADD CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES analytics.fact_orders (order_id);
CREATE INDEX ix_fact_payments_type ON analytics.fact_payments (payment_type);

-- ---------------------------------------------------------------------------
-- fact_reviews: one row per (review_id, order_id).
-- review_id alone is not unique because one review can cover several orders.
-- is_latest_for_order marks the review used for order-level scores.
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_reviews AS
WITH deduplicated AS (
    SELECT DISTINCT ON (review_id, order_id) *
    FROM staging.order_reviews
    ORDER BY review_id, order_id, review_answer_timestamp DESC
)
SELECT
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    (NULLIF(TRIM(review_comment_message), '') IS NOT NULL) AS has_comment,
    review_creation_date::DATE                            AS review_creation_date,
    review_answer_timestamp                               AS review_answer_ts,
    ROW_NUMBER() OVER (
        PARTITION BY order_id
        ORDER BY review_answer_timestamp DESC, review_creation_date DESC, review_id
    ) = 1                                                 AS is_latest_for_order
FROM deduplicated;

ALTER TABLE analytics.fact_reviews ADD PRIMARY KEY (review_id, order_id);
ALTER TABLE analytics.fact_reviews
    ADD CONSTRAINT fk_reviews_order FOREIGN KEY (order_id) REFERENCES analytics.fact_orders (order_id);
CREATE INDEX ix_fact_reviews_order ON analytics.fact_reviews (order_id);

ANALYZE analytics.dim_date;
ANALYZE analytics.dim_geolocation;
ANALYZE analytics.dim_product;
ANALYZE analytics.dim_seller;
ANALYZE analytics.dim_customer;
ANALYZE analytics.fact_orders;
ANALYZE analytics.fact_order_items;
ANALYZE analytics.fact_payments;
ANALYZE analytics.fact_reviews;
