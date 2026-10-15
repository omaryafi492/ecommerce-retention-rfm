-- Question: What was the month-over-month and year-over-year growth in delivered orders and GMV?
WITH monthly AS (
    SELECT
        purchase_month,
        COUNT(*)         AS delivered_orders,
        SUM(order_value) AS gmv
    FROM analytics.fact_orders
    WHERE is_delivered
      AND purchase_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY purchase_month
)
SELECT
    purchase_month,
    delivered_orders,
    ROUND(gmv, 2)                                                            AS gmv,
    ROUND(LAG(gmv) OVER w, 2)                                                AS prev_month_gmv,
    ROUND(100.0 * (gmv - LAG(gmv) OVER w) / NULLIF(LAG(gmv) OVER w, 0), 2)   AS gmv_mom_pct,
    ROUND(100.0 * (delivered_orders - LAG(delivered_orders) OVER w)
          / NULLIF(LAG(delivered_orders) OVER w, 0), 2)                      AS orders_mom_pct,
    ROUND(100.0 * (gmv - LAG(gmv, 12) OVER w) / NULLIF(LAG(gmv, 12) OVER w, 0), 2) AS gmv_yoy_pct
FROM monthly
WINDOW w AS (ORDER BY purchase_month)
ORDER BY purchase_month;
