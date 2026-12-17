### Neu
- Doku-Abdeckung für alle Sichtbarkeiten und Units (#4023): `AtlasServer --doc-coverage` nimmt `--doc-visibility published|public|protected|all` (Vorgabe `public`), `get_doc_coverage` kennt `visibility` `all`; `all` zählt auch `private` und `strict private`. Jede Unit zählt dazu als eigenes Mitglied (Art `unit`), dokumentiert mit einem `///`-Block mit `<summary>` über `unit …;`. `--doc-coverage` zählt auch Units des Ziels, die in keinem Projekt der Gruppe stehen (etwa nur für den Linux-Server übersetzte)
- Hover über einem Unit-Namen (etwa im uses-Eintrag) und die Unit-Seite der Atlas-Doku (`--doc-serve`, Doku-Browser) zeigen den `<summary>` über `unit …;` (#4023)

### Tests
- Doku-Abdeckung mit `all` und Unit-Kopf, Erkennen des Unit-Kopfs hinter Kommentaren und BOM, `--doc-visibility`, `get_doc_coverage` mit `all`, Unit-Doku im Hover und auf der Unit-Seite, Units außerhalb der Projekte (#4023)
