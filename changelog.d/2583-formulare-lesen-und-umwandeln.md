### Behoben
- Formulare mit Umlauten in Komponenten-, Klassen- oder Ereignisnamen (`btnLöschen`) liest Atlas jetzt vollständig: Bisher endete der Name vor dem Umlaut, und der Rest der Zeile galt als Fehler (#44).
- Binäre Formulare in Text umwandeln (#122): Gleitkommawerte stehen wie bei Delphi mit 18 Nachkommastellen da (`24.000000000000000000`), Werte vom Typ `Currency` als Zehntausendfaches (`125000c` für 12,5). Bisher schrieb Atlas `12.5c`, das Delphi als 0,00125 liest.
