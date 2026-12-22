### Neu
- Prüfung von Fehlerberichten vor dem Anlegen, Kern für den Dialog „Neues Issue“: `Atlas.Text.IssueDraft.BugCheck` erkennt fehlende Version, fehlende, leere oder nicht nummerierte Schritte, fehlendes Erwartet und Tatsächlich (deutsch und englisch, Überschriften, fett gesetzte Zeilen und „Erwartet: …“; Codeblöcke ausgenommen; Platzhalter aus dem Issue-Entwurf und „_No response_“ aus GitHub-Formularen gelten als leer) sowie Pfade, Benutzer- und Rechnernamen nach den Regeln der Fehlerberichte, Bibliothekspfade von Delphi ausgenommen. Dazu Knöpfe als reine Funktionen: Version einfügen, Abschnitt einfügen, Schritte nummerieren, anonymisieren. Die Hinweise im Dialog folgen (#2646)

### Tests
- DUnitX-Tests je Prüfung (positiv, negativ, deutsch und englisch, Codeblöcke ausgenommen), für den unveränderten Issue-Entwurf aus #2643 und für die Knöpfe samt Zeilenumbrüchen (#2646)
