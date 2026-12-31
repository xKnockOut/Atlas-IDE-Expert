### Behoben
- Issues und Zeiterfassung: acht Fehler behoben (#4594).
  - YouTrack-Adressen mit angehängtem Titel („…/issue/ATL-12/mein-titel“) ergeben die richtige Kennung.
  - Die Kachel „Meine Issues“ nennt alle gezählten Treffer; ist die Zahl unbekannt, steht dort „10+“ statt „10“.
  - Nach dem Abbruch des ersten Ladens bleibt im Issue-Fenster „Wird geladen …“ nicht mehr stehen, und „Aktualisieren“ lädt neu.
  - „Issue anlegen“: Ein von Hand geändertes Projekt lädt seine eigenen Vorlagen, Meilensteine und Felder; die des vorigen gehen nicht mehr an das neue Repository.
  - Testergebnisse: Nach einem neuen Lauf bleibt derselbe fehlgeschlagene Test gewählt.
  - Zeit buchen und Issue beenden: Kommen Rechte oder Arbeitstypen erst nach dem Schließen, greift Atlas nicht mehr auf den freigegebenen Dialog zu.
  - Issue-Formulare mit einem Apostroph im Text oder Kommentar („won't fix“) werden gelesen.
  - Ein Repository auf einem Server mit ähnlichem Namen (github.firma.de statt github.com) gilt nicht mehr als dasselbe.
