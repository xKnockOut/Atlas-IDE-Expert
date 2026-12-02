### Behoben

- Ein im Editor offenes Diagnoseprotokoll meldete sich im Sekundentakt als „extern geändert“: Die Protokollzeile über die Änderung war selbst wieder eine Änderung. Für die eigene Protokolldatei schreibt Atlas keine solche Zeile mehr.
- Menü Atlas und Einstellungspalette: Der Zustand der Schnellschalter las für jeden Schalter alle Einstellungen neu und das Öffnen des Menüs dauerte bis zu einer Sekunde. Die Einstellungen werden jetzt einmal je Abfrage gelesen.
