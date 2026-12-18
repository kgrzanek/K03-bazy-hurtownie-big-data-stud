-- LAB3 — transakcje w dwóch sesjach naraz: izolacja, blokady, zakleszczenie
-- Wersja: 5d4a7d1 z 2026-12-09
-- K3 Systemy baz danych, hurtownie danych i Big Data · laboratorium 3 (temat L3)
--
-- Jak pracować: instrukcja w README.md obok (tam też przebiegi w czasie).
-- Ten plik NIE jest do uruchomienia w całości. Pracujecie w DWÓCH terminalach
-- z psql (S1 i S2) i przepisujecie albo wklejacie polecenia po kolei:
--   [S1] — polecenie dla terminala S1,  [S2] — dla terminala S2.
-- Kolejność kroków (t1, t2, …) jest ważna — to ona tworzy anomalię.
-- Miejsca do uzupełnienia: `-- uzupełnijcie`.

-- ===========================================================================
-- 0. Start
-- ===========================================================================
-- [S1]  \i lab/LAB3/przygotowanie.sql
-- [S1]  \i lab/LAB3/sesja.sql
-- [S2]  \i lab/LAB3/sesja.sql
-- Zapiszcie pid obu sesji — przydadzą się w punkcie 3b.

-- ===========================================================================
-- 1. Raport dwa razy: niepowtarzalny odczyt (wykład S2, slajd 30)
-- ===========================================================================
-- S1 przygotowuje raport z dwóch zapytań; w międzyczasie S2 zmienia status
-- jednego zamówienia (wysłane → dostarczone).

-- a) READ COMMITTED (domyślny)
-- t1 [S1]
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';
-- t2 [S2]  (bez BEGIN: pojedyncze polecenie jest osobną, od razu zatwierdzoną transakcją)
UPDATE orders SET order_status = 'delivered' WHERE order_id = :'zamowienie';
-- t3 [S1]
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';
COMMIT;
-- [S2] przywrócenie stanu
UPDATE orders SET order_status = 'shipped' WHERE order_id = :'zamowienie';

-- b) REPEATABLE READ — ten sam przebieg
-- t1 [S1]
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';
-- t2 [S2]
UPDATE orders SET order_status = 'delivered' WHERE order_id = :'zamowienie';
-- t3 [S1]
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';
COMMIT;
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';
-- [S2] przywrócenie stanu
UPDATE orders SET order_status = 'shipped' WHERE order_id = :'zamowienie';
-- Pytanie 1: ile wysłanych zamówień pokazały oba zapytania S1 przy każdym poziomie?
-- Pytanie 2: S1 robi raport „ile wysłanych, ile dostarczonych, razem”. Który poziom
-- wybrać i dlaczego?

-- ===========================================================================
-- 2. Dwie sprzedaże tego samego produktu
-- ===========================================================================
-- a) Utracona aktualizacja (S2, slajd 31): aplikacja czyta stan, odejmuje 1
--    u siebie i zapisuje wynik. Dwie sprzedaże produktu A naraz; oczekiwane: 3 sztuki.
-- [S1]
UPDATE magazyn SET sztuk = 5;
-- t1 [S1]
BEGIN;
SELECT sztuk FROM magazyn WHERE product_id = :'a';
-- t2 [S2]
BEGIN;
SELECT sztuk FROM magazyn WHERE product_id = :'a';
-- t3 [S1]  (5 − 1 policzone „w aplikacji”)
UPDATE magazyn SET sztuk = 4 WHERE product_id = :'a';
-- t4 [S2]  (5 − 1 policzone „w aplikacji”) — obserwujcie, co się dzieje w terminalu S2
UPDATE magazyn SET sztuk = 4 WHERE product_id = :'a';
-- t5 [S1]
COMMIT;
-- t6 [S2]
COMMIT;
SELECT sztuk FROM magazyn WHERE product_id = :'a';
-- Pytanie 3: ile sztuk zostało? Dlaczego S2 w t4 nie odpowiadała od razu i na co czekała?

