### Geändert
- Prüfung: `unused-public-member` wertet String-Literale und Formularnamen je Datei nur noch einmal aus (über das Gedächtnis der Regeln), und die Namensauflösung merkt sich, welche Units Klassenhelfer enthalten. In einem Projekt mit 800 Formularen braucht die Regel 61 % weniger Zeit, die ganze Prüfung halbiert sich; die Befunde bleiben gleich.

### Tests
- `TPublicMemberNamesTests`: Literale und Formularnamen, Neuberechnung nur bei geändertem Text, Obergrenze.
