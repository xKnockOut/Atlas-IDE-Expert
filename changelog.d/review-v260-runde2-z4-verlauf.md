### Behoben

- Suche im Verlauf: Ist der neueste Commit ein Merge, prüft auch das Fortsetzen der Suche beide Zweige. Bisher fehlten Commits des einen ohne Hinweis.
- Suche im Verlauf, ganzes Wort: Commits, in denen das Wort nur vor einem Umlaut steht („pr“ in „prüft“), erscheinen nicht mehr als Treffer mit ±0.
- Merge-Risiken: Bezeichner, die mit einem Umlaut beginnen oder enden, werden im Verlauf gefunden, auch wenn git Bytes statt Zeichen vergleicht.
- Atlas-Vergleich: Im flachen Klon steht an der Grenze nicht mehr „neue Unit“, sondern dass der Stand davor fehlt und wie man ihn holt.
- Atlas-Vergleich eines Branchs: „Zur Stelle“ trifft die richtige Zeile auch dann, wenn die Unit seit dem Vergleich bearbeitet wurde.
- Atlas (Struktur): Eine umbenannte und leicht geänderte Tabelle von Konstanten steht wieder als umbenannt da statt als entfernt und neu.
- Commit-Nachricht und Commits aufteilen: Abbrechen und das Beenden des Servers beenden auch den laufenden Aufruf von git bzw. svn.
