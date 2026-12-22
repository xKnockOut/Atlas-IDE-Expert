### Neu
- Hänger-Sicherung je Funktion (#4009): Steht die IDE wiederholt in derselben Atlas-Funktion, arbeitet diese nach dem ersten und zweiten Hänger in einem längeren Takt (Designer-Leiste, Atlas-Struktur, Ereignis-Karte, Unit-Beziehungen, Problemliste) und ist nach dem dritten innerhalb von zehn Minuten bis zum Neustart abgeschaltet. Eine Benachrichtigung nennt Funktion, Dauer und Schwelle, mit „Stapel kopieren“, „Normaler Takt“, „Wieder einschalten“ und „Schwelle …“. Einstellungen `diagnostics.hangGuard` (Vorgabe an) und `diagnostics.hangGuardThresholdMs` (Vorgabe 1000 ms).
- Das Stabilitätsbuch führt Bremsungen der Hänger-Sicherung als eigene Ereignisart; sie zählen nicht als Abschaltung (#4009).

### Geändert
- Atlas-Struktur, Ereignis-Karte und Problemliste laufen im Takt über die Fehlersicherung unter ihrem eigenen Namen; Hänger und Fehler darin nennen die richtige Funktion (#4009).

### Tests
- Tests für Zählung, Zeitfenster, Stufen, Texte und Benachrichtigung der Hänger-Sicherung, die laufende Funktion im Hauptthread und die Bremsen von Designer und Analyse (#4009).
