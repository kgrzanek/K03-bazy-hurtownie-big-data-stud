-- LAB4 — model encja–związek i normalizacja na bazie sklepu
-- Wersja: 4d87384 z 2026-12-21
-- K3 Systemy baz danych, hurtownie danych i Big Data · laboratorium 4 (wykład S3)
--
-- Jak pracować: instrukcja w README.md obok. Fragmenty tego pliku uruchamiacie
-- po kolei — w psql albo zaznaczając fragment w VS Code (SQLTools). Jedna sesja
-- wystarczy. Miejsca do uzupełnienia: `-- uzupełnijcie`.

\set ON_ERROR_STOP off

-- ===========================================================================
-- 0. Sprawdzenie bazy (z LAB1)
-- ===========================================================================
-- Powinno wyjść: orders 99441, order_items 112650, order_reviews 99224, products 32951.
-- Jeśli nie: `\i lab/LAB2/odbudowa.sql`.

SELECT 'orders' AS tabela, count(*) AS wierszy FROM orders
UNION ALL SELECT 'order_items', count(*) FROM order_items
UNION ALL SELECT 'order_reviews', count(*) FROM order_reviews
UNION ALL SELECT 'products', count(*) FROM products;

-- ===========================================================================
-- 1. Liczność związku z danych (wykład S3, slajdy 5–6)
-- ===========================================================================
-- Związek zamówienie — recenzja. W LAB1 klucz order_reviews musiał być złożony:
-- (review_id, order_id). Sprawdźmy, dlaczego.
-- ĆWICZENIE a: ile najwięcej recenzji ma jedno zamówienie i ile zamówień ma więcej
-- niż jedną recenzję? (GROUP BY order_id w podzapytaniu, potem max i count … FILTER)
-- uzupełnijcie

-- ĆWICZENIE b: to samo z drugiej strony — ile najwięcej zamówień ma jedna recenzja
-- (review_id) i ile recenzji dotyczy więcej niż jednego zamówienia?
-- uzupełnijcie
-- Pytanie 1: jaka jest liczność związku zamówienie — recenzja (1 — 1, 1 — N, N — N)?
-- Którą regułę zamiany modelu ER na tabele (S3, slajd 8) stosuje się do takiego
-- związku i czy tabela order_reviews ją stosuje?

-- ===========================================================================
-- 2. Naruszenie 2NF w naszym schemacie: order_reviews (S3, slajdy 18–19, 24)
-- ===========================================================================
-- Klucz order_reviews to (review_id, order_id). Czy ocena, treść i daty recenzji
-- zależą od CAŁEGO klucza, czy od jego części — samego review_id?
-- ĆWICZENIE a: sprawdźcie zależność review_id → review_score zapytaniem
-- GROUP BY … HAVING count(DISTINCT …) > 1 (wynik 0 wierszy = dane nie przeczą).
-- uzupełnijcie

-- Pozostałe kolumny recenzji naraz (coalesce: puste komentarze liczymy jako '').
SELECT count(*) AS naruszen
FROM (SELECT review_id FROM order_reviews
      GROUP BY review_id
      HAVING count(DISTINCT coalesce(review_comment_title, '')) > 1
          OR count(DISTINCT coalesce(review_comment_message, '')) > 1
          OR count(DISTINCT review_creation_date) > 1
          OR count(DISTINCT review_answer_timestamp) > 1) t;

-- Nadmiarowość: ile wierszy zajmują recenzje zapisane przy kilku zamówieniach?
SELECT count(*) AS wierszy, count(DISTINCT review_id) AS recenzji
FROM order_reviews
WHERE review_id IN (SELECT review_id FROM order_reviews GROUP BY review_id HAVING count(*) > 1);

-- ĆWICZENIE b: rozkład. Dwie tabele: reviews (jedna recenzja — jeden wiersz: review_id
-- i wszystkie kolumny, które od niego zależą) i review_orders (review_id, order_id —
-- sam związek N — N). SELECT DISTINCT tworzy tabele; klucz główny dodajemy osobno —
-- jeśli dane łamałyby zależność, ALTER TABLE … ADD PRIMARY KEY zakończy się błędem.
DROP TABLE IF EXISTS review_orders, reviews;
-- uzupełnijcie
SELECT 'reviews' AS tabela, count(*) AS wierszy FROM reviews
UNION ALL SELECT 'review_orders', count(*) FROM review_orders;

-- ĆWICZENIE c: czy rozkład jest bez straty (S3, slajd 27)? Złączcie obie tabele
-- i porównajcie z order_reviews przez EXCEPT ALL w obie strony.
-- uzupełnijcie

-- Rozmiar przed i po (pg_table_size — dane bez indeksów).
SELECT pg_size_pretty(pg_table_size('order_reviews')) AS order_reviews,
       pg_size_pretty(pg_table_size('reviews')) AS reviews,
       pg_size_pretty(pg_table_size('review_orders')) AS review_orders;
