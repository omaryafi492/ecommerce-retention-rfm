-- Question: How do customer states compare on customers, revenue, order value, freight, repeat rate and delivery?
WITH state_orders AS (
    SELECT
        c.state,
        COUNT(DISTINCT o.customer_unique_id)    AS customers,
        COUNT(*)                                AS delivered_orders,
        SUM(o.order_value)                      AS gmv,
        SUM(o.freight_value)                    AS freight,
        100.0 * AVG(o.delivered_late::INT)      AS late_rate_pct,
        AVG(o.delivery_days)                    AS avg_delivery_days,
        AVG(o.review_score)                     AS avg_review_score
    FROM analytics.fact_orders o
    JOIN analytics.dim_customer c USING (customer_unique_id)
    WHERE o.is_delivered
    GROUP BY c.state
),
state_repeat AS (
    SELECT c.state, 100.0 * AVG((r.frequency >= 2)::INT) AS repeat_customer_pct
    FROM analytics.customer_rfm r
    JOIN analytics.dim_customer c USING (customer_unique_id)
    GROUP BY c.state
)
SELECT
    ROW_NUMBER() OVER (ORDER BY so.gmv DESC, so.state)          AS gmv_rank,
    so.state,
    so.customers,
    so.delivered_orders,
    ROUND(so.gmv, 2)                                            AS gmv,
    ROUND(100.0 * so.gmv / SUM(so.gmv) OVER (), 2)              AS pct_of_gmv,
    ROUND(so.gmv / so.delivered_orders, 2)                      AS aov,
    ROUND(100.0 * so.freight / so.gmv, 2)                       AS freight_pct_of_gmv,
    ROUND(sr.repeat_customer_pct, 2)                            AS repeat_customer_pct,
    ROUND(so.late_rate_pct, 2)                                  AS late_rate_pct,
    ROUND(so.avg_delivery_days, 2)                              AS avg_delivery_days,
    ROUND(so.avg_review_score, 3)                               AS avg_review_score
FROM state_orders so
JOIN state_repeat sr USING (state)
ORDER BY gmv_rank;
