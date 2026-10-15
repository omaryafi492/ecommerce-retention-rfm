-- Question: How fast and how reliable is delivery overall?
-- Late = delivered on a later calendar day than the estimated delivery date.
-- The timestamp-based rate is a sensitivity check that also counts same-day deliveries after midnight of the estimate as late.
SELECT
    COUNT(*)                                                             AS delivered_orders,
    COUNT(*) FILTER (WHERE delivered_late)                               AS late_orders,
    ROUND(100.0 * COUNT(*) FILTER (WHERE delivered_late) / COUNT(*), 2)  AS late_rate_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE delivered_customer_ts > estimated_delivery_date)
          / COUNT(*), 2)                                                 AS late_rate_timestamp_pct,
    ROUND(AVG(delivery_days), 2)                                         AS avg_delivery_days,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days)           AS median_delivery_days,
    ROUND(AVG(estimated_days), 2)                                        AS avg_estimated_days,
    ROUND(AVG(-delay_days) FILTER (WHERE NOT delivered_late), 2)         AS avg_days_early_when_on_time,
    ROUND(AVG(delay_days) FILTER (WHERE delivered_late), 2)              AS avg_days_late_when_late
FROM analytics.fact_orders
WHERE is_delivered;
