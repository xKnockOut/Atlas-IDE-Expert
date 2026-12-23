### Behoben
- `lock-without-finally` findet eine Sperre ohne `try … finally` auch direkt in `repeat … until` und im `else`-Teil eines `case`; bisher blieben beide Stellen still. Dasselbe gilt für die anderen Regeln, die Anweisungsfolgen lesen, etwa `thread-free-with-free-on-terminate`. Steht die Freigabe in der Bedingung hinter `until`, kommt der Befund ohne Korrektur.
