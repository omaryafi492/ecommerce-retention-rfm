-- Question: How large is each known data quality issue in the raw files, and how is it handled?
WITH review_ids_on_many_orders AS (
    SELECT review_id FROM staging.order_reviews GROUP BY review_id HAVING COUNT(DISTINCT order_id) > 1
),
orders_with_many_reviews AS (
    SELECT order_id FROM staging.order_reviews GROUP BY order_id HAVING COUNT(*) > 1
),
geo_duplicates AS (
    SELECT COUNT(*) - COUNT(DISTINCT (geolocation_zip_code_prefix, geolocation_lat, geolocation_lng,
                                      geolocation_city, geolocation_state)) AS n
    FROM staging.geolocation
),
customers_many_states AS (
    SELECT customer_unique_id FROM staging.customers GROUP BY customer_unique_id
    HAVING COUNT(DISTINCT customer_state) > 1
)
SELECT 'review_id linked to more than one order' AS check_name,
       (SELECT COUNT(*) FROM review_ids_on_many_orders) AS affected,
       'fact_reviews keyed on (review_id, order_id)' AS handling
UNION ALL
SELECT 'orders with more than one review',
       (SELECT COUNT(*) FROM orders_with_many_reviews),
       'latest review used for order-level score'
UNION ALL
SELECT 'orders without any review',
       (SELECT COUNT(*) FROM staging.orders o
        WHERE NOT EXISTS (SELECT 1 FROM staging.order_reviews r WHERE r.order_id = o.order_id)),
       'review_score left NULL, excluded from review averages'
UNION ALL
SELECT 'orders without order items',
       (SELECT COUNT(*) FROM staging.orders o
        WHERE NOT EXISTS (SELECT 1 FROM staging.order_items i WHERE i.order_id = o.order_id)),
       'kept with item_count = 0 and order_value = 0'
UNION ALL
SELECT 'status delivered but no delivery date',
       (SELECT COUNT(*) FROM staging.orders
        WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL),
       'is_delivered = false, excluded from delivery and customer metrics'
UNION ALL
SELECT 'delivery date present but status not delivered',
       (SELECT COUNT(*) FROM staging.orders
        WHERE order_status <> 'delivered' AND order_delivered_customer_date IS NOT NULL),
       'is_delivered = false (status is treated as authoritative)'
UNION ALL
SELECT 'products without category',
       (SELECT COUNT(*) FROM staging.products WHERE product_category_name IS NULL),
       'category set to uncategorized'
UNION ALL
SELECT 'categories missing from translation file',
       (SELECT COUNT(DISTINCT p.product_category_name) FROM staging.products p
        WHERE p.product_category_name IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM staging.product_category_name_translation t
                          WHERE t.product_category_name = p.product_category_name)),
       'English names added in dim_product build'
UNION ALL
SELECT 'geolocation exact duplicate rows', (SELECT n FROM geo_duplicates),
       'removed, one row per zip prefix in dim_geolocation'
UNION ALL
SELECT 'geolocation rows outside Brazil bounding box',
       (SELECT COUNT(*) FROM staging.geolocation
        WHERE geolocation_lat NOT BETWEEN -34.0 AND 5.5 OR geolocation_lng NOT BETWEEN -74.0 AND -34.0),
       'excluded before computing median coordinates'
UNION ALL
SELECT 'customer zip prefixes without geolocation',
       (SELECT COUNT(DISTINCT c.customer_zip_code_prefix) FROM staging.customers c
        WHERE NOT EXISTS (SELECT 1 FROM analytics.dim_geolocation g
                          WHERE g.zip_code_prefix = c.customer_zip_code_prefix)),
       'excluded from distance analysis only'
UNION ALL
SELECT 'orders without payment record',
       (SELECT COUNT(*) FROM staging.orders o
        WHERE NOT EXISTS (SELECT 1 FROM staging.order_payments p WHERE p.order_id = o.order_id)),
       'payment fields left NULL'
UNION ALL
SELECT 'customers seen in more than one state',
       (SELECT COUNT(*) FROM customers_many_states),
       'dim_customer uses the state of the most recent order';
