use customers_final;
UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE Customers MODIFY Age INT NULL;

select * from customers;

CREATE TABLE Transactions(
date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3),
Sum_payment DECIMAL(10,3));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS_final.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE "secure_file_priv";

#Используя данные таблиц customer_info.xlsx (информация о клиентах) и transactions_info.xlsx (информация о транзакциях за период с 01.06.2015 по 01.06.2016), нужно вывести:
#список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, средний чек за период с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период;информацию в разрезе месяцев:

 USE customers_final;

-- 1. Список лояльных клиентов (активны все 12 месяцев) и их общие метрики
SELECT 
    t.ID_client,
    COUNT(t.Id_check) AS total_operations,
    AVG(t.Sum_payment) AS avg_check,
    SUM(t.Sum_payment) / 12 AS avg_monthly_spend,
    COUNT(DISTINCT DATE_FORMAT(t.date_new, '%Y-%m')) AS active_months
FROM transactions t
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY t.ID_client
HAVING active_months = 12;

-- 2. Детализация по месяцам для этих же клиентов
SELECT 
    t.ID_client,
    DATE_FORMAT(t.date_new, '%Y-%m') AS month,
    COUNT(t.Id_check) AS monthly_operations,
    AVG(t.Sum_payment) AS monthly_avg_check,
    SUM(t.Sum_payment) AS monthly_total_sum
FROM transactions t
JOIN (
    -- Подзапрос выбирает только тех, кто совершал покупки каждый месяц
    SELECT ID_client
    FROM transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12
) AS loyal ON t.ID_client = loyal.ID_client
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY t.ID_client, month
ORDER BY t.ID_client, month;

#средняя сумма чека в месяц;
SELECT 
    ID_client,
    SUM(Sum_payment) / 12 AS avg_monthly_revenue -- Вся сумма за год / 12 месяцев
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client;

# среднее количество операций в месяц;

SELECT 
    ID_client,
    -- Считаем общее кол-во операций и делим на 12 месяцев периода
    COUNT(Id_check) / 12 AS avg_operations_per_month,
    -- Для точности: считаем общее кол-во операций
    COUNT(Id_check) AS total_operations_year
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client
-- Оставляем только тех, кто был активен весь год (как в вашем ТЗ)
HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12;

#среднее количество клиентов, которые совершали операции;

SELECT 
    AVG(monthly_client_count) AS avg_clients
FROM (
    -- Сначала считаем уникальных клиентов для каждого месяца
    SELECT 
        DATE_FORMAT(date_new, '%Y-%m') AS month,
        COUNT(DISTINCT ID_client) AS monthly_client_count
    FROM transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY month
) AS monthly_stats;

#долю от общего количества операций за год и долю в месяц от общей суммы операций;

SELECT 
    DATE_FORMAT(t.date_new, '%Y-%m') AS month,
    
    -- 1. Доля операций месяца от общего количества за год
    COUNT(t.Id_check) AS monthly_ops,
    (COUNT(t.Id_check) / (SELECT COUNT(*) FROM transactions 
                          WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01')) * 100 AS share_of_total_ops_pct,
    
    -- 2. Доля суммы операций месяца от общей суммы за год
    SUM(t.Sum_payment) AS monthly_revenue,
    (SUM(t.Sum_payment) / (SELECT SUM(Sum_payment) FROM transactions 
                           WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01')) * 100 AS share_of_total_revenue_pct

FROM transactions t
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY month
ORDER BY month;

#вывести % соотношение M/F/NA в каждом месяце с их долей затрат;

SELECT 
    DATE_FORMAT(t.date_new, '%Y-%m') AS month_label,
    c.Gender,
    
    -- 1. % соотношение по полу (количество клиентов)
    COUNT(DISTINCT t.ID_client) AS client_count,
    -- Используем MAX(), чтобы MySQL не жаловался на отсутствие в GROUP BY
    (COUNT(DISTINCT t.ID_client) / MAX(monthly_totals.total_clients_in_month)) * 100 AS gender_client_pct,

    -- 2. Доля затрат по полу
    SUM(t.Sum_payment) AS gender_total_spend,
    -- Используем MAX(), так как сумма месяца константна для этого JOIN
    (SUM(t.Sum_payment) / MAX(monthly_totals.total_spend_in_month)) * 100 AS gender_spend_pct

FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
JOIN (
    -- Считаем общие итоги месяца один раз
    SELECT 
        DATE_FORMAT(t2.date_new, '%Y-%m') AS m_label,
        COUNT(DISTINCT t2.ID_client) AS total_clients_in_month,
        SUM(t2.Sum_payment) AS total_spend_in_month
    FROM transactions t2
    WHERE t2.date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY m_label
) AS monthly_totals ON DATE_FORMAT(t.date_new, '%Y-%m') = monthly_totals.m_label

WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY month_label, c.Gender
ORDER BY month_label, c.Gender;

#возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.


WITH age_groups AS (
    -- 1. Категоризируем клиентов по возрасту
    SELECT 
        c.Id_client,
        CASE 
            WHEN c.Age IS NULL OR c.Age = 0 THEN 'NA'
            WHEN c.Age BETWEEN 1 AND 10 THEN '0-10'
            WHEN c.Age BETWEEN 11 AND 20 THEN '11-20'
            WHEN c.Age BETWEEN 21 AND 30 THEN '21-30'
            WHEN c.Age BETWEEN 31 AND 40 THEN '31-40'
            WHEN c.Age BETWEEN 41 AND 50 THEN '41-50'
            WHEN c.Age BETWEEN 51 AND 60 THEN '51-60'
            WHEN c.Age BETWEEN 61 AND 70 THEN '61-70'
            WHEN c.Age BETWEEN 71 AND 80 THEN '71-80'
            ELSE '80+' 
        END AS age_category,
        t.Sum_payment,
        t.Id_check,
        t.date_new,
        -- Определяем квартал
        QUARTER(t.date_new) AS qrt,
        YEAR(t.date_new) AS yr
    FROM customers c
    JOIN transactions t ON c.Id_client = t.ID_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
totals AS (
    -- 2. Считаем общие итоги для расчета %
    SELECT 
        SUM(Sum_payment) AS grand_total_sum,
        COUNT(Id_check) AS grand_total_ops
    FROM age_groups
)
-- 3. Финальный вывод со статистикой
SELECT 
    ag.age_category,
    CONCAT(ag.yr, '-Q', ag.qrt) AS quarter,
    
    -- Параметры за период внутри группы и квартала
    SUM(ag.Sum_payment) AS total_sum,
    COUNT(ag.Id_check) AS total_operations,
    
    -- Средние показатели
    AVG(ag.Sum_payment) AS avg_check,
    
    -- Процентные доли от общих итогов периода
    (SUM(ag.Sum_payment) / (SELECT grand_total_sum FROM totals)) * 100 AS pct_of_total_sum,
    (COUNT(ag.Id_check) / (SELECT grand_total_ops FROM totals)) * 100 AS pct_of_total_ops

FROM age_groups ag
GROUP BY ag.age_category, ag.yr, ag.qrt
ORDER BY ag.age_category, ag.yr, ag.qrt;






