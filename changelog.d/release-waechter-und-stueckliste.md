### Behoben
- Release-Wächter: Bekam die Prüfung der Stückliste (`build.sbom = afterRelease`) binnen 5 Sekunden keine brauchbare Antwort vom Atlas-Server, lief der Build still weiter wie bei einer Stückliste ohne Befunde. Jetzt steht „Stückliste nicht geprüft“ in der Meldungsgruppe „Atlas“; den Build hält das nie an
