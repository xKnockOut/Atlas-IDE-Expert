### Neu
- Prüfregel `dunitx-willraise-any` (#2407, Hinweis): `Assert.WillRaise` ohne Ausnahmeklasse und `Assert.WillRaiseAny` sind auch bei jeder anderen Ausnahme grün (Zugriffsverletzung, `EListError`). Die Schnellkorrektur setzt die Klasse ein, wenn die Raise-Analyse genau eine kennt.
