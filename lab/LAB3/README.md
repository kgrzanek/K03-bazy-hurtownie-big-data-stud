# LAB3 — transakcje w dwóch sesjach naraz

**K3 Systemy baz danych, hurtownie danych i Big Data** · laboratorium 3 (temat L3:
transakcje, poziomy izolacji, blokady i zakleszczenie)

Na wykładzie S2 (slajdy 29–37) dwie sesje przeplatał skrypt. Dziś przeplatacie je
**sami**: dwa terminale, w każdym `psql`, polecenia wpisywane na zmianę. Zobaczycie
na własne oczy trzy rzeczy, których jedna sesja nie pokaże: że druga sesja **zmienia
dane pod wami**, że sesja potrafi **czekać** na drugą i że dwie sesje mogą czekać
**na siebie nawzajem**.

Wszystkie polecenia są w pliku `LAB3.sql`, po kolei, z oznaczeniem sesji: `[S1]`
albo `[S2]`, i kroku w czasie: t1, t2, … **Kolejność kroków jest ważna** — to ona
tworzy anomalię. Plik otwórzcie w edytorze obok terminali i przepisujcie albo
wklejajcie polecenia; **nie uruchamiajcie go w całości**.

## 0. Start (10 min)

1. Swój Codespace, `make pobierz L=LAB3`, potem
   `git commit -m "pobrane LAB3" && git push`. Baza musi mieć dane z LAB1
   (`SELECT count(*) FROM orders;` → 99 441); jeśli nie — `\i lab/LAB2/odbudowa.sql`.
2. **Dwa terminale:** w panelu terminala VS Code ikona *Split Terminal* (albo
   `Ctrl+Shift+5`). Oba w **głównym katalogu** repozytorium.
3. Terminal po lewej: `psql -v sesja=S1`, potem `\i lab/LAB3/przygotowanie.sql`
   (tworzy dwie małe tabele: `magazyn` i `dyzur`) i `\i lab/LAB3/sesja.sql`.
4. Terminal po prawej: `psql -v sesja=S2`, potem `\i lab/LAB3/sesja.sql`.

Znak zachęty pokazuje teraz, która to sesja: `S1 olist# `. W środku transakcji
pojawia się gwiazdka (`S1 olist*# `), a po błędzie w transakcji wykrzyknik
(`S1 olist!# `) — wtedy zostaje już tylko `ROLLBACK`. `sesja.sql` ustawia też
**zmienne psql**: `:'a'` i `:'b'` to identyfikatory dwóch najczęściej kupowanych
produktów Olist (produkt A i B), `:'zamowienie'` — jedno zamówienie wysłane
(status `shipped`). Zapiszcie numer procesu (`pid`) obu sesji.

**Pamiętajcie:** polecenie bez `BEGIN` jest osobną transakcją, zatwierdzaną od
razu. Po `BEGIN` zmiany są widoczne dla drugiej sesji dopiero po `COMMIT`.

## 1. Raport dwa razy: niepowtarzalny odczyt (10 min)

S1 przygotowuje raport z dwóch zapytań o liczbę wysłanych zamówień; między nimi S2
zmienia status jednego zamówienia na „dostarczone”:

| czas ↓ | S1 | S2 |
|---|---|---|
| t1 | `BEGIN …;` `SELECT count(*) … 'shipped';` | |
| t2 | | `UPDATE orders SET order_status = 'delivered' …;` |
| t3 | `SELECT count(*) … 'shipped';` `COMMIT;` | |

Najpierw przy `READ COMMITTED`, potem przy `REPEATABLE READ`. Po każdym przebiegu S2
przywraca status.

**Pytanie 1:** ile wysłanych zamówień pokazały oba zapytania S1 przy każdym poziomie?
**Pytanie 2:** raport „ile wysłanych, ile dostarczonych, razem” — który poziom
wybrać i dlaczego?

## 2. Dwie sprzedaże tego samego produktu (30 min)

Tabela `magazyn`: produkt A ma 5 sztuk. Dwóch klientów kupuje po sztuce naraz —
po obu zakupach mają zostać **3** sztuki.

**a) Utracona aktualizacja** (wykład S2, slajd 31). Aplikacja czyta stan, odejmuje 1
u siebie i zapisuje wynik:

| czas ↓ | S1 | S2 |
|---|---|---|
| t1 | `BEGIN;` `SELECT sztuk …;` → 5 | |
| t2 | | `BEGIN;` `SELECT sztuk …;` → 5 |
| t3 | `UPDATE … SET sztuk = 4 …;` | |
| t4 | | `UPDATE … SET sztuk = 4 …;` — **obserwujcie terminal** |
| t5 | `COMMIT;` | |
| t6 | | `COMMIT;` |

