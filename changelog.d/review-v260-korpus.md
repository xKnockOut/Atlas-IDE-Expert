### Behoben
- Korpuslauf: Endet die Prüfung eines Projekts ohne Fehlertext (Zeitlimit, von außen beendet), gilt das Projekt als gescheitert statt als gelungen mit 0 Units; fehlt der Ordner der Projektdatei, nennt der Bericht ihn.
- Korpuslauf: Mit einer Projektdatei in einem Unterordner nennen Ablage und `bewertungen.csv` die Fundstellen relativ zum Projekt (`Lib/B.pas`) statt zum Ordner der Projektdatei (`B.pas`, `../Src/A.pas`).
