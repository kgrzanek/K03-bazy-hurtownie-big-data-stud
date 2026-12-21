// LAB5 — zamówienie jako dokument: część w MongoDB (mongosh)
// Wersja: 55f2ede z 2026-12-21
// K3 Systemy baz danych, hurtownie danych i Big Data · laboratorium 5 (wykład S4)
//
// Jak pracować: instrukcja w README.md obok. `make mongosh` w terminalu, potem
// kopiujecie stąd polecenia PO JEDNYM: polecenie to fragment od pustej linii do pustej
// linii. Z kilku poleceń wklejonych naraz konsola pokaże wynik tylko ostatniego.
// Konsola rozumie JavaScript; `db` to baza olist.
// Miejsca do uzupełnienia: `// uzupełnijcie`.

// ===========================================================================
// 1. Kontrola po załadowaniu
// ===========================================================================
// Powinno wyjść: orders 99441, products 32951.
db.orders.countDocuments()

db.products.countDocuments()

// Zamówienie z punktu 1 w LAB5.sql — cały dokument jednym odczytem, bez złączeń:
db.orders.findOne({ _id: "723e462ce1ee50e024887c0b403130f3" })

// ===========================================================================
// 2. Odczyt: warunki, pola zagnieżdżone, indeks
// ===========================================================================
// Warunek to też dokument: { pole: wartość }. Kilka pól naraz znaczy „i”.
// Do pola wewnątrz prowadzi kropka, a nazwa z kropką musi stać w cudzysłowie.
db.orders.countDocuments({ status: "canceled", "customer.city": "curitiba" })

// Porównania mają operatory z dolarem: { pole: { $gt: 100 } } (gt — greater than).
// Warunek na tablicy jest spełniony, gdy spełnia go KTÓRYKOLWIEK element.
// ĆWICZENIE a: ile zamówień ma co najmniej jedną pozycję droższą niż 1000?
// uzupełnijcie

// Pułapka: dwa warunki na elementach tablicy. Zamówienia, w których jest kosmetyk
// (beleza_saude) droższy niż 500 — tak ich NIE policzymy:
db.orders.countDocuments({ "items.category": "beleza_saude", "items.price": { $gt: 500 } })

// ĆWICZENIE b: policzcie je poprawnie. $elemMatch wymaga, żeby oba warunki spełnił
// TEN SAM element: { items: { $elemMatch: { pole: …, pole: … } } }
// uzupełnijcie
// Pytanie 2: skąd różnica? Co jest w zamówieniu, które liczy tylko pierwsza wersja?

// Ile pracy wykonuje serwer? explain podaje to samo co EXPLAIN ANALYZE z LAB2.
// Funkcja wybiera z niego trzy liczby (jest nasza, nie z MongoDB):
function work(query) {
  const s = query.explain("executionStats").executionStats;
  return {
    znalezionych: s.nReturned, przejrzanych: s.totalDocsExamined, ms: s.executionTimeMillis
  };
}

// Zamówienia z najczęściej kupowanym produktem (ten sam co w LAB4):
var product = "aca2eb7d00ea1a7b8ebd4e68314663af"

work(db.orders.find({ "items.product_id": product }))

// ĆWICZENIE c: załóżcie indeks na polu items.product_id i zmierzcie jeszcze raz.
// db.kolekcja.createIndex({ "pole": 1 }) — 1 znaczy: rosnąco.
// uzupełnijcie
// Pytanie 3: ile dokumentów przejrzał serwer przed założeniem indeksu, a ile po?

// ===========================================================================
// 3. Agregacje: potok etapów
// ===========================================================================
// aggregate dostaje listę etapów; wynik jednego etapu jest wejściem następnego.
// Ile zamówień ma każdy status (GROUP BY status; $sum: 1 to count(*)):
db.orders.aggregate([
  { $group: { _id: "$status", zamowien: { $sum: 1 } } },
  { $sort: { zamowien: -1 } }
])

