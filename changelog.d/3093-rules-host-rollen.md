### Geändert

- Modul Prüfregeln nach Host-Rollen und Features benannt (`Atlas.IDE.Rules.Shell.*`, `.Adapters.Module`, Features `Baseline`, `BulkFix`, `CustomRule`, `DfmRules`, `IdeErrors`, `Ownership`, `RuleEditor`) und aus `layerPackages` gestrichen. Ansichten erreichen die eigene Logik nur über Verträge (`IAtlasRuleTable`, `IAtlasOwnershipLogic`, `IAtlasBulkFixPreview`); Dienste von Base reicht die Shell als Records hinein, Eigenschaftsregeln übernehmen über `IAtlasCodeEdits`. Die Texte stehen je Feature in eigenen Tabellen (#3093).
