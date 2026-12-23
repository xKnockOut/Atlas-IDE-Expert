### Behoben

- `field-lock-inconsistent`: Eine private Methode, die auch eine lokale Routine einer anderen Methode aufruft, gilt nicht mehr als „nur im Konstruktor gerufen“. Startet der Konstruktor einen Thread, der sie aufruft, zählt das als Aufruf ohne Sperre.
- `windows-hook-unsafe`: Umwandlungen wie `DWORD(…)`, `LRESULT(…)` und `HWND(…)` gelten in Hook- und Fensterprozeduren nicht mehr als Aufruf, der eine Ausnahme auslösen kann.
- `stream-read-at-end`: Mit Inhalt angelegte Ströme (`TBytesStream.Create(ABytes)`, `TStringStream.Create(AText)`) stehen am Anfang und werden nicht mehr gemeldet. Die Korrektur hätte richtigen Code verändert.
- Unit umbenennen: Ein Merge-Konflikt in einer Datei, die den Namen nur als Teil eines anderen nennt (`StringUtils` bei `Utils`), hält die Anpassung der übrigen Dateien nicht mehr auf.
- `check_changes`: Eine neue Methode in einem Interface gilt als Änderung; der Bericht nennt die Klassen anderer Units, denen sie fehlt.
- `check_changes`: Nach der Änderung eines Konstruktors stehen fremde Aufrufe wie `TStringList.Create` nicht mehr im Bericht. Qualifizierte Aufrufe ohne Klammer und Aufrufe, deren Argumentzahl noch passt, deren Typ aber nicht mehr, stehen darin.
