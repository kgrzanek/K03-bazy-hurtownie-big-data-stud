-- LAB6: sześć plików Olist jako tabele źródłowe w schemacie src hurtowni DuckDB.
-- Wersja: 55f2ede z 2026-12-21
-- Uruchamiacie w konsoli DuckDB (make duckdb):  .read lab/LAB6/zrodlo.sql
-- Można uruchomić ponownie: zastępuje tylko tabele src.

CREATE SCHEMA IF NOT EXISTS src;

CREATE OR REPLACE TABLE src.customers   AS FROM read_csv('dane/olist/customers.csv.gz');
CREATE OR REPLACE TABLE src.sellers     AS FROM read_csv('dane/olist/sellers.csv.gz');
CREATE OR REPLACE TABLE src.products    AS FROM read_csv('dane/olist/products.csv.gz');
CREATE OR REPLACE TABLE src.orders      AS FROM read_csv('dane/olist/orders.csv.gz');
-- kwoty jako DECIMAL, bo sam z siebie DuckDB odczytałby je z pliku jako DOUBLE
CREATE OR REPLACE TABLE src.order_items AS FROM read_csv('dane/olist/order_items.csv.gz',
    types = {'price': 'DECIMAL(10, 2)', 'freight_value': 'DECIMAL(10, 2)'});
CREATE OR REPLACE TABLE src.order_payments AS FROM read_csv('dane/olist/order_payments.csv.gz',
    types = {'payment_value': 'DECIMAL(10, 2)'});

SELECT table_name AS tabela, estimated_size AS wierszy
FROM duckdb_tables() WHERE schema_name = 'src' ORDER BY tabela;
