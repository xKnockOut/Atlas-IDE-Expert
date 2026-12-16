### Behoben
- Branch anlegen: Folgt der Hauptbranch einem anderen Remote als origin (z. B. `upstream`), nannte die Auswahl der Basis trotzdem „origin/<Hauptbranch>“, obwohl Atlas vom Remote des Hauptbranchs abruft und abzweigt; jetzt steht dort der richtige Remote (Teil von #3990)

### Tests
- Versionsverwaltung (Hosting): Texte und Vorgaben von „Branch anlegen“ (Basis, Schritte, Externals, Ablageort, Hinweise, Fortschritt, Fehlermeldung), Zellen und Meldungen des Fensters „Arbeitskopien“ sowie Alter, Historienzeile, Commit-Hinweis und alter Stand der Änderungsmarken liegen in eigenen Units ohne VCL und laufen unter FPC; Abdeckung des Bereichs 100 % statt 48 % (Teil von #3990)
