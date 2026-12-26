### Behoben
- Update: AtlasUpdate prüft beim Laden auch die Adresse jeder Weiterleitung (nur https, nur GitHub und sein Dateispeicher, höchstens fünf) und nimmt keine Cookies mehr an; bisher galt die Prüfung nur für die erste Adresse.
- Suche über Dateien: Dateimasken mit einem Emoji hinter `*` finden ihre Dateien, und umgekehrte Zeichenmengen (`foo[!a]`) lesen nicht mehr über das Ende des Namens hinaus.
