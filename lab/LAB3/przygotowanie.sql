-- LAB3 — przygotowanie: dwie małe tabele do ćwiczeń ze współbieżnością.
-- Wersja: 5d4a7d1 z 2026-12-09
-- Uruchamiacie RAZ, w jednej sesji (S1), z głównego katalogu repozytorium:
--   \i lab/LAB3/przygotowanie.sql
-- Można uruchomić ponownie — kasuje i tworzy tabele od nowa.

\set ON_ERROR_STOP on

DROP TABLE IF EXISTS magazyn, dyzur;

-- Stan magazynu dwóch najczęściej kupowanych produktów Olist (produkt A i B), po 5 sztuk.
CREATE TABLE magazyn (
    product_id text PRIMARY KEY REFERENCES products,
    sztuk      integer NOT NULL CHECK (sztuk >= 0)
);
INSERT INTO magazyn
SELECT product_id, 5 FROM order_items
GROUP BY product_id ORDER BY count(*) DESC, product_id LIMIT 2;

-- Dyżur obsługi klienta z wykładu S2 (slajdy 32–36): reguła „co najmniej jedna osoba na dyżurze”.
CREATE TABLE dyzur (
    pracownik  text PRIMARY KEY,
    na_dyzurze boolean NOT NULL
);
INSERT INTO dyzur VALUES ('Ala', true), ('Bartek', true);

TABLE magazyn;
TABLE dyzur;

\set ON_ERROR_STOP off
