-- Question: Are late deliveries linked to sellers missing the carrier handover deadline?
-- Handover deadline = latest shipping_limit_ts of the order's items.
WITH order_deadline AS (
    SELECT order_id, MAX(shipping_limit_ts) AS shipping_limit_ts
    FROM analytics.fact_order_items
    GROUP BY order_id
),
classified AS (
    SELECT
        CASE WHEN o.delivered_carrier_ts > d.shipping_limit_ts
             THEN 'Seller missed handover deadline'
             ELSE 'Seller met handover deadline'
        END AS seller_handover,
        o.delivered_late,
        o.delay_days,
        o.review_score
    FROM analytics.fact_orders o
    JOIN order_deadline d USING (order_id)
    WHERE o.is_delivered AND o.delivered_carrier_ts IS NOT NULL
)
SELECT
    seller_handover,
    COUNT(*)                                                        AS delivered_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)              AS pct_of_orders,
    ROUND(100.0 * AVG(delivered_late::INT), 2)                      AS late_rate_pct,
    COUNT(*) FILTER (WHERE delivered_late)                          AS late_orders,
    ROUND(100.0 * COUNT(*) FILTER (WHERE delivered_late)
          / SUM(COUNT(*) FILTER (WHERE delivered_late)) OVER (), 2) AS pct_of_late_orders,
    ROUND(AVG(review_score), 3)                                     AS avg_review_score
FROM classified
GROUP BY seller_handover
ORDER BY seller_handover;
