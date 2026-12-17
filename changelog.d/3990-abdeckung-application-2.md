### Tests
- Unter FPC laufen jetzt auch `Editing.DocumentLinks.Tests`, `Editing.TestUnits.Protocol.Tests` und `Mcp.Paths.Tests` (Pfade mit Wurzel und Trenner der Plattform) und zählen zur Testabdeckung; der Pfadwächter der MCP-Werkzeuge ist damit auch im Linux-Server geprüft (Teil von #3990)
- Farbvorschau und Farbwähler (`textDocument/documentColor`, `textDocument/colorPresentation`) über den Dispatcher: Fundstellen mit Bereich und Farbe, unbekanntes Dokument, Format der Fundstelle beim Zurückschreiben, Hex ohne Fundstelle, fehlende Felder als InvalidParams (Teil von #3990)
