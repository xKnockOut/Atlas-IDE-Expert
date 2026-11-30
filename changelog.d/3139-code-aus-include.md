### Behoben

- Code aus `{$I}` mitten in einer Deklaration steht jetzt im Baum: `uses SysUtils {$I uses.inc};` kennt die Units aus der Datei, `class({$I Vorfahr.inc})` ihren Vorfahr, und Feldlisten oder Anweisungen aus eingebundenen Dateien fehlen nicht mehr. Syntaxfehler hinter dem ersten `{$I}` werden wieder gemeldet; Meldungen zum eingebundenen Code selbst gehören zur eingebundenen Datei (#3139).
