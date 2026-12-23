### Behoben
- `Tools/Build-Ide.ps1` ohne `-Json`: Lehnt die Bau-IDE ein Projekt ab, steht der Grund im Bericht; das Skript brach dort mit „Cannot bind argument to parameter 'Path'“ ab und verschwieg auch die Meldungen der folgenden Projekte.