-- b) Poprawka 1: niech odejmuje BAZA, nie aplikacja. Napiszcie jedno polecenie
--    UPDATE, które zmniejsza stan produktu A o 1, bez czytania go wcześniej.
-- [S1]
UPDATE magazyn SET sztuk = 5;
-- t1 [S1]  BEGIN; potem wasze polecenie
BEGIN;
-- uzupełnijcie
-- t2 [S2]  BEGIN; to samo polecenie — S2 będzie czekać
-- t3 [S1]  kto na kogo czeka? (pg_blocking_pids — numery sesji, które blokują daną sesję)
SELECT pid, state, wait_event_type, wait_event, pg_blocking_pids(pid) AS blokowana_przez
FROM pg_stat_activity
WHERE datname = 'olist' AND pid <> pg_backend_pid();
-- t4 [S1]
COMMIT;
-- t5 [S2]
COMMIT;
SELECT sztuk FROM magazyn WHERE product_id = :'a';
-- Pytanie 4: co pokazało pg_stat_activity dla S2? Ile sztuk zostało i dlaczego tym
-- razem poprawnie, choć S2 też czekała?

-- c) Poprawka 2: aplikacja musi najpierw przeczytać (np. sprawdzić coś więcej niż
--    stan). Wtedy czyta Z BLOKADĄ: SELECT … FOR UPDATE blokuje odczytany wiersz
--    do końca transakcji. Napiszcie ten odczyt.
-- [S1]
UPDATE magazyn SET sztuk = 5;
-- t1 [S1]
BEGIN;
-- uzupełnijcie
-- t2 [S2]  BEGIN; ten sam odczyt z FOR UPDATE — czeka
-- t3 [S1]  zapis tego, co przeczytaliście, minus 1; potem COMMIT
UPDATE magazyn SET sztuk = 4 WHERE product_id = :'a';
COMMIT;
-- t4 [S2]  ile przeczytała? Zapiszcie tę liczbę minus 1 i COMMIT
-- Pytanie 5: ile sztuk przeczytała S2 w t4 i ile zostało na końcu?

-- d) Ostatnia sztuka. Zostaje 1 sztuka produktu A, dwóch klientów kupuje naraz.
--    Napiszcie UPDATE, który zmniejsza stan o 1 TYLKO, gdy coś jeszcze zostało.
-- [S1]
UPDATE magazyn SET sztuk = 1 WHERE product_id = :'a';
-- t1 [S1]  BEGIN; wasze polecenie
BEGIN;
-- uzupełnijcie
-- t2 [S2]  BEGIN; to samo polecenie — czeka
-- t3 [S1]
COMMIT;
-- t4 [S2]  co odpowiedziała baza (UPDATE 1 czy UPDATE 0)? COMMIT
-- [S1]  a bez warunku na sztuk > 0, gdy już 0?
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'a';
-- Pytanie 6: kto kupił ostatnią sztukę, a kto nie — i po czym aplikacja S2 to pozna?
-- Co robi ostatnie polecenie i który mechanizm z LAB1 je zatrzymał?

-- ===========================================================================
-- 3. Przekos zapisu: dyżur (wykład S2, slajdy 32–36)
-- ===========================================================================
-- a) REPEATABLE READ — anomalia z wykładu, teraz waszymi rękami.
-- [S1]
UPDATE dyzur SET na_dyzurze = true;
-- t1 [S1]
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) FROM dyzur WHERE na_dyzurze;
-- t2 [S2]
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) FROM dyzur WHERE na_dyzurze;
-- t3 [S1]  (dwie osoby na dyżurze — Ala może zejść)
UPDATE dyzur SET na_dyzurze = false WHERE pracownik = 'Ala';
-- t4 [S2]  (dwie osoby na dyżurze — Bartek może zejść)
UPDATE dyzur SET na_dyzurze = false WHERE pracownik = 'Bartek';
-- t5 [S1]
COMMIT;
-- t6 [S2]
COMMIT;
TABLE dyzur;

