### Behoben
- Projektaufgaben mit Batchdateien (`.bat`, `.cmd`, auch als `cmd /c <Batchdatei>`) laufen in Ordnern wie `R&D`, und ein `&` oder `|` aus einem Datei- oder Ordnernamen in den Argumenten kann keinen Befehl mehr auslösen (#4364). Argumente mit `"`, `%` oder Steuerzeichen und Batchdateien in einem Ordner mit `%` im Namen lehnt Atlas ab und nennt sie in der Meldung; wer `%NAME%` braucht, schreibt es in die Batchdatei. Argumente mit Sonderzeichen, auch `=`, `,` und `;`, kommen in Anführungszeichen an (`%~1` liefert sie ohne), einfache Wörter wie `release` unverändert.
- Freie Befehlszeilen (`cmd /c type ${file} > log.txt`) laufen weiter wie geschrieben; setzt eine Variable `&`, `|`, `<`, `>`, `^`, `%` oder `"` ein, startet die Aufgabe nicht (#4364).

### Geändert
- „Projektaufgaben einrichten …“ trägt Batchdateien selbst als Befehl ein statt `cmd` mit `/c` (#4364). Batchdateien starten ohne die AutoRun-Befehle und ohne verzögerte Ersetzung (`!NAME!`) aus der Registry.
