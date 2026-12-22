### Neu
- Fenster „Atlas-Branches“ (#2586, `vcs.branches.show`, Vorgabe an): *Ansicht › Atlas › Branches* bzw. „Branches anzeigen“ listet die Branches des aktiven Projekts (Git, SVN) mit Stand, voraus und zurück gegenüber einer wählbaren Basis, letztem Commit, Autor und Issue. „Umschalten“ fragt bei lokalen Änderungen nach; „Gemergte löschen …“ und „Auswahl löschen …“ zeigen vorher alle Befehle und schreiben die letzten Stände in eine Wiederherstellungsliste, entfernte Branches und `git branch -D` nur mit eigenem Häkchen. Vor dem Löschen liest Atlas den Stand neu; Branches mit neuen Commits bleiben stehen.

### Tests
- Branch-Übersicht: Lesen, Messen und Umschalten mit aufgezeichneten Antworten, Reihenfolge, Filter und Sperren, Texte und Zellen, Löschdialog, Fenster, Wiederherstellungsdatei, Issue je Branch, Einstellung (#2586)
