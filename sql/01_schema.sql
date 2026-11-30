-- Структура таблиц и загрузка данных (PostgreSQL)

CREATE TABLE accounts (
    account           TEXT PRIMARY KEY,
    sector            TEXT,
    year_established  INT,
    revenue           NUMERIC,
    employees         INT,
    office_location   TEXT,
    subsidiary_of     TEXT
);

CREATE TABLE products (
    product      TEXT PRIMARY KEY,
    series       TEXT,
    sales_price  NUMERIC
);

CREATE TABLE sales_teams (
    sales_agent      TEXT PRIMARY KEY,
    manager          TEXT,
    regional_office  TEXT
);

CREATE TABLE sales_pipeline (
    opportunity_id  TEXT PRIMARY KEY,
    sales_agent     TEXT,
    product         TEXT,
    account         TEXT,
    deal_stage      TEXT,     -- Prospecting / Engaging / Won / Lost
    engage_date     DATE,
    close_date      DATE,
    close_value     NUMERIC
);

-- Загрузка CSV через psql:
-- \copy accounts       FROM 'data/accounts.csv'       CSV HEADER
-- \copy products       FROM 'data/products.csv'       CSV HEADER
-- \copy sales_teams    FROM 'data/sales_teams.csv'    CSV HEADER
-- \copy sales_pipeline FROM 'data/sales_pipeline.csv' CSV HEADER
