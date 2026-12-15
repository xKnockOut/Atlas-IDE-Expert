### Neu
- `deref-before-nil-check` und `out-param-read` zeigen den Weg zum Befund als nummerierte Schritte wie `use-after-free` und `possibly-uninitialized`: im Editor, im Fenster „Atlas-Prüfung“, in `--check` als JSON `path` und SARIF `codeFlows` (#3670).

### Tests
- Wege beider Regeln: Zweig, Schleife 0×, kürzester von mehreren Wegen, Ausgabe in JSON und SARIF (#3670).
