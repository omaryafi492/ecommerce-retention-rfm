-- Question: What share of each monthly cohort buys again in each month after its first order?
-- Month 0 is the cohort month itself (100%). Cells are only produced for months observable by August 2018.
WITH first_orders AS (
    SELECT customer_unique_id, MIN(purchase_month) AS cohort_month
    FROM analytics.fact_orders
    WHERE is_delivered
    GROUP BY customer_unique_id
),
activity AS (
    SELECT DISTINCT
        f.cohort_month,
        o.customer_unique_id,
        ((EXTRACT(YEAR FROM o.purchase_month) - EXTRACT(YEAR FROM f.cohort_month)) * 12
          + EXTRACT(MONTH FROM o.purchase_month) - EXTRACT(MONTH FROM f.cohort_month))::INT AS months_since_first
    FROM analytics.fact_orders o
    JOIN first_orders f USING (customer_unique_id)
    WHERE o.is_delivered
),
cohorts AS (
    SELECT cohort_month, COUNT(*) AS cohort_customers
    FROM first_orders
    WHERE cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY cohort_month
),
grid AS (
    SELECT c.cohort_month, c.cohort_customers, gs.months_since_first
    FROM cohorts c
    CROSS JOIN LATERAL GENERATE_SERIES(
        0,
        ((2018 - EXTRACT(YEAR FROM c.cohort_month)) * 12 + 8 - EXTRACT(MONTH FROM c.cohort_month))::INT
    ) AS gs(months_since_first)
),
active AS (
    SELECT cohort_month, months_since_first, COUNT(*) AS active_customers
    FROM activity
    GROUP BY cohort_month, months_since_first
)
SELECT
    g.cohort_month,
    g.cohort_customers,
    g.months_since_first,
    COALESCE(a.active_customers, 0)                                     AS active_customers,
    ROUND(100.0 * COALESCE(a.active_customers, 0) / g.cohort_customers, 3) AS retention_pct
FROM grid g
LEFT JOIN active a USING (cohort_month, months_since_first)
ORDER BY g.cohort_month, g.months_since_first;
