### Neu
- Prüfregel `dunitx-assert-pass` (#3321, Hinweis): `Assert.Pass` beendet den Test über eine Ausnahme, die der Leckmonitor von DUnitX als Leck zählt. Die Schnellkorrektur von `dunitx-test-without-assert` und die Vorlage „newtest“ fügen jetzt `Assert.Fail('Prüfung fehlt')` ein statt `Assert.Pass`; die vorhandenen Aufrufe in den Tests sind ersetzt.
