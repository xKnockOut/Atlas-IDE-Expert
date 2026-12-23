### Behoben
- Versionsverwaltung (Git): Zeilen- und Methodenhistorie funktionieren wieder für Units in Windows-1252 mit Umlauten; auch alte Commit-Nachrichten, die kein UTF-8 sind, bringen Verlauf und eingehende Commits nicht mehr zum Scheitern.
- Versionsverwaltung (Git): Große Ausgaben, etwa die Zeilenhistorie langer Units, liest Atlas unter Windows schneller; bisher bremste der kleine Puffer.
- Branch wechseln oder anlegen und Pull (Git): Schritte, die viele Dateien schreiben, haben 10 Minuten statt des kurzen Zeitlimits. Bricht einer trotzdem ab, entfernt Atlas seine liegen gebliebene `.git/index.lock`. Pull begrenzt nur noch den Abruf auf 2 Minuten, nicht mehr das Auschecken.
- `svn update` und Branch wechseln (SVN) haben 10 Minuten; nach einem Abbruch hebt Atlas mit `svn cleanup` die Sperren auf, statt eine Arbeitskopie zu hinterlassen, in der jeder weitere Aufruf mit E155004 endet. Unvollständige Ordner danach zählen nicht als eigene Änderung.
- SVN-Externals mit Umlauten überstehen das Festschreiben und das Anlegen eines Branchs. In einem Gesamt-Checkout gelten beim Anlegen nur die Externals des eigenen Branchs; bisher brach der Vorgang ab, nachdem der Branch schon auf dem Server lag.
- Fenster „Arbeitskopien“ (SVN): Bei Projekten unterhalb der Repository-Wurzel stimmen die Pfade der Externals mit `../`, und „Server prüfen“ funktioniert auch bei Pfaden mit Leerzeichen.
- Baumkonflikte und Konflikte der Eigenschaften von SVN gelten als Konflikt.
- SVN: Eine Datei, deren Name mit „-“ beginnt, gilt nicht mehr als Option. Mit einem passenden Namen konnte ein fremdes Repository so beim Anzeigen der Zeilenhistorie und beim Hotspots-Bericht ein Programm starten.
- Zeilenhistorie und Hotspots mit SVN starten nicht mehr das eigene Vergleichsprogramm des Benutzers (`diff-cmd`).
- Hotspots mit SVN: Der Ordner der Arbeitskopie darf ein „@“ enthalten.

### Tests
- Zeitlimits, Sperren und Aufräumen nach einem Abbruch, Kodierungen und Pfade mit Umlaut, Leerzeichen, „@“ und „-“; dazu Merge, Pull, Vormerken, „Konflikt gelöst“, Branches löschen, Externals und Gesamt-Checkout mit echtem git und svn.