**Pytanie 3:** ile sztuk zostało? Dlaczego S2 w t4 nie odpowiadała od razu i na co
czekała?

**b) Niech odejmuje baza.** Jedno polecenie `UPDATE`, które zmniejsza stan o 1 bez
wcześniejszego odczytu (`-- uzupełnijcie`). Gdy S2 czeka, S1 sprawdza w
`pg_stat_activity` (widok serwera: jedna linia na sesję), kto na kogo czeka.
**Pytanie 4:** co pokazało `pg_stat_activity` dla S2? Ile sztuk zostało i dlaczego
tym razem poprawnie, choć S2 też czekała?

**c) Odczyt z blokadą.** Czasem aplikacja musi najpierw przeczytać. Wtedy czyta
z blokadą: `SELECT … FOR UPDATE` blokuje odczytany wiersz do końca transakcji, tak
jak blokuje go `UPDATE` (`-- uzupełnijcie`). **Pytanie 5:** ile sztuk przeczytała S2
i ile zostało na końcu?

**d) Ostatnia sztuka.** Została 1 sztuka, dwóch klientów kupuje naraz. `UPDATE`,
który zmniejsza stan **tylko, gdy coś jeszcze zostało** (`-- uzupełnijcie`).
**Pytanie 6:** kto kupił ostatnią sztukę, a kto nie — i po czym aplikacja S2 to
pozna? Co robi ostatnie polecenie tego punktu (bez warunku) i który mechanizm z LAB1
je zatrzymał?

## 3. Przekos zapisu: dyżur (20 min)

Tabela `dyzur` z wykładu S2 (slajdy 32–36): Ala i Bartek na dyżurze, reguła
„co najmniej jedna osoba na dyżurze”. Każde z nich liczy osoby na dyżurze i schodzi,
jeśli są co najmniej dwie.

**a)** `REPEATABLE READ` — przebieg ze slajdu 33. Sprawdźcie, kto jest na dyżurze po
obu `COMMIT`. **b)** `SERIALIZABLE` — ten sam przebieg; gdy S2 dostanie błąd `40001`,
`ROLLBACK` i ponowienie od `BEGIN`. **Pytanie 7:** w którym kroku S2 dostała błąd?
Co pokazało ponowione liczenie?

**c) Blokada zamiast `SERIALIZABLE`.** Na wykładzie (slajd 36) blokada była tylko
wspomniana — **nie mierzyliśmy jej**; teraz zmierzycie. Poziom `READ COMMITTED`;
zamiast `count(*)` każde czyta **wiersze** osób na dyżurze `FOR UPDATE`
(`-- uzupełnijcie`; z `count(*)` się nie da — sprawdźcie). **Pytanie 8:** dlaczego
tym razem S2 zobaczyła jedną osobę? Co jest lepsze dla aplikacji: `SERIALIZABLE`
z ponawianiem czy `FOR UPDATE`?

## 4. Zakleszczenie (15 min)

Dwie transakcje sprzedają po sztuce produktów A i B — w **odwrotnej** kolejności:

| czas ↓ | S1 | S2 |
|---|---|---|
| t1 | `BEGIN;` sprzedaż A | |
| t2 | | `BEGIN;` sprzedaż B |
| t3 | sprzedaż B — czeka na S2 | |
| t4 | | sprzedaż A — czeka na S1? |

**Zakleszczenie** (ang. *deadlock*): każda sesja czeka na blokadę, którą trzyma
druga — bez pomocy z zewnątrz czekałyby wiecznie. **Pytanie 9:** jaki kod błędu
i po jakim czasie? Ile sztuk A i B zostało i czy to się zgadza z tym, co
zatwierdzono? **b) Poprawka:** obie transakcje blokują w tej samej kolejności,
najpierw A, potem B (`-- uzupełnijcie`). **Pytanie 10:** dlaczego wtedy
zakleszczenie jest niemożliwe?

## 5. Sprzątanie i wyjście (5 min)

W S1: `DROP TABLE magazyn, dyzur;` i kontrola — wysłanych zamówień ma być znowu
1107 (punkt 1 zmieniał i przywracał jedno). `\q` w obu terminalach; potem
`git add -A`, `git commit -m "LAB3"`, `git push`.

---

*Dane: Olist, Brazilian E-Commerce Public Dataset, CC BY-NC-SA 4.0 —
szczegóły w `dane/olist/ZRODLO.md`.*
