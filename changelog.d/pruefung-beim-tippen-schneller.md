### Geändert
- Atlas-Prüfung beim Tippen schneller: Die Regel `unused-public-member` merkt sich je Datei, wo ihre öffentlichen Mitglieder in den anderen Dateien gebraucht werden, und liest die anderen Dateien erst wieder, wenn sich eine davon oder die eigene Schnittstelle ändert. Im Atlas-Quelltext sinkt die Prüfzeit je Änderung von 1,6–2,0 s auf 0,8–1,0 s. Das Diagnoselog nennt bei `textDocument/diagnostic` jetzt die langsamste Regel und die Prüfdauer (`slowRule`, `checkMs`).

### Behoben
- „Für diesen Befund liegt gerade keine Korrektur vor“ beim Korrigieren mehrerer Befunde nacheinander: Alt+Enter und die Korrektur eines Befunds warten jetzt auf die Prüfung des geänderten Texts (bzw. stoßen sie an), statt nach 1,5 s ohne die Korrekturen der Regeln zu antworten. Die Glühbirne bleibt bei der kurzen Wartezeit.
