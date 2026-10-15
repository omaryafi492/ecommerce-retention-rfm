-- Question: How do the 20 highest-revenue sellers perform on delivery and reviews?
WITH seller_orders AS (
    SELECT
        i.seller_id,
        o.order_id,
        o.delivered_late,
        o.delivery_days,
        o.review_score,
        SUM(i.price) AS revenue
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o ON o.order_id = i.order_id
    WHERE o.is_delivered
    GROUP BY i.seller_id, o.order_id, o.delivered_late, o.delivery_days, o.review_score
),
seller_stats AS (
    SELECT
        seller_id,
        COUNT(*)                                AS delivered_orders,
        SUM(revenue)                            AS revenue,
        100.0 * AVG(delivered_late::INT)        AS late_rate_pct,
        AVG(delivery_days)                      AS avg_delivery_days,
        AVG(review_score)                       AS avg_review_score,
        ROW_NUMBER() OVER (ORDER BY SUM(revenue) DESC, seller_id) AS revenue_rank
    FROM seller_orders
    GROUP BY seller_id
)
SELECT
    st.revenue_rank,
    st.seller_id,
    s.state                         AS seller_state,
    st.delivered_orders,
    ROUND(st.revenue, 2)            AS revenue,
    ROUND(st.late_rate_pct, 2)      AS late_rate_pct,
    ROUND(st.avg_delivery_days, 2)  AS avg_delivery_days,
    ROUND(st.avg_review_score, 3)   AS avg_review_score
FROM seller_stats st
JOIN analytics.dim_seller s USING (seller_id)
WHERE st.revenue_rank <= 20
ORDER BY st.revenue_rank;
