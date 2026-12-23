# Antworten von OSV.dev für die Tests des Schwachstellen-Abgleichs (#3616)

Echte Antworten von <https://api.osv.dev/v1/query> vom 2026-12-23, gekürzt: wenige Treffer je Datei, `affected` nur mit
einigen Fassungen, `details` und `references` ohne Bedeutung für die Tests entfernt. Kennungen, Aliasse, Schweregrade
und die Frage, ob die gefragte Fassung aufgeführt ist, sind unverändert. Der Dateiname nennt Bibliothek und Fassung;
`-bitnami` ist die Antwort des Ökosystems Bitnami, `-fork` die zum Repository `kzalewski/openssl-1.1.1`, ohne Zusatz die
zum Repository des Herstellers. `{}` ist die vollständige Antwort ohne Treffer.

Quellen der Einträge: CVE-Liste (über OSV.dev) und Bitnami Vulnerability Database (Apache License 2.0). Die Dateien
werden nur von den Tests gelesen (`TTestData.Fixture('Osv', …)`), nicht ausgeliefert.
