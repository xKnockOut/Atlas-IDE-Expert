### Neu

- Erlaubte Werte im Parameter-Hint, Serverteil (#2584): Ist der aktive Parameter eine Aufzählung, eine Menge darüber oder `Boolean`, liefert `textDocument/signatureHelp` je Signatur in `data.values` die Werte in Deklarationsreihenfolge (bei `{$SCOPEDENUMS ON}` mit Typpräfix, höchstens 64 und die Zahl der übrigen), ob es eine Menge ist, und den Standardwert der Deklaration. Die Werte kommen aus derselben Auflösung wie „Werte ändern“ und „case vervollständigen“. Die Anzeige im Hint des Plugins folgt.
