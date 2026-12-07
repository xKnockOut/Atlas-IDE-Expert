### Behoben
- Schnellbefehle wie `/helper` wirkten in großen Units oft nicht („Schnellbefehl: keine Antwort“): Das Plugin verwarf Antworten nach 3 s, jetzt nach 10 s wie das Zeitlimit des Servers. Der Server zerlegt für die Prüfung der Befehlszeile nur den Text bis dorthin. Jeder Schnellbefehl schreibt seine Zeiten ins Protokoll (#3608).