-- Pytanie 2: która postać normalna jest złamana w order_reviews i dlaczego?
-- Pytanie 3: czy rozkład jest bez straty? Którą kolumnę wspólną mają obie części i czym
-- jest ona w jednej z nich (S3, slajd 27: kiedy rozkład jest bez straty)?

-- ===========================================================================
-- 3. Tabela płaska i anomalie — tym razem produkt (S3, slajdy 10–16)
-- ===========================================================================
-- Tabela płaska jak na wykładzie: pięć tabel złączonych w jedną (ok. 2 s).
DROP TABLE IF EXISTS sales_flat;
CREATE TABLE sales_flat AS
SELECT i.order_id, i.order_item_id, i.shipping_limit_date, i.price, i.freight_value,
       o.order_status, o.order_purchase_timestamp, o.order_approved_at,
       o.order_delivered_carrier_date, o.order_delivered_customer_date,
       o.order_estimated_delivery_date,
       c.customer_id, c.customer_unique_id, c.customer_zip_code_prefix, c.customer_city,
       c.customer_state,
       p.product_id, p.product_category_name, p.product_name_lenght,
       p.product_description_lenght, p.product_photos_qty, p.product_weight_g,
       p.product_length_cm, p.product_height_cm, p.product_width_cm,
       s.seller_id, s.seller_zip_code_prefix, s.seller_city, s.seller_state
FROM order_items i JOIN orders o USING (order_id) JOIN customers c USING (customer_id)
     JOIN products p USING (product_id) JOIN sellers s USING (seller_id);
ALTER TABLE sales_flat ADD PRIMARY KEY (order_id, order_item_id);
SELECT count(*) AS wierszy FROM sales_flat;

-- Najczęściej kupowany produkt i jego kategoria:
SELECT product_id, product_category_name, count(*) AS pozycji
FROM sales_flat GROUP BY product_id, product_category_name
ORDER BY pozycji DESC LIMIT 1;

-- ĆWICZENIE a: anomalia aktualizacji. Sklep przenosi ten produkt do kategorii
-- 'casa_construcao'. Zmieńcie kategorię w sales_flat i w products — w transakcji,
-- potem ROLLBACK. Ile wierszy zmieniło każde polecenie?
BEGIN;
-- uzupełnijcie
ROLLBACK;

-- Zmiana tylko części wierszy — np. aplikacja poprawiła tylko zamówienia z 2018 roku:
BEGIN;
UPDATE sales_flat SET product_category_name = 'casa_construcao'
WHERE product_id = 'aca2eb7d00ea1a7b8ebd4e68314663af'
  AND order_purchase_timestamp >= '2018-01-01';
SELECT product_category_name, count(*) AS wierszy
FROM sales_flat WHERE product_id = 'aca2eb7d00ea1a7b8ebd4e68314663af'
GROUP BY product_category_name;
ROLLBACK;
-- Pytanie 4: ile wierszy zmienia przeniesienie produktu w każdej z tabel? Co pokazuje
-- zapytanie po zmianie częściowej i którą zależność funkcyjną złamała ta zmiana?

-- ĆWICZENIE b: anomalia usuwania. Ile produktów występuje w dokładnie JEDNEJ pozycji?
-- Usuńcie te pozycje z sales_flat (w transakcji) i policzcie produkty przed i po.
SELECT count(DISTINCT product_id) AS produktow_przed FROM sales_flat;
BEGIN;
-- uzupełnijcie
ROLLBACK;
-- Pytanie 5: ilu produktów ubyło i co zniknęło razem z nimi? Co stałoby się z tymi
-- produktami, gdyby usuwać pozycje z order_items, a produkty trzymać w products?

-- ===========================================================================
-- 4. Zależność od czego? Cena (S3, slajdy 18–20)
-- ===========================================================================
-- Gdzie powinna stać cena: przy produkcie czy przy pozycji zamówienia? Sprawdźmy
-- dwie zależności w sales_flat.
-- ĆWICZENIE: policzcie naruszenia product_id → price oraz (order_id, product_id) → price.
-- uzupełnijcie
-- Przykład: ten sam produkt, różne ceny w czasie.
SELECT date_trunc('month', order_purchase_timestamp)::date AS miesiac,
       min(price), max(price), count(*) AS pozycji
FROM sales_flat WHERE product_id = 'aca2eb7d00ea1a7b8ebd4e68314663af'
GROUP BY 1 ORDER BY 1;
-- Pytanie 6: czy cena może stać w tabeli products? Co wynika z drugiej zależności dla
-- 3NF tabeli order_items (wskazówka: jej klucz to (order_id, order_item_id))?

DROP TABLE sales_flat;

