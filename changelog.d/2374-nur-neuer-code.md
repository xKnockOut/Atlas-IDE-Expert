### Experimentell
- Atlas-Prüfung „Nur neuer Code“, erster Teil (#2374): Der Filter des Fensters kennt die geänderten Zeilen aus `atlas/changedLines` und lässt dann nur Befunde durch, die eine geänderte Zeile berühren (mehrzeilige mit irgendeiner Zeile, ganz neue Dateien vollständig); die Zähler je Art folgen ihm, dazu zählt die Ansicht „gesamt“ ohne ihn. Anfrage und Antwort von `atlas/changedLines` teilen sich „Nur neuer Code“ und „Geänderter Code ohne Test“ (Atlas.Plugin.Problems.NewCode). Schalter in der Werkzeugleiste, Auffrischen und Statuszeile folgen.
### Tests
- DUnitX-Tests für Befunde im, an der Grenze und außerhalb eines geänderten Bereichs, mehrzeilige Befunde, neue und unbekannte Dateien, Pfade mit `/`, Filter und Zähler „n neu · m gesamt“ (#2374).
