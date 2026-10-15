-- Question: Did every source row load into staging, and how many rows does each modelled table hold?
WITH counts AS (
    SELECT 1 AS table_order, 'staging' AS schema_name, 'customers' AS table_name, COUNT(*) AS row_count FROM staging.customers
    UNION ALL SELECT 2, 'staging', 'geolocation', COUNT(*) FROM staging.geolocation
    UNION ALL SELECT 3, 'staging', 'order_items', COUNT(*) FROM staging.order_items
    UNION ALL SELECT 4, 'staging', 'order_payments', COUNT(*) FROM staging.order_payments
    UNION ALL SELECT 5, 'staging', 'order_reviews', COUNT(*) FROM staging.order_reviews
    UNION ALL SELECT 6, 'staging', 'orders', COUNT(*) FROM staging.orders
    UNION ALL SELECT 7, 'staging', 'products', COUNT(*) FROM staging.products
    UNION ALL SELECT 8, 'staging', 'sellers', COUNT(*) FROM staging.sellers
    UNION ALL SELECT 9, 'staging', 'product_category_name_translation', COUNT(*) FROM staging.product_category_name_translation
    UNION ALL SELECT 10, 'analytics', 'dim_customer', COUNT(*) FROM analytics.dim_customer
    UNION ALL SELECT 11, 'analytics', 'dim_product', COUNT(*) FROM analytics.dim_product
    UNION ALL SELECT 12, 'analytics', 'dim_seller', COUNT(*) FROM analytics.dim_seller
    UNION ALL SELECT 13, 'analytics', 'dim_date', COUNT(*) FROM analytics.dim_date
    UNION ALL SELECT 14, 'analytics', 'dim_geolocation', COUNT(*) FROM analytics.dim_geolocation
    UNION ALL SELECT 15, 'analytics', 'fact_orders', COUNT(*) FROM analytics.fact_orders
    UNION ALL SELECT 16, 'analytics', 'fact_order_items', COUNT(*) FROM analytics.fact_order_items
    UNION ALL SELECT 17, 'analytics', 'fact_payments', COUNT(*) FROM analytics.fact_payments
    UNION ALL SELECT 18, 'analytics', 'fact_reviews', COUNT(*) FROM analytics.fact_reviews
    UNION ALL SELECT 19, 'analytics', 'customer_rfm', COUNT(*) FROM analytics.customer_rfm
)
SELECT schema_name, table_name, row_count
FROM counts
ORDER BY table_order;
