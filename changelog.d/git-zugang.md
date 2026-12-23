### Behoben
- Verlauf eines Symbols (`get_symbol_history`): Mit `diff.noprefix`, `diff.mnemonicPrefix` oder `color.ui = always` in der git-Konfiguration fehlte die Datei des Commits, und der Commit, der das Symbol angelegt hat, war nicht erkannt. Ebenso bei einer entfernten Zeile, die mit `-- ` beginnt.
- `--changed-lines` mit SVN: Eine neue Zeile, die mit `++ ` beginnt, galt als Name einer Datei; die geänderten Zeilen danach blieben ungeprüft.
