### Neu
- Unit aufteilen (#3851): Andere Projektdateien (.dpr, .dpk, .dproj) und Listen (.txt, .tsv), die die Ausgangsunit zeilenweise führen, bekommen dieselbe Zeile für jede neue Unit (Vorschau je Zeile), die Testunit `<Unit>.Tests` bindet die neuen Units ein, und über MCP führt `refactor` mit `kind: splitUnit` die Aufteilung aus (`split_unit` liefert weiter den Vorschlag).
