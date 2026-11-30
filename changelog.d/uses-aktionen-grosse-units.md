### Behoben

- „Alle ungenutzten entfernen“ und „X entfernen“ im Hover eines uses-Eintrags liefen in großen Units ins Zeitlimit. Im uses-Abschnitt rechnet die Code-Aktion jetzt nur noch die uses- und Regel-Aktionen statt aller Umbauten der Datei, und die Namensauflösung zerlegt die Unit nicht ein zweites Mal (Testunit mit 31.000 Zeilen: 0,6 s statt 1,7 s).
