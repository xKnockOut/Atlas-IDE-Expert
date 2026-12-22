### Neu
- Testergebnisse vom Build-Server: neben Jenkins sind GitHub Actions, GitLab CI und TeamCity wählbar (`ci.provider` in der `.atlas`: `github`, `gitlab`, `teamcity`; Vorgabe ohne Eintrag `welcomePage.tests.ci.provider`, auch auf der Einstellungsseite Willkommensseite). Bei GitHub und GitLab genügt das Repository der Arbeitskopie (`origin`); `job` darf bei GitHub nur den Workflow nennen (`ci.yml`) (#1435).
- GitHub Actions: Testzahlen und Fehlschläge aus den JUnit- bzw. NUnit-Artefakten des Laufs, mehrere Artefakte (z. B. je Plattform) werden zusammengezählt. Läufe aus Forks und alte Versuche eines wiederholten Laufs zählen nicht (#1435).
- „Im Browser“ öffnet bei GitHub Actions und GitLab CI die Seite des einzelnen Laufs statt der Liste (#1435).
- „Zugang zum Build-Server hinterlegen …“ fragt je Anbieter, was er braucht: Benutzer und API-Token (Jenkins), dazu wahlweise nur ein Zugriffstoken (TeamCity), nur ein Token (GitHub, GitLab). GitHub Actions nutzt ohne eigenen Eintrag das Token des Issue-Trackers; öffentliche Repositorys gehen ohne Token (#1435).

### Geändert
- `.atlas`: Ein Abschnitt `ci` ohne `provider` nimmt den Anbieter aus `welcomePage.tests.ci.provider` statt fest Jenkins; die Vorgabe bleibt Jenkins (#1435).

### Tests
- `CiRepository.Tests`, `CiTestArchive.Tests`, `CiAuthorization.Tests`, `Access.Tests` und je Anbieter Anmeldung und Seite des Laufs; `System.Zip` läuft in den FPC-Tests über `Tools/Linux/Compat/AtlasZip.pas` (#1435).
