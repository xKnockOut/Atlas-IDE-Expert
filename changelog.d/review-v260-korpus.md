### Behoben
- Korpuslauf: Endet die Prüfung eines Projekts ohne Fehlertext (Zeitlimit, von außen beendet), gilt das Projekt als gescheitert statt als gelungen mit 0 Units; fehlt der Ordner der Projektdatei, nennt der Bericht ihn.
- Korpuslauf: Mit einer Projektdatei in einem Unterordner nennen Ablage und `bewertungen.csv` die Fundstellen relativ zum Projekt (`Lib/B.pas`) statt zum Ordner der Projektdatei (`B.pas`, `../Src/A.pas`).
- Korpuslauf: Ein unerwarteter Fehler bei einem Projekt (etwa ein gesperrter Ordner) steht als Grund im Bericht; die übrigen Projekte laufen weiter, statt dass der ganze Lauf ohne Bericht endet.
- Korpuslauf: Ist `bewertungen.csv` gesperrt (in Excel offen), entsteht der Bericht trotzdem und nennt die fehlende Stichprobe; eine nicht lesbare Bewertungsdatei überschreibt der Lauf nicht mehr.
- Korpuslauf: Die Ablage des letzten Laufs ersetzt erst ein fertiger Bericht; scheitert er, vergleicht der nächste Lauf wieder mit dem Vorlauf.
- Korpuslauf: Mehrere Treffer einer Regel in derselben Zeile kommen nur einmal in die Stichprobe zum Bewerten.
- Korpuslauf: Bei Regeln mit sehr vielen Treffern dauert die Stichprobe am Ende des Laufs nicht mehr Minuten.
- MCP-Werkzeug `run_corpus`: Bericht und Meldungen des Korpuslaufs stehen in der Sprache des Servers, auch wenn sie nur von `--locale` kommt.
