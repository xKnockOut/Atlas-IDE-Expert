### Geändert

- Die Foundation von Base enthält nur noch Verträge: Die Zugänge und Null-Objekte (Versionsverwaltung, Änderungsmarken, Maus-Verlauf, Schattentext-Anbieter) liegen in `Atlas.IDE.Base.Core.*`, die Kachel der Willkommensseite reicht ihr Steuerelement ohne VCL im Vertrag. `architecture-contract-content` prüft auch die Foundation der Anwendung und der Fachcode-Packages (#3091).
- Die Foundation der Versionsverwaltung bindet nur noch Verträge ein: Fundort und Prüfung der Werkzeuge, Zugang zum Server und die Daten von „Branch anlegen“ stehen in `Atlas.VersionControl.Repository.Contract`, die Projektzeile der Versionsverwaltung in `Atlas.Plugin.Projects.Contract.VersionControl` (#3091).
