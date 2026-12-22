### Tests
- Neue Tests für die MCP-Werkzeuge der IDE, `get_hotspots`, `run_tests`, `generate_sbom` und `check_ci`, für die Debugger-Befehle des Servers, die Editor-Refactorings, die Schnellbefehle über den Editor und Gehe-zu-Definition, Datenfluss und CodeLens (#3990)
- Sieben Testunits, die bisher nur unter Windows liefen, laufen jetzt auch unter Linux in jedem Pull Request (#3990)
- `Check-TestCoverage.ps1` meldet Testmethoden ohne `[Test]`; vier davon liefen bisher nie und laufen jetzt mit (#3990)