// Pozycje siedzą w tablicy. $unwind robi z jednego zamówienia tyle dokumentów, ile ma
// ono pozycji — każdy z jedną pozycją w polu items:
db.orders.aggregate([
  { $match: { _id: "723e462ce1ee50e024887c0b403130f3" } },
  { $unwind: "$items" },
  { $project: { status: 1, "items.category": 1, "items.price": 1 } }
])

// ĆWICZENIE a: sprzedaż według kategorii: suma cen i liczba pozycji, tylko zamówienia
// o statusie "delivered", pięć największych. Etapy: $match, $unwind, $group, $sort, $limit.
// uzupełnijcie
// Teraz to samo w SQL: punkt 3 w LAB5.sql. Liczby mają się zgadzać.

// b. Suma cen wszystkich pozycji. Pierwsza wersja rozwija jedną tablicę, druga — dwie:
db.orders.aggregate([
  { $unwind: "$items" },
  { $group: { _id: null, suma: { $sum: "$items.price" }, wierszy: { $sum: 1 } } }
])

db.orders.aggregate([
  { $unwind: "$items" },
  { $unwind: "$payments" },
  { $group: { _id: null, suma: { $sum: "$items.price" }, wierszy: { $sum: 1 } } }
])
// Pytanie 4: która suma zgadza się z SQL i skąd nadwyżka w drugiej? Czy złączenie
// order_items z płatnościami w SQL dałoby ten sam błąd?

// c. Kwoty zapisaliśmy jako liczby zmiennoprzecinkowe (double). Sprzedaż trzech kategorii:
db.orders.aggregate([
  { $unwind: "$items" },
  { $group: { _id: "$items.category", suma: { $sum: "$items.price" } } },
  { $match: { $expr: { $ne: ["$suma", { $round: ["$suma", 2] }] } } }
])

// Ta sama suma dwóch kwot jako double i jako Decimal128 (dziesiętny typ MongoDB):
0.1 + 0.2

db.aggregate([
  { $documents: [{ kwota: NumberDecimal("0.10") }, { kwota: NumberDecimal("0.20") }] },
  { $group: { _id: null, suma: { $sum: "$kwota" } } }
])
// Pytanie 5: skąd cyfry na dalszych miejscach po przecinku? Jaki typ miała cena
// w PostgreSQL i jakiego typu użylibyście w MongoDB w prawdziwym sklepie?

// ===========================================================================
// 4. Osadzanie czy referencja
// ===========================================================================
// W orders kategoria jest OSADZONA: skopiowana do każdej pozycji. Zbudujmy drugą kolekcję,
// w której pozycja ma tylko product_id — REFERENCJĘ do dokumentu w products:
db.orders.aggregate([{ $unset: "items.category" }, { $out: "orders_ref" }])

db.orders_ref.findOne({ _id: "723e462ce1ee50e024887c0b403130f3" }).items

// a. Sklep przenosi produkt do kategorii "casa_construcao" (jak w LAB4).
// Osadzona kategoria: poprawić trzeba każde zamówienie z tym produktem. $[x] znaczy:
// te elementy tablicy, które spełniają warunek z arrayFilters.
db.orders.updateMany(
  { "items.product_id": product },
  { $set: { "items.$[x].category": "casa_construcao" } },
  { arrayFilters: [{ "x.product_id": product }] }
)

// ĆWICZENIE a: ta sama zmiana, gdy kategoria stoi raz, w products
// (updateOne z warunkiem na _id i $set na polu category).
// uzupełnijcie
// Pytanie 6: ile dokumentów (modifiedCount) zmieniło każde z poleceń? Bez transakcji MongoDB
// gwarantuje „wszystko albo nic” tylko dla JEDNEGO dokumentu. Co zostaje w bazie, gdy awaria
// przerwie updateMany w połowie?

// Przywracamy poprzednią kategorię w obu miejscach:
db.orders.updateMany(
  { "items.product_id": product },
  { $set: { "items.$[x].category": "moveis_decoracao" } },
  { arrayFilters: [{ "x.product_id": product }] }
)

db.products.updateOne({ _id: product }, { $set: { category: "moveis_decoracao" } })

