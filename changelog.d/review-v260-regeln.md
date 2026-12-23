### Behoben
- Prüfregel `stream-read-at-end`: Die Korrektur setzt `Position := 0` vor die Leseschleife statt hinein. Dort las jeder Durchlauf wieder vom Anfang, `repeat … until Gelesen = 0` endete nie. Ist vor der Schleife kein Platz für eine Anweisung, bleibt es beim Befund.
- Prüfregel `codepage-char-constant`: still bei Elementen von AnsiString, ShortString, `string[N]`, PAnsiChar und Arrays aus AnsiChar sowie in AnsiChar-Tabellen jeder Größe; Argumente eines Aufrufs gelten nicht mehr als sicher. Große Tabellen prüft sie schneller. Die Beschreibung verspricht keine Sammelkorrektur mit `--fix` mehr, und die Erklärung zu W1063 nennt die Regel.
- Hover und Typprüfungen kennen `S[i]` eines AnsiString oder ShortString als AnsiChar statt Char.
- Prüfregeln `exception-rewrapped` und `reraise-exception-object`: Eine schon beendete anonyme Methode vor dem `raise` verdeckt den Befund nicht mehr; am Dateiende lesen sie nicht mehr über den Text hinaus. `exception-rewrapped` ist in großen Units ohne Handler nicht mehr langsam.
- Prüfregel `deref-before-nil-check`: Der gezeigte Weg führt nicht mehr über eine Zuweisung mit `Create` als „Wert, der nil sein kann“.
