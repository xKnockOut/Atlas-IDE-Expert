### Neu
- Bau-Zwilling, Teil 2 Stufe 3 (#2303): Auslöser `build.twin.trigger` (Optionen › Compiler). `commit` startet den Zwilling, sobald sich der Stand der Arbeitskopie ändert (Commit, Pull, Wechsel des Branchs), `idle` nach dem Speichern, wenn eine Minute lang keine Eingabe kam; `manual` (Vorgabe) wie bisher nur über den Befehl. Der Start der IDE löst nichts aus; solange in der eigenen IDE ein Build, eine Compilerprüfung oder der Debugger läuft, wartet der Auslöser. Kommt ein neuer Stand während eines Laufs, bricht Atlas ihn ab und beginnt neu. Ein automatischer Lauf zeigt sein Ergebnis nur im Statusfeld, ohne Fenster.

### Tests
- Auslöser des Bau-Zwillings (erster Takt, commit, idle mit Ruhezeit, Warten auf den eigenen Build, ein Lauf je Stand), Neustart des laufenden Zwillings ohne Ergebnis des abgebrochenen Laufs und die Einstellung `build.twin.trigger` (#2303).
