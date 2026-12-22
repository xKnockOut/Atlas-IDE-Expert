### Neu
- Hauptthread-Zeit je Modul (#3925): Atlas misst Notifier, Befehle, eingereihte Aufrufe, Serverantworten und die über seine Fehlersicherung laufenden Timer und Ereignisse seiner Module (die übrigen Timer fehlen); der neue Reiter „Hauptthread je Modul“ im Fenster „Atlas-Diagnose“ zeigt je Modul die letzten 60 s, die Spitzen ab 50 ms und den häufigsten Eintrag, sortierbar, ein Doppelklick die Einträge des Moduls. Abschaltbar mit `diagnostics.mainThreadByModule`
- Diagnosepaket mit `main-thread.json`; `analyze_report` hängt daraus den Abschnitt „Hauptthread je Modul“ an (#3925)

### Tests
- DUnitX-Tests für Messpunkte (Verschachtelung, Dialoge, Abmelden, Entladen, Kosten unter 1 µs), Zuordnung von Code zu Modul und Methode, Sortieren und Zusammenfassen, Diagnosepaket, Auswertung im Server und den Reiter (#3925)
