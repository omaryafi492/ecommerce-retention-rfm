-- Question: Which three categories led revenue in each full quarter?
WITH quarterly AS (
    SELECT
        d.year,
        d.quarter,
        p.category_name,
        SUM(i.price) AS revenue
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o ON o.order_id = i.order_id
    JOIN analytics.dim_date d    ON d.date_key = o.purchase_date
    JOIN analytics.dim_product p ON p.product_id = i.product_id
    WHERE o.is_delivered
      AND o.purchase_date BETWEEN DATE '2017-01-01' AND DATE '2018-06-30'
    GROUP BY d.year, d.quarter, p.category_name
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY year, quarter ORDER BY revenue DESC, category_name) AS category_rank,
        100.0 * revenue / SUM(revenue) OVER (PARTITION BY year, quarter)                   AS pct_of_quarter
    FROM quarterly
)
SELECT
    year || '-Q' || quarter     AS quarter,
    category_rank,
    category_name,
    ROUND(revenue, 2)           AS revenue,
    ROUND(pct_of_quarter, 2)    AS pct_of_quarter_revenue
FROM ranked
WHERE category_rank <= 3
ORDER BY year, quarter, category_rank;
