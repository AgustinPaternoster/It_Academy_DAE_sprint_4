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