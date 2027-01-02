### Behoben
- Vorschläge kennen die umgebende Routine auch bei Tab-Einrückung
- Die Gliederung kennzeichnet Variablen aus `class var` als Klassenmitglieder und das erste Feld einer Klasse nicht mehr fälschlich
- Die Vervollständigung bietet in VCL-Projekten keine Helfer aus ausgeblendeten FireMonkey-Units mehr an
- Die Vervollständigung erkennt Klassen mit verschachtelten Typbedingungen wie `TFoo<T: TBar<X>>`
- Mitglieder mit reserviertem Wort als Namen fehlen bei Typen ohne Quelltext nicht mehr
- Die Hervorhebung zusammengehöriger Schlüsselwörter irrt nicht mehr bei der Typbedingung `record`
- Die Parameterhilfe hebt bei kurzen Namen die Parameter statt Buchstaben in `const` hervor
