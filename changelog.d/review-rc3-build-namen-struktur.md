### Behoben
- Aufgaben-Zustimmung: Nach „Nicht jetzt“ oder „Für dieses Projekt nie“ baut Atlas das Projekt jetzt ohne die Aufgabe neu. Vorher blieb der erste Build abgebrochen und musste von Hand wiederholt werden.
- `unused-public-member` liest und vergleicht die Texte der anderen Units und Formulare je Prüflauf einmal statt für jedes Mitglied ohne Verwendung erneut.
- Atlas-Struktur: Nach dem Neuanlegen des Fensters (Themenwechsel, Umdocken) geht das Markieren der gewählten Komponente nur noch einmal durch den ganzen Baum, nicht bis zum nächsten Füllen jedes Mal.

### Tests
- Neubau nach „Nicht jetzt“ und „Nie“, ein Lesezugriff je Datei und Prüflauf, Markieren nach neuem Fenster.
