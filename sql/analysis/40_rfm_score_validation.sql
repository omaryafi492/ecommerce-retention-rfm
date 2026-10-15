-- Question: Do the stored RFM scores match a fresh NTILE scoring of delivered orders, and is every customer in exactly one segment?
WITH customer_values AS (
    SELECT
        customer_unique_id,
        (SELECT MAX(purchase_date) + 1 FROM analytics.fact_orders WHERE is_delivered) - MAX(purchase_date) AS recency_days,
        COUNT(*)         AS frequency,
        SUM(order_value) AS monetary
    FROM analytics.fact_orders
    WHERE is_delivered
    GROUP BY customer_unique_id
),
rescored AS (
    SELECT
        customer_unique_id,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
        CASE WHEN frequency >= 2 THEN 2 ELSE 1 END                     AS f_score,
        NTILE(5) OVER (ORDER BY monetary, customer_unique_id)          AS m_score
    FROM customer_values
)
SELECT
    (SELECT COUNT(*) FROM rescored)                                        AS customers_rescored,
    (SELECT COUNT(*) FROM analytics.customer_rfm)                          AS customers_stored,
    COUNT(*) FILTER (WHERE s.r_score <> r.r_score
                        OR s.f_score <> r.f_score
                        OR s.m_score <> r.m_score)                         AS score_mismatches,
    (SELECT COUNT(DISTINCT segment) FROM analytics.customer_rfm)           AS segments,
    (SELECT COUNT(*) FROM analytics.customer_rfm WHERE segment IS NULL)    AS customers_without_segment
FROM rescored r
JOIN analytics.customer_rfm s USING (customer_unique_id);
