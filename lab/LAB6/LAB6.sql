-- LAB6 — gwiazda dla sklepu: model wymiarowy w DuckDB
-- Wersja: 55f2ede z 2026-12-21
-- K3 Systemy baz danych, hurtownie danych i Big Data · laboratorium 6 (wykład S5)
--
-- Jak pracować: instrukcja w README.md obok, decyzje zapisujecie w MODEL.md.
-- `make duckdb` w terminalu, potem fragmenty tego pliku po kolei. Tabele źródłowe mają
-- przedrostek src., tabele hurtowni nie mają żadnego.
-- Miejsca do uzupełnienia: `-- uzupełnijcie`.

-- ===========================================================================
-- 0. Tabele źródłowe
-- ===========================================================================
-- Powinno wyjść: customers 99441, order_items 112650, order_payments 103886,
-- orders 99441, products 32951, sellers 3095.
.read lab/LAB6/zrodlo.sql

-- ===========================================================================
-- 1. Na papierze: ziarnistość (MODEL.md)
-- ===========================================================================
-- Kandydaci na „jeden wiersz tabeli faktów”: jedno zamówienie albo jedna pozycja
-- zamówienia. Pytanie P1 dotyczy kategorii produktu.
-- ĆWICZENIE: ile zamówień ma produkty z więcej niż jednej kategorii? (złączenie
-- src.order_items z src.products, GROUP BY order_id, HAVING count(DISTINCT …) > 1)
-- uzupełnijcie
-- Pytanie 1: jaką kategorię miałby wiersz takiego zamówienia, gdyby faktem było całe
-- zamówienie? Zapiszcie w MODEL.md ziarnistość, wymiary, miary i macierz pytań.

-- ===========================================================================
-- 2. Wymiary
-- ===========================================================================
-- Wzór: wymiar produktu. product_key to klucz zastępczy z sekwencji, product_id — klucz
-- naturalny ze źródła. Brak kategorii (NULL) zapisujemy słowami, żeby było go widać
-- w raportach.
CREATE SEQUENCE seq_product;
CREATE TABLE dim_product (
    product_key INTEGER PRIMARY KEY,
    product_id  VARCHAR NOT NULL UNIQUE,
    category    VARCHAR NOT NULL,
    weight_g    INTEGER
);
INSERT INTO dim_product
SELECT nextval('seq_product'), product_id,
       coalesce(product_category_name, 'brak kategorii'), product_weight_g
FROM src.products;

-- ĆWICZENIE a: tak samo wymiar sprzedawcy dim_seller: seller_key, seller_id, city, state.
-- uzupełnijcie

-- Wymiar klienta. W Olist customer_id jest nowy przy każdym zamówieniu, a osobę wskazuje
-- customer_unique_id (u nas person_id). Miasto jest więc miastem z chwili zamówienia.
CREATE SEQUENCE seq_customer;
CREATE TABLE dim_customer (
    customer_key INTEGER PRIMARY KEY,
    customer_id  VARCHAR NOT NULL UNIQUE,
    person_id    VARCHAR NOT NULL,
    city         VARCHAR NOT NULL,
    state        VARCHAR NOT NULL
);
INSERT INTO dim_customer
SELECT nextval('seq_customer'), customer_id, customer_unique_id, customer_city,
       customer_state
FROM src.customers;

-- Osoby, które zamawiały z więcej niż jednego miasta:
SELECT count(*) AS osob
FROM (SELECT person_id FROM dim_customer
      GROUP BY person_id HAVING count(DISTINCT (city, state)) > 1) t;
-- Pytanie 2: gdyby wymiar miał jeden wiersz na osobę, co stałoby się z jej dawną sprzedażą
-- w raporcie według miast po nadpisaniu miasta (typ 1)? Co zmienia typ 2 (nowy wiersz)?

