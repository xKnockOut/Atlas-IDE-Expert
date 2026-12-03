### Behoben

- `/sortuses`, `format.sortUses`, „uses aufräumen“ mit `sortUses` und „In implementation-uses verschieben“ ändern nicht mehr, aus welcher Unit ein Bezeichner kommt: Deklarieren mehrere Einträge einer Liste einen benutzten Namen (etwa `DeleteFile` in `Winapi.Windows` und `System.SysUtils`), bleibt die zuletzt genannte Unit, deren Deklaration Delphi nimmt, hinter den anderen. Vorher sortierte `Winapi.Windows` hinter `System.SysUtils`, und die Unit übersetzte nicht mehr. Nach Herkunft gegliedert kann eine Gruppe dafür zweimal erscheinen (#3445).
