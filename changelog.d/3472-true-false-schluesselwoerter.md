### Verbessert

- Vervollständigung: Wo ein `Boolean` erwartet wird (`B := `, Argument, Anfang einer Bedingung nach `if`, `while`, `until`), passen `True` und `False` und stehen vorn, auch schon ohne Eingabe. In einer leeren Anweisungszeile bietet Strg+Leer die Schlüsselwörter für den Anfang einer Anweisung (`begin`, `if`, `for` …) an, `string` gibt es auch in Anweisungen (Typumwandlung). Abschaltbar wie bisher mit `completion.keywords` (#3472).
