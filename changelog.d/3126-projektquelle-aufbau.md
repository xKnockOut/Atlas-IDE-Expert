### Neu

- Prüfregel `project-source-layout` (Hinweis, Standard an): meldet in der `.dpr` einen Aufbau, den die IDE beim Pflegen der Projektquelle nicht erwartet: Projektname weicht vom Dateinamen ab, `{$R *.res}` fehlt, `Application.Initialize` fehlt oder steht nach dem ersten `CreateForm`, Projekteintrag in einer zweiten `uses`-Klausel. Option `cases` wählt die Fälle; Schnellkorrekturen für Name, Ressource und `Initialize` (#3126).
