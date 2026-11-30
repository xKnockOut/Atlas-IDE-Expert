### Neu

- Umbauen: „Klasse herauslösen“ kann die Aufrufer umschreiben statt Weiterleitungen anzulegen (`rewriteCallers`): Die alte Klasse zeigt das neue Feld als Property (`Kunde.Adresse.FormatAdresse`), die Referenzsuche ändert alle sicheren Stellen im Projekt; Mitglieder mit erschlossenen Stellen bleiben als Weiterleitung und werden gemeldet. Auch über das MCP-Werkzeug `refactor` (`extractClass`) (#2151).
