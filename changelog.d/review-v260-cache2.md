### Behoben
- Die Prüfung einer einzelnen Datei (Commit-Hook), eines Unterordners oder mit einem anderen Profil verwirft den Befund-Cache des ganzen Projekts nicht mehr: Jeder Lauf dieser Art hat seine eigene Datei (`findings-<Format>-<Lauf>.atlasidx`). Atlas behält die acht zuletzt benutzten und löscht, was 30 Tage liegt.
- Statusseite über `server.statusPort`: Endet der Server, der sie anbietet, übernimmt ein anderer laufender Atlas-Server den Port nach wenigen Sekunden; bisher blieb die Seite weg, bis ein neuer Server startete.
