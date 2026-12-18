-- LAB3 — ustawienia jednej sesji. W KAŻDYM z dwóch terminali, po starcie psql:
-- Wersja: 5d4a7d1 z 2026-12-09
--   terminal 1:  psql -v sesja=S1    potem  \i lab/LAB3/sesja.sql
--   terminal 2:  psql -v sesja=S2    potem  \i lab/LAB3/sesja.sql
-- (najpierw w S1 \i lab/LAB3/przygotowanie.sql — tabela magazyn musi istnieć)

-- Znak zachęty pokazuje nazwę sesji i stan transakcji: „*” — w transakcji,
-- „!” — transakcja przerwana błędem (zostaje tylko ROLLBACK).
\set PROMPT1 :sesja ' %/%x%# '

-- Zmienne psql: :'a', :'b' — identyfikatory produktów A i B; :'zamowienie' — jedno
-- zamówienie o statusie shipped. W poleceniach piszemy :'a' zamiast długiego identyfikatora.
SELECT min(product_id) AS a, max(product_id) AS b FROM magazyn \gset
SELECT min(order_id) AS zamowienie FROM orders WHERE order_status = 'shipped' \gset
SELECT pg_backend_pid() AS pid \gset

\echo sesja :sesja — numer procesu serwera (pid) :pid
\echo produkt A :a
\echo produkt B :b
\echo zamówienie :zamowienie
