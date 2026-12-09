### Neu
- Index-Cache für die CI und frische Cloud-Umgebungen (#2995): Die Prüfläufe der Plugin-Packages in `linux-server.yml` stellen den Symbolindex von `main-merging` bzw. `main` wieder her (`actions/cache`, Schlüssel `atlas-index-f<Formatversion>-t<Teil>-<sha>`) und lesen nur geänderte Units neu; `Tools/Linux/Check-PluginPackages.sh` nimmt dafür `--index-cache <Ordner>` und reicht ihn an jeden `AtlasServer`-Aufruf weiter. Auf `main` landet der Index zusätzlich als `AtlasIndex-f<Format>-x86_64-linux.tar.xz` im Release `cloud-linux`; das neue `Tools/Linux/Fetch-IndexCache.sh` (mit `--help`) lädt ihn nach `Build-AtlasServer.sh` in den Cache-Ordner des Servers. Fehlt der Cache oder passt er nicht (Formatversion, Pfad, beschädigt), baut der Server den Index wie bisher auf.

### Geändert
- `AtlasServer --check` meldet auf stderr, wie viele Units aus dem Index-Cache kamen („Symbolindex: 6547 Units in 6,4 s (6547 aus dem Cache)“).
- `Build-AtlasServer.sh`: Die Hilfen für das Release `cloud-linux` (`github_repo`, `fetch_asset`) liegen in `Tools/Linux/Release-Assets.sh` und werden von `Fetch-IndexCache.sh` mitbenutzt.
