### Behoben
- Der Diff der Formatierung kennzeichnet einen fehlenden Umbruch am Dateiende wie `diff -u` und ergibt als Patch keine Leerzeile zu viel
- `--changed` prüft auch nach einer Änderung an `delphi-lsp.json` alle Units
- Die Prüfung der Dateiformate zählt eine Datei nur einmal, auch wenn sie selbst und ihr Ordner angegeben sind
- Der lokale HTTP-Server schickt auf eine abgelehnte HEAD-Anfrage keinen Inhalt mehr
- Aufträge mehrerer Assistenten bearbeitet das Plugin in der Reihenfolge ihres Eingangs