-- Wymiar daty: jeden wiersz na każdy dzień kalendarza, wygenerowany, nie wzięty ze
-- źródła. Kluczem jest liczba RRRRMMDD, np. 20171124.
CREATE TABLE dim_date (
    date_key   INTEGER PRIMARY KEY,
    date       DATE NOT NULL UNIQUE,
    year       INTEGER NOT NULL,
    quarter    INTEGER NOT NULL,
    month      INTEGER NOT NULL,
    weekday    INTEGER NOT NULL,      -- 1 = poniedziałek, 7 = niedziela
    is_weekend BOOLEAN NOT NULL
);
-- ĆWICZENIE b: uzupełnijcie wymiar daty. range(…) daje kolejne dni; pierwsze dwie kolumny
-- są gotowe. Potrzebne funkcje: year(d), quarter(d), month(d), isodow(d).
INSERT INTO dim_date
SELECT CAST(strftime(d, '%Y%m%d') AS INTEGER), CAST(d AS DATE),
-- uzupełnijcie
FROM range(DATE '2016-01-01', DATE '2019-01-01', INTERVAL 1 DAY) t(d);

-- Dni bez żadnego sprzedanego produktu od stycznia 2017 do sierpnia 2018:
SELECT date, weekday
FROM dim_date
WHERE date BETWEEN '2017-01-01' AND '2018-08-31'
  AND date NOT IN (SELECT CAST(order_purchase_timestamp AS DATE)
                   FROM src.orders JOIN src.order_items USING (order_id))
ORDER BY date;
-- Pytanie 3: czego nie dałoby się policzyć, gdyby wymiar daty zawierał tylko dni ze źródła?

