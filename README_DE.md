# Atlas IDE Expert

[![Spenden mit PayPal](https://img.shields.io/badge/Spenden-PayPal-00457C?logo=paypal)](https://www.paypal.com/paypalme/xKnockOut288)

*English version: [README.md](README.md).*

Atlas ist ein Experte für RAD Studio (Delphi/Object Pascal). Er ersetzt die eingebaute Code Insight durch eigene Fenster und ergänzt die IDE um Code-Analyse mit 390 Prüfregeln, Refactorings, Navigation, Formular-Unterstützung, Test- und Debug-Hilfen und eine eigene Willkommensseite. Die Daten liefert der **Atlas-Server**, ein eigener Language Server (LSP), der das Projekt indiziert und auch ohne IDE als Linter oder als MCP-Server für Claude Code läuft. Ab 2.0 besteht das Plugin aus dem Kern-Package `Atlas.IDE.Base` und 15 Modul-Packages, die man nach Bedarf installiert ([Aufbau](#aufbau)).

Funktionsumfang und Ausbaustufen stehen in den [Issues](https://github.com/xKnockOut/Atlas-IDE-Expert/issues).

![Atlas in RAD Studio: Brotkrumenleiste, Inlay Hints, Outline, Atlas Findings und Lesezeichen](docs/images/hero.png)

## Schnellstart

Voraussetzung ist RAD Studio bzw. Delphi ab Version 12. Fertige Pakete stehen unter [Releases](https://github.com/xKnockOut/Atlas-IDE-Expert/releases); die Releases 1.0.0 bis 1.2.0 enthalten das Plugin nur für Delphi 13. Was in jeder Version neu ist, steht im [Changelog](CHANGELOG.md), kurze zweisprachige Fassungen stehen in [docs/Release-Notizen](docs/Release-Notizen/), die jüngste zu [2.4.0](docs/Release-Notizen/2.4.0.md).

**Weg A – Release-Paket von Hand einbinden:**

1. `atlas-ide-expert-<Version>.zip` aus dem Release laden und in einen festen Ordner entpacken, z. B. `%LOCALAPPDATA%\Programs\Atlas`. Delphi vorher schließen.
2. Delphi starten, *Komponente › Packages installieren › Hinzufügen* und `Win32\Atlas.IDE.Base370.bpl` aus diesem Ordner wählen (64-Bit-IDE: `Win64\…`). Den Server `AtlasServer.exe` findet das Plugin eine Ebene über der BPL.
3. Ab 2.0: aus demselben Ordner auch die Modul-Packages hinzufügen (`Atlas.IDE.Debugger370.bpl`, `Atlas.IDE.Tests370.bpl` …, siehe [Aufbau](#aufbau)); das Kern-Package `Atlas.IDE.Base` immer zuerst. Nicht benötigte Module weglassen.
4. Delphi einmal neu starten.

Ab 2.0 erledigt `AtlasUpdate.exe install` aus dem Paket diese Schritte im Konsolendialog: IDE und Profil, Zielordner und Module wählen (#1519). Bis 1.1.0 lag dem Paket der Installer `AtlasSetup.exe` bei; seit 1.2.0 gibt es ihn nicht mehr. Einzelheiten: [docs/Installation.md](docs/Installation.md). Updates lädt `AtlasUpdate.exe` nur von GitHub; ist es signiert, erkennt es den Herausgeber am Fingerabdruck des Signaturschlüssels, nicht am Namen. Aus dem Quelltext baut es nur nach Bestätigung, weil die gebauten Packages nicht an den Herausgeber gebunden sind. Die BPLs und EXEs tragen Dateiversion, Produktversion und Herausgeber in ihren Dateieigenschaften.

**Weg B – selbst bauen und das Package in der IDE installieren:**

1. Delphi ab 12 installieren und dieses Repository klonen.
2. `Atlas.groupproj` in Delphi öffnen und alle Projekte für **Win64** erstellen (*Alle erstellen*). Für die klassische 32-Bit-IDE zusätzlich `Atlas.IDE.Base` für **Win32** erstellen.
3. In Delphi *Komponente › Packages installieren › Hinzufügen* und die BPL wählen: `Output\Win32\Debug\Bpl\Atlas.IDE.Base370.bpl` für die klassische IDE (Delphi 12: `…290.bpl`), `Output\Win64\Debug\Bpl\…` für die 64-Bit-IDE. Den Server `Output\Win64\Debug\Bin\AtlasServer.exe` findet das Plugin dort von selbst. Danach die Modul-Packages aus demselben Ordner hinzufügen (`Atlas.IDE.Debugger370.bpl` …); das Kern-Package `Atlas.IDE.Base` immer zuerst.
4. Delphi einmal neu starten.

Ausführlich: [Installation](#installation).

## Packages des IDE-Plugins

Das Plugin besteht aus dem Kern `Atlas.IDE.Base` und 15 Modulen. Man installiert Base und dazu nur die Module, die man braucht; jedes Modul lässt sich auch in den Optionen mit seinem Schalter abschalten. Die Zahl der Units nennt den groben Umfang (Stand 2.4).

| Package | Umfang | Units | Schalter |
|---|---|--:|---|
| `Atlas.IDE.Base` | Kern, immer nötig: Serversitzung und Code-Insight-Manager, Brotkrumenleiste, Statusfeld, Befund-Marken und Fehlertext am Zeilenende, Navigation und Ergebnisfenster, Befunde und Fenster „Atlas-Prüfung“, Compilermeldungen erklärt, Optionen mit Suche, Befehlspalette, Diagnosemodus; Registry und alle Verträge zwischen den Modulen | 878 | – |
| `Atlas.IDE.Editor` | Editor (#2929): Vervollständigung, Hover mit Parametern und Unit-Inhalt, Parameter-Hint, gelernte Vorschläge als Schattentext, mitlaufender Kopf, Minimap, Inlay-Hints, Editorleiste, Gliederung, Faltungen, Refactorings und Glühbirne, Mehrfachmarken, Vorlagen, Formatieren | 369 | – |
| `Atlas.IDE.Designer` | Designer-Leiste: „Anordnen“ (Breite nach Text, Knopfleiste, Formularraster, In Reihe duplizieren, Platz einfügen, An Inhalt anpassen, Ebenen, Einpacken, Schriften und Farben, Anchors vorschlagen, Format-Pinsel, Gruppen), Abstände messen und per Griff setzen, gemeinsame Größengriffe, Schnellleiste, Lupe, Tab-Reihenfolge, Größe und Skalierung ausprobieren, sprechende Namen, Fenster „Atlas-Struktur“ und „Ereignis-Karte“, Datenbindung, In Frame auslagern, Verwendungen im Code, Komponenten und Eigenschaften suchen, Rückgängig (experimentell) | 218 | `designer.enabled` |
| `Atlas.IDE.Tracker` | Issue-Tracker (YouTrack, GitHub u. a.): „Meine Issues“ mit Projektwahl, Beginnen, Beenden und Prüfen entlang der Workflow-Übergänge, Zeiterfassung, Zustand im Statusfeld, Board mit Swimlanes, Sprint-Kachel, Ablauf-Karte, „An Issue anhängen“, Issue-Kennungen im Code | 267 | `issues.enabled` |
| `Atlas.IDE.Welcome` | Willkommensseite mit Projekten, „Weiterarbeiten“ samt Arbeitsstand je Issue, „Neu in Atlas“, „Atlas entdecken“ und „Atlas-Einrichtung“ mit Indexaufbau je Projekt; „Atlas-Start“ | 98 | `welcomePage.enabled` |
| `Atlas.IDE.Debugger` | Debuggen: Werte in Hover und Editor, Fenster „Auswerten“, Exceptions, Schrittfilter, gezielt hineinspringen, eigene Wertdarstellung je Typ, Zugriffsverletzungen erklären samt Modul der Fehleradresse, worauf Threads warten, Haltepunkte vor dem Start prüfen, Haltepunkte auf Methoden nach Muster, parallele Aufrufstapel, Haltepunkt-Sätze, Threads im Quelltext, bis hier ausführen per Klick im Rand, „Warum bin ich hier?“, Bedingungen vorausschauen, Ereignisprotokoll, Herkunft eingereihter Methoden, Logpunkte, Fenster „Kein Quelltext“, Neu starten, erneut an Prozess anhängen, Startverbünde, Leckbericht am Programmende (Fenster „Atlas-Lecks“), Haltepunktfenster mit Suche, Etiketten und Trefferzahlen, angeheftete Werte, Werte beim Debuggen ändern, Debug-Hover aufklappen mit geänderten Werten, Haltepunkte nur für ein Objekt, Haltepunkte wandern mit dem Code, Haltepunkt-Regeln, anhalten, wenn sich ein Feld ändert | 454 | `debug.enabled` |
| `Atlas.IDE.Search` | Atlas-Suche mit Ersetzen, Regex und Projektbereich, Units suchen, Code-Abfragen | 80 | `search.enabled` |
| `Atlas.IDE.Analysis` | Architektur, Hotspots, Unit-Beziehungen, Weg zwischen Symbolen, Code Lens mit Code-Metriken, „Unit-Beziehungen“ und „Abhängige Units“ auch aus der Projektverwaltung | 68 | `analysis.enabled` |
| `Atlas.IDE.VersionControl` | Versionsverwaltung: Git und SVN, Änderungsmarken mit Inline-Diff, Zeilenhistorie, Branch beim Beginnen, Arbeitskopien, Projektzustand | 36 | `vcs.enabled` |
| `Atlas.IDE.Bookmarks` | Notizen, benannte und schnelle Lesezeichen, TODO-Liste | 54 | `bookmarks.enabled` |
| `Atlas.IDE.Build` | Build-Werkzeuge: Bauen beim Öffnen, Projektaufgaben, Startprofile, Compiler-Schalter | 47 | `buildTools.enabled` |
| `Atlas.IDE.Rules` | Prüfregeln: Regel-Editor, Baseline und Unterdrückungen, Compilermeldungen in die Baseline, Eigenschaftsregeln für Formulare, Sammelkorrektur, Fehler der IDE (Error Insight) neben den Befunden; Regel am Befund unterdrücken, einstellen, abschalten (ohne das Modul bleiben nur die Befunde und „Regel erklären“) | 40 | `ruleChecks.enabled` |
| `Atlas.IDE.Tests` | DUnitX-Läufer, Test am Cursor, Code Lens, Marken „getestet von“, ungetestete Methoden, betroffene Tests, Assistent „DUnitX-Testunit zu Unit …“, Leckprüfung einrichten | 118 | `tests.enabled` |
| `Atlas.IDE.BuildPipeline` | Builds auf Auftrag (auch für MCP), Prüfung vor dem Kompilieren, Release-Wächter, Bewertung und Build-Zusammenfassung | 17 | `buildPipeline.enabled` |
| `Atlas.IDE.Assistants` | KI-Assistenten: Builds über `build_project` und Änderungen an offenen Dateien durch MCP-Clients, eigene Optionsseite | 86 | `assistants.enabled` |
| `Atlas.IDE.Help` | F1-Hilfe: Seiten zu Regeln, Einstellungen und Fenstern der Doku | 21 | `help.enabled` |

## Funktionen

Kurzer Überblick; jede Überschrift führt zur ausführlichen Beschreibung. Mit *(experimentell)* markierte Funktionen sind standardmäßig aus und lassen sich unter *Tools › Optionen › Drittanbieter › Atlas* einschalten, sobald der Hauptschalter „Experimentell“ an ist. Was sich je Version geändert hat: [CHANGELOG](CHANGELOG.md).

### [Schreiben](docs/features/de/Schreiben.md)

![Atlas-Vervollständigung: unscharfe Treffer für TStringList mit „+ System.Classes“ für den fehlenden uses-Eintrag, rechts der Detailbereich](docs/images/completion.png)

![Gelernter Vorschlag als grauer Geistertext nach TStringList.Create: try … finally mLines.Free; end;](docs/images/ghost-text.png)
- **Vervollständigung** im eigenen Popup mit Detailpanel, unscharfer Suche, Favoriten und `+ Unit` für fehlende uses; nach `X.` stehen die im Projekt meistverwendeten Mitglieder oben („im Projekt 214×“)
- **Vervollständigung nach erwartetem Typ:** In `mList := |` mit `mList: TStrings` passen die Nachfahren der erwarteten Klasse (konkrete vor abstrakten, abstrakte ohne `.Create`, auch aus noch nicht eingebundenen Units; im VCL-Projekt keine FireMonkey-Units und keine Units anderer Plattformen, im FMX-Projekt keine VCL-Units) und Klassen, die ein erwartetes Interface implementieren; übernommen wird `TStringList.Create` (bei erwarteter Metaklasse und in Typpositionen nur der Name); Objekte mit einem öffentlichen Mitglied dieses Typs stehen als `Memo1.Lines` in der Liste; das Ziel der Zuweisung selbst (auch `Result` bei erwartetem `TObject`) und die Methoden von `TObject` selbst passen nicht, und ist es schon belegt, stehen Typen mit `.Create` hinter den passenden Werten. Die Liste gliedert sich in „Passt zu T“, „Enthält T“ und „Weitere“, unpassende Typen sind abgeblendet (abschaltbar: `completion.expectedTypeGroups`)
- **Vervollständigung nach dem Verlauf der Routine:** Werte, die die Routine vor dem Cursor freigegeben hat (`Free`, `FreeAndNil`, `:= nil`), stehen hinter den übrigen passenden und sind als freigegeben markiert; bei `Result := |` steht die mit `.Create` angelegte lokale Variable vorn; zuletzt zugewiesene oder verwendete Werte stehen vor den übrigen; ein im Konstruktor angelegtes Feld gilt in anderen Methoden als belegt (nicht im Destruktor oder nach `FreeAndNil`), in `if X = nil then X := |` bleibt `.Create` vorn; `TButton.Create(|` bietet `Self` zuerst und `nil` als Eintrag an, und `.Create` bekommt nur Klammern, wenn der Konstruktor Parameter hat; das Tippen von `try` in der Zeile nach `X := TK.Create;` bietet `try … finally X.Free; end` an, nach `Result := TK.Create;` `try … except Result.Free; raise; end`; Enter hinter einer solchen Zeile zeigt denselben Block als Schattentext (Tab übernimmt, `suggestions.guard`)
- **Vorschläge nach Kontext:** `True` und `False` vorn, wo ein `Boolean` erwartet wird (auch nach `if`, `while`, `until` und schon ohne Eingabe), in einer leeren Zeile mit Strg+Leer die Schlüsselwörter für den Anfang einer Anweisung, Aufzählungswerte, `case`-Werte, Exception-Klassen nach `raise`, Gerüste für anonyme Methoden, nach `if X is T then` die Mitglieder von `T` mit Umwandlung, in der Fußzeile die Treffer, die nur fehlen, weil sie private oder protected sind; Enter darauf bietet an, die Sichtbarkeit anzuheben oder eine Eigenschaft anzulegen
- **Parameter-Hint** mit Wahl der Überladung, Prüfung der `Format`-Platzhalter und den erlaubten Werten von Aufzählungs-, Mengen- und Boolean-Parametern (Klick setzt einen ein); nach `%` im Formatstring schlägt die Vervollständigung Platzhalter passend zum Typ des Arguments vor, mit Beispielausgabe
- **Vorlagen:** Code-, Postfix- und klassenbezogene Vorlagen, eigene Snippets, Schrägstrich-Befehle wie `/uses` und `/extract`
- **Code-Vorlagen der IDE mit Atlas-Platzhaltern:** Skript-Engine `atlas` füllt Issue, Klasse unter Test, Namen nach der Namensregel, Unit, Methode, Datum und Benutzer; mitgeliefert `atodo`, `atest`, `afield`
- **Reiter „Atlas“ unter dem Editor:** Steckbrief der Unit mit Befunden, längsten und komplexesten Methoden, Tests, Abhängigkeiten und Doku; Doppelklick springt in den Code
- **Generieren-Menü** (Alt+Einfg) und Bearbeitungshilfen: umschließen, Zeilen verschieben, Kommentare umschalten, var-Blöcke aufräumen
- **Formatierer** (Strg+Umschalt+Alt+L), auch ohne IDE
- **Mehrere Einfügemarken** *(experimentell)*: Alt+Klick, Strg+D und Alt+Ziehen über Zeilen setzen Marken, ein Rahmen über gleich aufgebaute Zeilen markiert in jeder Zeile dasselbe Stück; Strg+Alt+N nummeriert sie durch
- **Mausrad und Rückgängig:** Umschalt+Mausrad scrollt waagerecht, das Mausrad erweitert eine Markierung beim Ziehen, und auf Wunsch nimmt Strg+Z nur Textänderungen zurück, statt erst zu alten Cursorstellen zu springen (`editor.shiftWheelHScroll`, `editor.selectWhileWheel`, `editor.undoSingleStep`)
- **Klassenvervollständigung:** `{ TKunde }` über den Rümpfen (oder Trennlinie, Doku-Satz, Region), Konstruktor und Destruktor zuerst, dann Get/Set-Paare; neue Rümpfe mit `inherited` und `Result := FName` vorbefüllt; genau eine Leerzeile zwischen angelegten oder geordneten Rümpfen (`classCompletion.blankLines`)
- **Einrückung beim Tippen:** Nach Enter steht die Schreibmarke an der richtigen Stelle der Blockstruktur, `end`, `until`, `finally` und `else` rücken auf ihr Gegenstück, ein String wird beim Umbruch mit `' +` getrennt; das erste Strg+Z danach nimmt nur die Einrückung zurück
- **Einfügen als Delphi-Typen:** JSON aus der Zwischenablage wird zu Records oder Klassen mit passenden Feldtypen, eine Tabelle aus Excel, CSV oder Markdown zu Record und Array-Konstante (Strg+Umschalt+Alt+V)
- **Gelernte Vorschläge:** Nach `X := TFoo.Create;` oder `L.BeginUpdate;` und Enter schlägt Atlas als grauen Schattentext vor, was im eigenen Projekt meist folgt (`try … finally X.Free; end;`), ohne KI und ohne Netz; Tab übernimmt, Esc verwirft, Hausregeln des Teams in `atlas.json`
- **KI-Schattentext (zuschaltbar):** Passt kein gelernter Vorschlag, kann Atlas nach Enter einen KI-Anbieter fragen (zuerst die Anthropic-API; Modell, Kontextzeilen, ausgenommene Dateien und eine Tagesgrenze sind Einstellungen, Vorgabe aus). Vorschläge erscheinen erst, wenn der Server sie gegen den Index geprüft hat (keine neuen Syntaxfehler, nur bekannte Bezeichner); der Schlüssel bleibt im Anmeldespeicher von Windows
- **Lokale und firmeneigene KI-Modelle:** Die KI-Assistenten sprechen auch mit jedem OpenAI-kompatiblen Server (LM Studio, llama.cpp-Server, Ollama, Firmen-Gateways); Adresse, Modell und Zeitlimit sind Einstellungen, die Modellliste kommt vom Server, „Verbindung testen“ zeigt die Antwortzeit gegen die Tipppause; ein Schlüssel geht nur über https oder an den eigenen Rechner
- **Issues mit KI zusammenfassen:** „Zusammenfassen“ im Fenster „Atlas-Issue“ fragt den eingestellten KI-Anbieter nach Stand, offenen Fragen (mit wem) und nächstem Schritt, die betroffenen Units als Links in den Editor; nur auf Knopfdruck, mit Hinweis vor dem ersten Senden je Tracker-Verbindung, je Issue zwischengespeichert und als veraltet markiert, wenn sich das Issue ändert; „Als Kommentar übernehmen“ füllt nur das Kommentarfeld
- **KI-Anbieter mit Smart CodeInsight teilen (ab Delphi 12.2):** Einfache KI-Aufgaben (eine Frage, eine Antwort, z. B. ein Issue zusammenfassen) können einen schon in der IDE eingerichteten KI-Anbieter mitbenutzen (Tools › Optionen › Smart CodeInsight) statt eines zweiten Schlüssels, und Atlas kann seinen eigenen Anbieter dort als „Atlas (…)“ für Chat und Anweisungen der IDE anmelden, mit derselben Tagesgrenze; beides Vorgabe aus, nie im Kreis

### [Verstehen](docs/features/de/Verstehen.md)

![Atlas-Hover über einer Methode: Deklaration, XML-Doku, Parameter und Rückgabewert, mit Links zur Deklaration und zu den Verwendungen](docs/images/hover.png)
- **Hover** mit Deklaration, XMLDoc, Vererbung, Werten von Konstanten und Werten beim Debuggen; bei Mitgliedern generischer Typen mit eingesetzten, anklickbaren Typargumenten (`Add(const Value: TFinding)`, `hints.genericBindings`); über Ereignis-Eigenschaften die verdrahteten Handler aus Formular und Code, ein Klick springt zum Handler (`hints.eventBindings`); über Records, Klassen und Interfaces die von der Stelle aus sichtbaren Mitglieder als anklickbare Tabelle, geerbte mit deklarierendem Typ (`hints.typeMembers`); über Routinen die Exceptions, die sie auslösen können, auch über aufgerufene Routinen bis Tiefe 3, mit dem kürzesten Weg und anklickbarer Fundstelle (`hints.raises`); die aufgeklappten published-Mitglieder großer Komponenten scrollen mit dem Mausrad (`hover.membersMaxLines`, Vorgabe 15 Zeilen); Parameter und Rückgabe einer Routine stehen wie bei Help Insight immer untereinander unter der Deklaration, auch ohne XMLDoc (`hover.signatureParams`); über einem uses-Eintrag listet er die Typen der Unit nach Art gruppiert und anklickbar, die in der Datei benutzten zuerst (`hints.unitContents`); unter einem Befund klappt „Beispiel zeigen“ Beschreibung und Beispiel falsch/richtig aus dem Regelkatalog auf (`hover.ruleExamples`)
- **Typ des Ausdrucks** (Strg+Umschalt+T): Typ der Markierung mit Umwandlungen und gewählter Überladung; der Wert konstanter Ausdrücke dezimal, hexadezimal und binär (`69 · $45 · %0100_0101`, negative Werte im Zweierkomplement des Typs), auch für Gleitkomma, Text und Mengen; ein Klick kopiert eine Schreibweise, „Wert einsetzen“ ersetzt den Ausdruck, „Als Kommentar anhängen“ setzt `{ = 69 }` dahinter (`hints.expressionType.radix`)
- **Typhinweise, Code-Metriken und Rekursionsmarken** im Editor; inaktive `{$IFDEF}`-Zweige und ungenutzte uses-Einträge abgeblendet, uses-Einträge im interface, die nur die implementation braucht, in Hinweisfarbe (`editor.highlightMovableUses`)
- **Paarfarben und Blocklinien** nach Tiefe; lokale Routinen heben sich ab (eine Stufe tiefer oder eigene Farbe, auf Wunsch hinterlegt)
- **Architekturübersicht:** Teilsysteme, zentrale Units, Zyklen, Vergleich mit einem gespeicherten Stand
- **Code-Abfragen** wie `classes where inherits TForm and methods > 40`
- **Hotspots, Aufrufdiagramm, Unit-Beziehungen** und der Weg zwischen zwei Symbolen
- **Fenster „Atlas-Doku“** (`help.docBrowser`): die XMLDoc des Projekts als Baum Unit › Typ › Mitglied mit Abdeckung, Suche über Namen und Doku-Text, Verweise, Zurück/Vor, „Zur Quelle“, „Doku anlegen“ für Undokumentiertes, „Im Browser öffnen“ und „Mit Editor verknüpfen“ (`help.docBrowser.linkWithEditor`, `help.docBrowser.visibility`)

### [Navigieren](docs/features/de/Navigieren.md)
- **Gehe zu** Definition, Implementierung und Gegenstück; Navigationsverlauf (auch mit den Maustasten Zurück/Vor)
- **Gegenstück neben dem Editor:** Eine Leiste rechts neben (oder unter) dem Editor zeigt zur Methode am Cursor dauerhaft ihr Gegenstück, in der Deklaration den Rumpf, im Rumpf die Deklaration samt XMLDoc, und folgt dem Cursor; Doppelklick springt hin (Befehlspalette, Ansicht › Atlas, `keys.counterpartView`)
- **Brotkrumenleiste, Editorleiste und Atlas-Statusleiste** über und unter dem Editor; die Brotkrumen zeigen in einer Klasse auch den Sichtbarkeitsabschnitt (`private`, `public` …) und den Unterblock (`const`, `type`, `class var`), im Menü des Abschnitts Mitgliederzahl, „Neue Zeile am Ende von …“ und „Abschnitt anlegen“, an jedem Glied ein Rechtsklick-Menü (Namen, mit Unit oder Signatur kopieren, Verwendungen suchen, Umbenennen, Komponente im Designer zeigen), bei Überladungen einen Zähler (`Laden (2/3)`) mit Menü aller Überladungen samt Parametern, an Methoden, die Interface-Methoden erfüllen, die Interface-Marke (`Speichern [IKunde]`) mit Sprung zur Deklaration im Interface, eine Kennzahlen-Karte beim Überfahren von Methoden und Typen (Zeilen, Komplexität, Tiefe, Parameter; über der Grenze gelb, Strg+I), im Methodenrumpf die Sichtbarkeitsmarke (`−`, `#`, `+`, `◆`) der Methode auf Unit-Ebene den Deklarationsblock (`type`, `const`, `var`, `resourcestring` …) den Bedingungszweig (`{$IFDEF …}`) die Region (`{$REGION}`) und auf Wunsch `try`/`except`/`finally` und den `case`-Zweig im Rumpf; „Zur uses-Klausel“ der Editorleiste wechselt zwischen interface- und implementation-uses
- **Aktivitätsleisten** (auf Wunsch, `ui.activityBar.enabled`): schmale Symbolleisten links und rechts am IDE-Hauptfenster zeigen oder verstecken Objektinspektor, Struktur, Projekte, Tool-Palette und Atlas-Prüfung mit einem Klick, markieren offene Fenster mit einem Akzentstrich und tragen Atlas-Server mit Statuspunkt und ein Zahnrad für Atlas- und IDE-Optionen; Suche, Ausführen und Debuggen, Tests, Lesezeichen, Gliederung, Issues und das KI-Protokoll kommen aus ihren Modulen dazu; Einträge in oder zwischen den Leisten ziehen, per Rechtsklick verschieben oder ausblenden, Fenster docken an der Seite ihrer Leiste an, im Modus „switch“ (Click Behavior) teilen sich die Fenster einer Seite einen Bereich, und „Weitere …“ sammelt, was nicht passt
- **Schnell öffnen** (Strg+P), Unitsuche (Strg+F12, zuletzt benutzte Units oben wie bei „Schnell öffnen“) und kompakte, bei schmalem Editor umbrechende Suchleiste (Optionen als Umschalter Aa, ab, Id, .*, Wert; ↑, ↓ und „3 von 17“ direkt am Suchfeld) mit Ersetzen über Dateien hinweg (eingegrenzt durch Dateimasken wie `*.pas, !Tests\*`, Schreibweise erhalten mit „AB“, Regex-Bausteine für Delphi am Schalter „.*“, alle Treffer als Mehrfachmarken mit Alt+Enter, Werte in allen Schreibweisen mit „Wert“: `$F0F0F0` findet auch `RGB(240, 240, 240)` und Konstanten); eine Frage mit „?“ in der Befehlspalette („?wo wird der Rabatt berechnet“) zeigt passende Routinen mit Grund im Ergebnisfenster (`search.meaning`); „Atlas-Suche: Herkunft einer Ausgabe …“ führt eingefügte Logzeilen oder Meldungen auf die Formatmuster zurück, die sie erzeugt haben (`search.output`); die Treffer in den Meldungen stehen nach Routine gruppiert (`search.resultsByRoutine`) und lassen sich als eigener Reiter festhalten und später neu suchen (`search.keptResults`); Treffer in Formulardateien nennen Komponente und Eigenschaft, Doppelklick zeigt sie im Designer (`search.formHitsInDesigner`)
- **Ergebnisfenster** für Referenzen, Aufrufer und Implementierungen, dazu Auswirkungen und Datenfluss
- **Lesezeichen, Notizen, Minimap und mitlaufender Kopf**; Treffer einer Suche über Dateien als abhakbare **Lesezeichengruppe** („3 von 12 erledigt“), Strg+Alt+N springt zur nächsten offenen Stelle (`bookmarks.groups.autoDone`); **Ortsstapel**: Stelle merken (Strg+Alt+Einfg) und nach dem Abtauchen gezielt zurückkehren (Strg+Alt+Pos1), mit Liste im Statusfeld (`navHistory.placeStack`); **Erinnerungen an Notizen** an einem Tag, nach dem Schließen eines Issues oder dem Mergen eines Branches, in der Benachrichtigungszentrale (`notes.reminders`); **Codevorschau** mit ±4 Zeilen beim Überfahren eines Lesezeichens oder einer Notiz im Fenster, in der Rinne oder der Spalte (`bookmarks.hoverPreview`); **Code-Rundgänge**: Stellen mit Erklärtext als `atlas-tours/<Name>.json` neben dem Projekt aufnehmen und mit einer Leiste im Editor Schritt für Schritt abspielen (`bookmarks.tours`)
- **Gliederung** als Fenster mit Filter: fehlende Methodenrümpfe direkt aus der Gliederung anlegen, einzeln oder alle eines Typs; Ordnung „Aufrufe“ zeigt je Klasse die Einstiege und darunter die gerufenen Methoden; auf Wunsch die geerbten Mitglieder je Vorfahr, abstrakte, die noch niemand überschreibt, rot mit „Überschreiben“; mehrere Mitglieder einer Klasse wählen und gemeinsam verschieben, als Interface oder Basisklasse herauslösen oder sicher löschen; ein Mitglied ziehen (oder Strg+Alt+↑/↓) ordnet es um, der Rumpf folgt (`outline.dragMembers`); dieselbe Gliederung mit Befundzahlen je Routine füllt auf Wunsch auch die Strukturansicht der IDE, wenn sie leer bleibt oder immer (`outline.structureView`)
- **Regionen:** alle `{$REGION}`-Blöcke beim Öffnen einer Datei oder auf Befehl zu- bzw. aufklappen
- **Große Blöcke einklappen:** `if`/`else`-Zweige, Schleifen, `try`-, `repeat`- und `case`-Blöcke ab 15 Zeilen (`editor.blockFolds.minLines`) über vorübergehende Regionsmarken in denselben Zeilen einklappen; vor dem Speichern entfernt

### [Code-Analyse](docs/features/de/Code-Analyse.md)

![Fenster Atlas Findings nach Regel gruppiert: leerer except-Block, CurrToStr ohne TFormatSettings, lokales Objekt nicht freigegeben, fehlendes begin … end](docs/images/findings.png)
- **390 Prüfregeln** schon beim Tippen: 255 Fehler, 124 Code-Smells, 11 Sicherheitsregeln; Befunde folgen ihrer Zeile beim Bearbeiten sofort, schon bevor der Server antwortet (`editor.trackLines`)
- **„Compiler vorab“:** Fehler und Warnungen von dcc vor dem Build, mit Schnellkorrekturen; Units sucht Atlas wie dcc, samt Namespaces und Unit-Aliasen (`WinTypes`, `WinProcs`)
- **Fenster „Atlas-Prüfung“** für Datei, Projekt oder Gruppe, mit Sammelkorrekturen; bei offener Gruppe bietet die Bereichsliste auch jedes Projekt der Gruppe einzeln an; auf Wunsch stehen die Fehler der IDE (Error Insight) daneben, mit Spalte und Filter „Quelle“ (`problems.ideErrors`); per Rechtsklick „Leiste anpassen“ lassen sich Knöpfe, Auswahllisten, Filter und Statuszeile einzeln ausblenden (`problems.window.hiddenControls`)
- **Leisten anpassen** in den Atlas-Andockfenstern: Rechtsklick auf eine Leiste (oder im Kontextmenü der Liste) „Leiste anpassen“ blendet Knöpfe, Auswahllisten, Filter, Suchfeld und Status- oder Tastenzeile einzeln aus; ausgeblendete Filter filtern nicht (`ui.windowBars.hiddenControls`)
- **Befunde als Auftrag für einen KI-Assistenten:** „Als Auftrag für KI-Assistenten kopieren“ im Fenster „Atlas-Prüfung“ (auch mehrere Befunde, je Datei gruppiert) und im Editor legt Regel, Meldung, Codeausschnitt, Erklärung und das MCP-Werkzeug zum Nachprüfen in die Zwischenablage
- **Weitere Stellen eines Befunds:** `use-after-free` zeigt jede Freigabe auf dem Weg, `deref-before-nil-check` die spätere nil-Prüfung, `duplicate-declaration` die erste Deklaration, `hides-virtual` die verdeckte Methode des Vorfahren (auch in einer anderen Unit) und `declared-not-implemented` die Stelle des fehlenden Rumpfs: im Fenster „Atlas-Prüfung“ als aufklappbare Unterzeilen, die per Klick springen (Pfeil, Leertaste, → und ←), am Zeilenende als „→ Zeile n“, wenn es genau eine Stelle in derselben Datei ist, in `--check` als `related` (JSON) und `relatedLocations` (SARIF)
- **Compilermeldungen erklärt:** Der Hover zeigt unter einer Meldung von dcc oder der IDE wie E2003 oder W1035 die typische Ursache, dazu die Links „Erklären“ (Dialog mit falschem und richtigem Beispiel) und „DocWiki“; rund 40 Meldungen auf Deutsch und Englisch, auch ohne dcc (`hover.explainMessages`)
- **Threads, Lecks und Konstruktoren:** Regeln finden Ausnahmen, die einen Thread still beenden, weil `TThread.Execute` sie nicht fängt (`thread-execute-without-except`), und Objekte, die lecken, wenn das zweite von mehreren `Create` vor einem gemeinsamen `try … finally` scheitert (`multiple-create-in-try`, mit sicherer Korrektur), und Warteschleifen, die ein Feld mit `Sleep` abfragen, statt auf ein Ereignis zu warten (`sleep-polling-loop`), und Konstruktoren, die eine virtuelle Methode aufrufen, deren Überschreibung im Nachfahren ein Feld liest, das erst nach `inherited` gesetzt wird (`virtual-call-in-constructor`, Nachfahren über den Index auch aus anderen Units)
- **IDE-Packages:** Regeln finden `Register`-Routinen von Packages, die Arbeit starten (Timer, Threads, Formulare, `Sleep`, auch über nur von dort aufgerufene Hilfsroutinen), statt nur anzumelden (`register-does-work`), öffentliche Methoden von Notifiern, Wizards und Tastaturbindungen, aus denen eine Ausnahme ohne Schutzroutine oder `try … except` die IDE erreicht (`ota-entry-without-guard`, Schutzroutinen einstellbar, mit Korrektur), und Threads, die mit `Queue` am eigenen Thread einreihen, ohne dass jemand die Einträge mit `RemoveQueuedEvents` entfernt (`queue-without-remove`, mit Korrektur)
- **Profile, Konfidenz, Baseline und Unterdrückungen** für gewachsene Projekte
- **Experimentelle Stilregeln mit wenig Fehlalarmen:** `hardcoded-string` übergeht Protokoll-, Prüf- und Vergleichsaufrufe, Datumsmasken und Markup; `magic-number` übergeht die DPI-Basis 96, volle Bitmasken, Zeiteinheiten und Punktlisten; `naming-prefix` lässt Ereignis-Handlern, die der Code zuweist, ihre Parameternamen; `public-field` übergeht Hilfsklassen unter `private type`
- **Typen aus installierten Packages:** Die IDE meldet Atlas die Typen ihrer Packages (auch ohne .pas). „Typ ist nicht deklariert“ schweigt für sie, die Schnellkorrektur schlägt ihre Unit vor, die Vervollständigung bietet sie mit `uses`-Eintrag an
- **Mitglieder der Typen aus installierten Packages:** Für Units ohne Quelltext fragt Atlas die IDE nach den Mitgliedern, die sie über die RTTI kennt (Properties, Methoden mit Parametertypen, Felder, Interfaces, Aufzählungswerte). Hover, Vervollständigung nach `.`, Parameterhilfe und Aufzählungswerte für Parameter funktionieren dann auch für diese Typen, ohne „Gehe zu Deklaration“.
- **Lücken im Index sichtbar (`index.coverage`):** Fehlt eine Unit aus einer `uses`-Liste im Index (nicht auf den Suchpfaden, nur als `.dcu`, ausgeschlossen, Parserfehler), nennt das Statusfeld „Index: 3 Units fehlen“ mit Grund und den Regeln, die dort schweigen oder nur teilweise prüfen; `get_index_coverage` und `--index-coverage` liefern dieselbe Liste für KI-Assistenten und CI
- **Linter für CI** mit Ausgabe als Text, JSON oder SARIF. Alle Regeln: [docs/Regeln.md](docs/Regeln.md)

### [Umbauen und Code-Aktionen](docs/features/de/Umbauen.md)

![Alt+Enter auf dem unbekannten Bezeichner VipDiscount: lokale Variable oder Konstante mit passendem Typ anlegen, Befund unterdrücken, an einen KI-Assistenten geben oder einen Testfall anlegen](docs/images/code-actions.png)

![Umbenennen von „Revenue“ in „TotalRevenue“: Vorschau aller 5 Stellen in 4 Dateien einschließlich der Testunit, vorher und nachher](docs/images/refactoring.png)
- **Umbenennen** projektweit samt Formularen, **Signatur ändern**, **Typ ändern** über den Datenfluss, **sicheres Löschen**
- **Methode extrahieren, Variable einführen, `if` ⇄ `case`** und viele weitere Umwandlungen; *Methode extrahieren* ersetzt auf Wunsch auch gleiche Stellen der Unit, jede in der Vorschau abwählbar; **out-Parameter ⇄ Rückgabewert** samt aller Aufrufer
- **Klassenaktionen:** Interface implementieren, Interface, Basisklasse oder eigene Klasse herauslösen, Properties erzeugen, Sichtbarkeit eines Mitglieds anheben
- **Unit aufteilen:** eine zu große Unit nach Zusammenhang in mehrere Units zerlegen; der Dialog schlägt Gruppen vor, warnt vor Zyklen, lässt Deklarationen verschieben und trägt die neuen Units samt uses der Verwender ein
- **uses:** fehlende Units ergänzen, sortieren (mit `/sortuses` nach Herkunft gegliedert: System, Delphi-Komponenten, VCL/FMX, Bibliothek, Packages der Projektgruppe, Projekt; wahlweise auch beim Formatieren der ganzen Datei, `format.sortUses`), ungenutzte entfernen; eine Unit gilt nur als benutzt, wenn ein Name wirklich zu ihr aufgelöst wird, so wie dcc entscheidet (Mitglieder ihrer Klassen und später verdeckte Namen zählen nicht, Aufzählungswerte, Helper, Attribute und inline-Rümpfe schon)
- **Schnellkorrekturen** für viele Regeln (Alt+Enter) und **Atlas-Änderungen rückgängig** über Dateien hinweg

### [Formulare](docs/features/de/Formulare.md)

![Formulardesigner mit Atlas: Tab-Reihenfolge als Nummern je Container mit dem Menü zur Tab-Reihenfolge, das Fenster Atlas Structure und die Event map mit den Handlern je Komponente](docs/images/designer.png)
- **Designer-Ansichten** mit eigenen Knöpfen in der Designer-Leiste: Abstände messen beim Ziehen und mit Alt, Formulargröße ausprobieren, Skalierung und lange Texte prüfen, sprechende Namen vorschlagen, Fenster „Atlas-Struktur“ mit Verknüpfungen der Komponenten, Datenbindung der Auswahl als Brotkrumenleiste unter dem Designer, Auswahl in einen Frame auslagern, Ereignis-Karte, Rückgängig mit Strg+Z und Schrittliste (experimentell); eigenes Desktop-Layout beim Wechsel in den Designer; Umschaltknöpfe behalten ihren Zustand über IDE-Neustarts
- **Ungespeicherter Stand des Designers** zählt für Referenzen, Umbenennen und Prüfungen
- **Tab-Reihenfolge** in der Designer-Leiste: Marken mit Rücksprüngen, Lücken und Doppelten, verschachtelte Container in Farben, per Klick neu vergeben, nach Lesereihenfolge sortieren
- **Prüfungen zwischen Formular und Code** und Property-Regeln für Formulardateien
- **Binäre Formulare** in Textformulare umwandeln
- **Im Designer zeigen** (Umschalt+F12): vom Feld oder Handler im Code zur Komponente im Designer
- **Komponenten suchen** im Designer unscharf (`bspei` findet `btnSpeichern`), auch in Frames; Enter macht verdeckte Registerseiten sichtbar, Strg+Enter ergänzt die Auswahl
- **Verwendungen im Code** aus dem Designer (Umschalt+Alt+F7): echte Zugriffe auf die markierte Komponente je Unit und Methode, eingeordnet als liest, schreibt, übergibt oder Ereignis, dazu ein Zähler im Statusfeld
- **Eigenschaften suchen** in Formular, Projekt oder Projektgruppe (`Font.Name = 'Tahoma'`, `Visible = False`, `Klasse = TDBGrid`), geerbte Werte markiert
- **Designer-Werkzeuge** in der Designer-Leiste: gleiche Komponenten auswählen (Klasse, Elternelement, Eigenschaftswert, Handler), benannte Auswahlsätze je Formular mit Strg+Umschalt+1…9, Alt+Pfeil zum benachbarten Steuerelement, Menü „Anordnen“ (Breite nach Text, Knopfleiste, in Reihe duplizieren, Platz einfügen und entfernen, an Inhalt anpassen, fast bündige Kanten, Standardgrößen je Klasse, Ebenen schrittweise ordnen, Format-Pinsel, Anchors vorschlagen, alle Texte des Formulars als Tabelle, Label und Feld als Paar, als Formularraster anordnen, in Container einpacken und auflösen, in einen vorhandenen Container verschieben (auch per Ziehen in „Atlas-Struktur“), Schriften und Farben vereinheitlichen, Gruppen ohne Container), Beschriftungen mit F2 oder langsamem Doppelklick direkt bearbeiten, Abstandsgriffe für eine Reihe oder Spalte, gemeinsame Größengriffe, Schnellleiste für eine Mehrfachauswahl, Lupe

### [Bauen, Testen, Debuggen](docs/features/de/Bauen-Testen-Debuggen.md)

![Fenster Atlas Tests: DUnitX-Tests als Baum mit bestandenen und fehlgeschlagenen Tests, Testfällen je Parametersatz und der Fehlermeldung des gewählten Tests](docs/images/tests.png)

![Debuggen mit Atlas: Werte neben dem Code am Haltepunkt, Debug-Hover mit den Record-Feldern, Fenster Atlas Call Stack, Variables, Evaluate und Exceptions](docs/images/debugger.png)
- **Schranke für Hinweise und Warnungen**, Schnellkorrekturen für Compilermeldungen, Wächter für den Release-Build
- **Strenge der Prüfung je Branch:** `main` und Release-Branches brechen den Compile bei Fehlern ab, Feature-Branches melden nur oder prüfen gar nicht; im Team einheitlich in der `atlas.json` des Projekts (`build.gateByBranch`)
- **Laufendes Programm vor dem Build beenden** statt F2039 am Ende des Builds
- **Projektoptionen vergleichen:** *Atlas › Build › Projektoptionen vergleichen …* stellt die Optionen aller Konfigurationen und Plattformen nebeneinander (eine Zeile je Option, eine Spalte je Konfiguration und Plattform, der wirksame Wert in der Zelle, die Herkunft im Hover), markiert Abweichungen, bietet „nur Abweichungen“ und eine Suche und vergleicht zwei Projekte der Projektgruppe in derselben Tabelle; nur lesend, Ändern bleibt in den Projektoptionen der IDE
- **Projektänderungen anzeigen:** *Atlas › Build › Projektänderungen anzeigen …* listet in Klartext, was sich seit dem letzten Commit (Git oder SVN; ohne Versionsverwaltung seit dem Öffnen des Projekts) an der Projektdatei geändert hat: „Bedingtes Symbol `TRACE` entfernt (Release, alle Plattformen)“, „Unit `Orders.pas` ins Projekt aufgenommen“, „Versionsinfo Build: `41` → `42` (alle Konfigurationen und Plattformen)“; gleiche Einstellungen stehen mit ihrem Geltungsbereich in einer Zeile, was nur die Reihenfolge oder den Leerraum ändert, bleibt weg und wird gezählt; „Rückgängig“ nimmt eine Änderung in den Projektoptionen der IDE zurück (erst mit dem Speichern des Projekts gesichert)
- **Ohne Kommandozeilen-Compiler** (Starter, Community): Atlas erkennt das beim Start, sagt es einmal, und Projektaufgaben mit dcc oder MSBuild nennen den Grund, statt zu scheitern (`diagnostics.editionCheck`)
- **Projektaufgaben für die ganze Projektgruppe:** Aufgaben (`tasks`) aus der `atlas.json` neben der `.groupproj` stehen für jedes Projekt der Gruppe bereit, neben denen des Projekts und der globalen Datei (bei gleichem Namen Projekt vor Gruppe vor global); die Palette „Aufgabe ausführen …“ zeigt die Herkunft je Aufgabe
- **DUnitX-Tests** aus dem Editor, auch **nur die von einer Änderung betroffenen**; geänderte Tests zeigen ihr altes Ergebnis als **veraltet**, Methoden zeigen, **welche Tests sie prüfen** („3 Tests · bestanden“), Fehlschläge stehen am **fehlgeschlagenen Assert** mit „erwartet 4, erhalten 3“ und lassen sich **nebeneinander vergleichen** (JSON/XML eingerückt; die Statusleiste zeigt den **Teststand** („Tests 41/42“ mit Ampel, Klick führt die fehlgeschlagenen erneut aus); **Vergleichsdateien** mit der Hilfs-Unit `Atlas.Testing.Approval`, mit einem Klick übernommen und per Befehl aufgeräumt, „Vergleichen“ direkt im Hover, an der Testmarke und auf der Willkommensseite); die Hilfs-Unit `Atlas.Testing.Wait` (`TWait.ForCondition`) wartet auf eine Bedingung statt mit festem `Sleep` (Regel `dunitx-fixed-sleep`); Prüfregeln finden `[TestCase]`-Werte, die nicht zur Methode passen, Testklassen, die nie registriert werden oder deren Unit in keinem Testprojekt steht, Prüfungen, die die Werte verschweigen oder erwartet und erhalten vertauschen, Felder, die Setup erzeugt und TearDown nicht freigibt, Testprogramme ohne **Leckmonitor** und falsch gesetzte Attribute (`[Ignore]` ohne Begründung, leere `[Category]`, Fixtures ohne Test, doppelte); jede Testmarke zeigt die **Dauer**, **langsame Tests** werden gelb, Tests mit **Speicherleck** ebenfalls (Lecks am Programmende nennt die Meldungsansicht nach dem Lauf); das Fenster **Atlas-Tests** zeigt alle Tests des Testprojekts mit Stand, Filtern und Mehrfachauswahl zum Ausführen oder Debuggen, **öffnet sich von selbst, wenn Tests fehlschlagen**, und zeigt das **Protokoll je Test** (Log- und Konsolenausgabe genau dieses Tests, Dateiverweise anklickbar; Hilfs-Unit `Atlas.Testing.Log`), dazu **Testlisten** als Reiter (fest oder mit Regeln wie „Kategorie ist nicht Benchmark“, im Projekt fürs Team oder nur für mich, per Palette oder Taste ausführen); **wackelnde Tests** (bei unverändertem Rumpf grün, rot, wieder grün) bekommen eine gelbe Marke „wackelt (3 von 10 rot)“ und einen eigenen Filter mit dem Verlauf der letzten Läufe; **`[TestCase]`-Fälle als Tabelle** bearbeiten (Zeilen hinzufügen, löschen, verschieben, Prüfung beim Tippen, letzter Lauf je Fall, einen Fall ausführen oder debuggen); auf Wunsch laufen die betroffenen Tests **bei jedem Speichern im Hintergrund**; **Testabdeckung** aus DelphiCodeCoverage als Balken in der Rinne; ein experimenteller **Mutationslauf** verändert eine Methode oder Unit an kleinen Stellen und zeigt in der Rinne, ob die Tests jede Veränderung bemerken
- **Tests mehrfach oder in zufälliger Reihenfolge ausführen:** den Test am Cursor N-mal starten („20× ausgeführt · 18 bestanden, 2 rot“ an der Marke) oder die Tests einer Klasse einzeln in zufälliger Reihenfolge mit wiederholbarem Startwert, um wackelnde Tests und versteckte Abhängigkeiten zwischen Tests zu finden; auch aus dem Fenster **Atlas-Tests**, abbrechbar
- **Fenster „Atlas-Tests“** (*Ansicht › Atlas*): alle Tests des Testprojekts als Baum mit Stand, Dauer, Filtern und Mehrfachauswahl, eigene **Testlisten** als Reiter und das **Protokoll je Test** (`Log`, `Status`, `WriteLn`); bei roten Läufen öffnet es sich von selbst
- **Zeitgrenze je Test:** Ein Test, der hängt, hält den Lauf nicht mehr zehn Minuten fest: Nach `tests.testTimeoutSec` (Vorgabe 60 s) beendet Atlas die Testanwendung, behält die Ergebnisse aller vorher fertigen Tests und zeigt den Hänger im Fenster „Atlas-Tests“ als „hängt“; im Kontextmenü führt *Rest ohne den hängenden Test* alle anderen aus, *Hängenden Test mit Debugger* hält ihn nach der Grenze im Debugger an (braucht den Atlas-Logger im Testprojekt)
- **Lecks je Test:** Mit dem Leckmonitor von DUnitX steht ein Test, der Speicher nicht freigibt, gelb an seiner Marke und mit der Byte-Zahl in *Atlas-Probleme*; **ungetestete Methoden:** an der unit-Zeile „7 von 12 Methoden getestet“, ein Klick listet die übrigen
- **Testabdeckung** aus einem Bericht von DelphiCodeCoverage als Balken in der Rinne (grün durchlaufen, rot nicht), dazu die **Zweigabdeckung** (welche Seite von `if`, `case` und `while` nie lief, aus dem Zeilenbericht abgeleitet); *(experimentell)* **Mutationslauf**, der prüft, ob die Tests kleine Änderungen am Code bemerken
- **Schnellbefehle für Tests:** `/mock`, `/testcase`, `/dump` und `/assert` legen Mock-Klassen, Testfälle, Variablenausgaben und Asserts passend zum Typ an
- **Testfall aus der Unit anlegen:** Code-Aktion an einer Methode trägt einen Entwurf mit Aufruf und Platzhalter-Prüfungen in die Testunit ein und legt sie bei Bedarf an
- **Testunits wie das Hauptprojekt gliedern:** `testUnits.folder` = `Tests/{path}` legt die Testunit zu `Source/Core/Foo.pas` als `Tests/Core/Foo.Tests.pas` an (`testUnits.sourceRoot`, auch `{namespace}`)
- **Leckprüfung einrichten …** im Kontextmenü eines Projekts: zeigt, was für die Lecksuche fehlt (FastMM4/FastMM5 gefunden, erste Unit im uses, Meldung beim Beenden, Symbole und DLL der Konfiguration Debug), und richtet die gewählte Variante mit Vorschau ein, nur im Debug-Build (`tests.leakSetup`)
- **Test aus dem Debug-Halt:** „Test daraus anlegen …“ in der Exception-Leiste macht aus den Werten des Halts einen DUnitX-Test, der funktionieren oder die Exception werfen soll
- **Debuggen:** Werte im Hover und im Editor, Visualisierer, Auswertungsfenster, Fenster „Variablen“ (Autos, Lokal, Überwachung auch je Klasse oder Unit, Suche auch in Unterelementen), gezieltes Hineinspringen, Aufrufstapel mit benannten Parameterwerten, Suche und Vergleich mit dem letzten Halt; Laufzeit seit dem letzten Halt am Zeilenende; **Objekte markieren** mit einem Etikett, das überall erscheint, wo dasselbe Objekt wieder auftaucht; Rückgabewerte nach F8 und Umschalt+F8 *(experimentell)*; **parallel auswerten**: Ausdrücke in allen Threads auf einmal
- **Befunde weichen beim Debuggen:** Solange ein Programm im Debugger läuft, blendet Atlas Wellenlinien, Fehlertext am Zeilenende und Befunde im Hover aus, damit Debug-Werte und Tooltips der IDE frei bleiben; Fenster „Atlas-Prüfung“ und Zähler bleiben (`problems.hideWhileDebugging`, Vorgabe an)
- **Haltepunkte:** eigenes Fenster „Haltepunkte“ mit Suche, Etiketten und Trefferzahlen; Haltepunkte auf Methoden nach Muster, nur für ein Objekt, **Anhalten, wenn sich ein Feld ändert**, Regeln (abhängig, Trefferbedingung, Thread, **nur bei Aufruf aus einer bestimmten Methode**), benannte Sätze, Prüfung vor dem Start; sie wandern mit dem Code, „bis hier ausführen“ per Klick in den Rand; Ausführungspfeil ziehen setzt die nächste Anweisung *(experimentell)*
- **Anhalten bei Datenzugriff:** hält, wenn das Programm SQL ausführt oder eine HTTP-Anfrage stellt, auf Wunsch nur bei passendem Muster (`*FROM Kunden*`, `POST */api/auftrag*`); FireDAC, dbExpress, ADO, Zeos, `THTTPClient`, `TNetHTTPClient`, `TRESTRequest`, `TIdHTTP` und eigene Klassen; die Leiste zeigt SQL mit Parametern bzw. Methode und URL, „Nur protokollieren“ schreibt stattdessen in die Meldungen (`debug.dataBreaks`)
- **„Warum bin ich hier?“ und Bedingungen vorausschauen:** Beim Halt stehen an den umgebenden `if`, `while` und `case` die Werte ihrer Bedingungen, an den kommenden die vorhergesagten Ergebnisse; übersprungene Zweige sind blass
- **Werte im Debug-Hover** aufklappen (geänderte Werte hinterlegt, alter Wert dahinter), direkt **ändern** (F2) und **anheften**
- **Ausgabe von Konsolenprogrammen andocken** (experimentell, `debug.captureConsole`): stdout und stderr im Fenster „Atlas: Konsolenausgabe“ mit Eingabefeld und anklickbaren Fundstellen, auch mit Debugger und Haltepunkten ab der ersten Zeile
- **Neu starten** mit Strg+Umschalt+F2 (beenden, bei Änderungen bauen, starten, zurück an die Stelle), **erneut an einen Prozess anhängen** (Umschalt+Alt+P) und **mehrere Programme gemeinsam debuggen** (Startverbünde `launchGroups` in `.atlas`)
- **Exceptions:** Verlauf, Exception-Leiste, anhalten oder weiterlaufen nach Meldungstext, Regeln nach Klasse und Ort (auch fürs Team in `.atlas`), „nur mein Code“, Zugriffsverletzungen erklärt, Modul der Fehleradresse (Programm, RTL/VCL, Windows, Fremd-DLL), bekannte Fehler aus dem Issue-Tracker mit Öffnen, Kommentar und neuem Issue
- **Threads:** Was wartet worauf? (Wartepunkt jedes Threads, Muster von Verklemmungen wie `WaitFor` gegen `Synchronize`), parallele Aufrufstapel aller Threads als Baum, andere Threads im Rand (markieren, experimentell: einfrieren), experimentell: woher eine mit `TThread.Queue`, `Synchronize` oder `TTask.Run` eingereihte Methode kam
- **Ereignisprotokoll beim Debuggen:** Ausgaben, Module und Threads mit Filter (auch regulärer Ausdruck), Farben nach Muster und Sprung zu `Datei.pas(123)`
- **Profiler** (experimentell): „Mit Profil ausführen“ oder „Profil starten/beenden“ im Debugger nimmt in festem Abstand die Aufrufstapel aller Threads, ohne das Programm anzuhalten; das Fenster „Atlas: Profil“ zeigt die teuersten Methoden mit Eigen- und Gesamtanteil und heißester Zeile, auf Wunsch nur eigenen Code und den Vergleich mit dem vorigen Lauf
- **Logpunkte:** Haltepunkte, die nicht anhalten, sondern Text mit Platzhaltern wie `x={x}, Summe {Summe:0.00}` ins Ereignisprotokoll schreiben (Umschalt+F5, Raute in der Rinne)
- **Leck- und Absturzberichte:** FastMM-Log, madExcept-, EurekaLog- oder JclDebug-Bericht einfügen; der Stapel steht anklickbar in der Meldungsansicht, die Erzeugungs- bzw. Absturzstelle als Diagnose im Editor, Adressen ohne Debug-Informationen löst die Map-Datei auf
- **Wer gibt das frei?** Hinter jedem `T.Create(…)` steht auf Wunsch, wer das Objekt freigibt: grün „frei in Destroy, Z. 48“, „frei in finally“, „Owner Self“, „gehört FListe“ oder „Referenzzählung“, gelb „weitergegeben an Registry.Add“, „an Aufrufer zurückgegeben“, „frei in Weg“, „übernommen von THalter.Create“ oder „nur geliehen an StrBreakApart“ (was eine Routine einer anderen Unit mit dem Objekt macht, liest Atlas aus dem Symbolindex), rot „nie freigegeben“, wo eine Leck-Regel meldet; Klick springt zur Freigabe, der Tooltip erklärt den Weg (`editor.ownershipHints`, Vorgabe aus)
- **Fenster „Kein Quelltext“:** Hält der Debugger in Code ohne Quelltext, nennt ein kleines Fenster Routine, Modul, Grund (Debug-DCUs aus, `{$D-}`, nur DCU, nicht im Suchpfad, Systemcode) und Auswege
- **Fenster „Atlas-Lecks“:** Meldet das Programm am Ende Lecks (Meldungsfenster von `ReportMemoryLeaksOnShutdown` oder FastMM-Protokoll), zeigt Atlas sie je Name mit Vergleich zum letzten Lauf (neu, mehr geworden, bekannt) und darunter die Stellen: mit Aufrufstapeln die Erzeugungsstelle, sonst Kandidaten des Servers mit Bewertung; Enter springt hin (`debug.leakReport`)
- **Debug-Notiz:** „Debug-Zustand festhalten“ hält den angehaltenen Zustand als Markdown fest (Stelle, Aufrufstapel, lokale Variablen, Überwachte Ausdrücke, Exception, letzte Ereignisse, Geheimnisse maskiert), in der Zwischenablage und auf Wunsch als Datei neben dem Projekt (`debug.note`, `debug.note.saveFile`)
- **Vom Debugger geöffnete Dateien schließen:** Units, die der Debugger beim Schrittweise-Ausführen geöffnet hat (`System.pas` …), schließt Atlas nach der Sitzung auf Nachfrage oder selbst, mit „Wieder öffnen“; geänderte Dateien und solche mit Haltepunkt oder Lesezeichen bleiben offen; auf Wunsch teilen sie sich einen Vorschau-Reiter (`debug.closeOpenedFiles`, `debug.previewTab`)
- **Logpunkt-Verlauf:** Logpunkte mit „Zahl aufzeichnen“ zeichnen ihre Werte als Linie über die Zeit im Fenster „Atlas: Logpunkt-Verlauf“, je Thread, Text-Werte als Lücke, mit Minimum, Maximum und letztem Wert, Klick springt ins Ereignisprotokoll, „CSV kopieren“ (`debug.logpoints.recordValues`, `debug.logpoints.recordLimit`)
- **Speicherverlauf beim Debuggen:** Das Fenster „Atlas: Speicher“ zeigt privaten Speicher, Arbeitssatz, Handles, GDI- und USER-Objekte des Programms über die Sitzung mit Marken bei jedem Halt; ein gezogener Bereich zeigt den Zuwachs, „CSV kopieren“ den Verlauf (`debug.memoryTimeline`). Experimentell zählt „Objekte zählen“ im angehaltenen Programm lebende Objekte je Klasse und vergleicht mit der vorigen Zählung, Zuwächse oben (`debug.memoryTimeline.objectCount`)

### [IDE-Komfort](docs/features/de/IDE-Komfort.md)

![Atlas-Willkommensseite: dort weiterarbeiten, wo man aufgehört hat, Projekte mit Bauzustand, letzte Testergebnisse mit den fehlgeschlagenen Tests, Serverzustand und Projektverlauf](docs/images/welcome.png)
- **Atlas-Willkommensseite** mit Projekten, Verlauf, Issues und Neuigkeiten; „Weiterarbeiten“ merkt sich den Arbeitsstand je Issue (Reiter „Issues“) und setzt ihn mit „Fortsetzen“ auf dem Branch des Issues fort
- **Issue-Tracker** (GitHub, YouTrack) und **Versionsverwaltung** (Git, SVN) in der IDE; „Meine Issues“ zeigt auf Wunsch ein festes oder alle Tracker-Projekte, mit Arbeitskopien je Tracker-Projekt; „Beginnen“ und „Beenden“ halten sich an die Zustandsmaschine von YouTrack und bieten nur die ab dem aktuellen Zustand erlaubten Übergänge an; wieder geöffnete Issues bekommen eine Marke mit Grund und „Weiterarbeiten auf <Branch>“; „Beenden“ bucht die erfasste Zeit, setzt Pflichtfelder (`issues.endFields`) und schreibt in der Reihenfolge der Workflow-Regeln (Zeit, Felder, Kommentar, Übergang), mit Schrittanzeige und Fortsetzen nach einer Ablehnung; das Statusfeld zeigt den Zustand des aktuellen Issues („ATL-2052 · In Bearbeitung · 1:25“) und bietet per Klick die erlaubten Übergänge, „Mit Kommentar …“ und „Beenden …“, die Befehlspalette dieselben Übergänge (`issues.statusState`); steht das Issue in keinem laufenden Sprint des Boards, fragt „Beginnen“, ob es aufgenommen werden soll (`issues.sprintOnStart`: fragen, immer, nie); „Prüfen …“ checkt den Branch eines Issues im Prüfzustand aus, baut, führt die betroffenen Tests aus und verifiziert oder gibt zurück, danach geht es zurück auf den eigenen Branch; bei GitHub fragt „Beenden“ nach dem Abschluss (erledigt, nicht geplant, Duplikat von #n oder offen lassen) und schließt mit diesem Grund; bei „nicht geplant“ und „Duplikat“ bietet Atlas keine Zeitbuchung an und vergisst den Arbeitsstand des Issues; liegt ein GitHub-Issue in einem Projekt, setzen „Beginnen“ und „Beenden“ dort das Feld „Status“ statt eines Labels (`issues.github.stateTarget`), auf Wunsch nach Aufnahme ins eingestellte Projekt (`issues.github.project`, `issues.github.addToProject`), und melden „#2122: Status im Projekt „Atlas 2.1“ Todo → In Progress“; mit `issues.github.linkBranch` legt „Beginnen“ den Branch auf GitHub an, verknüpft ihn mit dem Issue (Bereich „Development“) und checkt ihn mit Upstream aus, der Reiter „Entwicklung“ kennzeichnet verknüpfte Branches auch mit abweichendem Namen; bei GitHub pusht „Beenden“ auf Wunsch den Branch und legt einen Pull Request an („Closes #n“, Ziel `issues.github.prBase` oder der Standard-Branch, Text aus `issues.github.prBody`, Labels und Meilenstein des Issues, ein Prüfer, Entwurf) bzw. nennt den schon offenen; mit ungesicherten Änderungen oder einem `origin` auf einen Fork wird nichts gepusht (`issues.github.createPr`)
- **„Issue anlegen …“** mit GitHub-Issue-Formularen: Die Vorlagen aus `.github/ISSUE_TEMPLATE` (aus der Arbeitskopie, sonst aus dem Repository) stehen als Klappliste „Vorlage“ mit ihren Feldern (Text, mehrzeilig, Auswahl, Kontrollkästchen, Hinweise) im Dialog, Pflichtfelder werden vor dem Senden geprüft, und die Beschreibung sieht aus wie aus dem Formular von GitHub; Präfix, Labels, Zuständige, Issue-Typ und Projekte der Vorlage werden übernommen, Version, IDE, Code und Fundstelle vorbelegt (`issues.github.templateFields`, `tracker.templateFields` in der `.atlas`); Meilenstein, Issue-Typ und Issue-Felder erscheinen nur, wenn das Repository sie hat; „Im Browser fortsetzen“ öffnet das Formular von GitHub mit den Werten (`issues.create.templates`)
- **Befehlspalette** (Strg+Umschalt+P), Benachrichtigungen, Serverfenster
- **Eigene Tasten für jeden Atlas-Befehl** im Fenster *Atlas – Tastenkürzel*: „Auch Befehle ohne Taste“ zeigt alle Befehle der Palette, „Zuweisen …“ (oder Doppelklick) nimmt die nächste Taste auf und nennt eine andere Belegung; „Methode suchen …“ hat ab Werk Strg+D (`keys.commands`)
- **Alle Atlas-Fenster unter *Ansicht › Atlas***, die Fenster des Debuggers und des Designers (*Atlas-Struktur*, *Ereignis-Karte*) in eigenen Untermenüs (`commands.viewMenu.windows`)
- **Kontextmenü *Atlas*** im Editor mit Untermenüs (Navigation, Bearbeiten, Suchen und analysieren, Befunde mit Zahl, Module) und rechtsbündigen Tastenkürzeln; zeigt nur, was passt (Debuggen beim Debuggen, Tests in Testunits, Designer mit Formular), Untermenüs einzeln abwählbar (`commands.editorContextMenu.*`)
- **Atlas-Assistenten unter *Datei › Neu › Weitere***: *DUnitX-Testunit zu Unit …*, *Unit nach Architekturrolle …* und *Eigene Prüfregel …* in der Galerie-Kategorie *Atlas* (`generate.galleryWizards`)
- **Untermenü *Atlas* in der Projektverwaltung**: *Mit Atlas prüfen* für Units, Ordner und Projekte (auch Mehrfachauswahl, ohne die Units zu öffnen), *Unit-Beziehungen*, *Abhängige Units (n)* und *Tests dieser Unit ausführen* (`commands.projectContextMenu`)
- **Robustheit:** Fehler erreichen nie die IDE, sicherer Start, nachspielbare Absturzfälle

### [Einstellungen](docs/features/de/Einstellungen.md)

![Atlas-Optionen in der IDE: eine Seite je Modul, Baum aller Einstellungen der Seite mit eigener Suche, Funktionen des Bereichs mit Schaltern und Links zu den Details](docs/images/settings.png)
- **Optionsseite als Baum**, jede Funktion mit eigenem Schalter
- **Einstellungen suchen** über dem Baum (Strg+F) und mit `@` in der Befehlspalette, auch nach Schlüssel, Synonym oder mit Tippfehler; Alt+Enter schaltet Schnellschalter direkt um
- **Modulschalter** für ganze Bereiche wie Debuggen, Tests oder Issue-Tracker; jedes Modul bringt seine Einstellungen selbst mit, ohne installiertes Modul fehlen sie
- **F1-Hilfe** zu Atlas: F1 auf einem Befund (Editor oder „Atlas-Prüfung“), einer Einstellung oder in einem Atlas-Fenster öffnet die passende Seite der Doku, online oder aus der lokalen Doku (`help.enabled`, `help.source`)
- **Exportieren, Importieren, Profile und Zurücksetzen**
- **Werte fürs Team** in `.atlas` und `atlas.json`
- **Sprache wie die IDE** (Deutsch oder Englisch), auch Issue-Tracker, Willkommensseite und Debugger; unveränderte Vorgabetexte wie Textbausteine wechseln mit; ebenso Meldungen, Statuszeilen, Hinweise der Vervollständigung, Code-Vorlagen, Hinweise zu Serverabstürzen und das Aufrufdiagramm; außerdem Hinweise zu ungültigen Projektaufgaben, die Antworten von IDE-Builds für Claude Code und die Fragen des pre-commit-Hooks für betroffene Tests; dazu Meldungen und Korrekturen aller Prüfregeln; und die Antworten des Servers: Meldungen, Codeaktionen, Hover, MCP-Antworten, Berichte und Architekturkarte sowie die Meldungen von `--check` und die Beschreibungen der MCP-Werkzeuge; ohne `language` in settings.json folgt der Server der Sprache, die die IDE tatsächlich zeigt (geladene Ressourcendateien, dann `Locales` in der Registry, dann Windows), `atlas.log` nennt die erkannte Sprache und ihre Quelle

### [Claude Code und MCP](docs/features/de/Claude-Code.md)
- **61 MCP-Werkzeuge** zum Lesen, Prüfen, Bauen, Testen, Umbenennen und Korrigieren von Delphi-Code
- **Refactorings über MCP:** `refactor` listet die Umbauten des Kontextmenüs an einer Stelle mit ihren Argumenten und führt sie mit Argumenten statt Rückfragen aus (Signatur ändern, Typ ändern, Interface, Basisklasse oder Klasse herauslösen, sicher löschen, Mitglied verschieben, Typ-Alias …), mit Vorschau aller Dateien und als ein Rückgängig-Schritt in der IDE
- **Grenzfälle als Testfälle:** `suggest_test_cases` liest sie aus den Bedingungen einer Routine ab (`>= 100` gibt 99, 100, 101; case-Marken, Textvergleiche, Längen) als Werte für `[TestCase]`; in der IDE zeigt „Grenzfälle vorschlagen …“ sie als Liste und schreibt die gewählten in die Testunit, mit eigenen Erwartungen oder „Heutiges Ergebnis übernehmen“ aus einem Lauf
- **Das begonnene Issue für KI-Assistenten:** Nach „Beginnen“ legt das Plugin das Issue samt Checkliste, Codeverweisen, Beschreibung und letzten Kommentaren neben das Commit-Präfix ins Git-Verzeichnis; `get_current_issue` liest es, ohne Tracker-Zugang und ohne Token. Hakt jemand im Tracker etwas ab, steht es nach der nächsten Auffrischung dort (`issues.shareWithAssistants`, Vorgabe an)
- **Compilermeldungen erklären:** `explain_compiler_message` nennt zu Meldungen wie E2010 die Ursache an der Stelle, die bekannte Delphi-Falle dahinter (z. B. zwei gleiche Methodenreferenztypen unter Delphi 12, `TMonitor` aus `Vcl.Forms`, `Exit([...])`), die Atlas-Regel, die sie schon beim Tippen meldet, und eine sichere Korrektur als Diff; `build_project` und `get_last_build` verweisen darauf
- **Letzter Testlauf ohne neuen Lauf:** `get_last_tests` liefert, was die IDE beim letzten Testlauf gesehen hat: rote Tests mit Datei:Zeile, erwartet und erhalten, Protokollauszug und Marken neu rot, wieder grün, wackelig, Leck und veraltet (`tests.lastRun`)
- **Umsetzungen finden:** `find_implementations` nennt zu einer Interface- oder virtuellen Methode alle Rümpfe mit Art (umgesetzt, überschrieben, abstrakt, Zuordnung, Delegation über `implements`), auf Wunsch mit Rumpf; „Gehe zu Implementierung“ im Editor findet jetzt auch Methodenzuordnungen und Delegation
- **Gibt es das schon?** `find_symbol` mit `signature` statt `name` sucht Routinen und Methoden nach Parameter- und Ergebnistypen: `fn(string, string): TArray<string>`, `*` für einen beliebigen Typ, `...` für weitere Parameter, `order: "any"` für beliebige Reihenfolge. Typen passen auch über Alias, Typparameter und Vorfahr (`TFileStream` auf `TStream`); genaue Treffer zuerst. Dasselbe als `signature matches 'fn(…)'` in `query_code` und mit `fn(` in der Symbolsuche des Servers und in „Datei und Symbol schnell öffnen“ (Strg+P, `quickOpen.signatureSearch`)
- **Wo steht dieser Wert noch?** `find_value` findet eine Zahl oder Farbe in allen Schreibweisen: `$00F0F0F0`, `$F0F0F0`, `15790320`, `RGB(240, 240, 240)`, eine Konstante mit diesem Wert (auch aus einer anderen Unit) und konstante Ausdrücke wie `10 * 60 * 1000` für `600000`; dazu `%1010`, `1_000`, `#13` und benannte Farben (`clRed`), auf Wunsch auch Systemfarben (`clBtnFace`). Kommentare und Strings zählen nicht, `$FFFFFFFB` und `-5` gelten als gleich
- **Woher kommt diese Meldung?** `find_output_source` führt eingefügte Ausgabe (Logzeile, Fehlermeldung, Text aus einem Bericht) auf die Stellen zurück, die sie erzeugt haben können: „Zeitgrenze von 600 s erreicht.“ findet `Format('Zeitgrenze von %d s erreicht.', …)` mit `%d = 600`. Formatmuster mit `%d`, `%s`, `%n`, `%.2f` und Index (`%1:s`), Verkettungen, resourcestrings und Texttabellen; ein englischer Text führt auf denselben Eintrag wie der deutsche. Mehrere Zeilen werden je einzeln gesucht
- **Wer setzt das Feld?** `find_references` gruppiert die Verwendungen eines Symbols nach Art des Zugriffs: schreibend (Zuweisung, Laufvariable, `Inc`/`Dec`, `write` einer Property), Adresse oder Übergabe an `var`/`out`, Aufrufe, lesend und Typverweise; `access: "write"` zeigt nur die schreibenden und zählt den Rest, `unit` grenzt die Units ein, `format: "json"` liefert die Art je Treffer. Die LSP-Antwort `textDocument/references` trägt sie als `atlasAccess`; in der IDE zeigt die Liste der Verwendungen sie hinter der Zeilennummer (`12 [schreibt]: …`) mit den Umschaltern „Lesen“, „Schreiben“ und „Aufrufe“ (`references.access`)
- **Anweisungen für KI-Assistenten:** `AtlasServer --write-instructions` schreibt Regelprofil, Grenzwerte, Benennung, verbotene Symbole, Fehler-Regeln, geschützte Dateien und Pflichtprüfungen aus `atlas.json` als markierten Abschnitt in `AGENTS.md` (oder die Dateien aus `assistants.instructions.file`); `--check-instructions` meldet in CI einen veralteten Abschnitt, in der IDE aktualisiert „Anweisungen für KI-Assistenten aktualisieren“ ihn und zeigt die Änderung
- **KI-Assistenten debuggen in der laufenden IDE:** `debug_start`, `debug_step`, `debug_state`, `debug_evaluate` u. a. starten ein Projekt oder einen einzelnen DUnitX-Test im Debugger, setzen Haltepunkte (Gruppe `Atlas-KI`, die eigenen bleiben unberührt), gehen Schritte und lesen Aufrufstapel, lokale Variablen und Werte; standardmäßig aus (`debug.mcp`), Aufrufe und Zuweisungen brauchen eine eigene Erlaubnis, eine Leiste im Editor zeigt, wer debuggt, mit „Pause für KI“ und „Übernehmen“. Das Projekt wählt der Assistent selbst: Es wird das aktive der Gruppe, ein nicht offenes Projekt öffnet die IDE nach Rückfrage (`mcp.openProjects`), und ein Test ohne `project` startet sein eigenes Testprojekt; Haltepunkte, die nicht greifen werden, kommen in der Antwort zurück statt in einem Dialog, der auf Sie wartet
- **Wo du in der IDE bist:** `get_ide_context` nennt KI-Assistenten die offene Datei mit Cursor und Methode, die Auswahl, das aktive Projekt mit Konfiguration und Plattform, den letzten Build und die Reiter; „diese Methode“ muss niemand mehr kopieren (`assistants.context`)
- **RAD Studio als verbundene IDE:** Kommandozeilen-Assistenten verbinden sich mit der laufenden IDE wie mit einem Editor mit eigener Erweiterung (WebSocket nur auf 127.0.0.1, Token je Sitzung): Sie sehen die Auswahl live, öffnen Dateien, lesen Befunde und zeigen Vorschläge als Vergleich zum Annehmen oder Ablehnen; Statusfeld „Assistent verbunden“ mit Trennen, „Auswahl an den Assistenten“ im Kontextmenü (`assistants.link`, Vorgabe aus)
- **Mehrere Abfragen auf einmal:** `batch` führt bis zu 10 lesende MCP-Werkzeuge in einem Aufruf aus, auf einem gemeinsamen Indexstand mit einem einzigen Dateiabgleich; ein Fehler betrifft nur seinen Abschnitt
- **Doku von Atlas durchsuchen:** `search_atlas_docs` beantwortet Fragen wie „Wie schalte ich die Brotkrumen ab?“ oder „Was macht `method-order`?“ aus dem eingebetteten Regelkatalog, den Einstellungen, Fenstern und Tastenkürzeln, mit dem wirksamen Schweregrad einer Regel und dem aktuellen Wert einer Einstellung im Projekt, auch ohne Repository
- **Geschichte eines Symbols:** `get_symbol_history` nennt die Commits, die eine Routine oder einen Typ geändert haben, mit Issues, und folgt mit Git Umbenennungen und Verschiebungen in andere Units über die Ähnlichkeit der Rümpfe
- **5 Prompts** als Schrägstrich-Befehle, z. B. Unit-Review oder Commit vorbereiten
- **Hook:** Jede Pascal-Datei, die Claude ändert, wird sofort geprüft
- **Aufrufstatistik:** `delphi://stats` und `get_server_status` zeigen, welche Atlas-Werkzeuge der KI-Assistent aufruft, wie oft sie scheitern und wie langsam und groß ihre Antworten sind; ein Verlauf über 30 Tage nennt Werkzeuge, die nie vorkommen; der Reiter „KI-Assistenten“ in AtlasMonitor und im IDE-Fenster „Atlas-Server“ zeigt dieselben Zahlen für alle laufenden KI-Assistenten und hebt auffällige Fehlerquoten hervor (`mcp.statistics`, bleibt lokal)
- **KI-Assistent aktiv:** Das Atlas-Statusfeld zeigt, was ein KI-Assistent gerade über die IDE baut oder ändert; ein Klick hält KI-Assistenten an („Pause für KI“, `assistants.banner`), ein Rechtsklick öffnet das Atlas-KI-Protokoll
- **KI-Änderungen an ungespeicherten Dateien warten:** Statt abzulehnen hält die IDE die Änderung zurück, bis du „Speichern und übernehmen“, „Als Vergleich öffnen“ oder „Verwerfen“ wählst; bei Überschneidung mit deinen Änderungen öffnet sich der Vergleich (`assistants.editHoldModified`)
- **KI-Assistenten fragen in der IDE:** `ask_user` zeigt eine Rückfrage als Fenster mit Antworten zur Auswahl oder eigener Antwort; „Später“ legt sie ins Statusfeld (`assistants.questionsInIde`); `rename_symbol` und `fix_findings` fragen vor heiklem Schreiben nach, über den KI-Client (MCP-Elicitation) oder die IDE (`mcp.confirm`)
- **Atlas-KI-Protokoll:** Ein andockbares Fenster listet, was KI-Assistenten in dieser Sitzung geändert, gebaut, gefragt und was die IDE abgelehnt hat; Unterschied je Änderung oder für die ganze Sitzung, Zurücknehmen einer Änderung als ein Rückgängig-Schritt (`assistants.log`)
- **Mehrere KI-Assistenten:** Jeder Auftrag nennt seinen Assistenten mit Name und Sitzung, auch zwei Prozesse desselben Clients; das KI-Protokoll zeigt ihn in der Farbe seiner Sitzung und filtert je Assistent, geänderte Zeilen tragen bis zum Speichern eine Randmarke in dieser Farbe (`assistants.editMarks`)
- **Befunde nach der Änderung:** Die schreibenden MCP-Werkzeuge hängen die neuen und behobenen Befunde der geänderten Dateien an ihre Antwort (`delphi://edits/last` für die letzte Änderung)
- **Geschützte Dateien:** `assistants.protected` in `atlas.json` nennt Dateien, die KI-Assistenten nicht ändern dürfen (erzeugte Units, `CHANGELOG.md`), mit Grund und richtigem Weg; die schreibenden MCP-Werkzeuge lehnen solche Änderungen ab, ohne etwas zu schreiben, der Hook lehnt sie ab oder meldet sie

### Geplant

Als Issues angelegt, Reihenfolge in [docs/Roadmap-Entwurf.md](docs/Roadmap-Entwurf.md):

- 2.5: Tests und Build
- 2.6: Team: Issue-Tracker, Versionsverwaltung, CI
- 2.7: Formular-Designer, Architektur, Einstellungen und Hilfe
- 2.8: KI
- 3.0: Plattform, darunter AtlasServer unter Linux

## Installation

### IDE-Plugin für RAD Studio 13 und 12

1. Repository klonen und `Atlas.groupproj` in RAD Studio öffnen.
2. `Atlas.Text`, `Atlas.Common`, `Atlas.Windows`, `AtlasServer` und `AtlasUpdate` für **Win64** erzeugen (alle für dieselbe Plattform). Ergebnis: `Output\Win64\Debug\Bin\AtlasServer.exe` und `AtlasUpdate.exe`. Alternativ `AtlasServer.exe` aus einem [Release](https://github.com/xKnockOut/Atlas-IDE-Expert/releases) nehmen; der Server hängt nicht von der Delphi-Version ab.
3. Das Kern-Package `Atlas.IDE.Base` und danach die Modul-Packages `Atlas.IDE.<Modul>` ([Aufbau](#aufbau)) mit der Delphi-Version erzeugen, in der das Plugin laufen soll: für die klassische IDE **Win32**, für die 64-Bit-IDE **Win64**. Ergebnis: `Output\Win32\Debug\Bpl\Atlas.IDE.Base370.bpl`, `Atlas.IDE.Debugger370.bpl` … (Delphi 13; Delphi 12: `…290.bpl`, 64-Bit-IDE: `Output\Win64\…`).
4. *Komponente › Packages installieren › Hinzufügen*: zuerst `Atlas.IDE.Base`, dann jedes gewünschte Modul. Ein Modul braucht nur das Kern-Package; fehlt es oder ist es ausgeschaltet (`debug.enabled` …), fallen nur seine Funktionen weg. Verschwinden Module später aus „Known Packages“ der IDE, meldet Atlas das beim Start mit „Wieder eintragen“ und protokolliert jede Änderung der Liste ([Einzelheiten](docs/RAD-Studio.md)).
5. Liegt der Server nicht unter `Output\…\Bin` oder neben der BPL: *Tools › Optionen › Drittanbieter › Atlas*, Feld „Atlas-Server“. Die Seite zeigt an, ob der Server gefunden wird.
6. Delphi einmal neu starten: Atlas schaltet Help Insight, die Strukturhervorhebung und die Ausdrucksauswertung im Kurzhinweis (ToolTip Watches) der IDE ab, damit nichts doppelt erscheint; die IDE liest diese Schalter nur beim Start. Außerdem blendet Atlas die Navigationssymbolleiste der IDE aus, solange die Brotkrumen an sind, und übernimmt die IDE-Lesezeichen 1–9 einer Datei beim ersten Öffnen (`bookmarks.quick.importIde`; in der IDE werden sie dabei gelöscht). Werden die Packages bei laufender IDE entfernt, gibt Atlas die drei Schalter und die Navigationssymbolleiste zurück ([Einzelheiten](docs/RAD-Studio.md)). Sind CnPack, MMX, Castalia oder Code Insight Plus geladen, nennt die Einrichtungs-Prüfliste, welche ihrer Funktionen dasselbe zeigen wie Atlas; Atlas schaltet dort nichts ab.

Einzelheiten und Fehlersuche: [docs/RAD-Studio.md](docs/RAD-Studio.md).

### Unterstützte Versionen

- RAD Studio bzw. Delphi **13 Florence** und **12 Athens** (ab 12.0). Das Plugin wird mit genau der Version gebaut, in der es läuft; die BPL trägt die Package-Version im Namen (`370` für Delphi 13, `290` für Delphi 12), damit beide nebeneinander liegen können.
- Klassische 32-Bit-IDE (BPL für Win32) und 64-Bit-IDE ab Delphi 12.3 (BPL für Win64).
- Windows 10 und 11.

Gebaut und geprüft wird bisher nur mit RAD Studio 13 in der 32-Bit-IDE. Was ohne Delphi-12-Installation und 64-Bit-IDE noch ungeprüft ist, steht in [docs/RAD-Studio.md](docs/RAD-Studio.md#ungeprüft).

### Claude Code und ohne Editor

- **Claude Code:** MCP-Werkzeuge und LSP als Plugin, siehe [Editors/ClaudeCode](Editors/ClaudeCode/README.md)
- **CI und Kommandozeile:** `AtlasServer.exe --check`, siehe [Linter-Modus](docs/features/de/Kommandozeile.md#linter-modus)
- **Wortgleiche Rümpfe über Units hinweg:** `AtlasServer --check . --check-duplicates` findet Routinen, deren Rumpf (ohne Kommentare, Leerraum und Groß-/Kleinschreibung) wortgleich mit einem in einer anderen Unit ist, und vergleicht sie mit der Baseline `atlas-duplicates.json`; neue Kopien und entfernte, aber noch eingetragene Kopien lassen den Build scheitern. Im Editor gibt es denselben Vergleich als Regel `duplicate-routine-body` (Profil strict, abschaltbar)
- **AtlasMonitor (Windows):** eigenes Fenster mit Symbol im Infobereich für alle laufenden Atlas-Server (IDE, MCP, Kommandozeile): Zustandspunkt (ruht, arbeitet, hängt), Einzelheiten, Server beenden (mit Warnung, wenn der Profiler gerade ein Programm misst), Protokoll öffnen, Index-Cache leeren, mit Windows starten (#1901). Jeder Server schreibt dafür alle 5 s `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` (`server.statusFile`). Einstellungen in `%APPDATA%\Atlas\monitor.json`. Reiter **Prüfen** (#1900): alle Befehle der Kommandozeile ohne IDE (check mit allen Optionen, Metriken, TODOs, Formatierung prüfen/schreiben, Fix mit Probelauf, betroffene Tests, Architektur speichern/vergleichen, Hotspots, Abfrage, Replay) auf einer Zielliste (Ordner, .dproj, .groupproj, Dateien; an/aus, speichern/laden). Jedes Ziel läuft als unsichtbarer Kindprozess mit Fortschritt, Abbrechen und einem Job, der beim Schließen des Monitors alle Läufe beendet; Befunde mit Filter, Doppelklick öffnet den Editor, Export als HTML oder SARIF, „Aufruf kopieren“. Architektur- und Hotspot-Seiten erscheinen im Reiter **Bericht** (WebView2, sonst Standardbrowser).
- **Claude Code in der Cloud (Linux):** Setup-Skript der Umgebung und SessionStart-Hook legen den Server als `AtlasServer` (und `AtlasServer.exe`) nach `/usr/local/bin`, fertig gebaut aus dem Vorab-Release `cloud-linux` oder mit Free Pascal; Einrichtung in [Editors/ClaudeCode](Editors/ClaudeCode/README.md#in-cloud-sitzungen-linux) ([Bauen unter Linux](#bauen-unter-linux))

Ausführlich: [docs/Installation.md](docs/Installation.md).

## Benutzerdokumentation

- [Funktionen](#funktionen) im Einzelnen: eine Seite je Bereich unter [docs/features/de](docs/features/de/)
- [Installation](docs/Installation.md) für RAD Studio, Claude Code und die Kommandozeile
- [IDE-Plugin](docs/RAD-Studio.md): alle Funktionen im Einzelnen
- [Einstellungen](docs/Einstellungen.md) des Plugins
- [Konfiguration](docs/Konfiguration.md) von `atlas.json` (erzeugt aus dem JSON-Schema mit `pwsh Tools/Update-ConfigDoc.ps1`)
- [Prüfregeln](docs/Regeln.md) (erzeugt aus dem Regelkatalog mit `pwsh Tools/Update-RuleCatalog.ps1`)
- [MCP-Werkzeuge](docs/MCP.md) und das [Plugin für Claude Code](Editors/ClaudeCode/README.md)
- [Schlüsselwörter](docs/Schluesselwoerter.md): Kurzhilfe im Hover zu Schlüsselwörtern und Direktiven
- [Benchmark](docs/Benchmark.md) der Leistungs-Zielwerte und der Zeit bis „bereit“ einer Projektgruppe (`Tools/Benchmark/ready.mjs`, mehrere Läufe je Fassung, Median und Spannweite)

Englisch gibt es dieselben Seiten unter [docs/en](docs/en/) und [docs/features/en](docs/features/en/): [Installation](docs/en/Installation.md), [IDE-Plugin](docs/en/RAD-Studio.md), [Einstellungen](docs/en/Settings.md), [Konfiguration](docs/en/Configuration.md), [Prüfregeln](docs/en/Rules.md), [Schlüsselwörter](docs/en/Keywords.md), [MCP](docs/en/MCP.md), [Benchmark](docs/en/Benchmark.md), [Claude Code](Editors/ClaudeCode/README.en.md). Jede Seite verlinkt ihr Gegenstück.

## Aufbau

| Projekt | Inhalt |
|---|---|
| `Packages/Atlas.Text` | Package, nur RTL (frei von Windows und VCL); das IDE-Plugin bindet es als Quelltext ein |
| `Packages/Atlas.Common` | Package, frei von Windows und VCL: Parser, Index, Prüfregeln, LSP- und MCP-Logik |
| `Packages/Atlas.Windows` | Package für Windows-spezifische Funktionen, frei von VCL |
| `Packages/Atlas.Linux` | Linux-Gegenstücke der Windows-Adapter des Servers, nur Quelltext, für den Bau mit Free Pascal |
| `Application/AtlasServer` | Der Server (Konsolenprogramm, spricht LSP über stdin/stdout, MCP mit `--mcp`, Linter mit `--check`) |
| `Application/AtlasUpdate` | Installer und Updater (#1519): `install`, `prepare`, `apply` |
| `Application/AtlasMonitor` | Fenster und Symbol im Infobereich für alle laufenden Atlas-Server (#1901), Prüfen ohne IDE (#1900), VCL |
| `Packages/Atlas.IDE.*` | Das IDE-Plugin: ein Kern-Package und Modul-Packages (unten) |
| `Tests/Atlas.Tests` | DUnitX-Tests |

### Packages des IDE-Plugins im Aufbau

Alle sind Designtime-Packages für Win32 (klassische IDE) und Win64 (64-Bit-IDE ab Delphi 12.3) mit den Schichten `Atlas.Core.*`, `Atlas.UI.*`, `Atlas.IDE.*`. Jedes Modul requiret nur `Atlas.IDE.Base`, nie ein anderes Modul; Base kennt kein Modul. Seine Einstellungen im Optionsdialog bringt jedes Modul als Abschnitt selbst mit, samt Modulschalter: Ist nur `Atlas.IDE.Base` installiert, zeigt *Tools › Optionen › Atlas* nur die Einstellungen von Base.

Die Liste der Packages mit Umfang und Schalter steht oben unter [Packages des IDE-Plugins](#packages-des-ide-plugins).

`TAtlasMainThread` führt die Einträge je Modul: Meldet sich ein Modul ab oder wird sein Package entladen, verfallen seine noch wartenden Einträge in den Hauptthread, statt danach in nicht mehr geladenem Code zu laufen.

Beim Tippen und Klicken wartet der Hauptthread nicht auf den Server: Schnellbefehle mit „/“, ///-Gerüste und „Zur Testunit wechseln“ (auch über die Code Lens) fragen im Hintergrund. Das Diagnose-Fenster zählt offene modale Dialoge nicht als Belegung und nennt bei einem langsamen Aufruf die Serveranfrage, auf die der Hauptthread wartete. Im Server laufen lesende Befehle (Testunit, interface-Kosten, Metriken, TODOs, Unit-Beziehungen, Markierungen im Editor, Units suchen u. a.) nebenläufig; Hover, Vervollständigung und Diagnosen warten nicht mehr hinter einem langen Befehl.

Wie sich ein Modul anmeldet, welche Verträge es nutzt und die Regeln für Laden und Entladen: [docs/Architektur.md](docs/Architektur.md) (Abschnitt „Module und Verträge des Plugins“); jede Unit heißt nach ihrem Package (`<Package>.*`). Details zu Rollen, Benennung und Importregeln: [docs/Architektur.md](docs/Architektur.md); die umgesetzten Features je Bereich in [docs/architektur](docs/architektur).

## Voraussetzungen

- Delphi 12 Athens oder neuer, gebaut wird derzeit mit RAD Studio 13 (Win32 und Win64). Das IDE-Plugin muss mit der Delphi-Version gebaut werden, in der es laufen soll; der Server ist davon unabhängig.
- Das Testprojekt ist nur für Win64 eingerichtet, weil DUnitX in der Starter-Edition nur als Win64-Bibliothek vorliegt
- DUnitX (in RAD Studio enthalten, Umgebungsvariable `$(DUnitX)` der IDE)
- PowerShell für die Prüfskripte

## Bauen

In der IDE `Atlas.groupproj` öffnen und **Alle erstellen**. Die Reihenfolge Text → Common → Windows → Server → AtlasUpdate → AtlasMonitor → `Atlas.IDE.Base` → Modul-Packages → Tests ist in der Projektgruppe hinterlegt. Text, Common, Windows und Server müssen für dieselbe Plattform gebaut werden, sonst findet der Server die Units der Packages nicht. Die Packages des Plugins sind für Win32 (klassische IDE) und Win64 (64-Bit-IDE ab Delphi 12.3) eingerichtet; welche BPL die IDE lädt, hängt von der IDE ab.

Auf der Kommandozeile (RAD-Studio-Eingabeaufforderung bzw. nach `rsvars.bat`):

```bat
msbuild Atlas.groupproj /t:Build /p:Config=Debug /p:Platform=Win32
```

Die Ausgabe landet in `Output\<Plattform>\<Konfiguration>\` (`Bin`, `Bpl`, `Dcp`, `Dcu`).

### Bauen unter Linux

Nur der Server, nur für Claude-Code-Sitzungen in der Cloud und andere Linux-Rechner ohne Delphi:

```bash
Tools/Linux/Build-AtlasServer.sh --install /usr/local/bin
```

Das Skript nimmt zuerst das fertige Programm aus dem Vorab-Release `cloud-linux` (Workflow `linux-server.yml`, Stand von main), wenn es zum Quelltext passt. Sonst holt es Free Pascal trunk in einem festen Stand aus demselben Release oder baut ihn einmalig selbst (etwa 10 Minuten, unter `~/.cache/atlas-fpc`), bereitet den Quelltext mit `Tools/Linux/Convert-ForFpc.py` auf und übersetzt nach `Output/Linux64/Bin/AtlasServer`. Hat sich der Quelltext nicht geändert, baut es nicht neu. Plattform-Adapter liegen in `Packages/Atlas.Linux`, die Auswahl trifft `Platform.Server`. Der Linux-Bau ersetzt den Delphi-Bau vor dem Merge nicht.

Ohne jede Delphi-Installation nehmen `AtlasServer --check X.dproj` und der Editor die Delphi-Version, die das Projekt erwartet: `delphiVersion`, sonst die zur `<ProjectVersion>` der .dproj, sonst die neueste bekannte. Sie setzt nur `CompilerVersion`, `RTLVersion` und `VERxxx` (keine Bibliothekspfade), damit von `{$IF CompilerVersion >= 36}…{$ELSE}…{$ENDIF}` wie in der IDE nur ein Zweig bleibt (#1321).

## Testen

Die DUnitX-Tests laufen ohne geöffnete IDE, nach dem Bau von `Atlas.Tests` (Win64):

```bat
Tests\Tests.bat              :: Funktionstests ohne Benchmarks
Tests\Tests.bat benchmark    :: nur die Benchmarks (Kategorie Benchmark)
Tests\Tests.bat alle         :: beides
```

Ohne Delphi laufen die plattformunabhängigen Tests (Atlas.Text, Atlas.Common, Kern des Plugins) unter Linux mit Free Pascal; das tut auch jeder Pull Request (`linux-server.yml`):

```bash
Tools/Linux/Test-Fpc.sh      # Testunits aus Tools/Linux/FpcTests.txt
```

Die Liste enthält nur Testunits, die unter FPC vollständig grün sind. Eine neue Testunit ohne Windows- und VCL-Bezug gehört dazu. Ohne Delphi-Runner meldet `server.yml` den Delphi-Lauf als neutral; Pull Requests nach `main` oder `release/*` scheitern dann.

Prüfskripte (laufen auch als GitHub Action):

```powershell
pwsh Tools/Check-PackageDependencies.ps1   # Packages halten ihre Abhängigkeiten und Modulgrenzen ein
pwsh Tools/Test-PackageDependencies.ps1    # Selbsttest der Modulgrenzen mit absichtlichen Verstößen
pwsh Tools/Check-ConsoleOutput.ps1         # kein Write/Writeln auf stdout
pwsh Tools/Check-TestCoverage.ps1          # jede Unit mit Logik hat Tests, jede Testunit läuft
pwsh Tools/Check-WindowHosts.ps1           # Fenster und Editorleisten über die gemeinsamen Hüllen
pwsh Tools/Check-ProjectFiles.ps1          # Projektdateien für MSBuild lesbar (Quelltext-Bau Delphi 12)
pwsh Tools/Check-RuntimeChecks.ps1         # jedes Projekt mit Bereichs- und Überlaufprüfung im Debug-Build
```

MCP-Werkzeuge ohne Claude prüfen ([docs/MCP.md](docs/MCP.md#werkzeuge-entwickeln-und-prüfen)): `pwsh Tools/Test-McpTools.ps1` ruft jedes Werkzeug mit seinem Beispiel aus `Tools/Mcp/Werkzeug-Beispiele.json` gegen das Referenzprojekt auf und schreibt den rohen JSON-RPC-Mitschnitt; `pwsh Tools/Start-McpInspector.ps1` öffnet den MCP Inspector (Browser, `-Tui` oder `-Method` für einen Aufruf).

Selbsttest in der laufenden IDE (#3638, [docs/Selbsttest.md](docs/Selbsttest.md)): Szenariodateien in `Tests/Ide/Scenarios/*.json` (Schema `schemas/selftest-scenario.schema.json`) öffnen eine Datei eines Demo-Projekts, drücken Tasten oder führen Atlas-Befehle aus und vergleichen, was Atlas anzeigt, mit Erwartungen; die anderen Module stellen dafür lesende Prüfpunkte bereit (`Atlas.IDE.Base.Foundation.SelfTest`). Das Modul `Atlas.IDE.SelfTest` ist nur im Testprofil installiert und gehört nicht ins Release-Paket.

`Tests/DccFaelle` enthält Minimalfälle für die Compilerregeln, je Fall mit der Angabe, ob dcc meldet oder übersetzt. `pwsh Tools/Build-DccFaelle.ps1` baut sie über `Tools/Build-Ide.ps1` (Win32 und Win64) und schreibt die dcc-Meldungen je Fall nach `Output/DccFaelle-Ergebnis.txt`; die Regeln dürfen nicht strenger sein als dieses Ergebnis (#1328).

`Tests/Compilermeldungen` enthält je Warnung, Hinweis und Fehler von dcc, den Delphi 13 gezielt meldet, einen Fall (471 Fälle; Codes ohne Fall stehen mit Grund in `ohne-fall.txt`). `pwsh Tools/Build-Compilermeldungen.ps1 -IdeProfile <Profil> -AtlasServer <exe>` baut jeden Fall einzeln über `Tools/Build-Ide.ps1` (Win32 und Win64) und prüft sie mit `AtlasServer --check`; `python3 Tools/Compare-Compilermeldungen.py` schreibt nach `vergleich.md`, was Atlas erkennt, verpasst oder mit anderem Code meldet. Die Ergebnisse des ersten Laufs mit Delphi 13 liegen in `Tests/Compilermeldungen/Ergebnisse` (Atlas erkennt 211 von 332 Codes; die fehlenden Regeln sind #1369–#1383). Ohne IDE baut `-Dcc` die Fälle mit `dcc32`/`dcc64` der mit `-BdsVersion` gewählten Delphi-Version (`23.0` = Delphi 12), `-ResultFile` legt diesen Lauf getrennt ab (#1383). Stilregeln nennen den Compilercode in der Meldung nur, wo dcc ihn meldet: `unused-assignment` H2077 nur bei nicht verwalteten Typen, `uses-cycle` F2047 nur bei reinen interface-Zyklen (F2092 bei einer Unit, die sich selbst nennt), `xmldoc-mismatch` W1205 bis W1208 nur im interface-Teil und nur für Formen, die dcc ablehnt; der Vergleich zählt diese Regeln nur über den Code in der Meldung. Ein zweiter Lauf mit Delphi 13 und Zusatzfällen (#1383) zeigte: dcc meldet W1009 nicht für Felder und statische Methoden, H2367 (auch mit `-JPHNE`), H2440, H2444, W1071, E2373, E2121 und E2287 für denselben Eintrag zweimal gar nicht und übersetzt in der IDE Zeilen bis 1222 Zeichen; die Regeln nennen diese Codes dort nicht mehr, `exports-invalid` lässt Variablen zu und nennt für Konstanten und Typen E2276, `inline-not-expanded` meldet strict private-Mitglieder nicht mehr. Mit der Community Edition bricht `-Dcc` mit Exit-Code 3 ab, weil `dcc32` dort nur meldet, dass es nicht auf der Kommandozeile übersetzt.

## Branches

- `main`: nächste Version. Hierher gehen alle neuen Änderungen.
- `release/X.Y`: Fehlerkorrekturen der veröffentlichten Version, ab ihrem Tag. Jede Korrektur wird danach vorwärts nach `main` gemergt.

## CI

- `server.yml`: Build der Projektgruppe über das Bau-Skript in der Umgebungsvariablen `ATLAS_DELPHI_BUILD` des Runners (Parameter und JSON wie `Tools/Build-Ide.ps1`; die Gruppe enthält das Atlas-Plugin selbst und lässt sich deshalb nicht über `Tools/Build-Ide.ps1` bauen) für Win64 und Win32, samt Plugin-BPLs `Atlas.IDE.*370.bpl` (Kern und Module) für die klassische und die 64-Bit-IDE (Win32 und Win64, als Artefakte abgelegt), und DUnitX-Tests (nur Win64). Ergebnisse als Check „DUnitX-Ergebnisse“ im Pull Request.
  - Der Job braucht einen selbst gehosteten Windows-Runner (Labels `self-hosted`, `windows`, `delphi`) auf dem Arbeitsrechner des Entwicklers. Er läuft im angemeldeten Benutzerkontext und nicht als Dienst, falls das Bau-Skript eine IDE startet, und nur, solange dieser Rechner eingeschaltet ist. Ohne `ATLAS_DELPHI_BUILD` scheitert der Job mit einer klaren Meldung.
  - Er läuft nur mit der Repository-Variablen `DELPHI_RUNNER=true`; sonst meldet der Job „uebersprungen“ das in der Zusammenfassung des Laufs.
  - Ein neuer Push auf denselben Branch bricht den laufenden Build ab (`concurrency`).
- Bauen ohne Kommandozeilen-Compiler (Community und Starter Edition): `pwsh Tools/Build-Ide.ps1 -Project <dproj|groupproj> -Platform Win32|Win64 -Mode build|make|check -Json` baut in einer eigenen RAD-Studio-Instanz mit dem Registry-Profil `AtlasBuild` und einer festen Kopie des Atlas-Plugins (einmal einrichten mit `-Setup <Bpl-Ordner>`); die eigene IDE bleibt unberührt. In einer laufenden RAD Studio mit Atlas bauen MCP-Clients über das Werkzeug `build_project`.
- `release.yml`: Release zum Tag `v<Version>`. Ohne Delphi-Runner fehlt das Release-Paket; `pwsh Tools/Publish-ReleasePackage.ps1 -Version <Version>` hängt danach ein lokal gebautes an und trägt es in die Versionsdateien des Update-Installers ein (#1849, [docs/Release.md](docs/Release.md)). Beide Wege signieren die Versionsdatei mit dem eigenen Schlüssel für Updates (Geheimnis `ATLAS_UPDATE_SIGNING_KEY`); AtlasUpdate prüft die Signatur vor jedem Download.
- `package-dependencies.yml`: Package-Abhängigkeiten, stdout-Regel, Delphi-12-Verträglichkeit, Regelkatalog, Konfigurationsdoku, keine Embarcadero-Quellen in `Tests/` und Atlas-Fenster und Editorleisten nur über ihre gemeinsamen Hüllen.

## Kommandozeile

Der Server läuft auch ohne Editor: Linter für Pre-Commit-Hooks und CI (`--check`, als Text, JSON oder SARIF), Formatierer (`--format-check`, `--format-write`), Architekturbericht, Code-Abfragen, Hotspots und betroffene Tests. Alle Parameter: [docs/features/de/Kommandozeile.md](docs/features/de/Kommandozeile.md).

## Wichtig: stdout gehört dem Protokoll

Der Server spricht LSP über stdin/stdout. Jede zusätzliche Ausgabe auf stdout (`Writeln`, unbehandelte Exceptions) zerstört die Kommunikation mit dem Editor. Alle Diagnosemeldungen laufen über `ILogger` (`Atlas.Common.Logging`) an `OutputDebugString`, die Logdatei, `window/logMessage` und bei Fehlern stderr. Nach dem Start biegt der Server das stdout-Handle und `Output` auf stderr um, sodass auch Bibliotheken das Protokoll nicht stören können.

## Lizenzen

Atlas steht unter der MIT-Lizenz (`LICENSE`); die Lizenzvereinbarung steht in `EULA.txt` (liegt dem Release-Paket bei); Drittanbieter-Komponenten mit Lizenztexten stehen in `THIRD-PARTY-NOTICES.md` (erzeugt von `Tools/Update-ThirdPartyNotices.ps1`).

Cache und Benchmark-Korpus bleiben lokal, VCL-Quellen werden nie eingecheckt. Der Index-Cache liegt unter `%LOCALAPPDATA%\Atlas`; RTL- und VCL-Quellen liest der Server nur aus der lokalen Delphi-Installation. `Tools/Check-NoEmbarcaderoSources.ps1` prüft in der CI, dass `Tests/` keine Datei mit Embarcadero-Copyright-Kopf enthalten.
