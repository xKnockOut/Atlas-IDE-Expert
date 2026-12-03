### Behoben

- Einrückung beim Tippen (#3325): Das erste Strg+Z direkt nach Enter nimmt nur die Einrückung von Atlas zurück, der Zeilenumbruch bleibt; das zweite Strg+Z nimmt ihn zurück. Das gilt auch, wenn die IDE beides mit „Gruppiertes Rückgängig“ zu einem Schritt zusammenlegt oder einen Cursorsprung davorschiebt.
- Regel `loop-invariant-call`: still, wenn die Schleife eine Methode am Empfänger der Eigenschaft aufruft (`while (S.Text <> X) and S.Step(True)`, `while L.Text <> '' do L.Delete(0)`).
