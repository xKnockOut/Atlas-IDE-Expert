### Behoben

- SBOM: `sqlite3.dll` meldet drei Schwachstellen nicht mehr, die in der gefundenen Fassung schon behoben sind (CVE-2024-0232, CVE-2025-29088, CVE-2025-6965). Die Datenbank nennt dort keine behobene Fassung und meldete sie bisher auch zur neuesten.
- Beim Einfügen von Code schlägt Atlas für Namen aus System (`TArray<T>`, `TMonitor`) keine weitere Unit mehr vor.
- MCP: Liegt der Arbeitsordner hinter einer Verknüpfung im Netz, sind seine Dateien unter beiden Pfaden lesbar. Pfade mit dem Vorsatz `\\?\` gelten wie ohne ihn.
- Atlas-Branches: Das Umschalten auf einen Branch, den es nur auf dem Server gibt, bricht in großen Repositorys nicht mehr nach wenigen Sekunden ab.
- Sitzungen je Branch: Wechselt `svn switch` zwischen zwei Branches desselben Ordners, wartet Atlas auch dort, bis der Wechsel fertig ist.
- Wirkungen: „kein VCL“ fehlt nicht mehr, nur weil eine Routine eingebaute Aufrufe wie `Length` oder `Exit` enthält.
