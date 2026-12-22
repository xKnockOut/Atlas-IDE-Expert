### Neu
- Fenster „Atlas-Vergleich“ (#2055, `vcs.structuredDiff`): „Mit HEAD vergleichen (nach Methoden)“ vergleicht die Unit im Editor mit dem letzten Commit oder dem Abzweigpunkt des Branchs nach uses, Klassen und Methoden, mit Git und SVN. Verschobenes zählt nicht als Änderung und lässt sich ausblenden (`vcs.structuredDiff.hideMoved`); rechts stehen nur die Zeilen des gewählten Eintrags. Aufrufen lässt er sich auch am Block der Änderungsmarken, unter dem Commit der Zeilenhistorie (Unit vor und nach diesem Commit) und als Betrachter „Atlas-Vergleich“ im Verlauf der IDE. Lässt sich ein Stand nicht zerlegen, gilt der Vergleich nach Zeilen.

### Behoben

- Die Regel `created-result-not-freed` meldete den Aufruf `TAndere.Name` einer fremden Klasse, wenn die geprüfte Unit selbst eine Funktion gleichen Namens hat, die ein neues Objekt liefert. Über einen Typnamen zählen jetzt nur noch Funktionen von Typen derselben Unit (#2055).
