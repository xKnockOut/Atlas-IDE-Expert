### Behoben

- Fenster „Atlas-Prüfung“ hält die IDE nicht mehr an (#3284): Die Zeilen ungeöffneter Units für die Spalte „Zeile“ liest ein eigener Thread und hält sie je Datei und Änderungszeit; vorher las jeder Neuaufbau sie im Hauptthread von der Platte (bei großen Projekten und Netzlaufwerken Hänger von mehreren Sekunden). Im Diagnose-Fenster zählt der Takt des Fensters jetzt zu „Probleme“, das Öffnen einer Unit beim Sprung zu einem Befund zur IDE.
