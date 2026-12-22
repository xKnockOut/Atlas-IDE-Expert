### Experimentell
- Fenster „Atlas-Commits aufteilen“ (`vcs.commitSplit`, ab Werk aus): ordnet die nicht übertragenen Änderungen des aktiven Projekts zu Gruppen mit je einer Commit-Nachricht. Blöcke lassen sich per Ziehen oder Strg+M verschieben, Gruppen umbenennen und umsortieren; eine Warnung nennt Bezeichner aus einer späteren Gruppe. „Commits anlegen“ legt unter Git genau die gezeigten Commits an, unter SVN Änderungslisten je Datei; „Rückgängig“ stellt HEAD und Index genau wieder her, auch wenn die IDE mitten im Anlegen endete (#2589)
- `suggest_commit_message` mit `split: true`: Vorschlag, die nicht übertragenen Änderungen auf mehrere Commits aufzuteilen, ohne etwas zu übernehmen – Umbenennungen über Dateien, gekoppelte Änderungen samt Tests der geänderten Unit, Doku und Changelog, reine Formatierung; je Commit Grund, Blöcke und Nachricht (Teil von #2589)

### Tests
- Commits anlegen und zurücknehmen mit echtem git und svn (Index, neue und umbenannte Dateien, Hooks, Fehler und Abbruch mitten im Ablauf, verknüpfte Arbeitsverzeichnisse), Umsortieren, Ablauf des Fensters mit nachgestelltem Server (#2589)
- Gruppierung (Umbenennung über Dateien, einzelne Ersetzung, nur Leerraum, Test zur Unit, Block in zwei Symbolen, Changelog), Nachricht auf dem Stand nach den Commits davor, Text des Vorschlags, Aufteilen mit echtem git und das Argument `split` (#2589)
