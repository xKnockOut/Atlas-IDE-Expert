# Schreiben

Zurück zum [README](../../../README_DE.md)

## Vervollständigung

**Vervollständigung** im eigenen Popup:

- Detailpanel mit eingefärbter Deklaration und Doku
- Filter-Chips, unscharfe Suche, lernende Reihenfolge
- Rangfolge aus der Verwendung im Projekt (#2109, `completion.projectFrequency`): Solange die eigene Gewichtung leer ist, stehen nach `X.` die Mitglieder oben, deren Name in den Units des Projekts am häufigsten vorkommt, mit der Marke „im Projekt 214×“. Eigene Übernahmen („zuletzt“, „häufig“) und bessere Treffer gehen vor. Gezählt wird aus den Verwendungen des Index nach Namen; Bibliotheken zählen nicht, nach einer Änderung stimmt die Zahl ohne Neuaufbau.
- Favoriten (Strg+D)
- Tippfehler-Vorschläge („Meintest du“)
- Vorschau im Editor
- Hinweis `+ Unit` für noch nicht eingebundene Units

### Passend zum Kontext

- Aufzählungswerte zuerst
- Mengenelemente zum Abhaken
- `case` mit allen oder fehlenden Werten
- nur Typen nach `:`
- Typargumente nach Constraints
- Attribute nach `[` ohne Endung `Attribute` (DUnitX und JSON zuerst, Konstruktor im Parameter-Hint, #465)
- Exception-Klassen (#483, `completion.exceptionClasses`):
  - nur Exception-Klassen nach `raise` und `on E:`, übernommen als `EFoo.Create('')` samt `CreateFmt`
  - nach `on E:` zuerst die Klassen, die der `try`-Block auslösen kann (XMLDoc `<exception cref>`, `StrToInt` → `EConvertError`)
  - Warnung, wenn ein früherer Zweig die Klasse schon fängt
- Mitglieder von `with`-Objekten mit „aus qryOrders“ und Warnung, wenn sie `Self.Name` oder einen lokalen Namen verdecken (#481, `completion.withOrigin`)
- Gerüste anonymer Methoden, wo eine Methodenreferenz erwartet wird (#468, `completion.anonymousMethods`):
  - `TTask.Run(` ergibt `procedure begin … end`
  - `TPredicate<TCustomer>` ergibt `function(const Value: TCustomer): Boolean`
- vollständiger `inherited`-Aufruf
- Feld- und Parameternamen in `FieldByName('`
- Komponenten des Formulars
- `Sender` mit passender Typumwandlung
- nach einer Typprüfung die Mitglieder des geprüften Typs (#2107, `completion.typeGuards`):
  - im then-Zweig von `if X is T then` (auch in `and`-Ketten) und nach `if not (X is T) then Exit;` bis zum Blockende stehen nach `X.` die Mitglieder, die nur `T` hat, oben unter „X ist hier T (is-Prüfung, Zeile n)“
  - Übernehmen schreibt `T(X).Name` bzw. `(X as T).Name` nach `completion.senderCast`
  - nicht nach einer Zuweisung an `X`, nach Übergabe an einen `var`- oder `out`-Parameter, im else-Zweig und bei Feldern nach jeder weiteren Anweisung
  - nach `X is ` und `X as ` stehen die Nachfahren des Typs von `X` oben
- Treffer, die nur wegen ihrer Sichtbarkeit fehlen (#2108, `completion.hiddenMembers`):
  - nach `X.Pr` nennt die Fußzeile private, protected und strict protected Mitglieder, die zum Getippten passen, etwa „1 Treffer nicht sichtbar: FPrivat (private in TZaehler) · Strg+Leertaste zeigt ihn“
  - ein zweites Strg+Leertaste zeigt sie ausgegraut am Ende der Liste unter „Nicht sichtbar · Enter bietet Aktionen an“ mit der Marke „private · TZaehler“
  - Enter setzt sie nicht ein, sondern bietet „Sichtbarkeit von FPrivat auf protected/public anheben“ und bei Feldern „Eigenschaft Privat in TZaehler anlegen“ an (nur lesen oder lesen und schreiben); die Änderung trifft die Datei der Deklaration, auch wenn sie nicht offen ist. Für Mitglieder aus fremdem Code (Bibliothek, `$(BDS)`) gibt es keine Aktionen
  - ohne sichtbare Treffer nennt der leere Zustand sie
  - nur mit getipptem Präfix; ein gleichnamiges sichtbares Mitglied (Überladung) unterdrückt den Hinweis
- gleichnamige Symbole aus verschiedenen Units
- Helper-Methoden
- uses-Liste mit Gruppen

### Unvollständiger Code (#457)

- Schränkt ein Syntaxfehler vor dem Cursor in der aktuellen Routine bzw. Klassendeklaration den Kontext ein, meldet eine Warnleiste oben in der Liste „Ergebnisse möglicherweise unvollständig · Syntaxfehler in Zeile n“.
- Klick auf die Zeile springt dorthin.
- Ohne Vorschläge nennt der leere Zustand den Fehler.
- Fehler in anderen Routinen und die Stelle, an der gerade getippt wird, zählen nicht.

Einstellungen: `completion.syntaxNotice`

### Unbekannte Namen

- lokale Variable, Inline-Variable, Feld oder Methode direkt aus der Liste anlegen
- Namensvorschläge aus dem Typ

## Parameter-Hint (#451)

- mit allen Überladungen, aktivem Parameter und Auswahl nach Argumenttypen
- bei Aufzählungs-, Mengen- und Boolean-Parametern die erlaubten Werte in Deklarationsreihenfolge samt Standardwert, bei `{$SCOPEDENUMS ON}` mit Typpräfix in einer Zeile unter der Signatur; was nicht passt, steht als „+n“ dahinter, der Standardwert ist hervorgehoben, ein Klick setzt den Wert ein (bei Mengen `[Wert]`), abschaltbar mit `completion.parameterValues` (#2584)
- bei `Format` und anderen Formatroutinen:
  - nennt er den Platzhalter zum Argument am Cursor („Platzhalter 2 von 2 erwartet ganzzahlig“)
  - warnt vor überzähligen Argumenten, ungültigen Platzhaltern und Literalen vom falschen Typ
  - färbt jeden Platzhalter und sein Argument im Editor gleich ein
  - eigene Routinen über `formatFunctions` in `.atlas` oder `formatMethods` von `format-args`

Einstellungen: `completion.formatPlaceholders`

## Vorlagen und Befehle

- **Vorlagen:**
  - Code-Vorlagen (`tryf`, `forin`, `prop`, …)
  - eigene `*.atlas-snippet`-Dateien
  - die Live Templates der IDE
  - klassenbewusste Vorlagen (`prop`, `create`, `free`)
  - Postfix-Vorlagen (`Liste.forin`, `Obj.notnil`, `Obj.free`)
- **Schnellbefehle** nach Enter, etwa `/uses Unit`, `/extract`, `/inline`, `/fix`, `/explain`, `/case`, `/helper`, `/test`, `/mock`, `/testcase`, `/dump`, `/assert`, `/component`, `/unit`, `/sortuses`, `/cleanuses`
  - `/sortuses` gliedert die uses nach Herkunft: System, Delphi-Komponenten (Indy, FireDAC, DataSnap …), VCL/FMX, Bibliothek, Packages der Projektgruppe, Projekt; über jeder Gruppe ein Kommentar wie `{ System }` (#2794, `slashCommands.sortUsesOrder`, `usesGroupStyle`, für „uses aufräumen“ `sortUses: "origin"`); deklarieren zwei Einträge einen benutzten Namen (`DeleteFile` in `Winapi.Windows` und `System.SysUtils`), bleibt die Unit hinten, aus der Delphi ihn nimmt (#3445)
- **Erzeugen-Menü** (Alt+Einfg): Konstruktor, Properties, überschriebene Methoden, Interface-Methoden, Umschließen, Vorlagen
- **Freigabe absichern:** nach `X := TFoo.Create;` ein Angebot für `try … finally X.Free; end;`

## Schreibhilfen im Editor

| Funktion | Tastenkürzel | Issue |
|---|---|---|
| Gleichen Text wie die Markierung hervorheben | | #709 |
| Austrittspunkte einer Routine hervorheben, F3 springt zwischen ihnen | F3 | #698 |
| neu zugewiesene Variablen unterstreichen, mit Anzahl im Hover und wahlweise „Als Konstante deklarieren“ | | #712 |
| Typ des markierten Ausdrucks mit Umwandlungen, gewählter Überladung und Wert konstanter Ausdrücke (Ganzzahlen auch hexadezimal und binär, dazu Gleitkomma, Text und Mengen; Wert einsetzen oder als Kommentar anhängen, `hints.expressionType.radix`), erneutes Drücken erweitert | Strg+Umschalt+T | #689, #2561 |
| Blockkommentar umschalten | Umschalt+Alt+A | #703 |
| neue Zeile ober- oder unterhalb | Umschalt+Enter, Strg+Alt+Enter | #700 |
| Markierung beim Tippen umschließen | | #672 |
| Umschließung entfernen, mit Vorschau | Strg+Umschalt+Entf | #657 |
| Atlas-Spalte in der Zeilenleiste | | #768 |

- Methodenrümpfe ordnen (#660, #1836; `editor.methodPlacement`):
  - Vorgabe „gruppiert, Konstruktor zuerst“: Konstruktoren und Destruktor, dann Get/Set-Paare in der Reihenfolge der Properties, dann Überschreibungen, dann der Rest wie deklariert; außerdem „wie die Deklaration“ und „alphabetisch“, dort mit `classCompletion.lifecycleFirst` ebenfalls Konstruktor zuerst
  - neue Rümpfe aus der Klassenvervollständigung wandern im selben Rückgängig-Schritt an ihre Stelle
  - „implementation wie Klasse ordnen“ mit Vorschau; der Kommentar über dem Abschnitt einer Klasse und eine Region `{$REGION 'TKunde'}` wandern mit
- Klassenvervollständigung (#1834, `classCompletion.*`):
  - Kommentar über dem Abschnitt einer Klasse (#1835, `typeComment`): `{ TKunde }` wie die IDE (Vorgabe), Trennlinie mit `// TKunde`, `{ TKunde: erster Satz der Doku }`, Region um alle Rümpfe oder keiner; ein vorhandener wird nicht verdoppelt
  - neue Rümpfe vorbefüllt (#1837, `bodyStubs`): `inherited` bei `override`, im Destruktor am Ende, Getter `Result := FName` und Setter `FName := AValue`
  - Umbenennen und „Klasse verschieben“ nehmen den Kommentar `{ TKunde }` mit (#1838)
  - einheitliche Leerzeilen (#1839, `blankLines`): beim Anlegen und Ordnen genau eine Leerzeile zwischen zwei Rümpfen, vor und nach dem Klassenkommentar und vor `initialization`/`end.`; nur im betroffenen Bereich
- var-Block pflegen (#644):
  - Variable an ihrer ersten Zuweisung zur Inline-Variablen machen und zurück
  - var-Abschnitt aufräumen (ungenutzte entfernen, nach erster Verwendung oder Namen sortieren, gleiche Typen zusammenfassen)
  - Kommentare wandern mit

## Sprachunterstützung

### Bedingte Kompilierung

- Gliederung, Hover, Gehe zu und Prüfungen sehen nur die aktiven `{$IFDEF}`-Zweige des Projekts.
- Die Gliederung zeigt die Bedingung des Zweigs (#845).
- `{$IF}` versteht `SizeOf`, `High`, `Low`, `RTLVersion111` und `Declared`.
- `{$IFOPT}` folgt den Schaltern der `.dproj` und lokalen `{$R-}`.
- Unbekannte Werte lassen beide Zweige aktiv.
- Der Hover auf einer Bedingung erklärt ihren Wert (#847).

### Defines aus Include-Dateien (#860)

- Ein `{$DEFINE}` aus einer per `{$I}` eingebundenen Datei gilt für Abblenden, Gliederung, Prüfungen und Linter.
- Ein Inlay Hint hinter `{$I}` nennt die Symbole, die die Datei definiert.

### Variante Records und Helfer

- **Variante Records**: Felder wie `TRect.Left` oder `TMessage.WParam` stehen in Vervollständigung, Hover, Gehe zu und Gliederung, mit ihrem Zweig als Marke (#846)
- **Helfer mit Vorfahr**: `class helper (TBaseHelper) for TFoo` wird als Helfer gelesen, und `Foo.` bietet auch die Mitglieder des Vorfahr-Helfers an (#848)

### Seltenere Syntax

Folgendes ergibt keine Syntaxfehler:

- mehrere Einschränkungen je Typparameter
- benannte OLE-Argumente (`Open(FileName := 'a.docx')`)
- Aufrufkonventionen ohne Semikolon, `cdecl varargs`, `assembler asm`
- lokale Routinen in anonymen Methoden
- `{$I datei.inc}` als Wert einer Konstanten
- lange `else if`-Ketten
- Sprungmarken wie `@@End` in `asm`-Blöcken (#861)
- Steuerzeichen wie `^C` und die Klammern `(.` `.)` (#862, mit Inlay Hint für den Code)
- Bezeichner mit `&&` wie Spring4Ds `&&op_Equality` (#1137)
- leere Record-Konstanten `= ()` (#1138)
- `class threadvar`, `class operator In` und `type AnsiString(1252)` (#1140)
- `end align 16`, Attribute im varianten Record-Teil, `IBaz<string>=nil` und `%_0101` (#1142)
- benannte Argumente mit reserviertem Wort wie `Foo(Type := 1)`, Aufrufkonventionen an anonymen Methoden und Attribute an Inline-Variablen (`var [Weak] Obj: IFoo := nil`, #1167)
- sowie Methodenzuordnungen von Funktionen wie `function IFoo.GetX = MyGetX` (#1134)

Außerdem (#849):

- Unter `{$SCOPEDENUMS ON}` brauchen Werte ihr Typpräfix.
- Mitglieder aus `{$I}` in einer Klasse gehören zur Klasse.

## Weitere Schreibhilfen

- **Dokumentationskommentare:** `///` erzeugt das XMLDoc-Gerüst mit Platzhaltern
- **Anweisung vervollständigen** (Strg+Umschalt+Enter)
- **Muster fortsetzen** als Schattentext
- **Kommentare fortsetzen** beim Enter
- **Einrückung beim Tippen** (#1827, `smartIndent`, Seite *Eingabehilfen*): Nach Enter rechnet Atlas mit derselben Blocklogik wie der Formatierer, wohin die Schreibmarke gehört: eine Ebene tiefer hinter `begin`, `then`, `do`, `try`, `case`-Marken und Abschnitten, zurück nach der einzelnen Anweisung, in offener Klammer unter dem ersten Argument. Hinter `then`, `else` und `do` entscheidet `smartIndent.afterThenDo`: eine Ebene tiefer (`indent`), auf der Spalte von `if` für ein `begin` darunter (`keep`) oder wie die Datei es meist hält (`auto`, Vorgabe; ohne Beispiele in der Datei wie die übrigen Units des Projekts); nach einer unfertigen Bedingung wie `if () then` rückt Atlas nicht ein. Beginnt die Zeile darüber mit `end`, `until`, `finally`, `except` oder `else`, rückt sie auf ihr Gegenstück. Enter mitten in einem String schließt ihn mit `' +` und öffnet ihn in der neuen Zeile, eingerückt oder ausgerichtet (`smartIndent.splitStringsIndent`). Weicht die Datei vom Stil ab, folgt Atlas ihrer vorhandenen Einrückung. Ein `begin` allein in der Zeile rückt schon beim Tippen zurück. Shift+Enter bricht die Zeile ohne Einrückung durch Atlas um. Das erste Strg+Z direkt nach Enter nimmt nur die Einrückung zurück, das zweite den Zeilenumbruch, auch wenn die IDE beides zu einem Schritt zusammenlegt (#3325). `end;` fügt Atlas nie ein.
- **Gelernte Vorschläge** (#1890, `suggestions.*`, Seite *Vervollständigung*): Beim Indizieren merkt sich Atlas je Unit, welche Anweisung auf eine andere folgt: nach `X := TFoo.Create;` ein `try … finally X.Free; end;`, nach `L.BeginUpdate;` ein `try … finally L.EndUpdate; end;`, nach `Q.Open;` ein `while not Q.Eof do … Q.Next;`. Folgt ein Muster an mindestens `suggestions.minCount` Stellen (Vorgabe 5) mit einem Anteil von `suggestions.minShare` Prozent (Vorgabe 70), erscheint es nach Enter und einer Tipp-Pause (`suggestions.delayMs`, 300 ms) als grauer Schattentext in einer Zeile. Tab schreibt den ganzen Block und setzt die Schreibmarke in den Rumpf, Strg+→ übernimmt Wort für Wort, Esc verwirft. Im Statusfeld steht „gelernt aus N Stellen“; der Hinweis nennt drei Belege, ein Klick springt hin. Vor dem Anzeigen prüft Atlas den Vorschlag mit Parser und Namensauflösung. Verworfene Muster erscheinen seltener, angenommene eher (`suggestions.learnFromUsage`, je Projektgruppe in `%LOCALAPPDATA%\Atlas`). „Gelernte Vorschläge anzeigen …“ (Kontextmenü, Befehlspalette) listet alle Muster mit Anteil und Herkunft, schaltet einzelne ab und vergisst ihre Zähler. Hausregeln des Teams stehen in `atlas.json` unter `suggestions.patterns` und gehen den gelernten vor. Ohne KI und ohne Netz; abschaltbar mit `suggestions.learned`.
- **Formatieren** nach eigenen Regeln (Strg+Umschalt+Alt+L), weil RAD Studio 13 keinen Formatierer mehr hat:
  - Bereiche zwischen `// atlas-format: off` und `// atlas-format: on` bleiben unverändert.
  - Derselbe Formatierer läuft ohne IDE (`--format-check`, `--format-write`, MCP `format_code`, siehe [Formatieren ohne IDE](Kommandozeile.md#formatieren-ohne-ide)).
- **Zeilen verschieben und duplizieren** (Alt+↑/↓, Umschalt+Alt+↑/↓)
- **mehrere Einfügemarken** *(experimentell)*
  - **Rahmen mit Alt+Ziehen** (#2290, `editor.multiCursor.box`, an): Alt+Ziehen (bzw. Strg+Ziehen bei `editor.multiCursorModifier = ctrl`) zieht einen Rahmen über Zeilen. Beim Loslassen bekommt jede Zeile eine Marke an der Maus mit dem Rahmenstück als Markierung; die oberste ist die Hauptmarke. Ein Rahmen der Breite 0 setzt Marken ohne Markierung, etwa um vor allen Zeilen `// ` zu tippen. Spalten zählen wie im Editor, Tabs also aufgelöst. Zeilen, die die linke Kante nicht erreichen, bekommen eine Marke am Zeilenende oder keine (`editor.multiCursor.boxShortLines`: `end`, `skip`). Während des Ziehens zeigt der Editor Rahmen und künftige Marken und läuft über den Rand mit. Ein Klick ohne Ziehen setzt bzw. entfernt weiter eine Marke. Mit der Tastatur erweitern bzw. verkleinern Strg+Umschalt+Alt+Pfeile den Rahmen ab dem Cursor (`keys.multiCursor.boxUp`, `…Down`, `…Left`, `…Right`; Umschalt+Alt+↑/↓ gehören „Zeilen duplizieren“). Aus = Alt+Ziehen bleibt der IDE (Spaltenblock).
  - **Fortlaufende Werte** (#2559, `keys.multiCursor.sequence`, Strg+Alt+N, auch in der Befehlspalette): öffnet über dem Editor eine Leiste mit Start, Schritt, Format und „umgekehrt“. Start ist die Zahl, die an der ersten Marke markiert ist, sonst 0. Die Leiste zeigt die Werte sofort; Enter bzw. „Übernehmen“ setzt an jede Marke ihren Wert (in Textreihenfolge, wie Einfügen aus der Zwischenablage, ein Rückgängig-Schritt), Esc schließt ohne Änderung. Formate: `0`, `00`, `000` (dezimal, mit führenden Nullen), `$0`, `$00` (hexadezimal), `A` bzw. `a` (Buchstaben, nach Z weiter mit AA) und Muster mit `#`, etwa `cProfile#` oder `Item##`. Ein Überlauf über Int64 und negative Werte bei Hex und Buchstaben gelten als ungültig; dann bleibt „Übernehmen“ gesperrt.
- **Bezeichner live mitziehen** *(experimentell)*
- **Einfügen mit uses-Ergänzung** *(experimentell)*
- **Einfügen als Delphi-Typen …** (#2558, Strg+Umschalt+Alt+V, Kontextmenü *Atlas*, Befehlspalette): Atlas liest die Zwischenablage und fragt nach dem Namen des Wurzeltyps (vorbelegt `TRoot`). Ein JSON-Objekt oder ein Array von Objekten wird je Objekt ein Record, mit `editor.pasteAs.objectKind` = `class` eine Klasse mit Feldern und Eigenschaften: Felder in Pascal-Schreibweise (`created_at` → `CreatedAt`, `type` → `&Type`), Typen aus den Werten (`Integer`, über `High(Integer)` `Int64`, `Double`, `Boolean`, `string`, ISO-Datum als `string` mit Kommentar), Listen als `TArray<T>`, verschachtelte Objekte als eigene Typen davor, gleich aufgebaute Objekte als ein Typ. Nur `null`, eine leere Liste oder gemischte Werte bekommen einen Kommentar statt eines geratenen Typs. Eine Tabelle aus CSV, TSV (Excel) oder Markdown wird ein Record mit einem Feld je Spalte und eine Array-Konstante mit sauber gequoteten Texten. Feld- und Konstantenpräfixe folgen `naming-prefix`; steht die Einfügemarke in einem `type`-Abschnitt, entfällt das Wort `type`. Der Code kommt an den Anfang der Zeile der Einfügemarke, als ein Rückgängig-Schritt. Wird nichts erkannt oder ist die Zwischenablage größer als 1 MB, fügt Atlas nichts ein und meldet das. `keys.pasteAs` = 0 nimmt die Taste weg.
- **Mausrad und Rückgängig** (#3412, Seite *Editor*, Unterpunkt *Mausrad und Rückgängig*): Umschalt+Mausrad scrollt waagerecht, so viele Zeichen je Raste wie in Windows eingestellt (`editor.shiftWheelHScroll`, an); dreht man beim Markieren mit gedrückter linker Maustaste das Mausrad, scrollt der Editor und die Markierung wächst mit, auch als Spaltenblock (`editor.selectWhileWheel`, an); Strg+Z überspringt die reinen Cursorschritte im Rückgängig-Puffer der IDE und nimmt sofort die letzte Textänderung zurück, Umschalt+Strg+Z stellt entsprechend wieder her (`editor.undoSingleStep`, aus). Strg+Mausrad, Alt+Mausrad und das Neigerad bleiben der IDE.
