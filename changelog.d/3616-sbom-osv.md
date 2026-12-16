### Experimentell
- `AtlasServer --sbom <Projekt> --vulnerabilities osv` fragt nach der Zusammenfassung bekannte Sicherheitslücken der Komponenten bei OSV.dev ab (opt-in, nur `--format text`): Bibliotheken mit Package-URL aus `sbom.components` und mitgelieferte DLLs, deren Dateiversion sich zuordnen lässt (OpenSSL, SQLite, MySQL-Client, libpq), mit Schweregrad je Treffer und dem Lebensende bekannter Fassungen ohne Updates (OpenSSL 1.0.2 …). Hinaus gehen nur Paketkennung und Version; ohne Netz ein klarer Grund statt eines Abbruchs. Prüfregel, Einstellung, Zwischenspeicher und Release-Wächter folgen (Teil von #3616)

### Tests
- Tests ohne Netz für CVSS-Grundwert, Paketkennungen der DLLs, Anfrage und Antwort von OSV.dev (nur Paketkennung und Version gehen hinaus), Bericht, curl-Adapter und `--vulnerabilities` (#3616)
