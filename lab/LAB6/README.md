# LAB6 — gwiazda dla sklepu

**K3 Systemy baz danych, hurtownie danych i Big Data** · laboratorium 6 (temat L5:
model wymiarowy hurtowni danych)

Baza sklepu z LAB1 jest dobra do przyjmowania zamówień, ale każdy raport wymaga w niej innego
zestawu złączeń. **Hurtownia danych** to osobna baza, ułożona pod pytania o sprzedaż. Dziś
zaprojektujecie jej najczęstszy układ, **schemat gwiazdy** (ang. *star schema*): w środku
tabela faktów, wokół niej tabele wymiarów. Potem zbudujecie go w DuckDB i zadacie mu pięć
pytań sklepu. 90 minut. Te same kroki czekają Was w Etapie 2 projektu, na Waszych danych.

| pojęcie | znaczenie |
|---|---|
| **fakt** (ang. *fact*) | jedno zdarzenie, które mierzymy, np. sprzedaż jednej pozycji |
| **miara** (ang. *measure*) | liczba opisująca fakt, np. cena; sumuje się ją, uśrednia albo zlicza |
| **wymiar** (ang. *dimension*) | okoliczności faktu: kto, co, gdzie, kiedy; po jego kolumnach grupuje się i filtruje |
| **ziarnistość** (ang. *grain*) | odpowiedź na pytanie „co dokładnie opisuje jeden wiersz tabeli faktów?” |
| **klucz naturalny** | identyfikator ze źródła, np. `product_id` |
| **klucz zastępczy** (ang. *surrogate key*) | liczba nadana wierszowi wymiaru w hurtowni, np. `product_key` |

## Pięć pytań sklepu

- **P1.** Które kategorie sprzedają się najlepiej w danym kwartale i stanie?
- **P2.** Czy w weekend sprzedajemy na dzień mniej niż w dni robocze?
- **P3.** Ile kosztuje dostawa, gdy klient i sprzedawca są z tego samego stanu, a ile, gdy
  z różnych?
- **P4.** Jaka jest średnia wartość zamówienia?
- **P5.** Ile klienci płacą kartą, a ile innymi sposobami?

## 0. Start (10 min)

1. `make pobierz L=LAB6`, potem `git commit -m "pobrane LAB6" && git push`.
2. `make duckdb` — konsola DuckDB. DuckDB nie jest serwerem: to program, który trzyma całą
   bazę w jednym pliku, tu `lab/LAB6/hurtownia.duckdb`. Plik może otworzyć naraz tylko **jedna**
   konsola. Wyjście: `.quit`.
3. Punkt 0 w `LAB6.sql`: sześć plików Olist jako tabele źródłowe. PostgreSQL ani wcześniejsze
   laboratoria nie są potrzebne.

Gdy coś pójdzie źle, najszybciej zacząć od nowa: `.quit`, `rm lab/LAB6/hurtownia.duckdb`,
`make duckdb` i wkleić plik od punktu 0. Całość liczy się kilka sekund.

## 1. Na papierze (20 min)

Uzupełnijcie `MODEL.md`, zanim napiszecie jakikolwiek `CREATE TABLE`:

1. **Ziarnistość** jednym zdaniem. Kandydaci: jedno zamówienie albo jedna pozycja zamówienia.
   Rozstrzyga zapytanie z punktu 1 w `LAB6.sql`.
2. **Wymiary:** kto, co, od kogo, kiedy. Dla każdego kolumny i tabela źródłowa.
3. **Miary:** co się sumuje? W Olist jedna pozycja to jedna sztuka, więc cena pozycji jest
   zarazem kwotą sprzedaży.
4. **Macierz pytań:** które pytanie korzysta z których wymiarów i miar. Na jedno z pięciu ten
   model nie odpowie. Na które?

**Pytanie 1:** jaką kategorię miałby wiersz zamówienia z kilkoma kategoriami, gdyby faktem
było całe zamówienie?

## 2. Wymiary (15 min)

Wymiar produktu jest wzorem, wymiar sprzedawcy piszecie sami, w wymiarze daty uzupełniacie
kolumny. **Pytanie 2:** osoba przeprowadza się do innego miasta. Są dwa sposoby zapisu (ang.
*slowly changing dimension*, SCD): **typ 1** nadpisuje miasto, **typ 2** dodaje nowy wiersz
i zachowuje stary. Co każdy z nich zrobi z dawną sprzedażą w raporcie według miast?
**Pytanie 3:** po co w wymiarze daty dni, w których nic nie sprzedano?

## 3. Tabela faktów (15 min)

Klucze obce do wymiarów, dwie miary i ładowanie: złączenia zamieniają klucze naturalne na
zastępcze. Kontrola po ładowaniu jest obowiązkowa: ta sama liczba wierszy i ta sama suma co
w źródle. **Pytanie 4:** których zamówień nie ma w faktach i czy to błąd ładowania?

## 4. Pytania do gwiazdy (15 min)

P1 jest gotowe w dwóch wersjach: na gwieździe i na tabelach źródłowych. P2–P4 piszecie sami.
**Pytanie 5:** ile złączeń ma każda wersja P1, po czym łączy tabele i co zyskuje osoba
pisząca raporty?

## 5. Zrób to sam: płatności (15 min)

Zostało P5. Dołączenie płatności do faktów sprzedaży psuje sumę. **Pytanie 6:** skąd dodatkowe
wiersze i jaką ziarnistość ma płatność? Zbudujcie dla płatności osobną tabelę faktów,
odpowiedzcie na P5 i obejrzyjcie raport, który łączy obie tabele faktów. **Pytanie 7:** dlaczego
płatności nie mają wymiaru produktu i skąd różnica między płatnościami a sprzedażą?

## Przed wyjściem

Odpowiedzi dopiszcie na końcu `MODEL.md`. Potem `.quit`, `git add -A`, `git commit -m "LAB6"`,
`git push`. Pliku hurtowni git nie zapisuje (`lab/LAB6/.gitignore`): to wynik programu, który
zawsze da się odtworzyć.

---

*Dane: Olist, Brazilian E-Commerce Public Dataset, CC BY-NC-SA 4.0 —
szczegóły w `dane/olist/ZRODLO.md`.*
