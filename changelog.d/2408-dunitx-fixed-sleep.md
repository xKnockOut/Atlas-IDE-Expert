### Neu
- Prüfregel `dunitx-fixed-sleep` (#2408, Hinweis): feste Wartezeit (`Sleep`, `SleepEx`, `TThread.Sleep`) in einer Testmethode, einem Setup oder TearDown außerhalb von Schleifen und anonymen Methoden. Stattdessen auf eine Bedingung warten.
- Neue Test-Hilfsunit `Atlas.Testing.Wait` (Setup/Vorlagen): `TWait.ForCondition(Bedingung, Zeitgrenze, Beschreibung)` prüft in kurzen Abständen, lässt Hauptthread-Einträge laufen und meldet nach der Zeitgrenze, worauf gewartet wurde.
