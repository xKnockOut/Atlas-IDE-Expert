### Behoben
- „Nur neu“ (`problems.newCode.base` = `branch`) richtet sich nach dem Hauptzweig aus der Team-Datei `.atlas`, nicht nur nach `vcs.projects`; `origin/` vor dem Namen stört nicht mehr.
- „Nur neu“, „Änderungen prüfen“ und der Vorschlag für die Commit-Nachricht funktionieren auch in einem Repository ohne ersten Commit: Dort gilt alles als neu.
- „Änderungen prüfen“: Während git oder svn auf einem langsamen Laufwerk arbeitet, beantwortet der Server weiter die Anfragen des Editors.
- Hänger-Sicherung: Gezählt wird nur die Zeit, die der Hauptthread in der Atlas-Funktion selbst stand. Bisher bekam sie die ganze Dauer eines Hängers der IDE angerechnet, wenn sie an dessen Ende lief, und konnte dadurch abgeschaltet werden. Auch das Öffnen einer großen Datei zählt nicht mehr für die Funktion, die sie öffnet.
- Lokaler Verlauf: Der Verlauf eines gelöschten Ordners (Worktree, altes Projekt) verschwindet nach Ablauf der Aufbewahrung, statt für immer auf der Platte zu bleiben.
- Zwei IDEs gleichzeitig: Wer in der einen eine Einstellung speichert, überschreibt nicht mehr, was in der anderen geändert wurde; eigene Kacheln und Notizen der Startseite aus beiden bleiben erhalten.
- Issue aus einer Exception: Lokal geänderte Dateien verweisen nicht mehr auf eine falsche Zeile im Commit auf GitHub.
- Anonymisieren von Berichten: Ein `/` im Satz nach einem Windows-Pfad („C:\Projekt\A.pas und/oder B“) löscht den Text danach nicht mehr mit.
