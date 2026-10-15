-- Question: How does the distance between seller and customer relate to delivery time and lateness?
-- Distance is the great-circle distance between zip-prefix centroids, using the order's first item seller.
WITH order_seller AS (
    SELECT order_id, seller_id
    FROM analytics.fact_order_items
    WHERE order_item_id = 1
),
distances AS (
    SELECT
        o.order_id,
        o.delivery_days,
        o.delivered_late,
        o.review_score,
        6371.0 * 2 * ASIN(SQRT(
            POWER(SIN(RADIANS(gc.lat - gs.lat) / 2), 2)
            + COS(RADIANS(gs.lat)) * COS(RADIANS(gc.lat)) * POWER(SIN(RADIANS(gc.lng - gs.lng) / 2), 2)
        )) AS distance_km
    FROM analytics.fact_orders o
    JOIN order_seller os               ON os.order_id = o.order_id
    JOIN analytics.dim_seller s        ON s.seller_id = os.seller_id
    JOIN analytics.dim_customer c      ON c.customer_unique_id = o.customer_unique_id
    JOIN analytics.dim_geolocation gs  ON gs.zip_code_prefix = s.zip_code_prefix
    JOIN analytics.dim_geolocation gc  ON gc.zip_code_prefix = c.zip_code_prefix
    WHERE o.is_delivered
),
banded AS (
    SELECT
        *,
        CASE
            WHEN distance_km < 100  THEN 1
            WHEN distance_km < 300  THEN 2
            WHEN distance_km < 600  THEN 3
            WHEN distance_km < 1000 THEN 4
            WHEN distance_km < 2000 THEN 5
            ELSE 6
        END AS band_order
    FROM distances
)
SELECT
    band_order,
    CASE band_order
        WHEN 1 THEN 'Under 100 km'
        WHEN 2 THEN '100 to 299 km'
        WHEN 3 THEN '300 to 599 km'
        WHEN 4 THEN '600 to 999 km'
        WHEN 5 THEN '1,000 to 1,999 km'
        ELSE '2,000 km or more'
    END                                           AS distance_band,
    COUNT(*)                                      AS delivered_orders,
    ROUND(AVG(distance_km)::NUMERIC, 0)           AS avg_distance_km,
    ROUND(AVG(delivery_days), 2)                  AS avg_delivery_days,
    ROUND(100.0 * AVG(delivered_late::INT), 2)    AS late_rate_pct,
    ROUND(AVG(review_score), 3)                   AS avg_review_score
FROM banded
GROUP BY band_order
ORDER BY band_order;