-- b) SERIALIZABLE — ten sam przebieg; zamieńcie poziom w obu BEGIN.
--    Gdy S2 dostanie błąd 40001: ROLLBACK i ponowienie od BEGIN (policzcie znowu).
-- Pytanie 7: w którym kroku S2 dostała błąd? Co pokazało ponowione liczenie i czy
-- Bartek zszedł z dyżuru?

-- c) Blokada zamiast SERIALIZABLE (wykład S2, slajd 36: „nie mierzyliśmy jej” — teraz
--    zmierzycie). Poziom READ COMMITTED. Zamiast count(*) czytamy WIERSZE osób na
--    dyżurze z blokadą (FOR UPDATE nie działa z count(*) — sprawdźcie).
-- [S1]
UPDATE dyzur SET na_dyzurze = true;
-- t1 [S1]
BEGIN;
-- uzupełnijcie
-- t2 [S2]  BEGIN; ten sam odczyt — czeka
-- t3 [S1]  dwie osoby — Ala schodzi
UPDATE dyzur SET na_dyzurze = false WHERE pracownik = 'Ala';
COMMIT;
-- t4 [S2]  ile osób na dyżurze zobaczyła S2? Jeśli jedna — Bartek nie schodzi: COMMIT
TABLE dyzur;
-- [S1]  sprawdzenie: FOR UPDATE z count(*)
SELECT count(*) FROM dyzur WHERE na_dyzurze FOR UPDATE;
-- Pytanie 8: dlaczego tym razem S2 zobaczyła jedną osobę, choć poziom to READ COMMITTED,
-- przy którym w wykładzie anomalia zachodziła? Co jest lepsze dla aplikacji:
-- SERIALIZABLE z ponawianiem czy FOR UPDATE?

-- ===========================================================================
-- 4. Zakleszczenie
-- ===========================================================================
-- Dwie transakcje sprzedają po sztuce produktów A i B, ale w odwrotnej kolejności.
-- a)
-- [S1]
UPDATE magazyn SET sztuk = 5;
-- t1 [S1]
BEGIN;
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'a';
-- t2 [S2]
BEGIN;
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'b';
-- t3 [S1]  — czeka (B ma zablokowane S2)
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'b';
-- t4 [S2]  — odczekajcie chwilę po t3, potem:
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'a';
-- t5  która sesja dostała błąd, a która poszła dalej? W tej z błędem: ROLLBACK;
--     w drugiej: COMMIT. Potem:
TABLE magazyn;
-- Pytanie 9: jaki kod błędu i po jakim czasie? Ile sztuk A i B zostało i czy to się
-- zgadza z tym, co zatwierdzono?

-- b) Poprawka: obie transakcje blokują wiersze w TEJ SAMEJ kolejności (najpierw A,
--    potem B). Przebieg z S1 jak w a); napiszcie dwa polecenia S2 w tej kolejności.
-- [S1]
UPDATE magazyn SET sztuk = 5;
-- t1 [S1]
BEGIN;
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'a';
-- t2 [S2]  BEGIN; pierwsze z dwóch poleceń — czeka
-- uzupełnijcie
-- t3 [S1]
UPDATE magazyn SET sztuk = sztuk - 1 WHERE product_id = :'b';
COMMIT;
-- t4 [S2]  pierwsze polecenie się wykonało; drugie polecenie, COMMIT
TABLE magazyn;
-- Pytanie 10: dlaczego przy tej samej kolejności zakleszczenie jest niemożliwe?

-- ===========================================================================
-- 5. Sprzątanie
-- ===========================================================================
-- [S1]
DROP TABLE magazyn, dyzur;
SELECT count(*) AS wyslanych FROM orders WHERE order_status = 'shipped';  -- ma być 1107