// b. Teraz raport: sprzedaż według kategorii. Funkcja mierzy najkrótszy z pięciu przebiegów:
function best(run) {
  let ms = Infinity;
  for (let i = 0; i < 5; i++) {
    const start = Date.now();
    run();
    ms = Math.min(ms, Date.now() - start);
  }
  return ms + " ms";
}

best(() => db.orders.aggregate([
  { $match: { status: "delivered" } },
  { $unwind: "$items" },
  { $group: { _id: "$items.category", sprzedaz: { $sum: "$items.price" } } }
]).toArray())

// ĆWICZENIE b: ten sam raport z orders_ref. Kategorię trzeba dołączyć etapem $lookup
// (odpowiednik LEFT JOIN); wynik trafia do tablicy w polu podanym w `as`:
//   { $lookup: { from: "products", localField: "items.product_id", foreignField: "_id",
//                as: "product" } }
// Potem { $unwind: "$product" }, a grupujemy po "$product.category". Zmierzcie czas przez best.
// uzupełnijcie
// Pytanie 7: ile razy wolniejszy jest raport z referencją? Kiedy mimo to ją wybrać?
// A cena — w pozycji zamówienia czy w products (LAB4, pytanie 6)?

// ===========================================================================
// 5. Baza nie zna schematu, dopóki go nie podamy
// ===========================================================================
// Dwa błędne zamówienia: w pierwszym cena jest napisem, w drugim literówka w nazwie pola.
var wrongPrice = {
  _id: "lab5-1", status: "delivered", purchased: new Date(), customer: { city: "lodz" },
  items: [{ product_id: "p1", category: "lab5", price: "49,90" }]
}

var wrongField = {
  _id: "lab5-2", stauts: "delivered", purchased: new Date(), customer: { city: "lodz" },
  items: [{ product_id: "p2", category: "lab5", price: 10 }]
}

db.orders.insertOne(wrongPrice)

db.orders.insertOne(wrongField)

// Sprzedaż kategorii "lab5":
db.orders.aggregate([
  { $unwind: "$items" },
  { $match: { "items.category": "lab5" } },
  { $group: { _id: "$items.category", sprzedaz: { $sum: "$items.price" }, pozycji: { $sum: 1 } } }
])

// Usuwamy oba zamówienia, żeby nie psuły dalszych wyników:
db.orders.deleteMany({ _id: { $in: ["lab5-1", "lab5-2"] } })

// ĆWICZENIE: walidator — reguły, które serwer sprawdza przy każdym zapisie. Brakuje
// reguły dla ceny: ma być liczbą (bsonType: "number") nie mniejszą niż 0 (minimum: 0).
db.runCommand({
  collMod: "orders",
  validator: { $jsonSchema: {
    required: ["status", "purchased", "customer", "items"],
    properties: {
      items: {
        bsonType: "array",
        items: {
          required: ["product_id", "price"],
          properties: {
// uzupełnijcie
          }
        }
      }
    }
  } }
})

// Oba zapisy powinny teraz zakończyć się błędem „Document failed validation”:
db.orders.insertOne(wrongPrice)

db.orders.insertOne(wrongField)
// Pytanie 8: co było groźniejsze: że błędne zamówienie weszło, czy że suma nie zgłosiła
// błędu? Kto pilnuje schematu, gdy walidatora nie ma?

// ===========================================================================
// 6. Zrób to sam: osadzić czy wskazać
// ===========================================================================
// Trzy decyzje (opis w README.md). Zanim je podejmiecie, policzcie, jak długie byłyby
// tablice.
// ĆWICZENIE a: ile zamówień ma osoba, która zamawiała najczęściej (customer.person_id)?
// uzupełnijcie

// ĆWICZENIE b: ile pozycji sprzedał sprzedawca, który sprzedał ich najwięcej?
// uzupełnijcie
// Pytanie 9: trzy decyzje z uzasadnieniem (README.md, punkt 6).

// ===========================================================================
// 7. Sprzątanie
// ===========================================================================
// Kolekcja orders_ref była ćwiczeniem. Kolekcje orders i products zostają.
db.orders_ref.drop()

// Błędne zamówienia z punktu 5, jeśli któreś weszło:
db.orders.deleteMany({ _id: { $in: ["lab5-1", "lab5-2"] } })
