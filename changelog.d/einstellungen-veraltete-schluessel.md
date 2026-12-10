### Behoben
- Globale Einstellungen: Das Speichern fragt nicht mehr bei jedem Mal „Hinweise zu den Einstellungen. Trotzdem speichern?“. `tests.leakSetup` kennt jetzt auch der Server (Fehlalarm „Unbekannte Einstellung“), und das veraltete `hints.xmlDocFull` wird beim Laden, Speichern und im Dialog auf `hints.xmlDocExpand` übernommen und aus `settings.json` entfernt.
