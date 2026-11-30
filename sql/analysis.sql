-- 1. Проверка данных

-- сколько сделок на каждом этапе и где не заполнен клиент
SELECT
    deal_stage,
    COUNT(*) AS deals,
    COUNT(*) - COUNT(account) AS no_account
FROM sales_pipeline
GROUP BY deal_stage;

-- дубликаты сделок
SELECT opportunity_id, COUNT(*)
FROM sales_pipeline
GROUP BY opportunity_id
HAVING COUNT(*) > 1;

-- продукты в сделках, которых нет в справочнике products
SELECT DISTINCT sp.product
FROM sales_pipeline sp
LEFT JOIN products p ON sp.product = p.product
WHERE p.product IS NULL;

-- исправляю название продукта (в справочнике GTX Pro с пробелом)
UPDATE sales_pipeline
SET product = 'GTX Pro'
WHERE product = 'GTXPro';


-- 2. KPI

SELECT
    SUM(CASE WHEN deal_stage = 'Won' THEN close_value END) AS revenue,
    COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) AS won_deals,
    COUNT(CASE WHEN deal_stage = 'Lost' THEN 1 END) AS lost_deals,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0
        / COUNT(CASE WHEN deal_stage IN ('Won', 'Lost') THEN 1 END), 1) AS win_rate,
    ROUND(AVG(CASE WHEN deal_stage = 'Won' THEN close_value END)) AS avg_deal,
    COUNT(CASE WHEN deal_stage IN ('Prospecting', 'Engaging') THEN 1 END) AS active_deals
FROM sales_pipeline;


-- 3. Выручка по месяцам и изменение к прошлому месяцу

WITH monthly AS (
    SELECT DATE_TRUNC('month', close_date)::date AS month,
           SUM(close_value)                      AS revenue
    FROM sales_pipeline
    WHERE deal_stage = 'Won'
    GROUP BY 1
)
SELECT
    month,
    revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
          / LAG(revenue) OVER (ORDER BY month), 1) AS mom_growth_pct
FROM monthly
ORDER BY month;


-- 4. Продукты: выручка и win rate

SELECT
    p.series,
    sp.product,
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value END) AS revenue,
    ROUND(COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) * 100.0
        / COUNT(CASE WHEN sp.deal_stage IN ('Won', 'Lost') THEN 1 END), 1) AS win_rate
FROM sales_pipeline sp
JOIN products p ON sp.product = p.product
GROUP BY p.series, sp.product
ORDER BY revenue DESC;


-- 5. Региональные офисы

SELECT
    st.regional_office,
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value END) AS revenue,
    ROUND(COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) * 100.0
        / COUNT(CASE WHEN sp.deal_stage IN ('Won', 'Lost') THEN 1 END), 1) AS win_rate
FROM sales_pipeline sp
JOIN sales_teams st ON sp.sales_agent = st.sales_agent
GROUP BY st.regional_office
ORDER BY revenue DESC;


-- 6. Топ-10 менеджеров по выручке

SELECT
    sp.sales_agent,
    st.regional_office,
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value END) AS revenue,
    COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) AS won_deals,
    ROUND(COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) * 100.0
        / COUNT(CASE WHEN sp.deal_stage IN ('Won', 'Lost') THEN 1 END), 1) AS win_rate
FROM sales_pipeline sp
JOIN sales_teams st ON sp.sales_agent = st.sales_agent
GROUP BY sp.sales_agent, st.regional_office
ORDER BY revenue DESC
LIMIT 10;


-- 7. Топ-10 клиентов и их доля в выручке

SELECT
    account,
    SUM(close_value) AS revenue,
    ROUND(SUM(close_value) * 100.0
        / (SELECT SUM(close_value) FROM sales_pipeline WHERE deal_stage = 'Won'), 1) AS share
FROM sales_pipeline
WHERE deal_stage = 'Won'
GROUP BY account
ORDER BY revenue DESC
LIMIT 10;
