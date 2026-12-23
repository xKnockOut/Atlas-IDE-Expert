### Experimentell
- Der Abgleich mit OSV.dev fragt zu den mitgelieferten DLLs zwei Quellen und führt die Treffer zusammen: SQLite und PostgreSQL auch bei Bitnami (zu Korrekturfassungen wie SQLite 3.45.1 oder PostgreSQL 16.1 gab es bisher nie Treffer), OpenSSL auch in einem zweiten Repository (zu 3.x fehlte ein großer Teil). Dieselbe Schwachstelle zählt einmal, mit CVE-Kennung und höherem Schweregrad. Bleibt eine Abfrage ohne Antwort, gilt die Komponente nicht als geprüft. Gemerkte Antworten der bisherigen Fassung gelten nicht mehr, Atlas fragt einmal neu (#3616)
- Bibliotheken mit einer Package-URL der Art `pkg:github`, `pkg:gitlab` oder `pkg:bitbucket` fragt der Abgleich jetzt als Git-Repository mit dem Tag aus der Package-URL (mit und ohne `v`); bisher galten sie als „nicht zu beantworten“. Package-URLs von Paketregistern gehen ohne Qualifier und Unterpfad hinaus. Arten, die OSV.dev nicht führt (`pkg:generic`, `pkg:conan`), stehen als nicht geprüft im Bericht statt als „keine Treffer“ (#3616)
- Zu OpenSSL vor 3.0 und zu MySQL sagen Bericht, Prüfregel und Release-Wächter, dass OSV.dev keine verlässliche Auskunft gibt, auch wenn es keine Treffer gibt; in JSON steht dafür `unreliable` (#3616)
- Der Abgleich mit OSV.dev liest auch CVSS-4.0-Vektoren: Lücken, zu denen es nur diese Angabe gibt, hatten bisher den Schweregrad „unbekannt“ und kamen damit nie als Fehler an. Trägt eine Lücke mehrere Vektoren, zählt der höchste Wert (#3616)

### Tests
- CVSS 4.0 gegen Werte der Referenz von FIRST, dazu gekürzte echte Antworten von OSV.dev unter `Tests/Data/Osv` (#3616)
