-- Question: Do a small number of sellers account for a large share of late deliveries?
-- Each late order is attributed to every distinct seller in it.
WITH seller_orders AS (
    SELECT DISTINCT i.seller_id, o.order_id, o.delivered_late
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o ON o.order_id = i.order_id
    WHERE o.is_delivered
),
seller_stats AS (
    SELECT
        seller_id,
        COUNT(*)                                AS delivered_orders,
        COUNT(*) FILTER (WHERE delivered_late)  AS late_orders
    FROM seller_orders
    GROUP BY seller_id
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (ORDER BY late_orders DESC, delivered_orders, seller_id) AS late_rank,
        COUNT(*) OVER ()                                                           AS total_sellers,
        SUM(late_orders) OVER ()                                                   AS total_late
    FROM seller_stats
),
cumulative AS (
    SELECT
        *,
        SUM(late_orders) OVER (ORDER BY late_rank) AS cumulative_late
    FROM ranked
)
SELECT
    band.top_sellers,
    ROUND(100.0 * band.top_sellers / MAX(c.total_sellers), 2)   AS pct_of_sellers,
    MAX(c.cumulative_late)::BIGINT                              AS late_orders,
    ROUND(100.0 * MAX(c.cumulative_late) / MAX(c.total_late), 2) AS pct_of_late_orders
FROM cumulative c
JOIN (VALUES (10), (50), (100), (300), (500)) AS band(top_sellers) ON c.late_rank <= band.top_sellers
GROUP BY band.top_sellers
ORDER BY band.top_sellers;
