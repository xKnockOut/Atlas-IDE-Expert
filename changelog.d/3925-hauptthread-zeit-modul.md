### Neu
- Hauptthread-Zeit je Modul, Grundlage ohne VCL (#3925): Atlas sammelt je Modul die Dauer der Einträge im Hauptthread über die letzten 60 s und seit Start (Summe, Anzahl, Spitzen ab 50 ms, längster, häufigster und teuerster Eintrag); nach dem Abmelden eines Moduls keine Zuordnung mehr dorthin. Abschnitt „Hauptthread je Modul“ als Text (teuerste zehn Module, übrige in einer Zeile, Atlas gesamt) und als JSON für das Diagnosepaket. Neue Einstellung `diagnostics.mainThreadByModule` (Vorgabe an). Messpunkte, Reiter im Fenster „Atlas-Diagnose“ und `analyze_report` folgen.

### Tests
- DUnitX-Tests mit gefälschter Uhr für Fenster und Fächer, Schwelle, Reihenfolge, Abmelden und Wiederanmelden, Text und JSON des Abschnitts; Einstellung im Hin- und Rückweg (#3925)
