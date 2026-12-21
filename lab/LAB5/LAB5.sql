-- LAB5 — zamówienie jako dokument: część w PostgreSQL (psql albo SQLTools)
-- Wersja: 4d87384 z 2026-12-21
-- K3 Systemy baz danych, hurtownie danych i Big Data · laboratorium 5 (wykład S4)
--
-- Jak pracować: instrukcja w README.md obok. Punkty 0 i 1 na początku, punkt 3 —
-- dopiero gdy README do niego odeśle. Reszta laboratorium jest w LAB5.js (mongosh).
-- Miejsca do uzupełnienia: `-- uzupełnijcie`.

\set ON_ERROR_STOP off

-- ===========================================================================
-- 0. Sprawdzenie bazy (z LAB1)
-- ===========================================================================
-- Powinno wyjść: customers 99441, orders 99441, order_items 112650, products 32951.
-- Jeśli nie: `\i lab/LAB2/odbudowa.sql`.

SELECT 'customers' AS tabela, count(*) AS wierszy FROM customers
UNION ALL SELECT 'orders', count(*) FROM orders
UNION ALL SELECT 'order_items', count(*) FROM order_items
UNION ALL SELECT 'products', count(*) FROM products;

-- Płatności z pliku Olist do tabeli tymczasowej (zniknie z końcem sesji).
CREATE TEMP TABLE payments_raw (
    order_id             text,
    payment_sequential   integer,
    payment_type         text,
    payment_installments integer,
    payment_value        numeric(10, 2)
);
\copy payments_raw FROM PROGRAM 'gzip -dc dane/olist/order_payments.csv.gz' WITH (FORMAT csv, HEADER true)

-- ===========================================================================
-- 1. Z tabel do dokumentu
-- ===========================================================================
-- Jedno zamówienie, dwa produkty, dwie płatności. W tabelach leży tak:
SELECT o.order_id, o.order_status, c.customer_city
FROM orders o JOIN customers c USING (customer_id)
WHERE o.order_id = '723e462ce1ee50e024887c0b403130f3';

SELECT i.order_item_id, i.product_id, p.product_category_name, i.price, i.freight_value
FROM order_items i JOIN products p USING (product_id)
WHERE i.order_id = '723e462ce1ee50e024887c0b403130f3'
ORDER BY i.order_item_id;

SELECT payment_sequential, payment_type, payment_installments, payment_value
FROM payments_raw
WHERE order_id = '723e462ce1ee50e024887c0b403130f3'
ORDER BY payment_sequential;

-- Funkcje, które z wierszy robią JSON:
--   jsonb_build_object('pole', wartość, …)   jeden obiekt z jednego wiersza
--   jsonb_agg(obiekt ORDER BY …)             tablica obiektów z wielu wierszy
-- Tablica płatności tego zamówienia:
SELECT jsonb_pretty(jsonb_agg(
           jsonb_build_object('type', payment_type, 'installments', payment_installments,
                              'value', payment_value)
           ORDER BY payment_sequential)) AS payments
FROM payments_raw
WHERE order_id = '723e462ce1ee50e024887c0b403130f3';

-- ĆWICZENIE: tak samo tablica pozycji tego zamówienia. Pola: product_id, category,
-- seller_id, price, freight; kategoria pochodzi z products, więc potrzebne jest złączenie.
-- uzupełnijcie
-- Cały dokument, dla wszystkich zamówień naraz, buduje plik eksport.sql. Obejrzyjcie go,
-- potem wróćcie do README.md: dwa polecenia ładujące dane do MongoDB.

-- ===========================================================================
-- 3. Sprzedaż według kategorii — to samo pytanie w SQL (po punkcie 3a w LAB5.js)
-- ===========================================================================
-- ĆWICZENIE: suma cen (price) i liczba pozycji według kategorii, tylko zamówienia
-- o statusie 'delivered', pięć kategorii o największej sprzedaży.
-- uzupełnijcie

-- Suma cen wszystkich pozycji — do porównania w punkcie 3b w LAB5.js:
SELECT sum(price) AS suma, count(*) AS pozycji FROM order_items;
