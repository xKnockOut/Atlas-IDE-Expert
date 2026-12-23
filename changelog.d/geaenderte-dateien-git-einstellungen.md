### Behoben
- `--changed`, `--changed-lines` und die Meldungen zu geänderten Zeilen in der IDE: Mit `diff.noprefix` oder `diff.mnemonicPrefix` in der git-Konfiguration und in Dateien mit Leerzeichen im Pfad fanden sie keine geänderten Zeilen und endeten ohne Befund.
- `--changed` fand keine Datei, wenn der Ordner über eine Verknüpfung, eine Junction oder `subst` geöffnet war.
- `vcs.timeoutSeconds` gilt jetzt auch für die Aufrufe von git und svn bei `--changed`: Ein hängender Aufruf wird beendet und als Fehler gemeldet, statt die Prüfung anzuhalten.
- SVN: Dateien im Konflikt zählen bei `--changed` als geändert.
- Muster mit mehreren Sternen (`exclude`, Optionen der Regeln) hielten die Prüfung bei langen Pfaden minutenlang auf.
