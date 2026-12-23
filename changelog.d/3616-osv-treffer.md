### Experimentell
- Der Abgleich mit OSV.dev liest auch CVSS-4.0-Vektoren: Lücken, zu denen es nur diese Angabe gibt, hatten bisher den Schweregrad „unbekannt“ und kamen damit nie als Fehler an. Trägt eine Lücke mehrere Vektoren, zählt der höchste Wert (#3616)

### Tests
- CVSS 4.0 gegen Werte der Referenz von FIRST, dazu gekürzte echte Antworten von OSV.dev unter `Tests/Data/Osv` (#3616)
