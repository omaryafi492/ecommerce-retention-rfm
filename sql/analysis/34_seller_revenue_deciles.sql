-- Question: How concentrated is revenue among sellers?
WITH seller_revenue AS (
    SELECT i.seller_id, SUM(i.price) AS revenue
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o ON o.order_id = i.order_id
    WHERE o.is_delivered
    GROUP BY i.seller_id
),
deciles AS (
    SELECT
        seller_id,
        revenue,
        NTILE(10) OVER (ORDER BY revenue DESC, seller_id) AS revenue_decile
    FROM seller_revenue
)
SELECT
    revenue_decile,
    COUNT(*)                                                         AS sellers,
    ROUND(MIN(revenue), 2)                                           AS min_seller_revenue,
    ROUND(MAX(revenue), 2)                                           AS max_seller_revenue,
    ROUND(SUM(revenue), 2)                                           AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2)       AS pct_of_revenue,
    ROUND(100.0 * SUM(SUM(revenue)) OVER (ORDER BY revenue_decile)
          / SUM(SUM(revenue)) OVER (), 2)                            AS cumulative_pct_of_revenue
FROM deciles
GROUP BY revenue_decile
ORDER BY revenue_decile;
