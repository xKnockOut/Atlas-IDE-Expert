### Behoben
- Einfrier-Wächter: Die Auswertung eines Hängers (Module, Rahmen, Map-Dateien) läuft im Hintergrund statt im Hauptthread. Sie dauerte dort selbst über eine halbe Sekunde und erschien als weiterer Hänger mit Atlas im Aufrufstapel.
- Einstellungen ändern parst den Einstellungskatalog nicht mehr jedes Mal neu (über eine halbe Sekunde je Änderung, etwa bei jedem Schnellschalter).
- Testprojekte erkennen liest die Hauptdatei nur noch bis zur Verwendung von `DUnitX.TestFramework`: Große Testprogramme mit Tausenden Units hielten die IDE beim Füllen von Listen und Befehlen eine halbe Sekunde an.
- Fehler der IDE (`problems.ideErrors`): Dauert der Abruf von Error Insight einmal zu lange (die IDE übersetzt dabei im Hauptthread, bis 30 s), fragt Atlas in dieser Delphi-Version auch nach einem Neustart nicht mehr nach. Aus- und wieder Einschalten der Einstellung versucht es neu.
- Code-Aktionen (Auswahlliste und „Beheben“ im Fenster Atlas-Prüfung) fragen den Server im Hintergrund: Bei beschäftigtem Server stand die IDE bis zum Zeitlimit (6 s). Ändert sich der Text, bevor die Antwort kommt, meldet Atlas das, statt veraltete Änderungen anzuwenden.
