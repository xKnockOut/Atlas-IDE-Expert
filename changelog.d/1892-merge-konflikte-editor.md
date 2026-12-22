### Neu
- Merge-Konflikte im Editor auflösen (Git und SVN, Zwei- und Dreiwege): eigene Fassung grün, andere blau, Basis und Marken grau hinterlegt, an jedem Block die Knöpfe „Meine“, „Andere“, „Beide“ und „Vergleichen“ (beide Fassungen nebeneinander, dazwischen die Basis); jede Wahl ist ein Rückgängig-Schritt (`vcs.conflicts.enabled`, #1892)
- Atlas-Statusleiste: Feld „2 Konflikte“ für alle Dateien der Projektgruppe im Konflikt, Klick zum nächsten Block, Rechtsklick für die Liste; dieselben Aktionen als Befehle „Nächster Merge-Konflikt“ und „Merge-Konflikte …“ in der Befehlspalette (#1892)
- Nach dem letzten Block einer Datei speichert Atlas sie auf Wunsch und markiert sie als gelöst, mit `git add` bzw. `svn resolve --accept working` (`vcs.conflicts.markResolved`: fragen, nie, immer; #1892)
- Kompilieren und Erzeugen halten an, solange Units, Formulare oder der Projektquelltext Merge-Konflikte enthalten; das Meldungsfenster nennt jede Stelle (`vcs.conflicts.blockBuild`, #1892)
- Formulare mit Merge-Konflikt öffnet Atlas als Text am ersten Block, statt den Designer an den Marken scheitern zu lassen (#1892)
### Tests
- DUnitX-Tests für Fassung je Zeile, Änderungen einer Wahl, nächster Block, Dateien im Konflikt, Prüfung vor dem Kompilieren, Zeilen des Vergleichs, Suche in Dateien, „Als gelöst markieren“ mit Git und SVN, Einstellungen, Texte und das Vergleichsfenster (#1892)
