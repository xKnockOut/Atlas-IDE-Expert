### Neu
- MCP-Werkzeug `analyze_report` mit `issueDraft: true`: Entwurf eines Fehler-Issues zu einem Absturz- oder Leckbericht – Titel aus Exception-Klasse, oberster eigener Routine und Meldung ohne Adressen, Zahlen und Pfade, eigene Rahmen als `Datei.pas:Zeile`, voller Stapel eingeklappt, Atlas-Version und Vorlage für Schritte, Erwartet und Tatsächlich; Pfade, Benutzer- und Rechnernamen bleiben draußen. Der Entwurf steht in `Atlas.Text.IssueDraft` und ist für Server und Plugin gemeinsam (#2643)

### Tests
- DUnitX-Tests für Titel bereinigen, eigene Rahmen wählen, Anonymisieren, Markdown (deutsch und englisch), Leckentwurf und den Abschnitt `issueDraft` von `analyze_report` (#2643)
