-- CRM Sales Pipeline Analysis — основные запросы (PostgreSQL)


-- 1. Проверка данных: пропуски по этапам сделки и продукты, которых нет в справочнике
SELECT
    deal_stage,
    COUNT(*)                       AS deals,
    COUNT(*) - COUNT(account)      AS null_account,
    COUNT(*) - COUNT(engage_date)  AS null_engage_date,
    COUNT(*) - COUNT(close_date)   AS null_close_date
FROM sales_pipeline
GROUP BY deal_stage
ORDER BY deals DESC;

SELECT DISTINCT sp.product
FROM sales_pipeline sp
LEFT JOIN products p ON p.product = sp.product
WHERE p.product IS NULL;


-- 2. Очищенное представление: сделки + справочники
--    (названия продуктов сравниваем без пробелов, чтобы связать все сделки со справочником)
CREATE OR REPLACE VIEW v_pipeline AS
SELECT
    sp.opportunity_id,
    sp.sales_agent,
    COALESCE(p.product, sp.product) AS product,
    p.series,
    sp.account,
    sp.deal_stage,
    sp.engage_date,
    sp.close_date,
    sp.close_value,
    st.manager,
    st.regional_office
FROM sales_pipeline sp
LEFT JOIN products    p  ON REPLACE(p.product, ' ', '') = REPLACE(sp.product, ' ', '')
LEFT JOIN sales_teams st ON st.sales_agent = sp.sales_agent;


-- 3. Ключевые KPI
SELECT
    SUM(close_value) FILTER (WHERE deal_stage = 'Won')                          AS total_revenue,
    COUNT(*)         FILTER (WHERE deal_stage = 'Won')                          AS won_deals,
    COUNT(*)         FILTER (WHERE deal_stage = 'Lost')                         AS lost_deals,
    ROUND(100.0 * COUNT(*) FILTER (WHERE deal_stage = 'Won')
          / COUNT(*) FILTER (WHERE deal_stage IN ('Won', 'Lost')), 1)           AS win_rate_pct,
    ROUND(AVG(close_value) FILTER (WHERE deal_stage = 'Won'), 0)                AS avg_deal_value,
    COUNT(*)         FILTER (WHERE deal_stage IN ('Prospecting', 'Engaging'))   AS active_opportunities
FROM v_pipeline;


-- 4. Выручка по месяцам и прирост к прошлому месяцу
WITH monthly AS (
    SELECT DATE_TRUNC('month', close_date)::date AS month,
           SUM(close_value)                      AS revenue
    FROM v_pipeline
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


-- 5. Продукты: выручка, доля и win rate
SELECT
    product,
    series,
    SUM(close_value) FILTER (WHERE deal_stage = 'Won')                          AS revenue,
    ROUND(100.0 * SUM(close_value) FILTER (WHERE deal_stage = 'Won')
          / SUM(SUM(close_value) FILTER (WHERE deal_stage = 'Won')) OVER (), 1) AS revenue_share_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE deal_stage = 'Won')
          / COUNT(*) FILTER (WHERE deal_stage IN ('Won', 'Lost')), 1)           AS win_rate_pct
FROM v_pipeline
GROUP BY product, series
ORDER BY revenue DESC;


-- 6. Менеджеры: рейтинг по выручке в целом и внутри регионального офиса
WITH agents AS (
    SELECT
        sales_agent,
        regional_office,
        SUM(close_value) FILTER (WHERE deal_stage = 'Won')                AS revenue,
        ROUND(100.0 * COUNT(*) FILTER (WHERE deal_stage = 'Won')
              / COUNT(*) FILTER (WHERE deal_stage IN ('Won', 'Lost')), 1) AS win_rate_pct
    FROM v_pipeline
    GROUP BY sales_agent, regional_office
)
SELECT
    sales_agent,
    regional_office,
    revenue,
    win_rate_pct,
    RANK() OVER (ORDER BY revenue DESC)                              AS rank_overall,
    RANK() OVER (PARTITION BY regional_office ORDER BY revenue DESC) AS rank_in_office
FROM agents
ORDER BY revenue DESC;


-- 7. Клиенты: ТОП-10 по выручке и накопленная доля (Парето)
WITH clients AS (
    SELECT account, SUM(close_value) AS revenue
    FROM v_pipeline
    WHERE deal_stage = 'Won'
    GROUP BY account
)
SELECT
    account,
    revenue,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 1)                    AS share_pct,
    ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC, account)
          / SUM(revenue) OVER (), 1)                                    AS cumulative_share_pct
FROM clients
ORDER BY revenue DESC
LIMIT 10;
