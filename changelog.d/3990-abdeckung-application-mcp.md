### Behoben
- `get_mutants` im Linux-Server: Ohne `operators` (oder mit leerem Text) fand das Werkzeug keine Mutanten, weil Free Pascal den leeren Text in einen leeren Eintrag teilt; leere Einträge zählen jetzt nicht, ohne Angabe gelten alle Operatoren (Teil von #3990)

### Tests
- MCP-Werkzeuge über den eingerichteten Server (`ConfigureServer`) an einem kleinen Projekt (neue Testhilfe `Atlas.Tests.McpProject`): `get_architecture`, `find_path`, `split_unit`, `split_units`, die Prüf-, Projekt-, Navigations-, Bericht-, Test-, Build-, Debug-, Test-Design- und Bearbeitungswerkzeuge samt Fehlern der Argumente; `ConfigureServer` mit abgeschalteten Werkzeugen, `--restricted`, `batch`, Nachladen geänderter Dateien und Prompts (Teil von #3990)
