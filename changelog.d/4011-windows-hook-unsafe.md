### Neu
- Prüfregel `windows-hook-unsafe` (Gruppe „Packages und Tests“, Warnung, Sicherheit mittel): Hook-Prozeduren (`SetWindowsHookEx`) und ersetzte Fensterprozeduren (`SetWindowLongPtr(…, GWLP_WNDPROC, …)`, `WindowProc :=` eines fremden Steuerelements) ohne Exception-Grenze (gleiche Bewertung wie `ota-entry-without-guard`, mit Korrektur über die erste Schutzroutine), ohne Weiterleitung auf irgendeinem Weg (`CallNextHookEx`, alte Fensterprozedur, `CallWindowProc`, `DefWindowProc`, `inherited`) oder ohne `UnhookWindowsHookEx` bzw. Zurücksetzen beim Abbau (Destruktor, `BeforeDestruction`, `finalization`, `finally`-Blöcke samt aufgerufener Routinen der Unit). Optionen `guards` und `teardown` (#4011)

### Geändert
- `ota-entry-without-guard`: Umwandlungen in Zeigertypen nach Namenskonvention (`PCWPStruct(…)`, `PMSLLHookStruct(…)`) zählen nicht mehr als Aufruf, der werfen kann; die Bewertung teilt die Regel jetzt mit `windows-hook-unsafe` (#4011)

### Tests
- DUnitX-Tests für `windows-hook-unsafe`: Beispiel aus dem Issue mit allen drei Befunden, berichtigte Fassung, Hook in derselben Routine gelöst, `try … except` und Schutzroutine, gezielt verschluckte Nachricht, Abbau über aufgerufene Routinen, `finalization`, `finally`-Blöcke und Option `teardown`, lokale Steuerelemente, Zeigerumwandlungen wie `PCWPStruct(…)`, `SetWindowLongPtr`, `WindowProc :=` eines fremden und des eigenen Steuerelements sowie die Korrektur (#4011)
