-- Question: On average, what share of a cohort is active again N months after its first order?
-- Weighted by cohort size, using only cohorts that can be observed for N months.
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
    SELECT
        cohort_month,
        COUNT(*) AS cohort_customers,
        ((2018 - EXTRACT(YEAR FROM cohort_month)) * 12 + 8 - EXTRACT(MONTH FROM cohort_month))::INT AS observable_months
    FROM first_orders
    WHERE cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY cohort_month
),
offsets AS (
    SELECT GENERATE_SERIES(1, 12) AS months_since_first
),
active AS (
    SELECT cohort_month, months_since_first, COUNT(*) AS active_customers
    FROM activity
    GROUP BY cohort_month, months_since_first
),
cells AS (
    SELECT
        o.months_since_first,
        c.cohort_month,
        c.cohort_customers,
        COALESCE(a.active_customers, 0) AS active_customers
    FROM offsets o
    JOIN cohorts c ON c.observable_months >= o.months_since_first
    LEFT JOIN active a ON a.cohort_month = c.cohort_month AND a.months_since_first = o.months_since_first
)
SELECT
    months_since_first,
    COUNT(*)                                                       AS cohorts_observed,
    SUM(cohort_customers)::BIGINT                                  AS customers_observed,
    SUM(active_customers)::BIGINT                                  AS active_customers,
    ROUND(100.0 * SUM(active_customers) / SUM(cohort_customers), 3) AS weighted_retention_pct
FROM cells
GROUP BY months_since_first
ORDER BY months_since_first;
