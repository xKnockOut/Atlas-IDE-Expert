### Behoben
- Testfall-Entwurf (#3570): Parameter vom Typ einer Klasse bekamen `Default(TKunde)`, also nil, und der Entwurf endete mit einer Zugriffsverletzung statt mit seiner Meldung. Jetzt legt der Entwurf ein Objekt an (öffentlicher Konstruktor mit den wenigsten Argumenten, Platzhalterwerte) und gibt es im `finally` frei; ohne öffentlichen Konstruktor bleibt `nil` mit Hinweis. Klassen aus Units im uses findet er über den Index. Auch das lokale Objekt unter Test entsteht jetzt, wenn sein Konstruktor Argumente braucht.

### Geändert
- Testfall-Entwurf: Lokale Variablen heißen nach der Namensregel mit `m` (`mMenge`, `mActual`, `mSubject`).
