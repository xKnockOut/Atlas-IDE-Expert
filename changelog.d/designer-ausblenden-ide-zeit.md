### Geändert

- Atlas Structure blendet die Symbole nichtvisueller Komponenten auf dem Formular nicht mehr von sich aus aus: `designer.structureHideOnForm` steht jetzt auf Vorgabe aus. Ein- und Ausblenden entscheidet der Benutzer selbst (Strg+H oder der Knopf der Designer-Leiste); wer das alte Verhalten möchte, schaltet die Einstellung ein. Wer die Einstellung schon einmal gespeichert hat, behält seinen Wert.

### Behoben

- Diagnosebericht: Das Ein- und Ausblenden nicht sichtbarer Komponenten über den Knopf der Designer-Leiste und über Atlas Structure zählt nicht mehr als Zeit der Designer-Leiste bzw. von Atlas Structure. Die Arbeit dabei macht die IDE (wie bei Strg+H blendet sie in allen offenen Designern um); sie steht jetzt wie andere Arbeit der IDE unter „IDE“. Atlas löst den Befehl nur beim Klick bzw. beim Öffnen und Schließen des Fensters aus.
