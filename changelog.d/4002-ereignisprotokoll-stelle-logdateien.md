### Neu
- Ereignisprotokoll: Die Spalte „Stelle“ nennt zu Ausgaben des Programms den Aufruf, der den Text geschrieben hat, auch mit `Format` zusammengesetzt; Doppelklick springt dorthin, bei mehreren Stellen über eine Auswahl. Eigene Logger nennt `debug.eventLog.outputRoutines` (#4002) <!-- whatsnew title="Ausgabe zur Stelle im Ereignisprotokoll" titleEn="From output to source in the event log" text="Die Spalte „Stelle“ zeigt, welcher Aufruf einen Text geschrieben hat. Doppelklick springt dorthin." textEn="The “Site” column shows which call wrote a text. Double-click jumps there." setting="DebugEventLogFindOutputSite" -->
- Ereignisprotokoll: „Logdatei mitlesen …“ liest die Logdateien des Programms während der Sitzung mit, je Startprofil (`logFiles` in der `.atlas` oder persönlich) oder ohne Profil je Projekt; Makros samt `$(OUTPUTDIR)`, Rotation und neu angelegte Dateien, Zeilen mit eigener Art „Log“ (#4002) <!-- whatsnew title="Logdateien beim Debuggen mitlesen" titleEn="Follow log files while debugging" text="Das Ereignisprotokoll zeigt neue Zeilen aus den Logdateien des Programms zwischen den Ausgaben." textEn="The event log shows new lines from the program's log files among the debug output." setting="DebugEventLog" -->

### Behoben
- Startprofile: Aktuelle Startoptionen unter einem vorhandenen Namen speichern behält die Schritte davor und danach und die Logdateien des Profils (#4002)

### Tests
- DUnitX-Tests für das Vormerken, Zusammenfassen und Auswählen der Stellen, erneutes Fragen ohne Antwort und bei halbem Index, Zeitstempel am Zeilenanfang, das Mitlesen (angefangene Zeilen, Rotation, Neuanlage, Sperre, Kodierung), den lesenden Thread, Liste und Makros der Logdateien, `logFiles` in `.atlas` und persönlichen Profilen, beide Dialogzustände (#4002)
