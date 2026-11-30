### Neu

- MCP `find_references` gruppiert die Verwendungen nach Art des Zugriffs: schreibend (Zuweisung, Laufvariable, `Inc`/`Dec`/`Include`/`Exclude`, `write` einer Property), Adresse oder Übergabe an `var`/`out`, Aufrufe, lesend und Typverweise, höchstens 200 je Gruppe. Neue Parameter `access` (nur diese Arten, der Rest als Zahl), `unit` und `format` (`json` mit Art je Treffer); `textDocument/references` liefert die Art im Feld `atlasAccess`. Der Symbolindex speichert die Art je Verwendung (Cache-Format 41), das Hervorheben in der Datei nutzt dieselbe Erkennung und markiert jetzt auch `Inc(X)`, Laufvariablen und `write X` als schreibend (#2994).

### Behoben

- Index-Cache: Die Spalten der Verwendungen kamen nach dem Laden aus dem Cache falsch zurück (halbiert oder negativ); nun stimmen sie (#2994).
- Willkommensseite: Die Formatversion des Index-Caches war nach den Parser-Korrekturen nicht mitgezogen, die Seite fand den Cache des Servers nicht (#2994).
