# Task 5 – #3871 uses-only-in-implementation

## Umgesetzt
- `Rules.Builtin.DeadCode.pas`:
  - Neue Klasse `TUsesTopNamesCache` (implementation-Teil): TopNames je Unit einmal je Regellauf als kleingeschriebene Menge; lebt in `TUsesOnlyInImplementationRule.Check` (try/finally), da die Regel ein zustandsloses Singleton ist (statt Feld einer Prüfklasse).
  - `SharedWithLater` nimmt den Cache, schneidet die Mengen und durchläuft dabei die kleinere.
  - `MoveChangesNames`: Kandidatentoken mit geteiltem Namen werden über den Resolver des Laufs (`TRuleDerived.EnsurePinnedResolver`, erst beim ersten Kandidaten, nur mit Index) aufgelöst; `DeclaredInOwnUnit` (Local oder Symbol der eigenen Datei bzw. ohne Dateiname) zählt nicht. Ohne Index oder Auflösung bleibt es beim bisherigen Textvergleich (konservativ, keine neuen Meldungen).
  - uses: `Atlas.Common.Semantics.NameResolver` ergänzt.
- Tests (`Rules.Builtin.UsesOnlyInImplementation.Tests.pas`): `LocalRedeclarationDoesNotBlockMove`, `[Category('Benchmark')] ManyCandidatesStayFast` (50 Units × 1000 gemeinsame Typen, < 5 s). `MoveThatRedirectsNameIsQuiet` unverändert.

## Nicht geprüft
Nicht gebaut, keine Tests ausgeführt (Vorgabe).

## Bedenken
- Annahme: Der Resolver löst `TBitmap` an der Deklarationsstelle und in Anweisungen einer lokalen Variablen als `TResolvedKind.Local` auf; das Feld `FBild: TBitmap` im interface-Teil ist nicht betroffen (nur implementation-Token).
- `Symbol` mit leerem `FileName` gilt als eigene Unit (wie in ConstantValues); falls der Resolver so auch Fremdsymbole liefert, würde der TBitmap-Fall melden – `MoveThatRedirectsNameIsQuiet` deckt das ab.
