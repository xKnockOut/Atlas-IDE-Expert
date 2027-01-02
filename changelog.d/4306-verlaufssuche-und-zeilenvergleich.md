### Behoben
- Suche im Verlauf (#4306): Der Knopf „In Meldungen“ beginnt eine fertige Suche neu, etwa nach einem eigenen Commit oder Pull. Enter lässt die fertige Liste stehen.
- Suche im Verlauf (#4306): Reguläre Ausdrücke mit Punkt, `[^…]` oder `\w` finden auch Umlaute in ANSI-Units.
- Zeilenvergleich (#4306): In sehr großen Texten ganz ohne einmalige Zeilen gelten nur noch die geänderten Zeilen als geändert statt des ganzen Textes.
- Unit-Suche (#4306): Der Git-Zustand in der Vorschau beachtet `vcs.git.path` und bricht nach zehn Sekunden ab, wenn git hängt.
