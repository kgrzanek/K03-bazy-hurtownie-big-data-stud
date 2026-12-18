# LAB4 — model encja–związek i normalizacja na bazie sklepu

**K3 Systemy baz danych, hurtownie danych i Big Data** · laboratorium 4 (wykład S3:
model ER, zależności funkcyjne, postacie normalne, ograniczenia integralności)

Na wykładzie S3 rozłożyliśmy tabelę płaską na pięć tabel Olist. Dziś sprawdzicie,
czy **nasz własny** schemat z LAB1 jest znormalizowany — i okaże się, że jedna tabela
nie jest. Potem anomalie tabeli płaskiej na innym przykładzie niż na wykładzie, pytanie,
gdzie powinna stać cena, i na koniec tabela płatności z ograniczeniami, których
prawdziwe dane nie spełniają. Około 60 minut.

## 0. Start (5 min)

`make pobierz L=LAB4`, potem `git commit -m "pobrane LAB4" && git push`. Plik
`LAB4.sql` uruchamiacie fragmentami w **jednej** sesji (psql albo SQLTools), z głównego
katalogu repozytorium. Punkt 0 sprawdza dane z LAB1; jeśli czegoś brakuje —
`\i lab/LAB2/odbudowa.sql`.

## 1. Liczność związku z danych (10 min)

W LAB1 klucz `order_reviews` musiał być złożony — (`review_id`, `order_id`). Dwa
zapytania pokażą dlaczego: ile recenzji ma zamówienie i ile zamówień ma recenzja.
**Pytanie 1:** jaka jest liczność związku zamówienie — recenzja? Którą regułę zamiany
modelu ER na tabele (S3, slajd 8) stosuje się do takiego związku i czy `order_reviews`
ją stosuje?

## 2. Naruszenie 2NF w naszym schemacie (15 min)

Czy ocena, treść i daty recenzji zależą od **całego** klucza (`review_id`, `order_id`),
czy od jego części? Sprawdźcie zależność zapytaniem jak na wykładzie (S3, slajd 19),
rozłóżcie tabelę na `reviews` i `review_orders` i sprawdźcie, czy rozkład jest bez
straty (`EXCEPT ALL` w obie strony, S3, slajd 27). **Pytanie 2:** która postać normalna
jest złamana i dlaczego? **Pytanie 3:** czy rozkład jest bez straty — i z jakiego powodu?

## 3. Tabela płaska i anomalie — tym razem produkt (10 min)

Tabela płaska jak na wykładzie (gotowe polecenie, ok. 2 s). Na wykładzie przeprowadzał
się sprzedawca; dziś **najczęściej kupowany produkt zmienia kategorię**, a potem znikają
pozycje produktów kupionych tylko raz. Wszystko w transakcjach wycofywanych `ROLLBACK`.
**Pytanie 4:** ile wierszy zmienia przeniesienie produktu w każdej tabeli i co daje zmiana
częściowa? **Pytanie 5:** ilu produktów ubyło po usunięciu pozycji i co zniknęło razem
z nimi?

## 4. Zależność od czego? Cena (5 min)

Gdzie powinna stać cena: przy produkcie czy przy pozycji zamówienia? Dwie zależności do
sprawdzenia i ceny jednego produktu miesiąc po miesiącu. **Pytanie 6:** czy cena może stać
w `products`? Co druga zależność mówi o 3NF tabeli `order_items`?

## 5. Zrób to sam: tabela płatności z ograniczeniami (15 min)

Płatności Olist ładujecie najpierw do tabeli **pośredniej** bez ograniczeń, potem
projektujecie tabelę docelową `order_payments` z regułami dziedziny zapisanymi jako
klucze i `CHECK`, przenosicie dane — i liczycie, które wiersze łamią które reguły.
Na koniec tłumaczenia kategorii z kluczem obcym. **Pytanie 7:** przy każdej regule — złe
dane czy zła reguła (S3, slajd 33)? **Pytanie 8:** dlaczego produkty bez kategorii
przeszły przez klucz obcy?

To jest dokładnie procedura z **Etapu 1 Waszego projektu**: tabela pośrednia, tabela
z ograniczeniami, liczba odrzuconych wierszy i decyzja opisana w dokumentacji.

## 6. Sprzątanie

Punkt 6 pliku usuwa tabele ćwiczebne; `order_payments` i tłumaczenia kategorii zostają.
Potem `git add -A`, `git commit -m "LAB4"`, `git push`.

---

*Dane: Olist, Brazilian E-Commerce Public Dataset, CC BY-NC-SA 4.0 —
szczegóły w `dane/olist/ZRODLO.md`.*
