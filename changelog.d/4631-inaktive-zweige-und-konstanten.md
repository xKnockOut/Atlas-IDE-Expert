### Behoben
- Der Sprung zu Namen in inaktiven Zweigen trifft die richtige Spalte; mehrere Variablen in einer Zeile werden alle erfasst
- `{$IFDEF`, `{$DEFINE` und `Defined(` mit Tabulator oder Zeilenumbruch, `{$IF 1_000 > 5}` und Hexzahlen ab `$80000000` werden richtig ausgewertet
- Der Typ von Klassenvariablen und von Parametern mit `[Ref]` ist bekannt
- Nach einem Schreibfehler wird der Projekt-Cache beim nächsten Lauf geschrieben; eine während der Abfrage veraltete Antwort bleibt nicht gespeichert
- Sehr lange Vorzeichenketten in Konstanten lassen den Server nicht mehr abstürzen
- Syntaxmeldungen und Hinweise zu verdeckten Namen sind in der englischen Oberfläche vollständig englisch
