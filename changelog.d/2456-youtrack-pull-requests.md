### Neu
- Reiter „Entwicklung“ der Issue-Vorschau zeigt bei YouTrack auch die Pull Requests aus der VCS-Anbindung: „Pull Requests (aus YouTrack, 2)“ mit Kennung oder Nummer, Titel, Branch, Autor und Zustand (offen, gemergt, geschlossen). Den Zustand liest Atlas aus den Aktivitäten des Issues; liefert YouTrack keinen, steht „Zustand unbekannt“. Ein Doppelklick öffnet den Pull Request nur, wenn seine Adresse mit https zu github.com, gitlab.com, bitbucket.org oder zum Server eines eingetragenen Trackers führt, sonst nennt der Reiter, dass ein Link fehlt (#2456)

### Behoben
- Reiter „Entwicklung“ mit YouTrack: Die verknüpften Änderungen nennen ihren Autor; Atlas las ihn bisher aus einem Feld, das es laut Doku von YouTrack nicht gibt (#2456)
- Reiter „Entwicklung“ mit YouTrack: Pull Requests erscheinen nicht mehr als verknüpfte Änderung ohne Hash (#2456)

### Tests
- DUnitX-Tests für Pull Requests aus YouTrack: gemischte Liste, Zustandswechsel, Zusammenführen doppelter Einträge, Rückfall bei abgelehnten Feldern, gemeinsame Zeitgrenze, gescheiterte zweite Abfrage, dazu die Adressen, die ein Link werden dürfen, und die Zeilen im Reiter (#2456)
