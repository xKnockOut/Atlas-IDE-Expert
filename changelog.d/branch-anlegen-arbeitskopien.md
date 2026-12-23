### Behoben
- „Arbeitskopien …“: Wer „Server prüfen“ klickte, solange die Revisionen noch geladen wurden, bekam für diese Zeilen einen Fehler, und „wird ermittelt …“ blieb bis zum nächsten Öffnen stehen. Atlas lädt die Revision jetzt zuerst.
- „Branch anlegen“ fragte die IDE in einem Hintergrund-Thread nach der Projektgruppe. Lud oder schloss die IDE gerade Projekte, waren ein falscher Hauptbranch oder eine Zugriffsverletzung möglich.
