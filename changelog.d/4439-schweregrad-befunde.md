### Geändert
- Intern: Schweregrad und Beweislage (`TRuleSeverity`, `TRuleConfidence`) stehen jetzt in einem eigenen Vertrag (`Atlas.Common.Severity.Contract`, #4439). Rund 370 Units binden den Vertrag der Konfiguration deshalb nicht mehr ein; an `atlas.json` ändert sich nichts.
