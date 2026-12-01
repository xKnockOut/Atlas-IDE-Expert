### Geändert

- Plugin: Neue Verträge in der Foundation von Base für die Module: `IAtlasHostServices` (Meldungen, Warnung, Diagnoselog, Serversitzung, Serverbefehle und -anfragen im Hintergrund, Felder der Statusleiste, aktive Projektdatei) und `IAtlasResultsItems` (Listen mit Kennungen im Ergebnisfenster; die Records `TAtlasResultsItem*` liegen jetzt in `Atlas.IDE.Base.Foundation.Results`) (#3093).
- Plugin: Gemeinsame Werttypen für Contracts der Features: `TTextPosition` liegt in `Atlas.Text.Lines.Contract`, `TLspTextPosition`, `TLspRange` und `TLspTextEdit` in `Atlas.Plugin.Lsp.Contract`, die Aufzählungen der Unterstreichung neu zugewiesener Variablen in `Atlas.Plugin.Settings.Contract`; die bisherigen Units führen sie als Alias weiter (#3093).
