### Behoben
- Zeilenvergleich großer Dateien: Lagen die erste und die letzte Änderung mehr als etwa 2000 Zeilen auseinander, galt alles dazwischen als ein geänderter Block. Änderungsmarken, „Block zurücksetzen“, Gliederungsvergleich und die Vorschau geänderter Dateien zeigen jetzt auch dort nur die geänderten Zeilen (#898)
- Änderungsmarken: Nach einem Bildlauf öffnete ein Klick auf eine Marke manchmal nichts, weil an derselben Stelle noch eine alte vermerkt war (#507)

### Tests
- DUnitX-Tests: Zufällige Änderungen in kleinen und großen Texten, die Blöcke führen immer vom alten zum neuen Text; 20.000 Zeilen als Benchmark (#898)
