# Navigieren

Zurück zum [README](../../../README_DE.md)

## Springen

| Funktion | Tastenkürzel |
|---|---|
| **Gehe zu** Definition | Strg+Klick |
| Wechsel zwischen Deklaration und Implementierung | Strg+Umschalt+↑/↓ |
| **Definition einblenden** unter der Zeile, ohne die Datei zu wechseln | Alt+F12 |
| **Gegenstück neben dem Editor** ein- und ausschalten | frei belegbar (`keys.counterpartView`) |
| **Datei und Symbol schnell öffnen** über Projekt, Projektgruppe und Suchpfad | Strg+P |
| **Units suchen** im eigenen Fenster mit Vorschau, Gruppen, Filtern und „In uses aufnehmen“; bei leerem Suchfeld oben die Gruppe „Zuletzt“ mit den zuletzt benutzten Units (derselbe Verlauf wie „Schnell öffnen“, Entf entfernt einen Eintrag, `unitSearch.recent`, #2288), beim Tippen gehen sie bei gleicher Güte vor | Strg+F12 |

- **Gehe zu** auch Implementierung und Typdefinition
- **Sprung zum Gegenstück** (begin ⇄ end, try → finally → end, `{$IFDEF}` → `{$ENDIF}`)
- projektweite **Symbolsuche**, auch nach lokalen Prozeduren und Funktionen der Projekt-Units
- **Suche nach Signatur** (#2610): `fn(string, string): TArray<string>` findet Routinen und Methoden nach Parameter- und Ergebnistypen statt nach Namen; `*` steht für einen beliebigen Typ, `...` für beliebig viele weitere Parameter, ohne `: Typ` zählen auch Prozeduren. Typen passen genau, über Alias (`TFileName` = `string`), Typparameter, `array of T` = `TArray<T>` oder Vorfahr (`TFileStream` passt auf einen Parameter `TStream`); untypisierte Parameter nur auf `*`. Genaue Treffer zuerst, dann gleiche Parameterzahl vor Standardwerten, Projekt vor Bibliothek. Über MCP `find_symbol` (`signature`, `order: "any"`), in Code-Abfragen (`routines where signature matches 'fn(TStream, ...): Boolean'`) und mit `fn(` in der Symbolsuche `workspace/symbol` sowie in „Datei und Symbol schnell öffnen“ (Strg+P, abschaltbar mit `quickOpen.signatureSearch`)
- **Suche nach Werten** (#2607): eine Zahl oder Farbe in allen Schreibweisen finden, z. B. `$00F0F0F0` auch als `$F0F0F0`, `15790320`, `RGB(240, 240, 240)` und über eine Konstante `cPanel = $00F0F0F0`. Die Eingabe darf dezimal, `$hex`, `0x…`, `%binär`, `&oktal`, mit Trennern (`1_000_000`), ein Zeichen (`#13`), `RGB(r, g, b)`, eine benannte Farbe (`clRed`), eine Konstante des Projekts oder ein konstanter Ausdruck (`10 * 60 * 1000`) sein. Gefunden werden Zahlen und Zeichen mit gleichem Wert, konstante Ausdrücke, die als Ganzes den Wert ergeben (`10 * cMinute` mit `cMinute` aus einer anderen Unit), Konstanten mit diesem Wert, `RGB(…)` und benannte Farben; Systemfarben (`clBtnFace`) nur auf Wunsch, weil ihr Wert vom Rechner abhängt. Kommentare und Strings zählen nicht, `X - 5` ist kein `-5`, als 32-Bit-Wert gleiche Zahlen gelten als gleich (`$FFFFFFFB` = `-5`). Eine Konstante, die in mehreren Units verschiedene Werte hat, zählt nicht. Über MCP `find_value` (`value`, `systemColors`, `unit`)
- **Ausgabe zur Stelle** (#2613): eine Zeile, wie ein Programm sie ausgegeben hat, auf die Muster im Quelltext zurückführen, die sie erzeugt haben können. Muster sind Stringliterale und Verkettungen (`'Lauf ' + mName + ' beendet'`, der Variablenteil wird eine Lücke), Formatmuster von `Format`, `CreateFmt` und Co. mit `%d` (ganze Zahl), `%n`/`%f`/`%.2f` (Zahl mit Trennern beider Sprachen), `%x`, `%s` und Index (`%1:s`), resourcestrings und Texttabellen (`(De: …; En: …)`, dann mit dem Text der anderen Sprache). Muster mit weniger als 6 festen Zeichen bleiben weg. Die Treffer stehen nach überdeckter Länge der Zeile, dann festen Zeichen; davor stehende Teile wie Datei:Zeile oder eine Regel-ID stören nicht. Je Treffer die eingesetzten Werte (`%d = 600`). Die Muster der Projekt-Units werden gemerkt und nur bei geänderten Units neu gelesen. Über MCP `find_output_source` (`text`, `unit`, `limit`, `outputRoutines`); mit `outputRoutines` (#4002) nur Ausgabestellen, also Muster, die `OutputDebugString` oder einer eigenen Ausgabe-Routine wie `TLogger.Warn` übergeben werden, mit Aufruf und Routine, gleicher Text zuerst (Grundlage für den Sprung aus dem Ereignisprotokoll); an einer Stichprobe von 142 echten Meldungen von Atlas stand bei rund 93 % das richtige Muster vorn
- **Navigationsverlauf** über Dateien hinweg; die Zurück- und Vor-Taste der Maus blättern darin wie Alt+←/Alt+→, im Code-Editor und im Formular-Designer. Über der Issue-Vorschau blättern sie in deren Verlauf (`navigation.mouseButtons`)

## Leisten

### Brotkrumenleiste

- über dem Editor mit Sprungmenüs zu Unit, Klasse, Methode und deren Kindern
- im Deklarationsteil einer Klasse, eines Records oder Helfers der Sichtbarkeitsabschnitt am Cursor (`strict private`, `private`, `protected`, `public`, `published`) als eigenes Glied; sein Menü springt zu den anderen Abschnitten, vor dem ersten Schlüsselwort steht die implizite Sichtbarkeit kursiv (`editor.breadcrumbsVisibility`)
- im Menü des Sichtbarkeitsglieds je Abschnitt Marke und Mitgliederzahl („− private · 7 Mitglieder · Zeile 27“, `editor.breadcrumbsSectionCounts`), „Neue Zeile am Ende von private“ (leere, eingerückte Zeile hinter dem letzten Mitglied, Cursor darin, Kommentare am Abschnittsende bleiben darunter, Strg+Z nimmt sie zurück; `editor.breadcrumbsSectionAppend`) und für fehlende Abschnitte „Abschnitt anlegen: protected“ an der Stelle der üblichen Reihenfolge (`editor.breadcrumbsSectionCreate`); „Neue Zeile am Ende des Abschnitts“ gibt es auch in der Befehlspalette und auf einer frei belegbaren Taste (`keys.sectionAppend`, Abschnitt am Cursor)
- Rechtsklick, Menütaste oder Umschalt+F10 auf ein Glied öffnet ein Kontextmenü: „Namen kopieren“ (`TKunde.Laden`), „Mit Unit kopieren“ (`uKunden.TKunde.Laden`), bei Routinen „Mit Signatur kopieren“ (Kopf mit Parametern), „Pfad der Leiste kopieren“, „Verwendungen suchen“ (Ergebnisfenster), „Umbenennen …“ (wie „Symbol umbenennen“) und für Komponentenfelder und Ereignisbehandler „Komponente im Designer zeigen“; am Unit-Glied „Unit-Namen kopieren“ und „Dateipfad kopieren“. Abschaltbar mit `editor.breadcrumbsContextMenu`.
- Hat eine Routine Überladungen im selben Typ bzw. in derselben Unit, trägt ihr Glied einen Zähler in Quelltextreihenfolge, etwa „Laden (2/3)“. Klick auf den Zähler (oder Umschalt+↓ mit Fokus) öffnet „Überladungen von Laden“ mit allen Überladungen samt Parametern und Zeile; Enter springt zur Implementierung, Umschalt+Enter zur Deklaration. Im Geschwistermenü stehen Überladungen ebenfalls mit Parametern, lange Listen gekürzt mit „…“; der Hinweis über der Zeile zeigt die volle Liste. Abschaltbar mit `editor.breadcrumbsOverloads`.
- Erfüllt eine Methode Interface-Methoden, trägt ihr Glied ganz rechts die Marke `[IKunde]`, bei mehreren `[IKunde +1]`. Der Hinweis nennt je Interface-Methode Unit und Zeile („Erfüllt IKunde.Speichern (KundenApi.pas, Z. 31)“); Klick auf die Marke (oder Alt+↓ mit Fokus) öffnet „Erfüllt“, Enter springt zur Deklaration im Interface, auch in anderen Units. Zuordnungen (`procedure IKunde.Speichern = Sichern;`) und vererbte Interfaces zählen mit, Interfaces einer Vorfahrklasse nur bei `override`. Die Angaben kommen mit der Gliederung nach einer Tipppause, nie bei Caret-Bewegung. Abschaltbar mit `editor.breadcrumbsInterfaces`.
- Liegt die Maus die Tooltip-Verzögerung lang auf einem Methoden- oder Typglied, zeigt eine Karte Kopfzeile und Kennzahlen: bei Methoden Zeilen, zyklomatische Komplexität, Verschachtelungstiefe und Parameter, bei Typen Zeilen, Mitglieder und Vererbungstiefe. Werte über der Grenze aus `atlas.json` stehen gelb mit der Grenze („86 (Grenze 60)“); Strg+I mit Fokus zeigt dieselbe Karte. Fehlen die Metriken noch, steht nur die Kopfzeile und „Kennzahlen noch nicht verfügbar“ (`editor.breadcrumbsMetrics`).
- dahinter der Unterblock am Cursor (`const`, `type`, `class var`); sein Menü springt zu den Unterblöcken des Abschnitts, ein ausdrückliches `var` beendet ihn (`editor.breadcrumbsMemberBlocks`)
- im Rumpf einer Methode die Sichtbarkeitsmarke der Deklaration vor dem Methodenglied (`−` private, `#` protected, `+` public, `◆` published); der Hinweis nennt die genaue Sichtbarkeit und die Zeile der Deklaration, etwa „strict private · deklariert in Zeile 42“ (`editor.breadcrumbsVisibilityMark`)
- auf Unit-Ebene Teil und Deklarationsblock am Cursor (`type`, `const`, `var`, `resourcestring`, `threadvar`, `label`, `exports`), etwa `uKunden › interface › resourcestring › sKundeFehlt`; das Menü des Blocks listet alle Blöcke der Unit mit Teil und Zeile, lokale Blöcke in Routinen zählen nicht (`editor.breadcrumbsDeclarationBlocks`)
- am Ende der Bedingungszweig um den Cursor (`{$IFDEF MSWINDOWS}`, im Gegenzweig `{$ELSE MSWINDOWS}`, `{$ELSEIF …}`), bei verschachtelten Blöcken einer je Ebene, außen zuerst; das Menü springt zu IF, ELSE und ENDIF des Blocks. Ob der Zweig aktiv ist, entscheidet die Leiste nicht (`editor.breadcrumbsConditionals`)
- hinter Unit bzw. Abschnitt die innerste `{$REGION}` um den Cursor, etwa `uKunden › Datenbankzugriff › TKunde › Speichern`; ihr Menü listet alle Regionen der Unit mit Zeile, verschachtelte eingerückt, eine Region ohne Namen heißt „Region (Z. n)“ (`editor.breadcrumbsRegions`)
- auf Wunsch im Methodenrumpf `try`, `except`, `finally` und der case-Zweig (`case Art of › akFirma`), höchstens die innersten drei; das Menü springt zu den Teilen des try-Blocks bzw. zu allen Zweigen des case (`editor.breadcrumbsStatements`, Vorgabe aus)
- wird die Leiste zu schmal, fallen zuerst diese Rahmen weg, dann die übrigen zusätzlichen Glieder, erst danach Glieder vorn

### Editorleiste

- mit Symbolen: Sprung zum interface- bzw. implementation-Teil (und zurück mit „↩ 214“), Methode suchen (auch lokale Prozeduren und Funktionen in Methoden, als „TFoo.Bar › Lokal“ direkt hinter ihrer Methode), Navigationsverlauf und beliebige Palettenbefehle
- „Zur uses-Klausel“ wechselt aus einer uses-Klausel zur anderen (interface ↔ implementation); fehlt sie, springt der Knopf zum Schlüsselwort `implementation` bzw. `interface`, ein weiterer Klick führt zurück. Der Tooltip nennt das Ziel, der Rücksprung führt zur Zeile vor dem ersten Klick
- Überlaufmenü, frei belegbar, auch rechts in der Brotkrumenzeile

### Designer-Leiste

Über dem Formular-Designer statt Brotkrumen und Editorleiste:

- Fenster „Komponenten suchen“ (Alt+^, groß mit Filtern und Vorschau oder klein wie Strg+P)
- Nichtvisuelle über Strg+H der IDE ein- und ausblenden
- Elternelement auswählen
- Tab-Reihenfolge als Marken auf den Steuerelementen
- Gleiche auswählen: gleiche Klasse (auch mit Nachfahren), gleiches Elternelement, Kinder, gleicher Eigenschaftswert oder Handler, Auswahl umkehren; mit Trefferzahl, Umschalt ergänzt die Auswahl
- experimentell: Tab-Reihenfolge per Klick neu vergeben und Ausrichten

### Atlas-Statusleiste

Unten in jedem Editorfenster (Zustandsfarben für helles und dunkles Design eigens abgestimmt):

- Server-Status
- Meldungen dieser Unit je Art (Klick springt zum nächsten Befund, Doppelklick öffnet „Atlas-Prüfung“ für die Unit)
- Live-Prüfung („live · geprüft vor 2 s“, während der Projektprüfung „· Projekt 45 %“, danach kurz „Projekt fertig“)
- die Methode am Cursor mit Zeilen und CC (über der Grenze der Metrikregeln in Warnfarbe)
- jedes Element abschaltbar
- das Atlas-Feld verlässt die Statuszeile der IDE, solange die Leiste den Status zeigt

### Weitere Ansichten

- <a id="window-atlasoutline"></a>**Gliederung** als andockbares Fenster mit Filter; lokale Prozeduren und Funktionen stehen unter ihrer Methode
  - Methoden ohne Rumpf stehen kursiv mit „nicht implementiert“. Kontextmenü „Rumpf anlegen“ bzw. am Typ „Alle fehlenden Rümpfe anlegen (n)“, unter der Liste der Knopf „Alle fehlenden anlegen (n)“ für den Typ am Cursor (#2577). Die Rümpfe legt die Klassenvervollständigung an (Reihenfolge nach `editor.methodPlacement`, ein Rückgängig-Schritt), danach steht der Cursor im ersten neuen Rumpf. Abstrakte Methoden und Interfaces bekommen keine Marke.
  - Knopf „Ordnung“: Quelltextreihenfolge, alphabetisch oder „Aufrufe“ (#2580, `outline.sort`). „Aufrufe“ zeigt je Klasse oben die Einstiege (öffentliche und veröffentlichte Methoden, `override` und Methoden, die in der Klasse niemand ruft), darunter eingerückt die gerufenen Methoden derselben Klasse in der Reihenfolge des ersten Aufrufs. Wird eine Methode mehrfach gerufen, steht sie unter dem ersten Aufrufer, sonst nur „↗ Name (oben)“; Klick darauf wählt den Eintrag. Rekursion endet ebenso. Felder, Properties und Konstanten stehen unten unter „Daten“. Aufrufe über `inherited`, andere Objekte, `with`, Methodenzeiger und anonyme Methoden zählen nicht; Ziele sind nur Methoden mit Rumpf in der Unit.
  - „Geerbte zeigen“ im Menü „Art“ (#2581, `outline.inherited`, Vorgabe aus): Unter jeder Klasse und jedem Interface folgen nach den eigenen Mitgliedern die Gruppen „geerbt von TBasis“ bis vor `TObject` mit den von hier sichtbaren Methoden, Properties und Feldern (strict private nie, private nur aus derselben Unit). Abstrakte Methoden, die bis hierher niemand überschreibt, stehen rot oben im Block („abstrakt, nicht überschrieben“); Kontextmenü „Überschreiben“ setzt die Deklaration mit `override` vor das `end` des Typs und legt den Rumpf an. Überschriebene sind durchgestrichen (gleicher Name und gleiche Parametertypen). Vorfahren aus RTL, VCL und anderen Bibliotheken sind zugeklappt. Klick öffnet die Deklaration im Vorfahr, auch in einer nicht geöffneten Unit. Findet der Server einen Vorfahr nicht (ohne Index oder Bibliothekspfad), steht dort „Vorfahr TFoo nicht gefunden“. Gefragt wird nur mit Schalter und wenn sich Datei oder Typen ändern.
  - Mehrfachauswahl (#2578): Strg+Klick, Umschalt+Klick und Umschalt+↑/↓ wählen mehrere Felder, Methoden und Properties derselben Klasse, ohne zu springen; ein Klick in eine andere Klasse beginnt eine neue Auswahl. Das Kontextmenü zeigt dann „n Mitglieder ausgewählt“ und die Umbauten, die der Server für die Mitglieder anbietet: „In Vorfahr verschieben …“, „In Nachfahren verschieben …“, „Interface herauslösen …“, „Basisklasse herauslösen …“ und „Sicher löschen …“. Die Dialoge öffnen mit genau den gewählten Mitgliedern angehakt; „Sicher löschen“ prüft alle in einem Durchgang. Abgeschaltete Umbauten (`refactoring.moveMember` usw.) fehlen. Filtern, Zuklappen oder ein neuer Stand der Gliederung beginnen wieder mit einer Auswahl.
  - Umordnen (#2373, `outline.dragMembers`): Ein Feld, eine Methode oder Property einer Klasse lässt sich in der Liste ziehen; eine Linie zeigt die Einfügestelle (obere Hälfte einer Zeile: davor, untere: dahinter), ein Hinweis, was geschieht („Laden hinter Speichern verschieben · Rumpf folgt“). Strg+Alt+↑/↓ verschiebt den gewählten Eintrag ebenso vor bzw. hinter seinen Nachbarn, Esc bricht das Ziehen ab. Die Deklaration wandert samt Kommentaren direkt darüber, der Rumpf folgt nach `editor.methodPlacement` wie beim Ordnen der Klasse, aber nur für dieses Mitglied; Rümpfe in Regionen oder `{$IF…}`-Zweigen bleiben stehen. Strg beim Loslassen verschiebt nur die Deklaration. Liegt das Ziel in einem anderen Sichtbarkeitsabschnitt, gilt dort dessen Sichtbarkeit, vorher kommt die Vorschau wie beim Umbenennen. Auf ein Mitglied eines Vorfahren oder Nachfahren in derselben Unit öffnet sich „Mitglied verschieben“ mit dem Mitglied angehakt; andere Ziele lehnt Atlas mit Grund ab. Ein Rückgängig-Schritt je Aktion. Mit Suchtext oder einer anderen Ordnung als der Quelltextreihenfolge ist Ziehen gesperrt.
  - Geänderte Mitglieder (#2576, `outline.changeMarks`): Vor jedem Eintrag, der gegenüber der Vergleichsbasis der Änderungsmarken neu oder geändert ist, steht ein Punkt in der Farbe der Marke am Rand, hinter Mitgliedern „neu“ oder „geändert“. Deklaration und Rumpf zählen zusammen: „neu“ ist ein Mitglied nur, wenn alle seine Zeilen neu sind. Ein Typ trägt den Punkt, wenn er selbst, eines seiner Mitglieder oder einer ihrer Rümpfe geändert ist. Wo in einem Typ Zeilen fehlen, auch direkt neben einer geänderten, steht am Ende seiner Mitglieder „⋯ Zeilen gelöscht (n)“; gelöschte Rümpfe im implementation-Teil bekommen keinen Hinweis. Grundlage ist der Zeilenvergleich: Ein neues Mitglied direkt neben einem geänderten kann deshalb auch „geändert“ heißen, und eine auf eine Zeile zusammengezogene Deklaration zählt als gelöschte Zeilen. Kommentare und Attribute über einem Mitglied zählen zum Typ. „Nur geänderte“ im Menü „Art“ blendet alles andere aus, auch zusammen mit Suchtext, Sichtbarkeit und Art; die Wahl bleibt beim Dateiwechsel und wird nicht gespeichert. Ohne Repository oder mit ausgeschalteten Änderungsmarken (`editor.gitGutter`) fehlen Punkte und Filter, die Liste zeigt dann alles. Die Strukturansicht der IDE zeigt keine Punkte.
  - Strukturansicht der IDE (#2655, `outline.structureView`, Standard „Wenn leer“): Die Gliederung erscheint auch im Fenster „Struktur“ der IDE, mit den Units der uses-Klauseln, Typen samt Mitgliedern, Routinen und `{$REGION}`-Blöcken (zugeklappt; eine Region nimmt die Einträge auf, die in ihr beginnen). Hinter jeder Routine steht die Zahl ihrer Befunde aus Deklaration und Rumpf (`▲2`, Hinweis „Atlas-Befunde: 2“; `outline.structureView.findings`, nur mit dem Modul der Prüfung). Klick springt an die Stelle, die Auswahl folgt der Einfügemarke. „Wenn leer“ übernimmt erst, wenn die Struktur der IDE für eine Pascal-Unit zwei Sekunden leer bleibt (DelphiLSP aus oder Fehler), und gibt sie zurück, sobald die IDE doch liefert; „Ersetzen“ zeigt für Pascal-Units immer die Atlas-Gliederung; „Aus“ lässt die Strukturansicht unberührt. Formulare im Designer behalten die Komponenten-Struktur der IDE. Beim Entladen von Atlas kommt der Inhalt der IDE zurück. Filter, Ordnung und Bearbeiten bleiben dem Fenster Gliederung vorbehalten.
- **Gegenstück neben dem Editor** (#2564): Eine Leiste rechts neben dem Editor (oder darunter, `editor.counterpartView.position`, Breite bzw. Höhe in Prozent mit `editor.counterpartView.width`) zeigt zur Methode am Cursor ihr Gegenstück: Steht der Cursor in der Deklaration, den Rumpf; steht er im Rumpf, die Deklaration samt XMLDoc und Attributen. Bewegt sich der Cursor in eine andere Methode, folgt die Leiste nach einer kurzen Pause; Tippen schließt sie nicht. Überladungen werden richtig zugeordnet, Methoden ohne Rumpf (abstract, Interface, external) und Routinen nur im implementation-Abschnitt zeigen einen Hinweis, außerhalb einer Methode bleibt der letzte Inhalt grau stehen. Darstellung wie „Definition einblenden“ (Zeilennummern, Syntaxfarben, Schrift und Zoom des Editors), das Mausrad scrollt, Doppelklick springt an die Stelle. Ein- und ausschalten je Editorfenster über die Befehlspalette, Ansicht › Atlas oder eine eigene Taste; die Zuordnung kommt aus der Gliederung, Cursorbewegungen fragen nie den Server. Nur lesend.
- **Übersichtsleiste** an der Scrollleiste mit Fehlern, Treffern und Änderungen
- **Minimap** *(experimentell)*
- **mitlaufender Kopf** der umgebenden Klasse, Routine und großen Blöcke, je Art abschaltbar *(experimentell)*

<a id="window-atlassearchreplace"></a>
## Suchen und Ersetzen

**Suchleiste** unter dem Editor (Strg+F):

- **Ersetzen** (Strg+H, „Alle ersetzen“ als ein Rückgängig-Schritt)
- **regulären Ausdrücken** mit Vorschau „vorher → nachher“
  - Bausteine für Delphi im Menü am Schalter „.*“ (Pfeil, Rechtsklick oder Alt+↓): String-Literal, Bezeichner, Typumwandlung, bedingte Direktive, Methodenkopf, Kommentare und mehr, `$1`/`$0` für das Ersetzen-Feld, eigene über `search.regexSnippets` (#2293)
- **Schreibweise erhalten** beim Ersetzen (Schalter „AB“, `search.preserveCase`, #2285): aus `PAINTER` wird `RENDERER`, aus `Painter` wird `Renderer`, mit `-` oder `_` je Teil
- **Alle Treffer markieren** (Knopf „Alle markieren“, Alt+Enter in der Suchleiste, `keys.searchSelectAll`, Palette „Atlas-Suche: alle Treffer markieren“, `search.selectAll`, #2284): jeder Treffer im Bereich Unit, Methode oder Auswahl wird eine Mehrfachmarke mit Markierung, die Leiste schließt und Tippen ändert alle Stellen in einem Rückgängig-Schritt; Esc beendet. Höchstens 500 Treffer; über Dateien bleibt „Alle ersetzen“. Braucht mehrere Einfügemarken (`editor.multiCursor`, experimentell). Im Editor bleibt Alt+Enter bei den Code-Aktionen.
- **Werte suchen** (Schalter „Wert“, `search.value`, #2607): Die Eingabe ist ein Wert statt Text, etwa `$F0F0F0`, `15790320`, `RGB(240, 240, 240)`, `clRed`, eine Konstante oder `10 * 60 * 1000`. Treffer sind alle Schreibweisen dieses Werts, auch Konstanten mit diesem Wert aus anderen Units; die Trefferliste nennt den Wert im Titel und je Zeile die Schreibweise („hex“, „rgb“, „constant cPanel“). Erkennen und Vergleichen macht der Server (`atlas.server.findValue`), Kommentare und Strings zählen nicht. Systemfarben wie `clBtnFace` nur mit `search.valueSystemColors`. Ohne Wert zeigt die Leiste den Grund; Groß/Klein, ganzes Wort, Bezeichner und Regex sind dabei aus.
- **Suche im Verlauf der Versionsverwaltung** (Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“, `search.history.vcs`, #2289): Enter listet im Reiter „Atlas-Suche“ die Commits, in denen der Suchtext dazukam oder verschwand, neueste zuerst, mit Datum, Autor und `+n / −m`; „Projekt“ meint das ganze Repository und nennt je Commit die Dateien. Doppelklick öffnet den Unterschied an der Stelle, der Knopf „Zuletzt entfernt“ den des jüngsten Commits, der den Text herausgenommen hat. Die Liste wächst, während der Server sucht; nach einer Minute oder 200 Commits hält die Suche an, Enter setzt sie fort. Eine fertige Suche beginnt der Knopf „In Meldungen“ neu, etwa nach einem eigenen Commit. Beendet eine andere Suche oder ein anderer Bereich den Lauf, steht „Angehalten“ in der Liste; beim Wechsel der Datei läuft „Verlauf: Projekt“ weiter. „Unit“ folgt der Datei über Umbenennungen. Groß/Klein, ganzes Wort, Bezeichner und Regex gelten wie sonst; Regex sucht je Zeile und lehnt ab, was git nicht kennt (Vorausschau, benannte Gruppen, `\p`, `\x`, Schalter wie `(?i)`). Umlaute im Suchtext findet die Suche in UTF-8- und in ANSI-Units; dafür läuft git je Abschnitt zweimal, die Suche dauert etwa doppelt so lange. Das gilt auch für reguläre Ausdrücke, die Umlaute nur treffen können (`Gr.ße`, `[^;]`, `\w`). Bleibt sie ohne Treffer oder ließen sich ANSI-Units nicht durchsuchen, rät ein Hinweis zu einem Teil des Textes ohne Umlaute. `?` hinter den Zahlen (`+1? / −0?`): Der Server konnte nicht alle Vorkommen zählen (sehr großer Commit, Binärdatei). Braucht Git und `search.resultsInMessages`.
- Such- und Ersetzen-**Verlauf** (Pfeil hoch/runter, über Neustarts)
- Bereiche Methode, Unit, Auswahl, **offene Dateien, Projekt und Projektgruppe**
  - Suche im Hintergrund, ungespeicherte Puffer zuerst
  - Ersetzen ausgewählter Treffer über Dateien mit Häkchen
  - Treffer in Formulardateien (#2291, `search.formHitsInDesigner`): Die Zeile nennt Komponente und Eigenschaft (`Kunden.dfm(17): grdDaten · Columns[1].FieldName = 'Kunde'`), auch in Frames, verschachtelten Panels, Sammlungen und mehrzeiligen Werten. Doppelklick öffnet das Formular im Designer und wählt die Komponente, die Eigenschaft steht in der Meldungszeile; Umschalt+Doppelklick öffnet den Text. Ohne Modul Designer bleibt es beim Text.

### Suche nach Bedeutung

In der Befehlspalette mit **„?“** davor (`search.meaning`, #2294): Die Eingabe ist eine Frage oder ein paar Stichworte, etwa „?wo wird der Rabatt berechnet“. Enter zeigt die passendsten Routinen und Typen (bis 20) im Ergebnisfenster, je Datei gruppiert, mit dem Grund („Name: nachlass ≈ rabatt“, „Doku: preisminderung“); Doppelklick oder Enter springt zur Deklaration. Gesucht wird ohne KI im Atlas-Server über Namen (CamelCase zerlegt), XML-Doku, Kommentare und Strings, mit Wortstämmen auf Deutsch und Englisch und einer Synonymliste; eigene Synonyme stehen in `navigation.meaningSynonyms`. Die erste Frage liest alle Projekt-Units, danach nur geänderte. Dieselbe Suche bietet das MCP-Werkzeug `search_meaning`.

### Herkunft einer Ausgabe

Befehl **„Atlas-Suche: Herkunft einer Ausgabe …“** in der Befehlspalette (`search.output`, #2613): Im Dialog fügt man eine Ausgabe ein, wie ein Programm sie geschrieben hat, etwa eine Logzeile, eine Fehlermeldung oder mehrere Zeilen aus einem Bericht; Strg+Enter sucht. Der Atlas-Server sucht für jede Zeile die Muster, die sie erzeugt haben können: Formatmuster mit `%d`, `%s`, `%n`, `%.2f`, `%x` und Index (`%1:s`), Stringliterale und Verkettungen, resourcestrings und Texttabellen (`De`/`En`). Das Ergebnisfenster zeigt je Zeile die passenden Muster (bis 5, beste zuerst) mit Stelle, eingesetzten Werten („%d = 600“) und dem Text der anderen Sprache; Doppelklick oder Enter springt zum Muster. Ein englischer Bericht führt so auf denselben Eintrag wie ein deutscher. Die erste Suche liest alle Projekt-Units, danach nur geänderte. Dieselbe Suche bietet das MCP-Werkzeug `find_output_source`.

## Projektaufgaben

Aus `atlas.json` (`tasks`):

- Skripte wie `pwsh Tools/Check-Delphi12.ps1` aus Befehlspalette, Menü Atlas, Taste je Aufgabe, Statusfeld oder Schnellaktion der Willkommensseite starten
- Ausgabe im Register „Atlas-Aufgaben“ mit grüner bzw. roter Kopfzeile
- Fundstellen (dcc, pwsh, msbuild, generic oder eigener regulärer Ausdruck) als Befunde in Problemliste und Editor
- auf Wunsch vor jedem Build (`warn` oder `block`)
- **Drei Quellen** (#2297): die `atlas.json` neben der `.dproj`, die `atlas.json` neben der `.groupproj` der geöffneten Projektgruppe und die globale `settings.json`. Eine Aufgabe in der Datei der Gruppe steht für jedes Projekt der Gruppe bereit (Palette, Menü, Tasten, „Alle Prüfungen ausführen“, `tasks.beforeBuild`), etwa eine Prüfung in der Wurzel eines Repositorys, dessen Projekte in eigenen Ordnern liegen. Bei gleichem Namen (Groß-/Kleinschreibung egal) gilt die nähere Quelle: Projekt vor Gruppe vor global. Das Palettenfenster „Aufgabe ausführen …“ zeigt hinter jeder Aufgabe ihre Herkunft (Projekt, Gruppe, Global); verworfene Einträge der Gruppendatei meldet Atlas einmal in der Meldungsansicht mit dem Namen der Gruppe. Eine geänderte Gruppendatei gilt ohne Neustart der IDE; ohne geöffnete Gruppe oder wenn die `.groupproj` im Ordner des Projekts liegt, ändert sich nichts.
- **Aufgaben einrichten** (#2298): *Atlas › Build › Projektaufgaben einrichten …* (auch in der Befehlspalette) schlägt Aufgaben aus dem vor, was im Projekt- bzw. Gruppenordner schon liegt. Gesucht wird in `Tools/`, `Scripts/`, `Build/` und der Wurzel nach `*.ps1` (Befehl `pwsh`), `*.py` (`python3`), `*.cmd` und `*.bat` (die Batchdatei selbst als Befehl) sowie in `run`-Schritten von `.github/workflows/*.yml` und `.gitlab-ci.yml` (einzeilig, `|`- und `>`-Blöcke, Zeilenfortsetzungen; Schritte mit `secrets.`, `sudo` oder `apt` fallen weg). Ruft ein CI-Schritt ein gefundenes Skript auf, übernimmt der Vorschlag dessen Argumente; Variablen der CI (`${{ … }}`, `$VAR`) bleiben weg und der Dialog weist darauf hin, ebenso auf Skripte mit Pflichtparametern. Je Vorschlag gibt es Name (Dateiname ohne Endung bzw. Name des CI-Schritts), Gruppe (`Check-*`, `Test-*` und `Build-*` ergeben check, test und build, sonst other) und Muster (`pwsh` für PowerShell, `dcc` oder `msbuild`, wenn der Befehl einen Compiler ruft, sonst `generic`); Gruppe und Muster lassen sich im Dialog ändern. Vorab angehakt sind Prüfungen, Tests und Builds ohne Pflichtparameter. Ziel ist die `atlas.json` neben der `.groupproj` (wenn eine Gruppe gilt) oder neben der `.dproj`; „vor dem Build: warn“ trägt `beforeBuild` für die Aufgaben der Gruppe check ein; „Vorschau JSON“ zeigt, was geschrieben wird. Geschrieben werden nur Einträge, deren Name es noch nicht gibt (in keiner Quelle); der Rest der Datei bleibt Byte für Byte erhalten (Kommentare, Einrückung, Zeilenenden, Kodierung), eine fehlende Datei entsteht als UTF-8 ohne BOM, eine unlesbare oder ungültige Datei bleibt unangetastet und die Meldungsansicht nennt den Grund. Auf der Willkommensseite bietet „Aufgaben ▾“ die Einrichtung an, solange ein Projekt Kandidaten, aber keine Aufgabe hat; `taskRunner.suggestSetup` schaltet das ab.
- **Nach dem Speichern starten** (#2299): Eine Aufgabe mit `"runOn": "save"` (Vorgabe `"manual"`) startet nach dem Speichern einer passenden Datei in der IDE, etwa `Tools/Check-PackageDependencies.ps1` nach einer Änderung an `uses`-Klauseln. `files` nennt die Masken, relativ zum Ordner der `atlas.json` der Aufgabe (bei einer Gruppenaufgabe der Ordner der `.groupproj`, bei einer globalen der des Projekts): `**` für beliebig viele Ordner, `*` und `?` innerhalb eines Namens, `/` und `\` gelten gleich, Groß-/Kleinschreibung egal, ein vorangestelltes `!` schließt aus (`["Packages/**/*.pas", "!**/Tests/**"]`); ohne `files` gelten `**/*.pas`, `**/*.dpr`, `**/*.dpk` und `**/*.inc`. Der Start ist 2 s entprellt (jedes weitere Speichern schiebt ihn hinaus), „Alle speichern“ startet jede Aufgabe einmal. Läuft dieselbe Aufgabe schon, bricht Atlas sie ab und startet sie neu, nie gestapelt; ein Lauf, der zu „Alle Prüfungen ausführen“ oder zur Prüfung vor dem Build gehört, bleibt unberührt. Während eines Builds, einer Debug-Sitzung oder einer Compilerprüfung startet nichts; das Vorgemerkte läuft danach einmal. Ausgabe und Befunde wie sonst im Register „Atlas-Aufgaben“ und in den Problemen, die Kopfzeile nennt den Auslöser („… nach Speichern von Main.pas (+2 weitere)“); ein so gestarteter Lauf ersetzt nicht „Letzte Aufgabe wiederholen“, und `taskRunner.saveBeforeRun` greift nicht. Speichern außerhalb der IDE (Git, anderer Editor) löst nichts aus. Hauptschalter `taskRunner.runOnSave` (Optionen › Atlas › Build, Vorgabe aus; setzt `taskRunner.enabled` voraus), die Aufgabe selbst bleibt von Hand startbar.
- **Zustimmung für selbst startende Aufgaben** (F-13): Aufgaben, die von selbst starten (nach dem Speichern, vor dem Build mit `beforeBuild`, vor dem Start oder nach dem Ende des Programms eines Startprofils), führen Befehle aus der `atlas.json` des Repositorys aus. Atlas startet sie erst nach Zustimmung und fragt einmal mit Name, Befehl, Argumenten und Arbeitsordner: „Erlauben“ merkt sich die Aufgabe, „Nicht jetzt“ fragt in dieser Sitzung nicht noch einmal, „Für dieses Projekt nie“ sperrt alle selbst startenden Aufgaben des Projekts. Die Zustimmung gilt für einen Fingerabdruck (SHA-256) über Name, Befehl, Argumente, `cwd`, `env` und Auslöser; ändert sich einer davon, fragt Atlas erneut. Gespeichert wird je Benutzer in `%APPDATA%\Atlas\task-trust.json`, nie im Projektordner; „Für dieses Projekt nie“ lässt sich dort wieder entfernen. Von Hand gestartete Aufgaben fragen nie. Unbeaufsichtigte Läufe (Selbsttest) setzen die Umgebungsvariable `ATLAS_TASK_TRUST=allow` oder legen die Zustimmung vorab an. Der Server meldet unbekannte Werte für `runOn` und Masken, die kein Text sind.
- **Aufgaben vor dem Start und nach dem Ende** (#2300): Ein Startprofil (`.atlas` oder persönlich) kann in `before` und `after` je den Namen einer Projektaufgabe nennen. `before` läuft, wenn jemand „Start“ oder „Ohne Debugger starten“ auslöst (Menü, Taste oder Werkzeugleiste der IDE), im Register „Atlas-Aufgaben“ mit dem Auslöser „vor Profil X“; das Programm startet erst, wenn die Aufgabe mit Exit-Code 0 endet (der Compile der IDE folgt danach, wie sonst). Exit-Code ungleich 0, Zeitlimit, Abbruch (*Aufgaben abbrechen*) oder eine Aufgabe, die es nicht gibt oder die sich nicht starten lässt, verhindern den Start; die Meldungsansicht (Gruppe Atlas) nennt den Grund, damit eine fehlende Vorbereitung nicht unbemerkt bleibt. `after` läuft genau einmal, wenn das Programm endet, mit und ohne Debugger („nach Ende von Main.exe“); Atlas merkt sich dazu die Prozesse des Programms (Host-Anwendung des Profils, sonst Ziel des Projekts) und prüft sie alle 0,5 s, solange das Programm erwartet wird. Gemeldet wird das Ergebnis nur, wenn es nicht sauber war; fehlt die Aufgabe, steht beim Start ein Hinweis und das Programm startet trotzdem. Ohne Wirkung: Läuft schon eine Debug-Sitzung („Start“ setzt sie nur fort), bei „Test debuggen“ (vorübergehende Startparameter) und wenn das Projekt kein aktives Startprofil mit solchen Feldern hat. Wer „Start“ drückt, während `before` noch läuft, bekommt eine Meldung statt eines zweiten Laufs. Die Profile mit Aufgaben stehen als JSON in `startProfiles` der `.atlas` bzw. in der persönlichen Profildatei (*Persönliche Startprofile bearbeiten*); einen eigenen Dialog dafür gibt es nicht. Schalter `taskRunner.startProfiles` (Optionen › Atlas › Compiler, Vorgabe an; setzt `taskRunner.enabled` voraus).

## Verwendungen und Zusammenhänge

<a id="window-atlasresults"></a>
### Ergebnisfenster „Atlas-Ergebnisse“

- für Referenzen (auch in Formularen), Implementierungen, Aufrufer, Aufrufe und Vererbung
- Verwendungen getrennt in „Sicher“ und „Erschlossen · vor dem Umbenennen prüfen“ mit Grund (Interface, überschrieben, Überladung unklar, inaktiver Zweig)
- Verwendungen mit **Art des Zugriffs** (#2994) hinter der Zeilennummer: liest, schreibt (auch `Inc`, Laufvariable), ruft auf, Adresse (`@X`, Übergabe an `var`/`out`), Typ; die Umschalter „Lesen“, „Schreiben“ und „Aufrufe“ mit Anzahl blenden Arten aus, Adressen zählen zum Schreiben, Typverweise und unklare Stellen bleiben immer sichtbar (`references.access`)
- Filter „Nur sichere“

### Auswirkungen anzeigen

Aufruf: Kontextmenü des Editors, *Atlas › Suchen*, Befehlspalette. Was ist betroffen, wenn sich das Symbol am Cursor ändert?

- direkte und indirekte Aufrufer und Verweise
- Overrides, die überschriebene Basismethode, Interface-Methode und Umsetzungen
- Ereignis-Handler und Komponenten in Formularen
- als Baum nach Ursache mit Tiefe 1 bis 5
- dazu die betroffenen DUnitX-Tests und „Betroffene Tests ausführen“
- Läuft im Hintergrund und meldet erreichte Grenzen (Tiefe, Anzahl, Zeit).

Einstellungen: `navigation.impact`, `navigation.impactDepth`

### Datenfluss

„Woher kommt der Wert?“ und „Wohin geht der Wert?“ zeigen einen Baum im Ergebnisfenster:

- Zuweisungen, var-/out-Argumente
- bei einem Parameter die Argumente der Aufrufer
- bei einer Funktion `Result` und `Exit(…)`
- Setter und Getter von Properties
- jeweils mit Datei, Zeile und Quelltextzeile

Weiter:

- Gleiche Stellen werden zusammengefasst („3 Zuweisungen“).
- Tiefere Ebenen laden beim Aufklappen bis `navigation.dataFlow.maxDepth`.
- Zyklen, Konstanten und Code außerhalb des Projekts beenden den Weg.
- Unsichere Kanten (Zeiger, `absolute`, `Move`, `FillChar`, `@`) sind markiert.
- Enter oder Doppelklick springt; Filter „Nur Projektcode“ und „Tests ausblenden“.
- Abschaltbar über `navigation.dataFlow`

<a id="window-atlasbookmarks"></a>
## Lesezeichen und Notizen

- **Benannte Lesezeichen** (Strg+Alt+K) und persönliche **Notizen** an Codezeilen, die nicht im Quelltext landen
- **Schnelle Lesezeichen** in einer Spalte links der Zeilennummern:

| Bedienung | Wirkung |
|---|---|
| Klick | setzt und entfernt |
| Strg+Umschalt+1…9 | nummeriert |
| Strg+1…9 | springt projektweit |
| Strg+Umschalt+K | unnummeriert (die Faltungsakkorde der IDE bleiben) |

- Sie wandern mit dem Code mit und übernehmen die IDE-Lesezeichen, sobald die Spalte gezeichnet ist.

### Codevorschau beim Überfahren

Wer mehrere Lesezeichen in derselben Methode hat, sieht vor dem Sprung, welches das gesuchte ist (`bookmarks.hoverPreview`, Vorgabe an):

- Bleibt die Maus kurz auf einem Eintrag im Fenster „Lesezeichen“, erscheint darunter ein Vorschaufenster mit ±4 Zeilen um die Stelle, die Zeile selbst hinterlegt, darüber Name und umgebende Methode.
- Dasselbe beim Überfahren eines Lesezeichens oder einer Notiz in der Rinne und eines Markers in der Spalte der schnellen Lesezeichen; bei Notizen steht der Notiztext über dem Code, mehrere Lesezeichen an einer Zeile teilen sich eine Vorschau.
- Der Code kommt aus dem offenen Editor (auch ungespeicherte Änderungen), sonst aus der Datei, ohne sie zu öffnen. Nicht gefundene Lesezeichen zeigen die zuletzt bekannten Zeilen mit dem Hinweis „Nicht gefunden“ statt des Codes, der jetzt dort steht.
- Syntaxfarben, Editorschrift und Thema wie im Editor; die Vorschau verschwindet beim Verlassen, bei Esc und beim Klick.

### Erinnerungen an Notizen

Eine Notiz kann eine Erinnerung tragen (`notes.reminders`, Vorgabe an). Im Notizdialog unter „Erinnern“:

- **An einem Tag** (JJJJ-MM-TT): fällig ab diesem Tag.
- **Wenn ein Issue geschlossen ist** (Kennung wie „#1234“ oder „ATL-12“): fällig, sobald der Issue-Tracker das Issue als erledigt kennt (aus seinem Zwischenspeicher).
- **Wenn ein Branch gemergt ist**: Git meldet, sobald der Branch keine Commits mehr vor dem Hauptbranch hat; SVN, sobald alle eigenen Revisionen des Branchs übernommen sind oder der Branch nach dem Reintegrieren unter `^/branches` entfernt ist.

Geprüft wird beim ersten Öffnen einer Datei des Projekts, danach höchstens stündlich, beim Öffnen der Liste und nach dem Speichern. Eine fällige Notiz erscheint einmal in der Benachrichtigungszentrale (Quelle „Notizen“) mit „Zur Stelle“, „Morgen erinnern“, „In einer Woche erinnern“ und „Erinnerung entfernen“; in der Notizliste steht sie vorn unter „Fällig“, der Tooltip in der Rinne nennt die Erinnerung. Läuft das Modul Issue-Tracker bzw. Versionsverwaltung nicht, bleibt die Bedingung offen; der Dialog sagt warum. Die Erinnerung liegt wie die Notiz nur unter `%LOCALAPPDATA%\Atlas\Notes`.

### Notizen weitergeben

Stellt sich eine Notiz als Arbeit für das Team heraus, geht sie mit einem Befehl weiter: im Kontextmenü der Notizliste, für die Notiz an der Cursorzeile in der Befehlspalette, im Atlas-Menü und im Kontextmenü des Editors (nach Rechtsklick auf das Notizsymbol in der Rinne für diese Zeile).

- **„Als TODO einfügen“** setzt den Text als Kommentar über die Zeile, eingerückt wie sie und in der Form, die die Datei schon benutzt (`// TODO: …`, `// TODO …` oder `{ TODO : … }`); eine mehrzeilige Notiz wird zu mehreren Kommentarzeilen. Ein Schritt zurück (Strg+Z) nimmt das TODO wieder heraus.
- **„Issue anlegen …“** öffnet den Dialog des Issue-Trackers: Titel aus der ersten Zeile, Text aus der ganzen Notiz mit Datei, Zeile, Methode, Branch und Commit. Ein TODO in der Zeile der Notiz bekommt danach die Kennung.
- **„Als Kommentar an Issue …“** öffnet das aktive Issue mit einem Entwurf im Kommentarfeld, darunter die Stelle im Code; ohne aktives Issue erscheint eine Auswahl der zuletzt gesehenen, auch mit Eingabe einer Kennung. Gesendet wird erst mit dem Knopf im Issue-Fenster.

Danach löscht Atlas die Notiz; mit `notes.keepAfterHandoff` bleibt sie an ihrer Zeile. Wer abbricht, ändert weder Code noch Notiz; wer die Notiz nach dem Weitergeben noch ändert, behält sie mit dem neuen Text. Nach „Issue anlegen …“ kommt die Kennung nur dann in ein TODO an der Zeile, wenn die Datei im Editor vorn ist. Die beiden Befehle für Issues erscheinen nur, solange das Modul Issue-Tracker läuft und ein Tracker eingerichtet ist (für Kommentare mit Issue-Fenster und Schreibrecht).

### Notizen nach Umbauten wiederfinden

Eine Notiz merkt sich wie ein Lesezeichen ihre Methode und folgt ihr, auch wenn der Code darum umgebaut wird:

- Ist die Zeile selbst nicht mehr zu finden, bleibt die Notiz an derselben Stelle der Methode. Notizliste und Tooltip in der Rinne sagen „Zeile geändert“. **„Zeile bestätigen“** (Kontextmenü der Notizliste, für die Cursorzeile auch Befehlspalette und Atlas-Menü) nimmt die jetzige Zeile als neuen Anker; dasselbe tut das Bearbeiten und Speichern der Notiz.
- Fehlt auch die Methode, steht die Notiz in der Liste unter „Verwaist“. **„An Cursorzeile heften“** setzt sie an die Zeile, in der der Cursor steht, auch in einer anderen Datei desselben Projekts.
- Ist die Methode in eine andere Unit gewandert, bietet das Kontextmenü **„Nach … umziehen“** mit der gefundenen Datei an, je Fundort ein Eintrag. Die Suche übernimmt der laufende Atlas-Server, sobald die Notizliste geöffnet wird.
- „Verwaiste Notiz an Cursorzeile heften…“ und „Verwaiste Notiz umziehen…“ gibt es auch in der Befehlspalette und im Atlas-Menü; bei mehreren verwaisten Notizen erscheint eine Auswahl. Wer während der Suche weiterschreibt, bekommt statt der Auswahl eine Meldung mit dem Knopf „Auswählen …“.

Lesezeichen und Notizen in Dateien außerhalb des Projekts speichern ihren Pfad mit der passenden Variable der IDE: `$(BDS)`, `$(BDSCOMMONDIR)`, `$(BDSUSERDIR)` oder eine Umgebungsvariable, mit der ein Ordner im Bibliothekspfad beginnt (etwa `$(DEVLIBS)/Source/Grid.pas`). Liegt die Datei im selben Repository (Git oder Subversion) wie die Lesezeichendatei, steht der Pfad eines Lesezeichens statt mit einer solchen Umgebungsvariablen relativ dort (`../../Source/Kunde.pas`) und gilt damit in jedem Klon. Kennt ein Rechner die Variable nicht, bleibt das Lesezeichen als „nicht gefunden“ stehen und nennt sie im Tooltip. Lange Pfade stehen in Listen, Tooltips und in der Statuszeile des Lesezeichen-Fensters in der Mitte gekürzt; gleichnamige Dateien zeigen den Ordner, der sie unterscheidet.

### Ortsstapel

Zum Abtauchen und gezielten Zurückkehren (zur Deklaration, zum Aufrufer, zu dessen Aufrufer, dann zurück zum Anfang):

- **Strg+Alt+Einfg** („Ortsstapel: Stelle merken“, `keys.placeStack.push`) legt die Stelle am Cursor mit ihrer Methode oben auf den Stapel.
- **Strg+Alt+Pos1** („Ortsstapel: zur gemerkten Stelle zurück“, `keys.placeStack.pop`) nimmt die oberste Stelle und springt hin, auch in geschlossene Dateien. Die Zeile wandert mit Bearbeitungen; fehlt die Datei, fällt die Stelle mit Hinweis weg.
- Das Atlas-Statusfeld zeigt „⤒ 2 gemerkt“, solange Stellen gemerkt sind. Ein Klick zeigt die Liste (oberste zuerst); ein Eintrag springt hin und nimmt alles darüber vom Stapel. Dieselbe Liste gibt es in der Befehlspalette („Ortsstapel: gemerkte Stellen …“).
- Unterschied zu Alt+←: Der Navigationsverlauf geht Schritt für Schritt durch alle Zwischenstationen, der Ortsstapel springt direkt zur bewusst gemerkten Stelle.
- Höchstens 20 Stellen, nur für die laufende Sitzung. Abschaltbar mit `navHistory.placeStack` (Optionen › Editor); dann sind beide Tasten frei.

### Suchtreffer als Lesezeichengruppe

Für Aufräumarbeiten über viele Stellen („alle `FreeAndNil` prüfen“):

- Nach einer Suche über Dateien (Bereich „Offene Dateien“, „Projekt“ oder „Projektgruppe“) legt **„Atlas-Suche: Treffer als Lesezeichengruppe“** in der Befehlspalette je Trefferzeile ein Lesezeichen an. Atlas fragt nach dem Namen der Gruppe (Vorschlag: der Suchtext), ab 500 Stellen vorher nach.
- Das Fenster „Lesezeichen“ zeigt die Gruppe mit Kopf „Name · 3 von 12 erledigt“. Ein Klick auf das Kästchen in der Spalte „Nr.“ oder die Leertaste hakt eine Stelle ab; abgehakte Zeilen stehen grau.
- **Strg+Umschalt+Alt+B** („Lesezeichen: nächstes offenes der Gruppe“, `keys.bookmarks.nextOpen`) springt zur nächsten offenen Stelle der zuletzt benutzten Gruppe; das Kontextmenü der Gruppe kann das auch, entfernt abgehakte Stellen oder löscht die Gruppe.
- Mit `bookmarks.groups.autoDone` hakt Atlas eine Stelle selbst ab, sobald der Suchtext nicht mehr in ihrer Zeile steht (nicht bei regulären Ausdrücken).
- Gruppen stehen in derselben Datei wie die Lesezeichen und brauchen benannte Lesezeichen (`bookmarks.named`). Ohne das Modul Lesezeichen fehlt der Befehl.

### Code-Rundgänge

Ein Rundgang ist eine geordnete Folge von Stellen mit Erklärtext, etwa für die Einarbeitung („So läuft eine Buchung durch“) oder ein Review (`bookmarks.tours`, Vorgabe an):

- **„Rundgang aufnehmen…“** (Menü Atlas › Notizen und Lesezeichen, Befehlspalette) fragt nach dem Namen; gibt es den Rundgang schon, geht die Aufnahme dort weiter.
- **„Stelle zum Rundgang hinzufügen…“** (auch im Kontextmenü des Editors) hängt die Zeile der Schreibmarke mit einem Erklärtext an und speichert sofort; ohne laufende Aufnahme fragt Atlas zuerst nach dem Namen.
- **„Rundgang abspielen…“** wählt einen Rundgang des Projekts und springt zum ersten Schritt, auch in geschlossene Dateien. Oben im Editor steht eine Leiste mit „Rundgang „Name“ · Schritt 3 von 7“ und dem Erklärtext, dazu **◀ Zurück**, **Weiter ▶**, **Früher** (den Schritt eine Stelle nach vorn stellen), **Text…** (Erklärtext ändern), **Entfernen** und **✕**; Esc beendet den Rundgang ebenfalls.
- Jeder Schritt wandert wie ein Lesezeichen mit dem Code (Methode, Abstand, Zeilentext). Findet Atlas die Stelle nicht mehr, springt es zur zuletzt bekannten Zeile und schreibt „nicht gefunden“ vor den Text.
- **„Rundgang löschen…“** entfernt einen Rundgang nach Rückfrage.
- Ablage: je Rundgang eine Datei `atlas-tours/<Name>.json` neben der Projektdatei, zum Einchecken; Pfade relativ mit „/“, unbekannte Felder bleiben erhalten.

## Regionen

- **Regionen beim Öffnen** (Optionen › Editor): `{$REGION}`-Blöcke beim ersten Anzeigen einer Datei „unverändert lassen“ (Vorgabe), „alle zuklappen“ oder „alle aufklappen“; die Region mit der Schreibmarke bleibt offen
- **Alle Regionen zuklappen** / **Alle Regionen aufklappen** im Menü Atlas (Navigation), im Kontextmenü des Editors und in der Befehlspalette
- „aus (auch keine Befehle)“ blendet auch die Befehle aus

## TODO-Übersicht

- **TODO-Übersicht** des Projekts aus `// TODO`, `// FIXME` und dem To-do-Format der IDE
