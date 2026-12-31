### Behoben
- Ein KI-Assistent, der nichts mehr liest, hält die IDE nicht mehr an: Atlas trennt die Verbindung nach einer Sekunde (#4558).
- Das KI-Protokoll behält den gewählten Eintrag, wenn neue Einträge dazukommen; angezeigte Einzelheiten und Auswahl gehören wieder zusammen (#4559).
- Aufrufstapel nennen Units mit Punkten im Namen auch dann vollständig, wenn die Map-Datei keine Zeilennummern für sie enthält (#4578).
- `{$IF}`-Ausdrücke, die etwas Unbekanntes vergleichen, blenden keinen Quelltext mehr aus (#4581).
- Sprünge in Zeilen mit Tabulatoren treffen die richtige Spalte, auch „Zurück“ im Verlauf und nach „Neu starten“ (#4581).
- Benachrichtigungen und „Regel erklären“ rollen mit Touchpads und feinen Mausrädern (#4581).
- Verbundene Assistenten bekommen Befunde auch für Dateien mit Umlaut, deren Adresse unkodiert oder in Windows-1252 kodiert ist, und für Dateien auf Netzlaufwerken (#4585).
- KI-Anfragen und Verbindungstest enden mit einer Meldung, wenn der Dienst mit ungültigem UTF-8 antwortet (#4585).
