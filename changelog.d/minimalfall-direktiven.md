### Behoben
- „Fehlalarm melden …“ und der Minimalfall zu einer Regellücke ließen in Direktiven Namen des Projekts stehen. Eigene Bedingungssymbole (`{$IFDEF KUNDE}`, `Defined(KUNDE)`) und Dateinamen in `{$I}`, `{$R}` und `{$L}` werden jetzt einheitlich ersetzt, Text hinter `{$ENDIF}` und `{$ELSE}` entfällt. Symbole von Compiler und RTL bleiben (#2604, #3933).
