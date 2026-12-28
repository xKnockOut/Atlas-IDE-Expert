### Behoben
- Zeilenverfolgung nach „Speichern unter“ und Umbenennen: Atlas führt die Anmeldung an der IDE unter dem neuen Namen weiter, statt eine zweite anzulegen. Bearbeitungen in der Kopie verschieben keine Marken der ursprünglichen Datei mehr, und beim Entladen von Atlas bleibt kein Beobachter in der IDE zurück; ließe sich einer nicht abmelden, bleibt das Package bis zum Neustart im Speicher (#4379, `editor.trackLines`).

### Geändert
- Zeilenverfolgung: Während Atlas Befunde zeichnet, ändert es die Zeilentabelle des Editors nie; ein Versuch wird abgelehnt und protokolliert (#4380).
