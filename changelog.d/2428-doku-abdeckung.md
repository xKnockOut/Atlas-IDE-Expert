### Neu

- Doku-Abdeckung (#2428): MCP-Werkzeug `get_doc_coverage` und `AtlasServer --doc-coverage <Pfad>` zählen dokumentierte Methoden, Konstruktoren, Properties und freie Routinen im interface-Teil (Sichtbarkeit wählbar, `override` und Properties ohne Typ ausgenommen, `<inheritdoc/>` und Doku am Rumpf zählen) gesamt und je Ordner bzw. Unit und nennen die Lücken nach Verwendungen. `--format json` liefert je Lücke Signatur, Datei und Zeile; `--fail-on 80` setzt eine Untergrenze für die CI.
