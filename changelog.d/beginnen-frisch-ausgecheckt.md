### Behoben
- „Beginnen“ mit SVN und „Danach: frisch auschecken“: Atlas öffnete nach dem Auschecken zuerst das bisherige Projekt (ohne offenes Projekt das erste der Willkommensseite) und bot den neuen Ordner erst danach an. Jetzt wird nur noch das Projekt im frisch ausgecheckten Ordner angeboten.

### Tests
- `TAtlasIssueStartPlanTests.OpenAndWorkAfterStart`: Nach einem frischen SVN-Checkout gilt nur der neue Ordner.
