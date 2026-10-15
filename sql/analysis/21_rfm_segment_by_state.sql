-- Question: How does the segment mix differ across the ten largest customer states?
WITH state_sizes AS (
    SELECT
        c.state,
        COUNT(*) AS customers,
        ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, c.state) AS state_rank
    FROM analytics.customer_rfm r
    JOIN analytics.dim_customer c USING (customer_unique_id)
    GROUP BY c.state
)
SELECT
    s.state_rank,
    s.state,
    r.segment_order,
    r.segment,
    COUNT(*)                                       AS customers,
    ROUND(100.0 * COUNT(*) / s.customers, 2)       AS pct_of_state_customers
FROM analytics.customer_rfm r
JOIN analytics.dim_customer c USING (customer_unique_id)
JOIN state_sizes s ON s.state = c.state
WHERE s.state_rank <= 10
GROUP BY s.state_rank, s.state, s.customers, r.segment_order, r.segment
ORDER BY s.state_rank, r.segment_order;
