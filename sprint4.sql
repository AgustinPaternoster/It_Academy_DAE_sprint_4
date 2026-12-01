-- *************
-- ** NIVEL I **
-- *************

-- Ejercicio 1
SELECT * 
FROM `sprint3-analytics-agustinp.sprint3_silver.companies_clean` AS c
INNER JOIN `sprint3-analytics-agustinp.sprint3_silver.transactions_clean` AS t
ON c.company_id = t.business_id
WHERE c.country = 'Germany' AND DATE(t.timestamp) = '2022-03-12'

