-- *************
-- ** NIVEL I **
-- *************

-- Ejercicio 1
SELECT * 
FROM `sprint3-analytics-agustinp.sprint3_silver.companies_clean` AS c
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
ON c.company_id = t.business_id
WHERE c.country = 'Germany' AND DATE(t.timestamp) = '2022-03-12'

-- Ejercico 2
CREATE OR REPLACE TABLE `sprint3-analytics-agustinp.sprint3_silver.transactions_recent` AS
SELECT * EXCEPT(`timestamp`),
TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL CAST((RAND() * 50) AS INT64) DAY) AS `timestamp`
FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t;

CREATE OR REPLACE TABLE `sprint3-analytics-agustinp.sprint3_gold.fact_transactions_optimized` 
PARTITION BY DATE(`timestamp`)
CLUSTER BY business_id
OPTIONS(
  require_partition_filter= true
)
AS
SELECT *
FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_recent`;


-- Ejercicio 3
SELECT *
FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_recent` AS t
WHERE DATE(t.timestamp) >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)


-- ejercicio 4

CREATE OR REPLACE MATERIALIZED VIEW `sprint3-analytics-agustinp.sprint3_gold.mv_daily_sales` AS
SELECT DATE(t.timestamp) AS date, SUM(t.amount) AS total_sales
FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
WHERE t.declined = 0
GROUP BY DATE(t.timestamp)



-- **************
-- ** NIVEL II **
-- **************

-- Ejercicio 1

WITH VIP_Stats AS(
SELECT 
  u.user_id,
  SUM(t.amount) AS total_sales, 
  COUNT(t.transaction_id)  AS total_transactions,  
  ROUND(AVG(t.amount),2) AS avg_sale,
  MAX(t.amount) AS max_sale,
FROM `sprint3-analytics-agustinp.sprint3_silver.users_combined` AS u
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
USING(user_id)
WHERE t.declined = 0
GROUP BY u.user_id
HAVING total_sales > 500),
users_combined AS (
  SELECT *
  FROM `sprint3-analytics-agustinp.sprint3_silver.users_combined`
)
SELECT u.user_id, CONCAT(u.name, ' ', u.surname) AS full_name, u.email, v.total_transactions, v.avg_sale , v.max_sale, ROUND(v.total_sales,2) AS total_sales
FROM VIP_Stats AS v
INNER JOIN users_combined AS u
USING(user_id)
ORDER BY total_sales DESC


-- Ejercicio 2
WITH sales_details AS (
  SELECT
    s.date,
    ROUND(s.total_sales, 2) AS current_day_sales,
    ROUND(LAG(s.total_sales) OVER (ORDER BY s.date ASC), 2) AS previous_day_sale
  FROM `sprint3-analytics-agustinp.sprint3_gold.mv_daily_sales` AS s
)
SELECT
  *,
  ROUND((SAFE_DIVIDE(current_day_sales, previous_day_sale) - 1) * 100, 2) AS percent_sales_variations
FROM sales_details
ORDER BY date DESC;


-- Ejercicio 3

SELECT
  date, round(total_sales, 2) as total_sales, 
  ROUND(
    CAST(
      SUM(s.total_sales) OVER (
        PARTITION BY EXTRACT(YEAR FROM s.date)
        ORDER BY s.date ASC
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
      ) AS NUMERIC
    ),
    2
  ) AS ytd_sales
FROM `sprint3-analytics-agustinp.sprint3_gold.mv_daily_sales` AS s
ORDER BY s.date DESC;



-- Ejercicio 4
WITH user_transactions AS (
 SELECT 
  t.user_id , 
  t.amount,
  t.timestamp,
  ROW_NUMBER() OVER (PARTITION BY t.user_id ORDER BY t.timestamp ASC ) AS row_number
FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
FROM t.declined = 0
QUALIFY ROW_NUMBER() OVER (PARTITION BY t.user_id ORDER BY DATE(t.timestamp) ASC ) < 4)
SELECT 
  u.user_id, 
  CONCAT(u.name, ' ', u.surname) AS full_name, 
  u.email, 
  ROUND(AVG(t.amount),2) AS avg_amount,
  MAX(IF(t.row_number =3,   t.amount, NULL)) AS third_purchase_amount,
  MAX(IF(t.row_number =3,   DATE(t.timestamp), NULL)) AS third_purchase_date
FROM user_transactions AS t
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.users_combined` AS u
USING (user_id)
GROUP BY u.user_id, full_name, email
HAVING COUNT(*) = 3




-- ***************
-- ** NIVEL III **
-- ***************

-- Ejercicion 1

CREATE OR REPLACE TABLE `sprint3-analytics-agustinp.sprint3_gold.dim_transactions_flat` AS
WITH product_ids AS (
  SELECT * EXCEPT(product_ids) 
  FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
  CROSS JOIN UNNEST(t.product_ids) AS product_id
  WHERE t.declined = 0)
SELECT i.transaction_id, i.timestamp, i.amount AS total_ticket, i.product_id AS product_sku, p.name AS product_name, p.price AS product_price
FROM product_ids AS i
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.products_clean` AS p
USING (product_id)

-- Ejercicio 2

SELECT 
  t.product_sku , 
  t.product_name, COUNT(*) AS total_sales,
  RANK() OVER (ORDER BY COUNT(*) DESC) AS rank_sales,
FROM `sprint3-analytics-agustinp.sprint3_gold.dim_transactions_flat` AS t
GROUP BY t.product_sku, t.product_name
QUALIFY rank_sales < 6

-- Ejercicio 3

CREATE FUNCTION sprint3_gold.calculate_tax(amount FLOAT64 , tax_rate_percentaje FLOAT64)
RETURNS FLOAT64
AS (
  amount * ((tax_rate_percentaje / 100) + 1)
)

CREATE OR REPLACE TABLE `sprint3-analytics-agustinp.sprint3_gold.dim_transactions_flat` AS
WITH product_ids AS (
  SELECT * EXCEPT(product_ids) 
  FROM `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
  CROSS JOIN UNNEST(t.product_ids) AS product_id
  WHERE t.declined = 0)
SELECT i.transaction_id, i.timestamp, i.amount AS total_ticket, i.product_id AS product_sku, p.name AS product_name, p.price AS product_price , 
  sprint3_gold.calculate_tax(p.price, 21) AS product_price_tax_inc
FROM product_ids AS i
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.products_clean` AS p
USING (product_id)

