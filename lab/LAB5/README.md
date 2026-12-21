# LAB5 — zamówienie jako dokument

**K3 Systemy baz danych, hurtownie danych i Big Data** · laboratorium 5 (temat L4:
baza dokumentowa, agregacje, osadzanie i referencje)

W PostgreSQL jedno zamówienie leży w kilku tabelach: `orders`, `customers`, `order_items`,
`products` i płatności. Żeby je pokazać na ekranie, trzeba je za każdym razem złożyć
złączeniami. Baza dokumentowa zapisuje je **w jednym kawałku**. Dziś przeniesiecie te same
zamówienia do MongoDB i sprawdzicie, co się przez to upraszcza, a co psuje. 90 minut.

Cztery pojęcia na start:

- **dokument** — obiekt z nazwanymi polami, jak w JSON; wartością pola może być też tablica
  albo następny obiekt;
- **kolekcja** — zbiór dokumentów, odpowiednik tabeli; dokumenty jednej kolekcji nie muszą
  mieć tych samych pól;
- **osadzanie** (ang. *embedding*) — dane powiązane leżą wewnątrz dokumentu: pozycje
  zamówienia w zamówieniu;
- **referencja** — dokument trzyma tylko identyfikator, a dane leżą w innej kolekcji, jak
  przy kluczu obcym. MongoDB nie sprawdza jednak, czy wskazany dokument istnieje.

Pracujecie na dwóch plikach: `LAB5.sql` (w `psql`) i `LAB5.js` (w `mongosh`, konsoli MongoDB).
Otwórzcie dwa terminale obok siebie, jak w LAB3.

## 0. Start (10 min)

1. `make pobierz L=LAB5`, potem `git commit -m "pobrane LAB5" && git push`.
2. `make mongo` — uruchamia serwer MongoDB; za pierwszym razem pobiera obraz (ok. 840 MB
   po rozpakowaniu), więc zróbcie to **od razu**.
3. Drugi terminal: `psql` i punkt 0 z `LAB5.sql`. Jeśli brakuje danych z LAB1:
   `\i lab/LAB2/odbudowa.sql`. LAB4 nie jest potrzebne.

## 1. Z tabel do dokumentu (15 min)

Punkt 1 w `LAB5.sql`: jedno zamówienie w tabelach, potem jego płatności jako tablica JSON
i ćwiczenie — tak samo pozycje. Obejrzyjcie `eksport.sql`, który składa całe dokumenty.

Załadujcie wszystkie zamówienia i produkty do MongoDB. Polecenia wpisujecie w zwykłym
terminalu (nie w `psql`), w głównym katalogu repozytorium: `psql` wypisuje dokumenty,
a `mongoimport` od razu je zapisuje.

```bash
psql -qAt -f lab/LAB5/eksport.sql \
  | docker compose exec -T mongo mongoimport --db olist --collection orders --drop

psql -qAt -c "SELECT jsonb_strip_nulls(jsonb_build_object('_id', product_id, 'category', product_category_name)) FROM products" \
  | docker compose exec -T mongo mongoimport --db olist --collection products --drop
```

Potem `make mongosh` i punkt 1 w `LAB5.js`. **Polecenia wklejajcie po jednym:** z kilku
wklejonych naraz `mongosh` pokaże wynik tylko ostatniego. Gdyby coś się popsuło w danych,
powtórzcie pierwsze polecenie: `--drop` usuwa kolekcję i ładuje ją od nowa.

**Pytanie 1:** z ilu wierszy i z ilu tabel powstał dokument, który zwraca `findOne`? Które
jego dane powtórzą się w innych dokumentach?

## 2. Odczyt (15 min)

Warunki, pola zagnieżdżone, tablice i indeks. **Pytanie 2:** dwa warunki na tablicy
`items` z `$elemMatch` i bez niego — skąd różnica? **Pytanie 3:** ile dokumentów przejrzał
serwer przed założeniem indeksu, a ile po? Które doświadczenie z LAB2 powtórzyliście?

## 3. Agregacje (15 min)

Potok etapów: wynik jednego jest wejściem następnego. Odpowiedniki z SQL:

| MongoDB | SQL |
|---|---|
| `$match` | `WHERE` (a po `$group` — `HAVING`) |
| `$unwind` | złączenie z tabelą pozycji: jeden wiersz na element tablicy |
| `$group` | `GROUP BY` z funkcjami agregującymi |
| `$sort`, `$limit` | `ORDER BY`, `LIMIT` |
| `$lookup` | `LEFT JOIN` (w punkcie 4) |

Sprzedaż według kategorii liczycie dwa razy: w `LAB5.js` i w `LAB5.sql` (punkt 3).
**Pytanie 4:** dlaczego suma cen rośnie, gdy rozwiniemy dwie tablice naraz? Czy w SQL
groziłoby nam to samo? **Pytanie 5:** skąd w sumach cyfry na dalszych miejscach po
przecinku i jakiego typu użyć dla pieniędzy?

## 4. Osadzanie czy referencja (15 min)

Te same dane w dwóch układach: kategoria **osadzona** w każdej pozycji (`orders`) albo
**wskazana** przez `product_id` (`orders_ref` i `products`). Dwie próby: zmiana kategorii
produktu i raport o sprzedaży. **Pytanie 6:** ile dokumentów zmienia przeniesienie produktu
w każdym układzie i co zostaje po awarii w połowie? **Pytanie 7:** ile razy wolniejszy jest
raport z referencją i kiedy mimo to ją wybrać? Gdzie powinna stać cena?

Czasy na Waszym Codespace będą inne niż u sąsiada. Porównujcie, ile razy, nie milisekundy.

## 5. Schemat, którego nie ma (10 min)

Wstawicie dwa błędne zamówienia: z ceną zapisaną jako napis `"49,90"` i z literówką w nazwie
pola. Potem **walidator**: reguły, które serwer sprawdza przy każdym zapisie, i te same dwa
zamówienia jeszcze raz. **Pytanie 8:** co było groźniejsze — że błędne zamówienie weszło,
czy że suma nie zgłosiła błędu? Kto pilnuje schematu, gdy walidatora nie ma?

## 6. Zrób to sam: osadzić czy wskazać (10 min)

Projektujecie bazę sklepu w MongoDB. Przy każdym przypadku zdecydujcie: osadzić czy
wskazać. Najpierw policzcie długość tablic (dwa ćwiczenia w `LAB5.js`), potem odpowiedzcie.

1. **Recenzje w zamówieniu.** Zamówienie ma najwyżej 3 recenzje, ale jedna recenzja może
   dotyczyć kilku zamówień, też najwyżej 3 (LAB4, punkt 1).
2. **Wszystkie zamówienia klienta w dokumencie klienta.**
3. **Wszystkie sprzedane pozycje w dokumencie sprzedawcy.** Jeden dokument MongoDB może mieć
   najwyżej 16 MB.

**Pytanie 9:** trzy decyzje, każda z jednym zdaniem uzasadnienia. Pomogą trzy pytania: co
czytamy razem? co się zmienia i w ilu miejscach? jak długo rośnie tablica?

## Przed wyjściem

Punkt 7 w `LAB5.js` usuwa kolekcję ćwiczebną. Odpowiedzi dopiszcie w plikach jako
komentarze, potem `git add -A`, `git commit -m "LAB5"`, `git push`.

---

*Dane: Olist, Brazilian E-Commerce Public Dataset, CC BY-NC-SA 4.0 —
szczegóły w `dane/olist/ZRODLO.md`.*
