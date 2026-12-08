### Neu
- Prüfregel `linear-lookup-in-loop` (#3319, Hinweis): `Contains` oder `IndexOf` auf einer ungeordneten Liste, die in derselben Schleife wächst (`if not L.Contains(X) then L.Add(X)`), wird quadratisch; die Meldung empfiehlt `THashSet<T>` bzw. `TDictionary`. Keine automatische Korrektur.
