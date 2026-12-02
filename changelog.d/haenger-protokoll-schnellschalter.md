### Behoben

- Ein im Editor offenes Diagnoseprotokoll meldete sich im Sekundentakt als „extern geändert“: Die Protokollzeile über die Änderung war selbst wieder eine Änderung. Für die eigene Protokolldatei schreibt Atlas keine solche Zeile mehr.
- Menü Atlas und Einstellungspalette: Der Zustand der Schnellschalter las für jeden Schalter alle Einstellungen neu und das Öffnen des Menüs dauerte bis zu einer Sekunde. Die Einstellungen werden jetzt einmal je Abfrage gelesen.
- Atlas-Struktur: Beim Neuaufbau des Baums (z. B. Formular mit rund 1 500 Komponenten) setzte Atlas das Symbol jeder Zeile einzeln, das dauerte mehrere Sekunden. Symbole kommen jetzt erst beim Zeichnen und nur für sichtbare Zeilen.
- Ereignis-Karte: Für jeden Handler wurde die ganze Unit nach seinem Rumpf durchsucht, bei großen Formularen sekundenlang und bei jeder Änderung der Unit erneut. Die Rümpfe werden jetzt in einem Durchlauf gefunden.
- Brotkrumenleiste: In großen Units wurde jedes Wort gegen alle Routinen geprüft und einzeln an die Liste angehängt (bis 0,6 s je Änderung). Beides ist jetzt linear.
- Fehler der IDE (`problems.ideErrors`): Der Abruf lässt Delphi im Hauptthread kompilieren und hielt die IDE in großen Projekten bis 30 s an. Dauert ein Abruf länger als 2 s, fragt Atlas in dieser Sitzung nicht mehr nach und sagt es einmal im Meldungsfenster.