-- ===========================================================================
-- 3. Tabela faktów
-- ===========================================================================
-- Ziarnistość: jeden wiersz to jedna pozycja zamówienia. Numer zamówienia i pozycji
-- wskazują, z którego wiersza źródła pochodzi fakt; status nie ma własnych atrybutów,
-- więc zostaje w faktach.
-- ĆWICZENIE a: dopiszcie klucze obce do czterech wymiarów i dwie miary: price i freight,
-- obie DECIMAL(10, 2) NOT NULL. Klucz obcy: `nazwa INTEGER NOT NULL REFERENCES tabela`.
CREATE TABLE fact_sales (
-- uzupełnijcie
    order_id      VARCHAR NOT NULL,
    order_item_id INTEGER NOT NULL,
    order_status  VARCHAR NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

-- ĆWICZENIE b: ładowanie. Wiersz źródła niesie klucze naturalne; klucze zastępcze dają
-- złączenia z wymiarami: customer_id, product_id, seller_id i data zakupu
-- (dim_date.date = CAST(order_purchase_timestamp AS DATE)). INSERT INTO … BY NAME dopasowuje
-- kolumny po nazwach, więc freight_value i order_status muszą dostać nazwy z fact_sales.
-- uzupełnijcie

-- Kontrola: liczba wierszy i suma muszą być takie same jak w źródle.
SELECT 'src.order_items' AS tabela, count(*) AS wierszy, sum(price) AS suma FROM src.order_items
UNION ALL
SELECT 'fact_sales', count(*), sum(price) FROM fact_sales;

-- Zamówienia, których nie ma w faktach:
SELECT order_status, count(*) AS zamowien
FROM src.orders
WHERE order_id NOT IN (SELECT order_id FROM fact_sales)
GROUP BY order_status ORDER BY zamowien DESC;
-- Pytanie 4: dlaczego ich nie ma i czy to błąd ładowania?

-- ===========================================================================
-- 4. Pytania sklepu do gwiazdy
-- ===========================================================================
-- P1 (gotowe): kategorie o największej sprzedaży w IV kwartale 2017 wśród klientów ze stanu
-- São Paulo (SP).
SELECT p.category, sum(f.price) AS sprzedaz, count(*) AS pozycji
FROM fact_sales f
JOIN dim_date     d USING (date_key)
JOIN dim_product  p USING (product_key)
JOIN dim_customer c USING (customer_key)
WHERE d.year = 2017 AND d.quarter = 4 AND c.state = 'SP'
GROUP BY p.category ORDER BY sprzedaz DESC LIMIT 3;

-- To samo na tabelach źródłowych:
SELECT p.product_category_name, sum(i.price) AS sprzedaz, count(*) AS pozycji
FROM src.order_items i
JOIN src.orders    o USING (order_id)
JOIN src.products  p USING (product_id)
JOIN src.customers c USING (customer_id)
WHERE o.order_purchase_timestamp >= '2017-10-01' AND o.order_purchase_timestamp < '2018-01-01'
  AND c.customer_state = 'SP'
GROUP BY p.product_category_name ORDER BY sprzedaz DESC LIMIT 3;
-- Pytanie 5: ile złączeń ma każde z zapytań? Po czym łączy się tabele w pierwszym, a po
-- czym w drugim? Co zyskuje osoba pisząca raporty?

-- Dni o największej sprzedaży:
SELECT d.date, d.weekday, sum(f.price) AS sprzedaz
FROM fact_sales f JOIN dim_date d USING (date_key)
GROUP BY ALL ORDER BY sprzedaz DESC LIMIT 2;

-- ĆWICZENIE a (P2): średnia sprzedaż NA DZIEŃ w weekendy i w dni robocze, od 1.01.2017 do
-- 31.08.2018. Dni bez sprzedaży też są dniami: zacznijcie od dim_date i LEFT JOIN.
-- uzupełnijcie

-- ĆWICZENIE b (P3): sprzedaż i średni koszt dostawy pozycji, gdy klient i sprzedawca są
-- z tego samego stanu i gdy są z różnych.
-- uzupełnijcie

-- ĆWICZENIE c (P4): średnia wartość ZAMÓWIENIA (same ceny, bez dostawy). Wiersz faktów to
-- pozycja, więc avg(price) odpowiada na inne pytanie. Policzcie obie liczby obok siebie.
-- uzupełnijcie

-- ===========================================================================
-- 5. Zrób to sam: płatności
-- ===========================================================================
-- P5: ile klienci płacą kartą, a ile innymi sposobami? Kuszące rozwiązanie: dołączyć
-- płatności do faktów sprzedaży. Sprawdźcie, co dzieje się z sumą sprzedaży:
SELECT count(*) AS wierszy, sum(f.price) AS sprzedaz
FROM fact_sales f JOIN src.order_payments p USING (order_id);
-- Pytanie 6: skąd dodatkowe wiersze (LAB5, pytanie 4)? Jaką ziarnistość ma płatność?

-- ĆWICZENIE a: osobna tabela faktów fact_payments: date_key, customer_key, payment_type,
-- installments, amount, order_id, payment_no; klucz główny (order_id, payment_no).
-- Kolumny źródła: payment_type, payment_installments, payment_value, payment_sequential.
-- uzupełnijcie

-- ĆWICZENIE b (P5): kwota i liczba płatności według rodzaju.
-- uzupełnijcie

-- Obie tabele faktów w jednym raporcie: każdą sumuje się OSOBNO do kwartału, a dopiero
-- gotowe sumy łączy się po wspólnym wymiarze.
WITH sales AS (
    SELECT d.year, d.quarter, sum(f.price + f.freight) AS sprzedaz_z_dostawa
    FROM fact_sales f JOIN dim_date d USING (date_key) GROUP BY ALL
), payments AS (
    SELECT d.year, d.quarter, sum(f.amount) AS platnosci
    FROM fact_payments f JOIN dim_date d USING (date_key) GROUP BY ALL
)
SELECT *, platnosci - sprzedaz_z_dostawa AS roznica
FROM sales FULL JOIN payments USING (year, quarter)
ORDER BY year, quarter;
-- Pytanie 7: dlaczego fact_payments nie ma klucza do dim_product? Skąd może się brać różnica
-- między płatnościami a sprzedażą?
SELECT sum(amount) AS platnosci_za_zamowienia_bez_pozycji, count(DISTINCT order_id) AS zamowien
FROM fact_payments WHERE order_id NOT IN (SELECT order_id FROM fact_sales);
