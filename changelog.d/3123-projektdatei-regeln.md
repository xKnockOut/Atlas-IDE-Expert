### Neu
- Prüfregel `project-unit-not-listed` (#3123, Warnung): Eine Unit aus dem Projektordner wird vom Programm über uses erreicht, steht aber weder in der .dpr noch als DCCReference in der .dproj. Die Meldung nennt die Kette (Haupt → Kunden.Daten); Korrektur trägt die Unit in .dpr und .dproj ein.
- Prüfregel `project-unit-orphan` (#3124, Hinweis, Standard aus, Profil strict): .pas unterhalb des Projektordners, die das Programm nicht erreicht und die in keinem Projekt der Gruppe steht; Optionen `scope` und `exclude`.
- Prüfregel `project-files-out-of-sync` (#3125, Warnung): .dpr bzw. .dpk und .dproj weichen ab (Eintrag ohne DCCReference, DCCReference ohne Eintrag oder auf eine fehlende Datei, verschiedenes Formular, fremde MainSource, requires gegen .dcp); Korrekturen gleichen die .dproj an.
- Prüfregel `project-source-layout` (#3126, Hinweis): Aufbau der .dpr, den die IDE erwartet (Projektname gleich Dateiname, `{$R *.res}`, `Application.Initialize` vor dem ersten `CreateForm`, Projekteinträge nur in der ersten uses-Klausel); Option `cases`.
- Prüfregel `search-path-invalid` (#3127, Hinweis): doppelter oder nicht vorhandener Ordner in den Suchpfadlisten der .dproj je Konfiguration und Plattform; Option `paths`, Korrektur entfernt den Eintrag.

### Geändert
- `exclude` als String statt Liste an einer Regel in `atlas.json` wird jetzt gemeldet (#3124).
