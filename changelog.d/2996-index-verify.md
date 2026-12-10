### Neu
- Index gegen den Compiler prüfen (#2996): `AtlasServer --check <Projekt> --index-verify <Ordner>` vergleicht den Symbolindex mit der XML-Ausgabe von dcc (`--doc`, `DCC_OutputXMLDocumentation`; die Machbarkeitsprobe mit Delphi 13 zeigte, dass das eine Deklarationsliste ist, `--symbol-report` nur eine Verwendungsliste und `--xml` mit einem fatalen Fehler abbricht). Je `.xml`-Datei die Unit gleichen Namens: fehlt im Index, nur im Index, andere Art, Sichtbarkeit, Parameterzahl und -typen, anderer Hinweis (`deprecated`, `platform`, `experimental`; der Text hinter `deprecated` steht nicht in der Ausgabe). `--index-verify-report <Datei>` schreibt den Bericht (Markdown, mit Endung `.json` JSON); Exit-Code 1 bei Abweichungen. Neue Units `Atlas.Common.Index.Verification` (+ `.Doc`, `.Report`) und `Core.Linter.IndexVerify`.

### Behoben
- `Tools/Probe-CompilerXml.ps1` las das Ergebnis von `Build-Ide.ps1` aus dem falschen Feld und meldete „Übersetzt: nein“ trotz erfolgreichem Bau.
