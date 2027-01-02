### Behoben

- MCP-Werkzeug `run_tests`: Ein Projekt außerhalb des Arbeitsordners oder ohne DUnitX startet nicht mehr, sondern meldet den Grund (#4339)
- MCP-Server: `mcp.statistics: false` gilt jetzt; bisher zählte und schrieb er trotzdem, weil er die Einstellung vor dem Laden las (#4339)
- Abgebrochene Anfragen beenden auch die Suche nach „Wirkungen“ (Hover, `get_declaration`) (#4339)
