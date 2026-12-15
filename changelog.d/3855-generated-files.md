### Neu
- MCP-Werkzeug `get_generated_files`: nennt die von der CI erzeugten Dateien samt erzeugendem Skript und ob der aktuelle Branch sie gegenüber dem Integrationsbranch geändert hat; die Liste steht in `Tools/CI/generated-files.json`, die auch `Tools/Check-GeneratedUntouched.ps1` liest (#3855).

### Tests
- `Core.GeneratedFiles.Tests` und Adapter-Test für `get_generated_files` (#3855).
