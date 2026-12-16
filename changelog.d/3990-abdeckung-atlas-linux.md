### Behoben
- Linux-Server: Der Dateibeobachter hing nach der ersten Meldung, und das Beenden wartete auf ihn (der inotify-Deskriptor war blockierend, weil inotify_init1 der FPC-RTL die Flags verwirft); ein fehlgeschlagener Compilerlauf meldete Exit-Code 0 statt seines Codes (TProcess.ExitCode wertete den Code doppelt aus) (#3990)

### Tests
- Linux-Adapter (Atlas.Linux): neue FPC-Tests für Prozessstart und Abbruch, Standard-Streams samt geschlossener Pipe als EJsonRpcPeerClosed, Debug-Ausgabe, Prozessinfo, Aufrufketten, Dateibeobachter (Nachsehen ohne inotify, neue Dateiliste, Fehler im Rückruf), Pfade ohne Verknüpfungen, Loopback-Socket (belegter Port, geschlossene Gegenseite), Prozessliste und Elternprozess-Beobachter (#3990)
