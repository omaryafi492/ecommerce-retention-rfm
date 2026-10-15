-- Question: Which product categories drive revenue, and how do they score on delivery and satisfaction?
WITH order_category AS (
    SELECT
        p.category_name,
        o.order_id,
        o.delivered_late,
        o.review_score,
        SUM(i.price)          AS revenue,
        SUM(i.freight_value)  AS freight,
        COUNT(*)              AS items
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o ON o.order_id = i.order_id
    JOIN analytics.dim_product p ON p.product_id = i.product_id
    WHERE o.is_delivered
    GROUP BY p.category_name, o.order_id, o.delivered_late, o.review_score
)
SELECT
    ROW_NUMBER() OVER (ORDER BY SUM(revenue) DESC, category_name)   AS revenue_rank,
    category_name,
    COUNT(*)                                                        AS orders,
    SUM(items)::BIGINT                                              AS items,
    ROUND(SUM(revenue), 2)                                          AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2)      AS pct_of_revenue,
    ROUND(SUM(revenue) / SUM(items), 2)                             AS avg_item_price,
    ROUND(100.0 * SUM(freight) / SUM(revenue), 2)                   AS freight_pct_of_price,
    ROUND(100.0 * AVG(delivered_late::INT), 2)                      AS late_rate_pct,
    ROUND(AVG(review_score), 3)                                     AS avg_review_score
FROM order_category
GROUP BY category_name
ORDER BY revenue_rank;
