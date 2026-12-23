### Neu
- Selbsttest „Entladen“ (#3926): Der Satz `unload` meldet jedes Modul von Atlas in der laufenden IDE ab, während eine Vervollständigung offen ist, und wieder an. Er nennt jeden Aufruf, der das Modul danach noch erreicht, mit Methode und Weg (Zeitgeber, eingereihter Aufruf, Ereignis, Serverantwort) und vergleicht den Zustand mit vorher. `unload-packages` entlädt die Packages wirklich. Neue Schritte `unload`, `load` und `hold`, `forEachModule` und die Prüfpunkte `module.lateCalls` und `module.state` ([docs/Selbsttest.md](docs/Selbsttest.md)).

### Behoben
- Meldet sich ein Modul in der laufenden IDE ab und wieder an, zeichnen Klammerpaare und haftender Kopf danach wieder, die Willkommensseite aktualisiert sich, und der Eintrag bei Smart CodeInsight kommt zurück (#3926). Vorher blockierte ein beim Abmelden verworfener Eintrag der Warteschlange alle späteren.