-- ===========================================================================
-- 5. Zrób to sam: tabela płatności z ograniczeniami (S3, slajdy 30–33)
-- ===========================================================================
-- Płatności Olist (order_payments) nie są jeszcze w bazie. Najpierw ładujemy je do
-- tabeli POŚREDNIEJ bez ograniczeń — tak jak w Etapie 1 projektu.
DROP TABLE IF EXISTS payments_staging, order_payments;
CREATE TABLE payments_staging (
    order_id             text,
    payment_sequential   integer,
    payment_type         text,
    payment_installments integer,
    payment_value        numeric(10, 2)
);
\copy payments_staging FROM PROGRAM 'gzip -dc dane/olist/order_payments.csv.gz' WITH (FORMAT csv, HEADER true)
SELECT count(*) AS wierszy, count(DISTINCT order_id) AS zamowien FROM payments_staging;

-- ĆWICZENIE a: tabela docelowa order_payments. Reguły dziedziny:
--   - płatność należy do istniejącego zamówienia; numer płatności w zamówieniu
--     (payment_sequential) wskazuje jedną płatność tego zamówienia;
--   - rodzaj płatności: credit_card, boleto, voucher, debit_card;
--   - liczba rat co najmniej 1;
--   - kwota większa od zera.
-- Zapiszcie je jako ograniczenia: klucz główny, klucz obcy, trzy CHECK.
-- uzupełnijcie

-- Przeniesienie wszystkiego naraz — co się stanie?
INSERT INTO order_payments SELECT * FROM payments_staging;
SELECT count(*) AS zaladowanych FROM order_payments;

-- ĆWICZENIE b: które wiersze łamią które reguły? Jedno zapytanie na tabeli pośredniej,
-- po jednej kolumnie na regułę (count(*) FILTER (WHERE …)).
-- uzupełnijcie
-- Obejrzyjcie te wiersze:
SELECT * FROM payments_staging
WHERE payment_type NOT IN ('credit_card', 'boleto', 'voucher', 'debit_card')
   OR payment_installments < 1 OR payment_value <= 0
ORDER BY payment_type, payment_value;

-- Pytanie 7: przy każdej regule zdecydujcie: złe dane czy zła reguła (S3, slajd 33)?

-- ĆWICZENIE c: wasza decyzja. Wzorcowa: bon (voucher) na 0,00 to prawdopodobnie
-- prawdziwa płatność (np. bon wykorzystany w całości) — reguła kwoty jest za ostra,
-- zmieniamy ją na >= 0; rodzaj „not_defined” i 0 rat przy karcie to złe dane —
-- odrzucamy te wiersze. Zmieńcie ograniczenie i przenieście poprawne wiersze.
-- uzupełnijcie
SELECT (SELECT count(*) FROM payments_staging) AS w_pliku,
       (SELECT count(*) FROM order_payments) AS zaladowanych,
       (SELECT count(*) FROM payments_staging) - (SELECT count(*) FROM order_payments)
           AS odrzuconych;
DROP TABLE payments_staging;

-- ĆWICZENIE d: tłumaczenia kategorii. Tabela product_category_name_translation
-- (S3, slajd 25) i klucz obcy products.product_category_name → tłumaczenia.
DROP TABLE IF EXISTS product_category_name_translation CASCADE;
CREATE TABLE product_category_name_translation (
    product_category_name         text PRIMARY KEY,
    product_category_name_english text NOT NULL
);
\copy product_category_name_translation FROM PROGRAM 'gzip -dc dane/olist/product_category_name_translation.csv.gz' WITH (FORMAT csv, HEADER true)
ALTER TABLE products ADD FOREIGN KEY (product_category_name)
    REFERENCES product_category_name_translation;
-- Klucz obcy nie powstał. Znajdźcie kategorie z products, których nie ma w tłumaczeniach
-- (i ile produktów ma każda).
-- uzupełnijcie
-- Tu winne są dane tłumaczeń (brak dwóch wierszy), nie reguła: dopisujemy je
-- (tłumaczenia nasze, nie z Olist) i zakładamy klucz obcy jeszcze raz.
INSERT INTO product_category_name_translation VALUES
    ('pc_gamer', 'pc_gamer'),
    ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers');
ALTER TABLE products ADD FOREIGN KEY (product_category_name)
    REFERENCES product_category_name_translation;
-- Pytanie 8: produkty bez kategorii (NULL) przeszły przez klucz obcy. Dlaczego? Ilu ich
-- jest? Gdyby reguła brzmiała „każdy produkt ma kategorię”, jakie ograniczenie dodać?
SELECT count(*) AS bez_kategorii FROM products WHERE product_category_name IS NULL;

-- ===========================================================================
-- 6. Sprzątanie
-- ===========================================================================
-- Tabele reviews i review_orders były ćwiczeniem — usuwamy. Zostają order_payments
-- i product_category_name_translation (przydadzą się w następnych laboratoriach).
DROP TABLE review_orders, reviews;
