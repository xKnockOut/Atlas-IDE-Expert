### Behoben
- Dateien und Ordner mit Umlauten gelten überall als dieselben, wenn sie einmal groß und einmal klein geschrieben sind (#4378): Baseline, Befund-Cache, Suchpfade der `.dproj`, Lesezeichen, Notizen, Haltepunkt-Sets und lokaler Verlauf vergleichen Pfade jetzt an einer gemeinsamen Stelle. Bisher ließ ein Teil der Funktionen nur A bis Z gleich gelten; ein Befund aus der Baseline konnte so wieder als neu erscheinen.
- Kosten einer Änderung: Die Anfrage an den Server nennt offene Dateien wieder mit ihrem Namen statt in Kleinbuchstaben (#4378).
