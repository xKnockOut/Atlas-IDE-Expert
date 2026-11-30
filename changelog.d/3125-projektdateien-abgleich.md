### Neu

- Prüfregel `project-files-out-of-sync`: meldet, wenn `.dpr` bzw. `.dpk` und `.dproj` auseinanderlaufen (Eintrag ohne `DCCReference` oder umgekehrt, `DCCReference` auf eine fehlende Datei, abweichendes Formular, falsches `MainSource`, bei Packages `requires` gegen `.dcp`-Verweise). Schnellkorrekturen tragen fehlende Einträge nach oder gleichen das Formular an (#3125).
