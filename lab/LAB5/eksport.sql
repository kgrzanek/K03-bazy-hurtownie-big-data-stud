-- LAB5: wszystkie zamówienia jako dokumenty JSON, jeden dokument w wierszu wyjścia.
-- Wersja: 4d87384 z 2026-12-21
-- Wynik idzie potokiem prosto do MongoDB (polecenie w README.md, punkt 1):
--   psql -qAt -f lab/LAB5/eksport.sql | docker compose exec -T mongo mongoimport …
-- Płatności bierzemy z pliku Olist, nie z tabeli order_payments: nie każdy ma ją z LAB4.

\set ON_ERROR_STOP on

CREATE TEMP TABLE payments_raw (
    order_id             text,
    payment_sequential   integer,
    payment_type         text,
    payment_installments integer,
    payment_value        numeric(10, 2)
);
\copy payments_raw FROM PROGRAM 'gzip -dc dane/olist/order_payments.csv.gz' WITH (FORMAT csv, HEADER true)

WITH items AS (
    SELECT i.order_id,
           jsonb_agg(jsonb_build_object(
               'product_id', i.product_id, 'category', p.product_category_name,
               'seller_id', i.seller_id, 'price', i.price, 'freight', i.freight_value)
               ORDER BY i.order_item_id) AS list
    FROM order_items i JOIN products p USING (product_id)
    GROUP BY i.order_id
), payments AS (
    SELECT order_id,
           jsonb_agg(jsonb_build_object(
               'type', payment_type, 'installments', payment_installments,
               'value', payment_value) ORDER BY payment_sequential) AS list
    FROM payments_raw
    GROUP BY order_id
)
SELECT jsonb_strip_nulls(jsonb_build_object(  -- pole bez wartości (NULL) znika z dokumentu
    '_id', o.order_id,
    'status', o.order_status,
    -- zapis daty, który mongoimport zamienia na typ Date
    'purchased', jsonb_build_object(
        '$date', to_char(o.order_purchase_timestamp, 'YYYY-MM-DD"T"HH24:MI:SS"Z"')),
    'customer', jsonb_build_object(
        'person_id', c.customer_unique_id, 'city', c.customer_city, 'state', c.customer_state),
    'items', coalesce(items.list, '[]'),
    'payments', coalesce(payments.list, '[]')))
FROM orders o
JOIN customers c USING (customer_id)
LEFT JOIN items USING (order_id)
LEFT JOIN payments USING (order_id);
