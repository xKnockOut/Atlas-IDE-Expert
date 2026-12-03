### Neu

- Prüfregel `project-form-comment` (Warnung): Formular-Kommentar `{frmX}` hinter einem Eintrag der `.dpr`/`.dpk` fehlt, passt nicht zum Formular, hat die falsche Art (Rahmen ohne `: TFrame`, Datenmodul ohne Klasse) oder steht an einer Unit ohne Formular. Korrekturen gleichen die `.dproj` mit an (#3480).
- Prüfregel `memory-manager-not-first` (Warnung): FastMM, ShareMem und andere Speichermanager stehen nicht als erste Unit im `uses` der `.dpr`; sichere Korrektur verschiebt sie an den Anfang (#3481).
- Prüfregel `project-define-scope` (Warnung): `{$DEFINE X}` in der `.dpr`, während Units des Projekts `X` prüfen; Korrektur verschiebt das Symbol nach `DCC_Define` der `.dproj`. Compilerschalter in der `.dpr` als Hinweis (#3482).
- Prüfregel `application-startup-order` (Warnung): `CreateForm` nach `Application.Run`, `MainFormOnTaskbar` oder `TStyleManager.TrySetStyle` nach dem ersten `CreateForm`, wahlweise Datenmodule nach Formularen (#3483).
- Prüfregel `project-output-shared` (Warnung): Zwei Plattformen schreiben `.dcu`, Programme oder Packages in denselben Ausgabeordner; Korrektur hängt `\$(Platform)\$(Config)` an (#3484).
- Prüfregel `release-config-debug` (Hinweis): Release-Konfiguration mit Optimierung aus, Assertions an oder vollen Debug-Informationen; Korrektur setzt die Release-Werte (#3485).
- Prüfregel `package-kind-mismatch` (Warnung): `{$RUNONLY}`-Package mit `designide`, IDE-Units oder `Register`-Prozedur, oder ein Laufzeit-Package requiret ein `{$DESIGNONLY}`-Package (#3486).
- `form-autocreate-and-manual` meldet auch ein doppeltes `Application.CreateForm` derselben Variable in der `.dpr` (#3487).
- `project-source-layout`: neue Fälle `absolute-path` (absoluter Pfad hinter `in`, Korrektur auf relativ samt `.dproj`) und `path-case` (Schreibweise weicht von der Datei ab, Vorgabe aus), auch für `contains` der `.dpk` (#3488).
