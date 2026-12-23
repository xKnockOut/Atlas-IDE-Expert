### Behoben
- Bau-Zwilling, Auslöser `commit` und `idle`: Verwaltungsarbeit der Versionsverwaltung ohne neuen Stand (`git gc`, `git pack-refs`, ein gelöschter anderer Branch, `svn cleanup`) startet keinen Bau mehr und bricht keinen laufenden ab. Atlas fragt nach einer Änderung der Verwaltungsdaten im Hintergrund nach Branch und Revision und baut nur, wenn sie sich unterscheiden.
