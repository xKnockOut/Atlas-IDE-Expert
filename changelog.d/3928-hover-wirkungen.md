### Neu
- Hover über Routinen und ihren Aufrufen: Zeile „Wirkungen: …“ mit blockierenden Aufrufen (Datei-IO, Netz, Prozess, Warten) samt kürzestem Weg über die aufgerufenen Routinen, VCL-Zugriff bzw. „kein VCL“, gestarteten Threads und den Exceptions aus „Kann auslösen“, darunter ein Link zur ersten Stelle; ohne die Exceptions auch in `get_declaration` für Assistenten; abschaltbar mit `hints.effects` (#3928)

### Geändert
- „Kann auslösen“ und „Wirkungen“ teilen sich Lesen, Parsen und Zwischenspeicher der Rümpfe (`TRoutineBodies`, `TFactCache`) (#3928)

### Tests
- DUnitX-Tests für die Wirkungen (Tabelle bekannter Aufrufe, Weg über Aufrufebenen, VCL-Zugriff, Threads, anonyme Methoden, Tiefe, Rekursion, virtuelle Aufrufe, Zwischenspeicher, Laufzeit), den Hover, `get_declaration` und `hints.effects` (#3928)
