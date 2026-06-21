CREATE DATABASE Final_Project;
UPDATE customer_info SET Gender = NULL WHERE Gender ='';
UPDATE customer_info SET Age = NULL WHERE Age ='';
ALTER TABLE customer_info MODIFY Age INT NULL;
SELECT * FROM customer_info;

CREATE TABLE transactions(
date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions_info.xlsx - TRANSACTIONS.csv"
INTO TABLE transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';
SELECT * FROM transactions;

#1 список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период,
-- средний чек за период с 01.06.2015 по 01.06.2016,
-- средняя сумма покупок за месяц,
-- количество всех операций по клиенту за период

SELECT t.Id_client,
		SUM(t.Sum_payment) / COUNT(DISTINCT t.Id_check) AS avg_check,
		SUM(t.Sum_payment) / 12 AS avg_monthly_payment,
		COUNT(DISTINCT t.Id_check) AS total_operations
FROM transactions t
WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
GROUP BY t.Id_client;


#2 информацию в разрезе месяцев:
-- средняя сумма чека в месяц;
-- среднее количество операций в месяц;
-- среднее количество клиентов, которые совершали операции;
-- долю от общего количества операций за год и долю в месяц от общей суммы операций;
-- вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

WITH Annual_Totals AS (
    SELECT 
        SUM(Sum_payment) AS annual_total_sum,
        COUNT(DISTINCT Id_check) AS annual_total_operations
    FROM transactions
    WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
),
Monthly_Totals AS (
    SELECT 
        DATE_FORMAT(date_new, '%Y-%m') AS tx_month,
        SUM(Sum_payment) AS month_total_sum,
        COUNT(DISTINCT Id_check) AS month_total_operations,
        COUNT(DISTINCT ID_client) AS month_total_clients
    FROM transactions
    WHERE date_new >= '2015-06-01' AND date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m')
),
Gender_Monthly_Totals AS (
    SELECT 
        DATE_FORMAT(t.date_new, '%Y-%m') AS tx_month,
        CASE 
            WHEN c.Gender IS NULL OR c.Gender = '' OR c.Gender = 'NA' THEN 'NA'
            ELSE c.Gender 
        END AS gender_group,
        SUM(t.Sum_payment) AS gender_month_sum,
        COUNT(DISTINCT t.Id_check) AS gender_month_operations,
        COUNT(DISTINCT t.ID_client) AS gender_month_clients
    FROM transactions t
    LEFT JOIN customer_info c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(t.date_new, '%Y-%m'), gender_group
)
SELECT g.tx_month, g.gender_group,
    ROUND(m.month_total_sum / m.month_total_operations,2) AS avg_check_monthly,
    ROUND(m.month_total_operations / m.month_total_clients,2) AS avg_operations_per_client,
    m.month_total_clients AS total_active_clients_monthly,
    ROUND((m.month_total_operations / a.annual_total_operations) * 100,2) AS pct_of_annual_operations,
    ROUND((m.month_total_sum / a.annual_total_sum) * 100,2)  AS pct_of_annual_revenue,
    ROUND((g.gender_month_clients / m.month_total_clients) * 100,2) AS pct_gender_distribution,
    ROUND((g.gender_month_sum / m.month_total_sum) * 100,2) AS pct_gender_spend_share
FROM Gender_Monthly_Totals g
JOIN Monthly_Totals m ON g.tx_month = m.tx_month
CROSS JOIN Annual_Totals a
ORDER BY g.tx_month, g.gender_group;

#3 возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации,
-- с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.
SELECT 
    CASE 
        WHEN Age IS NULL THEN 'NA'
        ELSE CONCAT(FLOOR(Age / 10) * 10, '-', (FLOOR(Age / 10) * 10) + 9)
    END AS age_group,
    SUM(t.Sum_payment) AS total_spend,
    COUNT(DISTINCT t.Id_check) AS total_operations
FROM transactions t
LEFT JOIN customer_info c ON t.ID_client = c.Id_client
WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
GROUP BY age_group
ORDER BY age_group = 'NA', CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED);

WITH quarter_age_data AS (
    SELECT 
        CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS tx_quarter,
        CASE 
            WHEN c.Age IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', (FLOOR(c.Age / 10) * 10) + 9)
        END AS age_group,
        SUM(t.Sum_payment) AS quarter_group_spend,
        COUNT(DISTINCT t.Id_check) AS quarter_group_operations
    FROM transactions t
    LEFT JOIN customer_info c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
    GROUP BY tx_quarter, age_group
)
SELECT 
    tx_quarter,
    age_group,
    ROUND(quarter_group_spend / quarter_group_operations,2) AS avg_check_quarter,
    ROUND((quarter_group_spend / SUM(quarter_group_spend) OVER(PARTITION BY tx_quarter)) * 100,2) AS pct_spend_share_in_quarter,
    ROUND((quarter_group_operations / SUM(quarter_group_operations) OVER(PARTITION BY tx_quarter)) * 100,2) AS pct_operations_share_in_quarter
FROM quarter_age_data
ORDER BY tx_quarter, age_group = 'NA', CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED);