### Behoben
- Linux-Server: Ein zweiter Server schreibt nicht mehr in dieselbe Logdatei wie der erste, sondern weicht wie unter Windows auf die Datei mit Prozess-ID aus; ohne Fortschreiben leert er die belegte Datei nicht mehr. Groß-/Kleinschreibung von Umlauten (AnsiLowerCase, AnsiUpperCase) hängt unter Linux nicht mehr an der Locale, Dokumentschlüssel für Windows-Pfade mit Umlauten stimmen auch ohne LANG (#3990)

### Tests
- 6 weitere Testunits laufen unter Free Pascal: Uris, RotatingFileStream, ExitWatch, Guard, LogRedaction, Setup.Checklist. Unter FPC sperrt ein benannter TMutex über flock, TComponent.Notification mit nil stürzt nicht mehr ab; die übrigen Einträge in FpcTestsOffen.txt nennen die gemessene Ursache (#3990)
