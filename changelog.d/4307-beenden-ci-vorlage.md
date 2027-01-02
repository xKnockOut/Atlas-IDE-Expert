### Geändert
- „Issue beenden“: Geänderte Include-Dateien prüft Atlas nicht für sich; der Abschnitt nennt jetzt ihre Zahl und wird nicht mehr grün
- Checkliste: Grüne Tests haken Punkte nur noch ab, solange das Fenster „Atlas-Issue“ offen ist (`issues.checklistTests.autoCheck`)
- CI-Abfrage (GitHub Actions): Die Testartefakte eines schon gelesenen Laufs werden nicht bei jeder Abfrage neu geladen; ein wiederholter Lauf schon
### Behoben
- Issue aus einer Exception: Die GitHub-Vorlage „Bug report“ ist vorgewählt, wenn sie die einzige mit „bug“, „fehler“, „defect“ oder „defekt“ im Namen ist
- CI-Abfrage: Große Testberichte halten nach Ablauf der Zeitgrenze und beim Beenden der IDE nicht mehr auf
