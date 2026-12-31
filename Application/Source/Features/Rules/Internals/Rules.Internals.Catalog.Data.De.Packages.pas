/// <summary>Regeln des Teils Packages aus regelkatalog.de.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.De.Packages;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Packages, Regeln durch Komma getrennt.</summary>
  cCatalogLinesDePackages: array[0..393] of string = (
    '{',
    '      "id": "implicit-package-import",',
    '      "name": "Implizit eingebundene Unit",',
    '      "description": "In einem Package (.dpk) verwendet eine Unit aus contains eine Unit, die weder in contains steht noch von einem Package aus requires geliefert wird. Der Compiler zieht sie implizi' +
    't hinein (W1033), was später zu doppelten Units führt, wenn ein anderes Package sie ebenfalls enthält. Die Schnellkorrektur nimmt die Unit in contains auf."',
    '    },',
    '{',
    '      "id": "project-files-out-of-sync",',
    '      "name": "Projektdateien passen nicht zusammen",',
    '      "description": "Die .dpr bzw. .dpk und die .dproj daneben beschreiben dasselbe Projekt doppelt und weichen voneinander ab: ein Eintrag X in ''X.pas'' ohne DCCReference, ein DCCReference auf eine .' +
    'pas, die nicht eingetragen ist (oder deren Datei fehlt), ein anderes Formular ({frmX} gegen <Form>), ein MainSource, das eine andere Datei nennt, oder bei Packages weichen requires und die DCCReferenc' +
    'e auf .dcp voneinander ab. Dann zeigt die Projektverwaltung etwas anderes, als der Compiler übersetzt, und MSBuild baut anders als die IDE. Pfade werden normalisiert verglichen (Schrägstriche, Groß-/K' +
    'leinschreibung, relativ zur Projektdatei); ein DCCReference mit Condition zählt nur, wenn die Bedingung für Vorgabe-Konfiguration und -Plattform gilt. Gemeldet in der .dpr bzw. .dpk am Eintrag, sonst ' +
    'am Projektnamen mit der Zeile der .dproj. Schnellkorrekturen: DCCReference in der .dproj ergänzen oder ihr Formular angleichen, Eintrag in der .dpr ergänzen, .dcp-Verweis für ein Package aus requires ' +
    'ergänzen. Ohne .dproj still."',
    '    },',
    '{',
    '      "id": "search-path-invalid",',
    '      "name": "Ungültiger Suchpfad",',
    '      "description": "Ein Eintrag in DCC_UnitSearchPath, DCC_IncludePath, DCC_ResourcePath oder DCC_ObjPath der .dproj steht doppelt oder zeigt auf einen Ordner, den es nicht gibt. Doppelte Pfade verl' +
    'angsamen den Bau und verschleiern, welche Unit gewinnt; tote Pfade bleiben nach Umzügen stehen und lassen Units scheinbar zufällig fehlen. Ausgewertet je Konfiguration und Plattform mit Vererbung, wie' +
    ' der DprojReader sie liest: derselbe Ordner zweimal (normalisiert: Schrägstriche, Groß-/Kleinschreibung, abschließender Trenner, relativ oder absolut), auch über Vererbung (Base und Debug nennen ihn b' +
    'eide). Einträge mit unaufgelöstem Makro wie $(BDS) ohne Installation und der geerbte Wert $(DCC_UnitSearchPath) zählen nicht. Gemeldet am Projektnamen der .dpr bzw. .dpk mit Konfiguration, Plattform u' +
    'nd Pfad. Schnellkorrektur: doppelte Einträge (der erste der Datei bleibt) bzw. den toten Eintrag aus der .dproj entfernen.",',
    '      "options": [',
    '        {',
    '          "name": "paths",',
    '          "description": "Pfadlisten der .dproj, die geprüft werden."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "project-unit-not-listed",',
    '      "name": "Projekt-Unit nicht eingetragen",',
    '      "description": "Eine Unit aus dem Projektordner wird vom Programm über uses erreicht (interface oder implementation, über beliebig viele Stufen), steht aber weder in der .dpr (X in ''X.pas'') noch' +
    ' als DCCReference in der .dproj. Der Compiler findet sie nur über den Projektordner oder den Suchpfad; die Projektverwaltung zeigt sie nicht, Umbenennen und Refactorings der IDE übergehen sie, und ein' +
    ' Umzug des Projekts bricht den Bau. Units außerhalb des Projektordners (Suchpfade, Bibliothekspfade, Installation, Packages) zählen nicht. Steht die Unit nur in einer der beiden Dateien, meldet das pr' +
    'oject-files-out-of-sync. Nur für Programme und Bibliotheken; in Packages meldet implicit-package-import. Läuft projektweit (--check, Hintergrundprüfung), sobald die Projektgruppe indiziert ist, nicht ' +
    'beim Tippen. Gemeldet am Eintrag der .dpr, von dem die Kette ausgeht; die Meldung nennt die Kette (Haupt → Kunden.Daten). Schnellkorrektur: Unit in .dpr und .dproj eintragen."',
    '    },',
    '{',
    '      "id": "project-unit-orphan",',
    '      "name": "Verwaiste Unit im Projektordner",',
    '      "description": "Eine .pas unterhalb des Projektordners wird vom Programm nicht über uses erreicht und steht weder in der .dpr noch als DCCReference in der .dproj. Meist ein Überbleibsel nach ein' +
    'em Umbau oder eine vergessene Datei; manchmal gewollt (Hilfs- oder Fremd-Units), daher standardmäßig aus. Mit scope projectGroup zählen Dateien nicht, die ein anderes Projekt der Gruppe einträgt oder ' +
    'erreicht (etwa das Testprojekt). Ordner, die mit __ beginnen (__history, __recovery), bleiben außen vor. Anders als unused-unit, das eingetragene Units ohne Verwendung meldet, meldet diese Regel Datei' +
    'en, die gar nicht im Projekt stehen. Gemeldet am Programmnamen, eine Meldung je Datei mit relativem Pfad. Läuft projektweit (--check, Hintergrundprüfung), sobald die Projektgruppe indiziert ist.",',
    '      "options": [',
    '        {',
    '          "name": "scope",',
    '          "description": "Ob Verwendungen in anderen Projekten der Gruppe zählen (projectGroup) oder nur das eigene Projekt (project)."',
    '        },',
    '        {',
    '          "name": "ignore",',
    '          "description": "Globs relativ zum Projektordner, deren Dateien nicht gemeldet werden, z. B. Fremd/**."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "sbom-component-incomplete",',
    '      "name": "Bibliothek ohne Version oder Lizenz in der Stückliste",',
    '      "description": "Eine Bibliothek, die das Programm einbindet und die außerhalb der Projektordner und der Delphi-Installation liegt, hat in der Stückliste (--sbom, get_sbom) keine Version oder kei' +
    'ne Lizenz: weder erkannt (Version aus Git-Tag oder Commit, Lizenz aus LICENSE oder COPYING durch Textvergleich) noch unter sbom.components in atlas.json eingetragen. Ohne beides nennt die Stückliste d' +
    'ie Bibliothek ohne Version oder Lizenz; das darf eine Stückliste für den EU Cyber Resilience Act und die BSI TR-03183-2 nicht offenlassen. Gemeldet am Eintrag der .dpr, über den das Programm eine Unit' +
    ' der Bibliothek zuerst erreicht; die Meldung nennt die Bibliothek, ihren Ordner, die verwendeten Units und die gefundene Lizenz. Schnellkorrektur: In atlas.json ergänzen legt unter sbom.components ein' +
    'en Eintrag mit den erkannten Werten an; was fehlt, bleibt leer zum Ausfüllen. Läuft projektweit (--check, Hintergrundprüfung), sobald die Projektgruppe indiziert ist, nicht beim Tippen. Units des Proj' +
    'ekts, der Projektgruppe und der Delphi-Installation zählen nicht."',
    '    },',
    '{',
    '      "id": "license-not-allowed",',
    '      "name": "Bibliothek mit einer Lizenz, die das Projekt nicht erlaubt",',
    '      "description": "Eine Bibliothek, die das Programm einbindet, hat eine Lizenz, die sbom.licenses.deny in der atlas.json (oder settings.json) verbietet, etwa GPL-* in einem geschlossenen, verkauft' +
    'en Programm. Die Lizenz stammt aus derselben Stückliste wie bei --sbom (erkannt aus LICENSE oder COPYING oder unter sbom.components eingetragen). Muster sind SPDX-Kennungen mit * am Ende (GPL-*, ohne ' +
    'Beachtung der Groß-/Kleinschreibung). Ein Ausdruck mit OR gilt als erlaubt, wenn eine Alternative nicht unter deny fällt; mit AND müssen alle Teile erlaubt sein; eine Ausnahme nach WITH (Classpath-exc' +
    'eption-2.0) hebt das Verbot nicht auf. Gemeldet an der ersten uses-Stelle jeder Datei des Projekts, die eine Unit der Bibliothek einbindet (bei mehreren Units die früheste), in der .dpr an ihren eigen' +
    'en Einträgen. Nach einer Prüfung mit Begründung unterdrücken (// lsp-ignore: license-not-allowed -- Grund). Schweigt in Testprojekten, in Dateien der Bibliothek selbst, beim Tippen und für Bibliotheke' +
    'n ohne Lizenz (die meldet sbom-component-incomplete). Atlas gibt keine Rechtsberatung."',
    '    },',
    '{',
    '      "id": "license-review",',
    '      "name": "Bibliothek mit einer Lizenz, die zu prüfen ist",',
    '      "description": "Eine Bibliothek, die das Programm einbindet, hat eine Lizenz, die sbom.licenses.review in der atlas.json (oder settings.json) für eine Prüfung vor dem Ausliefern vorsieht, etwa L' +
    'GPL-* oder MPL-*. Delphi linkt die Units fest in die exe: Die LGPL verlangt dann, dass Nutzer das Programm mit einer geänderten Fassung der Bibliothek neu linken können (Objektdateien mitliefern), die' +
    ' MPL, dass Änderungen an ihren Dateien offengelegt werden. Muster und Auswertung wie bei license-not-allowed (OR nimmt die mildeste Alternative, AND den strengsten Teil). Gemeldet an der ersten uses-S' +
    'telle jeder Datei des Projekts, die eine Unit der Bibliothek einbindet, in der .dpr an ihren eigenen Einträgen. Nach der Prüfung mit Begründung unterdrücken (// lsp-ignore: license-review -- statisch ' +
    'gelinkt, Objektdateien liegen bei). Schweigt in Testprojekten, in Dateien der Bibliothek selbst, beim Tippen und für Bibliotheken ohne Lizenz. Atlas gibt keine Rechtsberatung."',
    '    },',
    '{',
    '      "id": "project-source-layout",',
    '      "name": "Projektquelle nicht so aufgebaut, wie die IDE sie erwartet",',
    '      "description": "Die .dpr übersetzt, hat aber nicht den Aufbau, den die IDE erwartet, wenn sie die Projektquelle selbst pflegt (Units oder Formulare hinzufügen, speichern). Gemeldete Fälle (Optio' +
    'n cases): name: Der Programm- bzw. Bibliotheksname weicht vom Dateinamen ab (die IDE benennt ihn beim Speichern um; verglichen ohne Beachtung von Groß-/Kleinschreibung, Punkte gehören dazu wie in Atla' +
    's.Tests; ungemeldet, wenn der Dateiname kein gültiger Bezeichner ist, z. B. Mein-Tool.dpr). resource: {$R *.res} bzw. eine andere .res fehlt (keine Versionsinfo und kein Symbol). initialize: Applicati' +
    'on.Initialize fehlt oder steht nach dem ersten Application.CreateForm; nur VCL- und FMX-Anwendungen (Application.CreateForm oder Vcl.Forms/FMX.Forms im uses), nicht Bibliotheken (DLLs mit Formularen),' +
    ' Konsolenprogramme, Dienste (Vcl.SvcMgr) und DUnitX-Runner. single-uses: Ein Projekteintrag X in ''…'' steht in einer zweiten uses-Klausel, die die IDE nicht pflegt. absolute-path: Der Pfad hinter in is' +
    't absolut (C:\\…, \\\\server\\…); das Projekt bricht in einem anderen Ordner. path-case (Vorgabe aus): Die Schreibweise in in ''…'' weicht von der Datei auf der Platte ab; unter Windows gleich, für Git,' +
    ' CI unter Linux und Werkzeuge mit Groß-/Kleinschreibung nicht. Die beiden Pfad-Fälle gelten auch für contains einer .dpk. Einträge in inaktiven {$IFDEF}-Zweigen zählen nicht. Units werden nicht geprüf' +
    't. Nur projektweit, nicht beim Tippen. Schnellkorrekturen: Projekt umbenennen, {$R *.res} vor begin ergänzen (sicher), Application.Initialize vor das erste CreateForm einfügen bzw. verschieben, den re' +
    'lativen Pfad einsetzen (auch im DCCReference der .dproj; nicht bei anderem Laufwerk oder UNC-Pfad), die Schreibweise der Datei übernehmen.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: name, resource, initialize, single-uses, absolute-path, path-case."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "project-form-comment",',
    '      "name": "Formular-Kommentar eines Projekteintrags fehlt oder stimmt nicht",',
    '      "description": "Hinter X in ''X.pas'' nennt die .dpr bzw. .dpk das Formular der Unit als Kommentar ({frmX}), bei Rahmen und Datenmodulen mit Klasse ({fraX: TFrame}, {dmX: TDataModule}). Der Compil' +
    'er übergeht ihn, die IDE liest ihn: Ohne ihn ist die Unit für Projektverwaltung, Designer und die Liste „Automatisch erzeugen“ reiner Code. Gemeldete Fälle (Option cases): missing: Die Unit bindet ein' +
    'e Formulardatei ein ({$R *.dfm}, {$R *.fmx}), der Eintrag hat keinen Kommentar. name: Der Name im Kommentar weicht vom Wurzelobjekt der Formulardatei ab. kind: Rahmen ohne \": TFrame\", Datenmodul ohn' +
    'e Klasse, Formular mit Klasse; die Art kommt aus der Vorfahrenkette (Unit, dann Index), ist sie unbekannt, schweigt der Fall. superfluous: Kommentar an einer Unit ohne Formulardatei. Still für Einträg' +
    'e, deren Unit oder Formulardatei nicht lesbar ist, und in inaktiven {$IFDEF}-Zweigen; eine fehlende Formulardatei meldet form-resource-missing. Schnellkorrekturen (sicher) ergänzen, benennen um, änder' +
    'n oder entfernen den Kommentar und gleichen <Form> und <DesignClass> der .dproj mit an, damit project-files-out-of-sync still bleibt.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: missing, name, kind, superfluous."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "memory-manager-not-first",',
    '      "name": "Speichermanager nicht als erste Unit der .dpr",',
    '      "description": "Ein Ersatz-Speichermanager (FastMM4, FastMM5, ShareMem, SimpleShareMem, BorlndMM; Option units) muss die erste Unit im uses der .dpr sein. Jede Unit davor hat in ihrer Initialisi' +
    'erung schon mit dem Standard-Speichermanager angelegt; gibt der neue diesen Speicher frei, folgen Invalid pointer operation beim Beenden, falsche Leckberichte oder Abstürze über DLL-Grenzen. Programme' +
    ' und Bibliotheken; Einträge in inaktiven {$IFDEF}-Zweigen zählen nicht. Schnellkorrektur (sicher): die Unit an den Anfang des uses verschieben.",',
    '      "options": [',
    '        {',
    '          "name": "units",',
    '          "description": "Units, die den Speichermanager ersetzen."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "application-startup-order",',
    '      "name": "Anweisung an falscher Stelle beim Programmstart",',
    '      "description": "Manche Anweisungen im Hauptblock eines VCL- oder FMX-Programms wirken nur an bestimmter Stelle. Gemeldete Fälle (Option cases): after-run: Application.CreateForm nach Application' +
    '.Run läuft erst beim Beenden. taskbar: Application.MainFormOnTaskbar nach dem ersten CreateForm wirkt aufs Hauptformular nicht mehr. style: TStyleManager.TrySetStyle bzw. SetStyle nach dem ersten Crea' +
    'teForm (das Hauptformular entsteht ohne Stil und wechselt sichtbar). datamodules-first (Vorgabe aus): Datenmodul nach einem Formular erzeugt, das es im OnCreate schon braucht; die Art kommt aus dem Fo' +
    'rmular-Kommentar der .dpr. Nur Anweisungen am Anweisungsanfang in aktiven Zweigen; Konsolenprogramme, Dienste und Bibliotheken werden nicht geprüft. Application.Initialize prüft project-source-layout.' +
    ' Schnellkorrektur: die Zeile vor das erste CreateForm bzw. vor Run verschieben, wenn die Anweisung allein auf ihrer Zeile steht.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: after-run, taskbar, style, datamodules-first."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "project-define-scope",',
    '      "name": "{$DEFINE} in der .dpr gilt nicht für die Units",',
    '      "description": "Direktiven in der .dpr gelten nur für die .dpr selbst, nicht für die Units des Projekts. Gemeldete Fälle (Option cases): define: {$DEFINE X} in der .dpr, während eine eingetragen' +
    'e Unit (X in ''X.pas'') X mit {$IFDEF X}, {$IFNDEF X} oder Defined(X) in {$IF}/{$ELSEIF} prüft und X nicht in DCC_Define der .dproj steht; der Zweig ist in der Unit nie aktiv. Die Meldung nennt bis zu d' +
    'rei Units. switches (als Hinweis): Compilerschalter in der .dpr wie {$R+}, {$Q+}, {$O-}, {$C+} und ihre Langformen, die die Units ebenfalls nicht erreichen. Nur Programme und Bibliotheken; Direktiven ' +
    'in inaktiven Zweigen zählen nicht; nicht lesbare Units werden übergangen. Schnellkorrektur für define: X in DCC_Define der Basiskonfiguration der .dproj aufnehmen und die Direktive aus der .dpr entfer' +
    'nen.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: define, switches."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "undefined-conditional",',
    '      "name": "Unbekanntes bedingtes Symbol",',
    '      "description": "Eine bedingte Direktive fragt ein Symbol ab, das nirgends gesetzt wird: {$IFDEF DEBGU} ist für den Compiler kein Fehler, der Zweig ist einfach nie aktiv ({$IFNDEF DEBGU} immer). ' +
    'Gemeldet werden {$IFDEF}, {$IFNDEF} und Defined(…) in {$IF} und {$ELSEIF}, deren Symbol in keiner Quelle vorkommt, aus der der Compiler es nimmt: Vorgaben des Compilers für irgendeine Plattform oder V' +
    'ersion (MSWINDOWS, WIN64, VER370 …), DCC_Define der .dproj in irgendeiner Konfiguration oder Plattform (ein Symbol, das nur in Release gesetzt ist, gilt beim Prüfen von Debug auch als bekannt), {$DEFI' +
    'NE} in der Datei selbst oder ihren Include-Dateien und die Symbole aus conditionals.external (vom Build von außen gesetzt, etwa auf der Kommandozeile oder einem Build-Server). Die Meldung schlägt das ' +
    'ähnlichste bekannte Symbol vor („meinten Sie DEBUG?“); Korrektur: das Symbol ersetzen. Ein {$DEFINE} in einer anderen Unit zählt nicht, denn Delphi reicht Definitionen nicht von Unit zu Unit weiter. S' +
    'till ohne Projekt (Projektgruppe unbekannt, keine lesbare .dproj) und in Dateien mit {$I}-Dateien, die sich nicht lesen lassen, weil unbekannt ist, was sie definieren. Die Übersicht über alle Symbole ' +
    'eines Projekts (Abfragen, Definitionen, Konfigurationen, nie definierte und nie abgefragte Symbole) liefert der Befehl atlas.server.conditionalSymbols und das MCP-Werkzeug get_conditional_symbols."',
    '    },',
    '{',
    '      "id": "project-output-shared",',
    '      "name": "Plattformen teilen sich den Ausgabeordner",',
    '      "description": "Zwei Plattformen der .dproj schreiben ihre .dcu (bzw. Programme, Packages, .dcp-Dateien) in denselben Ordner, etwa .\\Dcu für Win32 und Win64. Sie überschreiben sich gegenseitig;' +
    ' nach einem Plattformwechsel folgen Fehler wie F2051, oder der Linker nimmt die falschen Units. Ausgewertet je Konfiguration und Plattform mit Vererbung, wie der DprojReader sie liest, mit eingesetzte' +
    'm $(Platform) und $(Config) und normalisierten Pfaden; Ordner mit unbekanntem Makro zählen nicht. Option paths wählt die Ausgabe-Einstellungen (Vorgabe DCC_DcuOutput, DCC_ExeOutput, DCC_BplOutput, DCC' +
    '_DcpOutput). Option cases: platforms (zwei Plattformen teilen einen Ordner) und configurations (Vorgabe aus: zwei Konfigurationen einer Plattform teilen einen Ordner, etwa Debug und Release). Gemeldet' +
    ' am Projektnamen der .dpr bzw. .dpk. Schnellkorrektur: \\$(Platform)\\$(Config) (was davon fehlt) an den Wert der Basiskonfiguration hängen; nur angeboten, wenn der Wert dort steht und die Ziele danac' +
    'h getrennt sind.",',
    '      "options": [',
    '        {',
    '          "name": "paths",',
    '          "description": "Verglichene Ausgabe-Einstellungen der .dproj."',
    '        },',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: platforms, configurations."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "release-config-debug",',
    '      "name": "Release-Konfiguration mit Debug-Einstellungen",',
    '      "description": "Eine Release-Konfiguration, die mit Debug-Einstellungen baut, fällt erst beim Kunden auf: langsam, Assertions aktiv, Debug-Informationen im Programm. Geprüft werden die Konfigura' +
    'tionen aus Option configurations (Vorgabe Release) auf die Einstellungen aus Option settings: optimization (DCC_Optimize false), assertions (DCC_AssertionsAtRuntime true), debug-information (DCC_Debug' +
    'Information 2, voll; 1, nur Zeilennummern für Stapelverfolgung, zählt nicht), local-symbols (DCC_LocalDebugSymbols true), debug-dcus (DCC_DebugDCUs true). Bereichs- und Überlaufprüfung stehen bewusst ' +
    'nicht in der Liste (eine bewusste Entscheidung vieler Teams). Nur Werte, die in der .dproj gesetzt sind, zählen, mit Vererbung (Basiskonfiguration, Plattformgruppen), nicht die Vorgaben des Compilers.' +
    ' Eine Meldung je Konfiguration mit allen betroffenen Einstellungen, am Projektnamen der .dpr bzw. .dpk. Schnellkorrektur: die Release-Werte in der PropertyGroup der Konfiguration setzen; nur angeboten' +
    ', wenn das alle Plattformen behebt.",',
    '      "options": [',
    '        {',
    '          "name": "configurations",',
    '          "description": "Konfigurationen, die nicht mit Debug-Einstellungen bauen dürfen."',
    '        },',
    '        {',
    '          "name": "settings",',
    '          "description": "Geprüfte Einstellungen: optimization, assertions, debug-information, local-symbols, debug-dcus."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "release-build-events",',
    '      "name": "Build-Ereignis nicht portabel oder ungeprüft",',
    '      "description": "Pre-Build-, Pre-Link- und Post-Build-Ereignisse der .dproj (PreBuildEvent, PreLinkEvent, PostBuildEvent) kopieren Dateien, erzeugen Ressourcen oder signieren; ihre Fehler fallen ' +
    'erst auf einem anderen Rechner oder im Release-Bau auf. Ausgewertet je Konfiguration und Plattform mit Vererbung (Basiskonfiguration, Konfiguration, Plattformgruppen), wie der DprojReader sie liest; M' +
    'akros, die die .dproj nicht setzt ($(OUTPUTPATH), $(PROJECTDIR), $(BDS)), bleiben stehen. Gemeldete Fälle (Option cases): absolute-path: ein Laufwerkspfad (C:\\Tools) oder UNC-Pfad (\\\\server\\freiga' +
    'be) außerhalb des Projektordners; Makros, relative Pfade und Pfade im Projektordner sind in Ordnung. single-configuration: Von den Konfigurationen aus Option configurations (Vorgabe Debug und Release)' +
    ' steht ein Ereignis je Plattform nur in einigen; unterschiedliche Befehle zählen nicht. unchecked-command: copy, xcopy, del, erase, move oder robocopy, deren Ergebnis niemand prüft: Weder die Zeile se' +
    'lbst noch die nächste wertet errorlevel aus, die Zeile hat kein ||, und es ist nicht der letzte Befehl des Ereignisses (dessen Rückgabewert bricht den Bau ab). Mit <Ereignis>IgnoreExitCode true oder <' +
    'Ereignis>CancelOnError false in der .dproj zählt auch der letzte Befehl. Die Erkennung ungeprüfter Befehle ist eine Heuristik; Batch-Logik über mehrere Zeilen bleibt im Zweifel still. Eine Meldung nen' +
    'nt die Ebene, auf der das Ereignis steht (Projekt, Konfiguration, Plattform), und kommt je Ebene einmal, am Projektnamen der .dpr bzw. .dpk. Option ignore: Muster (* und ?) für bewusst lokale Ereignis' +
    'se, als Konfiguration|Plattform|Ereignis (z. B. Debug|*|PostBuildEvent) oder nur der Name des Ereignisses.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: absolute-path, single-configuration, unchecked-command."',
    '        },',
    '        {',
    '          "name": "configurations",',
    '          "description": "Konfigurationen, die dieselben Ereignisse haben sollen (Fall single-configuration)."',
    '        },',
    '        {',
    '          "name": "ignore",',
    '          "description": "Bewusst lokale Ereignisse: Muster (* und ?) als Konfiguration|Plattform|Ereignis oder der Name des Ereignisses."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "package-kind-mismatch",',
    '      "name": "Laufzeit- und Entwurfszeit-Package vertauscht",',
    '      "description": "Ein Laufzeit-Package ({$RUNONLY}) darf nichts aus der IDE brauchen, ein Entwurfszeit-Package ({$DESIGNONLY}) darf nicht von einem Package requiret werden, das selbst keins ist. S' +
    'onst lässt sich das Package nicht installieren, oder eine Anwendung mit Laufzeit-Packages startet nicht. Gemeldete Fälle (Option cases): design-requires: Ein {$RUNONLY}-Package requiret ein IDE-Packag' +
    'e (Option packages, Vorgabe designide; am requires-Eintrag), oder eine Unit aus contains bindet eine IDE-Unit ein (Option units, Vorgabe DesignIntf, DesignEditors, ToolsAPI; an der Direktive). registe' +
    'r: Ein {$RUNONLY}-Package enthält eine Unit, die im interface procedure Register deklariert; die IDE installiert es nie (an der Direktive, die Unit wird genannt). requires-designonly: Ein Package ohne' +
    ' {$DESIGNONLY} requiret ein {$DESIGNONLY}-Package, dessen .dpk neben dieser oder in einem Nachbarordner gleichen Namens liegt (Name.dpk, ..\\Name\\Name.dpk). Units und andere Packages werden von der P' +
    'latte gelesen; nicht lesbare Dateien werden übergangen, inaktive Zweige zählen nicht. Schnellkorrektur (sicher) nur für design-requires, wenn keine Unit aus contains eine IDE-Unit einbindet: den requi' +
    'res-Eintrag entfernen.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: design-requires, register, requires-designonly."',
    '        },',
    '        {',
    '          "name": "packages",',
    '          "description": "IDE-Packages, die ein Laufzeit-Package nicht requiren darf."',
    '        },',
    '        {',
    '          "name": "units",',
    '          "description": "IDE-Units, die ein Laufzeit-Package nicht einbinden darf."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "ota-notifier-not-removed",',
    '      "name": "IDE-Notifier ohne RemoveNotifier",',
    '      "description": "AddNotifier an IOTAServices, IOTAEditorServices, IOTAModule usw. (oder ein anderes Paar aus registerPairs), dessen Index nie an RemoveNotifier geht: Der Aufruf steht als Anweisun' +
    'g ohne Zuweisung, oder die Variable, der er zugewiesen wird, erhält in der Unit kein RemoveNotifier (in finalization, im Destruktor oder in Destroyed). Die IDE ruft den Notifier dann nach dem Entladen' +
    ' des Packages in fremdem Speicher auf. Register…-Aufrufe in der Prozedur Register sind ausgenommen: Diese Wizards entfernt die IDE selbst. Ebenso Result := X.AddNotifier(…) in einer eigenen Methode Ad' +
    'dNotifier (Umsetzung einer Schnittstelle mit eigenem Notifier-Paar): Den Index bekommt der Aufrufer, er meldet über RemoveNotifier ab. Sicherheit mittel. Korrektur in Methoden: Index in ein Feld legen' +
    ' (FNotifierIndex im private-Abschnitt) und RemoveNotifier im Destruktor ergänzen, der bei Bedarf angelegt wird; in Prozeduren der Unit: globale Variable mit -1 und RemoveNotifier in finalization. Kein' +
    'e Korrektur, wenn der Empfänger ein Parameter oder eine lokale Variable ist.",',
    '      "options": [',
    '        {',
    '          "name": "registerPairs",',
    '          "description": "Paare der Open Tools API als [{\"open\": \"AddNotifier\", \"close\": \"RemoveNotifier\"}]; ersetzt die Vorgabe."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "ota-entry-without-guard",',
    '      "name": "Einstiegspunkt der IDE lässt Ausnahmen durch",',
    '      "description": "Eine Methode, die die IDE aufruft, kann eine Ausnahme in die IDE durchlassen; die IDE zeigt sie als Fehlermeldung, im schlimmsten Fall bricht sie Speichern oder Laden ab. Einstie' +
    'gspunkte sind die public- und published-Methoden einer Klasse, die ein Interface aus der Option interfaces implementiert, auch über Vorfahren (Vorgabe IOTA*Notifier*, INTA*Notifier*, IOTA*Wizard*, IOT' +
    'AKeyboardBinding, INTACustomDrawMessage, IOTALocalMenu, IOTAProjectManagerMenu), die Methoden, die eine solche Klasse an AddKeyBinding oder AddMenuCommand übergibt, und in Units eines Packages, die Me' +
    'nüeinträge in die IDE hängen (INTAServices, MainMenu, AddActionMenu, Editor- oder Projektmenü), die Methoden, die eine Routine OnClick oder OnExecute zuweist, wenn sie TMenuItem oder TAction nennt; Ha' +
    'ndler eines eigenen Kontextmenüs fängt die Anwendung. Gemeldet wird ein Rumpf mit etwas, das werfen kann (Aufruf, raise, Umwandlung mit as), außerhalb eines try … except, das jede Ausnahme fängt, und ' +
    'außerhalb des Aufrufs einer Schutzroutine aus der Option guards; ein raise im Handler zählt. Nicht als Wurf zählen eingebaute und reine RTL-Routinen (Length, Assigned, Supports, Copy, SameText …), Typ' +
    'umwandlungen (auch T…(x) und I…(x) mit Typen, die der Index nicht kennt, etwa der VCL), inherited, anonyme Methoden (laufen später) und Aufrufe von Routinen der Unit, deren Rumpf nicht werfen kann. Rü' +
    'mpfe, die nur Werte zuweisen (Felder, Result), bleiben still. Sicherheit hoch. Korrekturen: den Rumpf als anonyme Methode an die erste Schutzroutine übergeben (mit Klammer ist der Eintrag der Anfang d' +
    'es Aufrufs, z. B. \"TAtlasGuard.Run(TAtlasFeature.Menu, \"; nicht, wenn der Rumpf Result, var- oder out-Parameter oder inherited nutzt) oder, mit einem Feld vom Typ ILogger, in try … except legen und ' +
    'die Meldung mit Error protokollieren.",',
    '      "options": [',
    '        {',
    '          "name": "guards",',
    '          "description": "Schutzroutinen, die den Rumpf absichern, z. B. TAtlasGuard.Run; es zählt der Text vor einer Klammer. Die Korrektur nimmt den ersten Eintrag, mit Klammer als Anfang des Aufruf' +
    's."',
    '        },',
    '        {',
    '          "name": "interfaces",',
    '          "description": "Interfaces, deren Methoden Einstiegspunkte sind (Muster mit * und ?)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "windows-hook-unsafe",',
    '      "name": "Hook- oder Fensterprozedur ohne Grenze, Weiterleitung oder Abbau",',
    '      "description": "Eine Hook-Prozedur (SetWindowsHookEx) oder eine ersetzte Fensterprozedur (SetWindowLong(Ptr) mit GWL(P)_WNDPROC, auch über MakeObjectInstance direkt oder in einer Variablen, oder' +
    ' WindowProc := eines fremden Steuerelements) läuft in einem IDE-Plugin für jede passende Nachricht der IDE. Drei Befunde: 1. Ohne Grenze: Die Hook- bzw. rohe Fensterprozedur enthält etwas, das werfen ' +
    'kann (gleiche Bewertung wie ota-entry-without-guard: Aufrufe, raise, Umwandlungen mit as), außerhalb eines try … except, das alles fängt, und außerhalb einer Schutzroutine aus der Option guards; die A' +
    'usnahme läuft durch Windows-Code zurück und beendet die IDE oder hinterlässt sie in einem kaputten Zustand. Anders als dort zählen Aufrufe auch, wenn der Rumpf nur aus Zuweisungen besteht (Result := G' +
    'Hook.HandleHook(…)); steht die aufgerufene Methode in der Unit, darf die Grenze in ihr liegen. Gängige Routinen der Windows-API, die Fehler über ihren Rückgabewert melden (GetKeyState, PostMessage, Ge' +
    'tWindowRect, SetEvent), zählen nicht; SendMessage zählt. Methoden, die WindowProc zugewiesen werden, prüft die Regel darauf nicht, ihre Ausnahmen fängt die VCL in TWinControl.MainWndProc. 2. Kette unt' +
    'erbrochen: Die Prozedur gibt die Nachricht auf keinem Weg weiter: Eine Hook-Prozedur ruft nie CallNextHookEx, eine Fensterprozedur weder die gemerkte alte Prozedur (CallWindowProc, FOldWndProc(Message' +
    ')) noch DefWindowProc, DefaultHandler, Dispatch oder inherited und gibt ihren var-Nachrichtenparameter auch nicht an eine andere Routine weiter; anderen Plugins und der IDE fehlen Nachrichten. Routine' +
    'n und Methoden der Unit, an die sie übergibt, zählen mit (bis vier Ebenen); geht der Aufruf mit allen Werten der Nachricht in eine andere Unit, bleibt die Regel still. Eine absichtlich verschluckte Na' +
    'chricht (Exit(1) in einem Zweig) bleibt still, solange ein anderer Weg weiterleitet. 3. Nicht gelöst: Das Handle aus SetWindowsHookEx landet in einem Feld oder einer Unit-Variablen, und weder Destrukt' +
    'or, BeforeDestruction, der finalization-Abschnitt, ein finally-Block noch eine Routine aus der Option teardown ruft damit UnhookWindowsHookEx auf; ebenso eine Fensterprozedur, die nicht auf die gemerk' +
    'te zurückgesetzt wird, auch wenn ein zweites Steuerelement zurückgesetzt wird. Routinen der Unit, die diese aufrufen, zählen mit (bis vier Ebenen: Destroy → Cancel → Unhook). Still bleiben ein Hook, d' +
    'er in derselben Routine wieder gelöst wird (try … finally UnhookWindowsHookEx), Handles und Steuerelemente in lokalen Variablen, in Programmen und Bibliotheken alles, was der Hauptblock oder eine von ' +
    'ihm aufgerufene Routine löst, und Fensterprozeduren eigener Steuerelemente (WndProc überschrieben, WindowProc := am eigenen Objekt, beim dritten Befund auch eine eigene Methode an WindowProc einer pub' +
    'lished-Komponente des Formulars oder eines mit Create(Self) angelegten Felds: Sie sterben mit der Klasse). Außerhalb von Packages sprechen die Meldungen vom Programm statt von der IDE. Sicherheit mitt' +
    'el. Korrektur für 1: Rumpf über die erste Schutzroutine laufen lassen oder in try … except mit Meldung über ein ILogger-Feld legen; für 2 und 3 keine Korrektur.",',
    '      "options": [',
    '        {',
    '          "name": "guards",',
    '          "description": "Schutzroutinen, die den Rumpf einer Hook- oder Fensterprozedur absichern, z. B. TAtlasGuard.Run; es zählt der Text vor einer Klammer. Die Korrektur nimmt den ersten Eintrag, ' +
    'mit Klammer als Anfang des Aufrufs."',
    '        },',
    '        {',
    '          "name": "teardown",',
    '          "description": "Weitere Abbau-Routinen neben Destroy, BeforeDestruction, finalization und finally-Blöcken, als Klasse.Methode oder Name (Muster mit * und ?)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "register-does-work",',
    '      "name": "Register startet Arbeit statt nur anzumelden",',
    '      "description": "Die Prozedur Register eines Packages (bzw. eine andere Einstiegsroutine aus der Option entries) startet Arbeit, statt nur anzumelden: einen Aufruf aus workCalls (Vorgabe Sleep, W' +
    'aitFor…, CreateProcess, ShellExecute…, Application.CreateForm, ShowModal, ShowMessage, MessageDlg, TTask.Run, TThread.CreateAnonymousThread) oder das Erzeugen einer Klasse aus workClasses bzw. eines N' +
    'achfahren (Vorgabe TTimer, TThread, TForm, THTTPClient, TIdHTTP). Register läuft beim Start der IDE in nicht garantierter Reihenfolge der Packages; Arbeit dort verlängert den Start und greift womöglic' +
    'h auf noch nicht geladene Packages zu. Geprüft werden auch Routinen der Unit, die nur von der Einstiegsroutine aus erreicht werden (freie Routinen des implementation-Teils, private Methoden derselben ' +
    'Klasse); anonyme Methoden und als Argument übergebene Routinen laufen später und zählen nicht. Anmelden bleibt erlaubt (RegisterPackageWizard, RegisterComponents, AddNotifier …). Ein Eintrag mit Punkt' +
    ' passt auf den ganzen Routinennamen (*.RegisterModule), ohne Punkt nur auf freie Routinen. Sicherheit hoch in der Einstiegsroutine, mittel in einer Hilfsroutine. Keine Korrektur: den Start in einen Wi' +
    'zard, einen Notifier oder die Feature-Tabelle verlegen.",',
    '      "options": [',
    '        {',
    '          "name": "workCalls",',
    '          "description": "Aufrufe, die als Arbeit gelten; mit Punkt der ganze Aufruf (TTask.Run), sonst der letzte Namensteil; Muster mit * und ?."',
    '        },',
    '        {',
    '          "name": "workClasses",',
    '          "description": "Klassen, deren Erzeugen als Arbeit gilt, samt Nachfahren."',
    '        },',
    '        {',
    '          "name": "entries",',
    '          "description": "Einstiegsroutinen, z. B. auch *.RegisterModule; mit Punkt der ganze Name, sonst nur freie Routinen."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "modal-in-ide-callback",',
    '      "name": "Modaler Dialog mitten in einem IDE-Ereignis",',
    '      "description": "Ein modaler Dialog (ShowModal, MessageDlg, TaskMessageDlg, ShowMessage, TTaskDialog.Execute, Application.MessageBox, InputQuery, InputBox) oder Application.ProcessMessages in ein' +
    'em IDE-Ereignis öffnet eine Nachrichtenschleife, während die IDE mitten im Übersetzen, Speichern, Laden oder Anhalten des Debuggers steht: Wiedereintritt (zweiter Build, zweiter Speichervorgang), Noti' +
    'fier in unerwarteter Reihenfolge, Abstürze beim Schließen. Einstiegspunkte sind die public- und published-Methoden einer Klasse, die ein Interface aus der Option callbacks umsetzt, auch über Vorfahren' +
    '; ein Eintrag ist Interface.Methode (Muster mit * und ?), ohne Methodenteil zählt jede Methode (Vorgabe BeforeCompile, AfterCompile und FileNotification von IOTAIDENotifier*, alle Methoden von IOTACom' +
    'pileNotifier*, IOTADebuggerNotifier*, IOTAModuleNotifier*, IOTAEditorNotifier*). Die Regel folgt Aufrufen über den Index auch in andere Units bis maxDepth Aufrufebenen (Vorgabe 5), nur wo der Index ge' +
    'nau ein Ziel kennt: Ein Aufruf über ein Interface oder eine virtuelle Methode zählt nur mit genau einem Rumpf. Gemeldet wird jede Aufrufstelle im Einstiegspunkt, die einen Aufruf aus modalCalls erreic' +
    'ht, mit ihrer kürzesten Kette in der Meldung, auch wenn mehrere Stellen über dieselbe Routine dorthin kommen; ein Name mit Punkt trifft auch den Typ des Empfängers (mDialog.Execute mit mDialog: TTaskD' +
    'ialog). Ein Feld, eine Variable oder Eigenschaft mit einem solchen Namen ist kein Aufruf. Still bleibt alles im Aufruf einer Routine aus deferrers (Vorgabe TAtlasMainThread.Queue, ForceQueue und Post,' +
    ' TThread.Queue, ForceQueue und CreateAnonymousThread, TTask.Run, Aufrufe an einem Timer); anonyme Methoden und Methodenzeiger, die dorthin gehen, laufen nach dem Ereignis. Routinen, die einem Ereignis' +
    ' (On…) oder Timer zugewiesen werden, zählen ebenfalls nicht als Aufruf; anonyme Methoden, die an andere Routinen gehen (Schutzroutinen wie TAtlasGuard.Run), schon. Die Regel sieht keine Bedingungen (e' +
    'in Parameter, der das Fragen abschaltet), die Sicherheit ist daher mittel. Keine Korrektur: nach dem Ereignis fragen (in den Hauptthread einreihen und beim Entladen entfernen) oder vor dem Build.",',
    '      "options": [',
    '        {',
    '          "name": "callbacks",',
    '          "description": "Einstiegspunkte als Interface.Methode (Muster mit * und ?); ohne Methodenteil zählt jede public- und published-Methode einer Klasse, die das Interface umsetzt."',
    '        },',
    '        {',
    '          "name": "modalCalls",',
    '          "description": "Aufrufe, die eine Nachrichtenschleife öffnen; mit Punkt Empfänger oder sein Typ und Name (TTaskDialog.Execute), sonst der Name; Muster mit * und ?."',
    '        },',
    '        {',
    '          "name": "deferrers",',
    '          "description": "Routinen, die Übergebenes nach dem Ereignis ausführen; ihre Aufrufe samt Argumenten verfolgt die Regel nicht. Mit Punkt die letzten zwei Namensteile des Aufrufs, sonst der le' +
    'tzte; Muster mit * und ?."',
    '        },',
    '        {',
    '          "name": "maxDepth",',
    '          "description": "Aufrufebenen ab dem Einstiegspunkt, denen die Regel folgt; 0 prüft nur den Einstiegspunkt selbst."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "dunitx-test-without-assert",',
    '      "name": "DUnitX-Test ohne Assert",',
    '      "description": "Eine [Test]- oder [TestCase]-Methode, die keine Prüfung aufruft, weder selbst noch über ihre lokalen Routinen, Methoden derselben Klasse, Routinen der Unit oder freie Routinen an' +
    'derer Units, die der Symbolindex kennt (AssertTextPair aus einer gemeinsamen Testunit): Sie ist immer grün. Als Prüfung zählen Aufrufe nach assertPatterns (Vorgabe Assert.*, WillRaise*, Check*), Syste' +
    'm.Assert, TProperty.Check (Atlas.Testing.Properties) und Aufrufe an Klassen mit Assert im Namen (TRuleAssert.Reports). Tests mit [WillRaise] oder [Ignore] bleiben still. Sicherheit hoch. Korrekturen: ' +
    'Assert.Pass als Platzhalter einfügen oder zur Methode springen.",',
    '      "options": [',
    '        {',
    '          "name": "assertPatterns",',
    '          "description": "Aufrufe, die als Prüfung zählen, als Muster mit * und ?; ersetzt die Vorgabe."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "dunitx-testcase-mismatch",',
    '      "name": "TestCase passt nicht zur Methode",',
    '      "description": "Ein [TestCase], dessen Werte DUnitX der Methode nicht übergeben kann, was erst beim Testlauf auffällt: Die Zahl der Werte weicht von der Zahl der Parameter ab (DUnitX ruft über R' +
    'TTI auf, Vorgabewerte zählen nicht), ein Wert passt nicht zum Typ seines Parameters, oder die Methode hat gar keine Parameter. Geteilt wird wie bei DUnitX: an jedem Zeichen des Trennzeichens (drittes ' +
    'Argument, Vorgabe Komma; keine Anführungszeichen), ein leerer Text ergibt keinen Wert. Geprüfte Typen: Ganzzahlen (dezimal oder hex, $FF, 0xFF), Gleitkomma (Punkt oder Komma als Dezimaltrenner, DUnitX' +
    ' macht aus dem Komma einen Punkt), Boolean (True oder False) und Aufzählungen derselben Datei (über ihre Namen); andere Typen prüft die Regel nicht, ebenso Werte, die kein String-Literal sind (eine Ko' +
    'nstante, ''a'' + ''b''). Neben TestCase(''Name'', ''Werte''[, ''Trenner'']) kennt sie die neueren Formen TestCase(''Werte''[, ''Trenner''[, Trim]]) und NamedTestCase(''Name'', ''Werte''). Zwei Argumente ohne Boolean si' +
    'nd mehrdeutig, wenn das zweite weder Buchstaben noch Ziffern enthält (''],{,}'', ''/''): Ältere DUnitX-Stände kennen nur TestCase(''Name'', ''Werte''), es zählt die Lesart, deren Zahl der Werte zur Methode pa' +
    'sst. Nur in Testunits (uses DUnitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit hoch. Keine Schnellkorrektur: Was gemeint war, ist offen."',
    '    },',
    '{',
    '      "id": "dunitx-fixture-not-registered",',
    '      "name": "DUnitX-Testklasse nie registriert",',
    '      "description": "Eine Testklasse, die DUnitX nie zu sehen bekommt: Ihre Tests fehlen still. DUnitX findet Testklassen über RegisterTestFixture oder, wenn der Runner der .dpr UseRTTI := True setzt' +
    ' (Projektvorlage von DUnitX), über das Attribut [TestFixture]. 1. Nicht registriert: eine Klasse mit [Test]- bzw. [TestCase]-Methoden, die weder der initialization-Abschnitt der Unit noch eine Routine' +
    ' der Unit, die von dort aufgerufen wird, nennt (TDUnitX.RegisterTestFixture(TKlasse), eigene Helfer wie Registriere([TA, TB])) und keine andere Unit ihrer Projekte nennt, und die außerdem kein [TestFi' +
    'xture] hat oder zu einem Projekt gehört, dessen .dpr einen Runner (TDUnitX.CreateRunner) ohne UseRTTI := True anlegt. Ein Aufruf aus der Option registrationCalls in initialization (eigene Registrierfu' +
    'nktion, die alle Klassen findet) zählt für alle Klassen der Unit. Generische und abstrakte Klassen sowie Vorfahren anderer Klassen der Datei bleiben still. Schnellkorrekturen: TDUnitX.RegisterTestFixt' +
    'ure(TKlasse); in initialization ergänzen, den Abschnitt bei Bedarf anlegen; bei einem Runner mit RTTI auch [TestFixture] vor die Klasse setzen. 2. Unit in keinem Testprojekt: Die Gruppe hat Testprojek' +
    'te, aber keines enthält die Unit. Schnellkorrektur bei genau einem Testprojekt: Unit in uses der .dpr und als DCCReference in die .dproj eintragen. Nur in Testunits und nur mit bekannten Projekten der' +
    ' Gruppe; ohne sie schweigt die Regel. Sicherheit mittel.",',
    '      "options": [',
    '        {',
    '          "name": "registrationCalls",',
    '          "description": "Eigene Registrierfunktionen, die alle Testklassen einer Unit registrieren, wenn initialization sie aufruft, als Name oder Klasse.Name."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "dunitx-istrue-equality",',
    '      "name": "Assert.IsTrue mit Vergleich statt AreEqual",',
    '      "description": "Assert.IsTrue(A = B), Assert.IsFalse(A <> B), Assert.IsTrue(X = nil), Assert.IsTrue(Assigned(X)) und dasselbe mit not: Schlägt der Test fehl, meldet DUnitX nur, dass die Bedingun' +
    'g nicht gilt, ohne die verglichenen Werte. Assert.AreEqual bzw. AreNotEqual zeigt erwartet und erhalten, IsNull und IsNotNull sagen, was vorlag. Korrektur (sicher): AreEqual bzw. AreNotEqual mit der K' +
    'onstante oder dem Literal vorn als erwartetem Wert, AreSame bzw. AreNotSame bei zwei Objekten oder zwei Interfaces, IsNull bzw. IsNotNull bei nil und Assigned; ein Meldungsargument bleibt erhalten. An' +
    'geboten nur, wenn eine Überladung sicher passt: beide Seiten string, Boolean oder eine Ganzzahl bis Integer, bei nil und Assigned eine Klasse, ein Interface oder ein Zeiger. Gleitkomma (AreEqual brauc' +
    'ht eine Toleranz), Cardinal, Int64, NativeInt (Length eines dynamischen Arrays), Aufzählungen, Mengen und unbekannte Typen bekommen den Hinweis ohne Korrektur (AreEqual<T> mit ausdrücklichem Typ bzw. ' +
    'mit Toleranz). Still bleiben Records (AreEqual<T> vergleicht binär statt mit ihrem =) sowie nil und Assigned bei Methodenzeigern und -referenzen: Dafür gibt es kein passendes Assert. Nur in Testunits ' +
    '(uses DUnitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit hoch."',
    '    },',
    '{',
    '      "id": "dunitx-swapped-expected",',
    '      "name": "Erwarteter und erhaltener Wert vertauscht",',
    '      "description": "Assert.AreEqual, AreNotEqual, AreSame oder AreNotSame, deren erstes Argument weder Literal noch Konstante ist, das zweite aber schon: DUnitX erwartet den erwarteten Wert zuerst, ' +
    'die Meldung beim Fehlschlag nennt deshalb die Konstante als erhaltenen und den berechneten Wert als erwarteten Wert und führt in die Irre. Als Konstante zählen Literale, True, False, nil, deklarierte ' +
    'Konstanten und Aufzählungswerte, auch mit Vorzeichen oder über Operatoren verknüpft. Korrektur (sicher): die beiden Argumente tauschen; weitere Argumente (Meldung, Toleranz) bleiben. Aufrufe mit zwei ' +
    'Konstanten oder zwei berechneten Werten bleiben still. Nur in Testunits (uses DUnitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit hoch."',
    '    },',
    '{',
    '      "id": "dunitx-setup-not-torn-down",',
    '      "name": "Feld im Setup erzeugt, im TearDown nicht freigegeben",',
    '      "description": "Ein Feld einer Testklasse, dem die [Setup]-Methode (bzw. [SetupFixture]) ein neues Objekt zuweist (TFake.Create …) und das die passende [TearDown]-Methode (bzw. [TearDownFixture]' +
    ') weder mit Free, FreeAndNil, DisposeOf oder Destroy freigibt noch auf nil setzt: Jeder einzelne Test leckt das Objekt. Methoden derselben Klasse, die TearDown direkt aufruft, zählen mit (eine Ebene).' +
    ' Felder vom Interfacetyp (Referenzzählung) und Objekte mit Besitzer (TButton.Create(FForm)) bleiben still. Mit der Option managedFields (Vorgabe an) auch string- und dynamische Array-Felder, die Setup' +
    ' belegt und TearDown nicht leert: Der Leckmonitor von DUnitX zählt ihren Speicher jedem Test zu. Ohne TearDown-Methode gibt es eine Meldung am Setup für alle Felder. Korrektur (sicher): FreeAndNil(FFe' +
    'ld); (ohne SysUtils FFeld.Free; FFeld := nil;) bzw. FFeld := ''''; oder FFeld := nil; am Ende von TearDown; ohne TearDown legt sie die Methode samt Attribut und Deklaration an. Nur in Testunits (uses DU' +
    'nitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit mittel: Freigaben in tiefer liegenden Hilfsmethoden verfolgt die Regel nicht.",',
    '      "options": [',
    '        {',
    '          "name": "managedFields",',
    '          "description": "Auch string- und dynamische Array-Felder melden, die Setup belegt und TearDown nicht leert."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "dunitx-leak-monitor",',
    '      "name": "DUnitX-Testprogramm ohne Leckmonitor",',
    '      "description": "Ein Programm (.dpr), das DUnitX.TestFramework, aber keinen Leckmonitor von DUnitX (DUnitX.MemoryLeakMonitor.FastMM4 oder .FastMM5) verwendet: Ohne ihn misst DUnitX keine Lecks je' +
    ' Test, die Testmarken im Editor zeigen sie nie. DUnitX.MemoryLeakMonitor.Default zählt nicht, er misst nichts. Gemeldet am Eintrag DUnitX.TestFramework. Korrektur (sicher): den Monitor ins uses eintra' +
    'gen, DUnitX.MemoryLeakMonitor.FastMM5, wenn das Programm FastMM5 verwendet, sonst DUnitX.MemoryLeakMonitor.FastMM4, der auch mit dem Speichermanager der RTL ohne FastMM4.pas arbeitet. Units bleiben st' +
    'ill, ebenso ein Programm, dessen Projekt einen eigenen Monitor anmeldet (eine Unit verwendet laut Index IMemoryLeakMonitor). Sicherheit hoch."',
    '    },',
    '{',
    '      "id": "dunitx-ignore-without-reason",',
    '      "name": "[Ignore] ohne Begründung",',
    '      "description": "[Ignore] ohne Argument oder mit leerer Begründung ([Ignore('''')]): Der Testbericht sagt nicht, warum der Test nicht läuft, und später weiß niemand, ob er wieder an darf. Begründun' +
    'gen, die kein String-Literal sind (eine Konstante), gelten als vorhanden. Die Attribute werden über ihren Namen erkannt (mit oder ohne Unit und Endung Attribute), die Regel geht also auch ohne DUnitX ' +
    'im Suchpfad. Nur in Testunits (uses DUnitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit hoch. Keine Schnellkorrektur: Den Grund kennt nur, wer den Test abgeschaltet hat."',
    '    },',
    '{',
    '      "id": "dunitx-category-empty",',
    '      "name": "[Category] ohne Namen",',
    '      "description": "[Category('''')] oder ein Kategorietext nur aus Kommas und Leerzeichen ([Category('' , '')]): Der Test landet in keiner Kategorie, ein Filter wie --include findet ihn nie. Namen, die' +
    ' kein String-Literal sind, gelten als vorhanden. Die Attribute werden über ihren Namen erkannt, die Regel geht also auch ohne DUnitX im Suchpfad. Nur in Testunits (uses DUnitX.TestFramework, TestFrame' +
    'work oder TestInsight.*). Sicherheit hoch. Keine Schnellkorrektur: Die gemeinte Kategorie ist unbekannt."',
    '    },',
    '{',
    '      "id": "dunitx-fixture-without-test",',
    '      "name": "[TestFixture] ohne Test",',
    '      "description": "Eine Klasse mit [TestFixture], die keine Methode mit [Test], [TestCase], [NamedTestCase] oder [RepeatTest] und keine published-Methode hat (DUnitX nimmt published-Methoden ohne A' +
    'ttribut als Tests): Die Klasse läuft leer, der Bericht sieht grün aus. Klassen, deren Vorfahr (außer TObject) nicht in derselben Datei steht, bleiben still, ebenso Klassen, deren Vorfahr in der Datei ' +
    'Tests hat (geerbte Tests). Die Attribute werden über ihren Namen erkannt, die Regel geht also auch ohne DUnitX im Suchpfad. Nur in Testunits (uses DUnitX.TestFramework, TestFramework oder TestInsight.' +
    '*). Sicherheit mittel. Keine Schnellkorrektur."',
    '    },',
    '{',
    '      "id": "dunitx-duplicate-attribute",',
    '      "name": "Attribut doppelt",',
    '      "description": "Dasselbe DUnitX-Attribut zweimal an derselben Klasse oder Methode: [Test] [Test], [Ignore] zweimal, [TestFixture] zweimal usw. TestCase, NamedTestCase und Category dürfen mehrfac' +
    'h stehen und werden nur bei gleichen Argumenten gemeldet (der Fall liefe doppelt). Unbekannte Attribute bleiben still. Die Attribute werden über ihren Namen erkannt, die Regel geht also auch ohne DUni' +
    'tX im Suchpfad. Nur in Testunits (uses DUnitX.TestFramework, TestFramework oder TestInsight.*). Sicherheit hoch. Korrektur (sicher): das zweite entfernen, allein auf seiner Zeile samt Zeile, in einer ' +
    'Liste samt Komma."',
    '    },',
    '{',
    '      "id": "dunitx-assert-pass",',
    '      "name": "Assert.Pass verfälscht die Leckmessung",',
    '      "description": "Assert.Pass in einer Unit, die DUnitX.TestFramework einbindet (Testmethoden und ihre Hilfsroutinen). Assert.Pass beendet den Test über eine Ausnahme, deren Objekt und Meldung der' +
    ' Leckmonitor von DUnitX (DUnitX.MemoryLeakMonitor.FastMM4 oder .FastMM5) als Leck des Tests zählt. Eine echte Prüfung schreiben oder den Test abtrennen ([Ignore(''...'')] oder eigene Kategorie); für „üb' +
    'ersprungen, weil ein Werkzeug fehlt“ beendet Exit den Test ohne Ausnahme. Still in Units ohne DUnitX.TestFramework (dort ist Assert.Pass etwas anderes) und in Kommentaren und Zeichenketten. Die Schnel' +
    'lkorrektur von dunitx-test-without-assert fügt stattdessen Assert.Fail(''Prüfung fehlt''); ein, das als Prüfung zählt, aber rot bleibt. Konfidenz hoch, keine Schnellkorrektur: Was an die Stelle gehört, ' +
    'entscheidet der Mensch."',
    '    },',
    '{',
    '      "id": "dunitx-willraise-any",',
    '      "name": "Erwartete Ausnahme ohne Klasse",',
    '      "description": "Assert.WillRaise ohne Ausnahmeklasse (ein Argument oder nil als Klasse) und Assert.WillRaiseAny in einer Unit, die DUnitX.TestFramework einbindet. Der Test ist auch bei einer Zug' +
    'riffsverletzung oder einem EListError grün, obwohl der Code an ganz anderer Stelle abstürzt. Still bei Assert.WillRaise(Proc, EKlasse) und WillRaiseDescendant. Bei bewusst „irgendeiner Ausnahme“ (Fuzz' +
    '-Tests) // lsp-ignore: dunitx-willraise-any mit Begründung schreiben. Benannte Konstanten (cAny = nil) erkennt die Regel nicht. Schnellkorrektur: Besteht die anonyme Methode aus genau einem Aufruf ein' +
    'er Routine, deren Auslösungen die Analyse über den Index vollständig kennt (auch über mehrere Aufrufebenen), wird die Klasse eingesetzt: sicher bei genau einer Klasse, sonst je Klasse eine Alternative' +
    '. Die Klasse muss in der Unit sichtbar sein. Konfidenz hoch."',
    '    },',
    '{',
    '      "id": "dunitx-fixed-sleep",',
    '      "name": "Feste Wartezeit im Test",',
    '      "description": "Sleep, SleepEx oder TThread.Sleep als Anweisung einer Testmethode ([Test], [TestCase], [Setup], [TearDown] ...) außerhalb einer Schleife und einer anonymen Methode. Eine feste Wa' +
    'rtezeit „bis der Hintergrund fertig ist“ ist auf einem belasteten Rechner zu kurz und auf einem schnellen verschenkt. Stattdessen auf eine Bedingung warten: TWait.ForCondition(...) aus der Hilfs-Unit ' +
    'Atlas.Testing.Wait (Setup/Vorlagen). Still: Sleep in einer Schleife mit Abbruchbedingung, in einer anonymen Methode (Arbeit eines Hilfsthreads) und in Hilfsroutinen, die keine Testmethode sind. Bewuss' +
    'tes Warten (Zeitgeber, Fristen) mit // lsp-ignore: dunitx-fixed-sleep und Begründung. Keine Korrektur: Welche Bedingung gilt, kennt nur der Test."',
    '    },',
    '{',
    '      "id": "dunitx-category-required",',
    '      "name": "Testklasse ohne Kategorie ihres Moduls",',
    '      "description": "Eine DUnitX-Testklasse ([TestFixture]) ohne die Kategorie ihres Moduls oder mit der Kategorie eines anderen Bereichs. Ohne Kategorie lassen sich die Tests eines Moduls nicht alle' +
    'in starten (--include:Atlas.IDE.Debugger). Getestete Unit ist der Name der Testunit ohne „.Tests“; hat die Testunit keinen solchen Namen, zählen die Units ihrer uses-Klausel. Die Kategorie je Unit ste' +
    'ht in der Option categories (die erste passende Zeile gewinnt). Ohne die Option und für Units, auf die keine Zeile passt, ist die Regel stumm. Korrekturen: [Category(''...'')] über der Klasse einfügen b' +
    'zw. die Kategorie eines anderen Bereichs ersetzen. Mehrere [Category] und kommagetrennte Namen in einer Klammer zählen zusammen.",',
    '      "options": [',
    '        {',
    '          "name": "categories",',
    '          "description": "Tabelle der Kategorien, ein Objekt je Zeile: units (Muster der getesteten Units mit * und ?, die erste passende Zeile gewinnt) und category (z. B. {\"units\": \"Atlas.IDE.Deb' +
    'ugger.*\", \"category\": \"Atlas.IDE.Debugger\"})."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "unit-without-test",',
    '      "name": "Unit mit Logik ohne Testunit",',
    '      "description": "Eine Unit unter den Pfaden der Option sources, die Logik hat (eine Routine, deren Rumpf mehr ist als eine einzige Zuweisung; Interfaces, Records, Aufzählungen, Konstanten und rei' +
    'ne Zugriffe zählen nicht) und keinen Test: Keine Unit unter tests nennt sie in uses und <Unit>.Tests gibt es nicht. Gemeldet am Unit-Kopf, nur mit Projektindex. Zweiter Teil mit der Option testProject' +
    ' (ein oder mehrere Testprogramme): Eine Testunit mit [TestFixture], die in allen Testprogrammen fehlt (.dpr: <Unit> in ''...'', .dproj: DCCReference), läuft nie. Units, die bewusst ohne Test bleiben (Be' +
    'triebssystem, Netz, Einstieg), stehen mit Begründung in exceptions; eine Ausnahme, deren Unit inzwischen Tests hat, meldet die Regel als überflüssig. Ohne die Option sources ist die Regel stumm. Keine' +
    ' Korrektur: Die Tests schreibt man von Hand.",',
    '      "options": [',
    '        {',
    '          "name": "sources",',
    '          "description": "Muster der Unit-Dateien, die einen Test brauchen, relativ zur atlas.json (* und ?), z. B. Application/Source/**. Ohne die Option ist die Regel stumm."',
    '        },',
    '        {',
    '          "name": "tests",',
    '          "description": "Muster der Dateien mit Tests. Eine Unit gilt als getestet, wenn <Unit>.Tests existiert oder eine Unit hier sie in uses nennt."',
    '        },',
    '        {',
    '          "name": "testProject",',
    '          "description": "Testprogramme (.dpr oder .dproj) relativ zur atlas.json. Eine Testunit mit [TestFixture], die in keinem davon steht, läuft nie; nicht lesbare Dateien zählen nicht. Ohne Angab' +
    'e wird das nicht geprüft."',
    '        },',
    '        {',
    '          "name": "exceptions",',
    '          "description": "Units, die bewusst ohne Test bleiben, ein Objekt je Zeile: unit und reason (Begründung). Eine Ausnahme, die inzwischen Tests hat, wird gemeldet."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "co-change-missing",',
    '      "name": "Begleitänderung fehlt",',
    '      "description": "Eine Datei wurde geändert, die eine Regel unter coChange in atlas.json mit when nennt, aber keine Datei, auf die then passt, wurde mitgeändert (match any: zu keinem Muster; match' +
    ' all: nicht zu jedem), verglichen mit der Basis von AtlasServer --check . --changed [<Basis>] bzw. --diff <Ref> (Git und SVN). Typische Paare: README und Übersetzung, Schema und erzeugte Doku, Vertrag' +
    's-Interface und seine Versionsnummer. Muster sind Globs relativ zum Ordner von atlas.json (*, **, ?); eine Umbenennung zählt als Änderung des neuen Pfads, gelöschte Dateien und Dateien außerhalb des O' +
    'rdners zählen nicht. Gemeldet an der geänderten Datei A in Zeile 1, mit den fehlenden Mustern, dem Index der Regel (coChange[n]) und why. Ohne Basis keine Prüfung (Hinweis auf stderr), ohne coChange s' +
    'chweigt die Regel."',
    '    }');

implementation

end.
