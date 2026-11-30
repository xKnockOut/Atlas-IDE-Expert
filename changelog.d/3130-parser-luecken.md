### Behoben

- Parser: `end align (Ausdruck)` und `end align Konstante` am Record ohne Scheinfehler und ohne Scheintyp „align“ (#3130).
- Lexer: Zeichenketten in Anführungszeichen im asm-Block (`CMP AL,"'"`) geben kein E2052 mehr, etwa in `System.SysUtils` (#3132).
- Präprozessor: `{$IF Declared(AnsiChar)}` und andere eingebaute Namen der Unit System gelten auch ohne Index als deklariert; nur ein Zweig ist aktiv (#3134).
- Parser: `inherited Methode<T>;` mit Typargument, mit und ohne Argumente und als Ausdruck (#3137).
- Parser: Typumwandlung, Konstante, Bereich und Liste als Marke im Variantenteil eines Records; die Felder dahinter stehen wieder in Index, Vervollständigung und Hover (#3138).
