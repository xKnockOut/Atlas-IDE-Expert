### Geändert
- `type-mismatch` meldet auch einen Record ohne `class operator`, der mit `nil` verglichen wird (wie E2015) oder dem `nil` zugewiesen bzw. übergeben wird (wie E2010), etwa nachdem aus einer Klasse ein Record geworden ist. Records mit `class operator`, generische und bedingt deklarierte bleiben still (#3637).
- `get_merge_risks` nennt bei den Compiler-Regeln den Commit der Gegenseite auch, wenn sie nicht den Namen an der Stelle, sondern den Typ oder das Feld dahinter geändert hat (`M <> nil`, `Z := B.Wert`) (#3637).
