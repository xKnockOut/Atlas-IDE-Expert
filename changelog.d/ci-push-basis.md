### Behoben
- CI: Der Job „pruefungen“ brach bei jedem Push auf `Prepare/**` mit „-Base fehlt“ ab, weil es dort keinen Vergleichsstand gibt; die Prüfung auf unveränderte erzeugte Dateien läuft jetzt nur in Pull Requests, das Erzeugen weiterhin auch beim Push
