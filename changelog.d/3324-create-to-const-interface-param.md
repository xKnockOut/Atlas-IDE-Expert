### Neu
- Prüfregel `create-to-const-interface-param` (#3324, Warnung): Ein neues Objekt einer Klasse mit Referenzzählung (`TFoo.Create`) direkt an einen `const`-Parameter mit Interface-Typ wird nie freigegeben (Leck). Die Routine wird über den Index aufgelöst, auch bei Überladungen; sichere Korrektur: Interface-Variable vor der Anweisung.
