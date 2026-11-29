unit Rules.Catalog.Data.De.Packages;

// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.de.json.
// Nicht von Hand ändern.

interface

const
  cCatalogLinesDePackages: array[0..169] of string = (
    '{',
    '      "id": "implicit-package-import",',
    '      "name": "Implizit eingebundene Unit",',
    '      "description": "In einem Package (.dpk) verwendet eine Unit aus contains eine Unit, die weder in contains steht noch von einem Package aus requires geliefert wird. Der Compiler zieht sie implizi' +
    't hinein (W1033), was später zu doppelten Units führt, wenn ein anderes Package sie ebenfalls enthält. Die Schnellkorrektur nimmt die Unit in contains auf."',
    '    },',
    '{',
    '      "id": "project-files-out-of-sync",',
    '      "name": "Projektdatei und .dproj passen nicht zusammen",',
    '      "description": "Die .dpr bzw. .dpk und die .dproj daneben beschreiben dasselbe Projekt doppelt. Gemeldet wird: ein Eintrag mit in-Pfad ohne DCCReference in der .dproj, eine DCCReference auf eine' +
    ' .pas ohne Eintrag in der Projektdatei, eine DCCReference auf eine Datei, die es nicht gibt (steht sie auch in der .dpr, meldet das schon uses-unit-not-found), ein anderer Formularname im Kommentar {f' +
    'rmKunde} als im Element Form, eine MainSource, die eine andere Datei nennt, und bei Packages Abweichungen zwischen requires und den DCCReference-Einträgen auf .dcp. Pfade werden ohne Beachtung von Gro' +
    'ß-/Kleinschreibung und Trenner verglichen; DCCReference mit nicht erfüllter Condition zählt nicht. Abweichungen, die nur die .dproj betreffen, stehen am Kopf der Projektdatei mit der Zeile der .dproj.' +
    ' Ohne .dproj ist die Regel still; nur projektweit, nicht beim Tippen. Die Schnellkorrektur ergänzt die DCCReference, trägt die Unit in die Projektdatei ein bzw. gleicht das Formular in der .dproj an."',
    '    },',
    '{',
    '      "id": "project-source-layout",',
    '      "name": "Projektquelle nicht so aufgebaut, wie die IDE sie erwartet",',
    '      "description": "Die .dpr übersetzt, hat aber nicht den Aufbau, den die IDE erwartet, wenn sie die Projektquelle selbst pflegt (Units oder Formulare hinzufügen, speichern). Gemeldet wird: Der Pro' +
    'gramm- bzw. Bibliotheksname weicht vom Dateinamen ab (die IDE benennt ihn beim Speichern um; verglichen ohne Beachtung von Groß-/Kleinschreibung, Punkte gehören dazu wie in Atlas.Tests), {$R *.res} bz' +
    'w. eine andere .res fehlt (keine Versionsinfo und kein Symbol), Application.Initialize fehlt oder steht nach dem ersten Application.CreateForm, und ein Projekteintrag X in ''…'' steht in einer zweiten u' +
    'ses-Klausel (nur Einträge mit in-Pfad; eine zweite uses-Klausel ohne solche bleibt ungemeldet). Weicht der Dateiname ab, ist aber kein gültiger Bezeichner (Mein-Tool.dpr), bleibt der Name ungemeldet. ' +
    'Der Fall Initialize gilt nur für VCL- und FMX-Anwendungen (Application.CreateForm oder Vcl.Forms/FMX.Forms im uses), nicht für Konsolenprogramme, Dienste (Vcl.SvcMgr) und DUnitX-Runner. Einträge in in' +
    'aktiven {$IFDEF}-Zweigen zählen nicht. Nur projektweit, nicht beim Tippen. Schnellkorrekturen: Projekt umbenennen, {$R *.res} vor begin ergänzen (sicher), Application.Initialize vor das erste CreateFo' +
    'rm einfügen bzw. verschieben.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "description": "Geprüfte Fälle: name, resource, initialize, single-uses."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "project-unit-orphan",',
    '      "name": "Unit im Projektordner, die niemand verwendet und nirgends eingetragen ist",',
    '      "description": "Eine .pas unterhalb des Ordners eines Programms oder einer DLL wird über uses des Programms nicht erreicht und steht weder in der .dpr noch als DCCReference in der .dproj. Meist ' +
    'ein Überbleibsel nach einem Umbau oder eine vergessene Datei; manchmal gewollt (Hilfs- oder Fremd-Units), daher Standard aus (Profil strict). Mit scope projectGroup (Vorgabe) bleiben Dateien ungemelde' +
    't, die ein anderes Projekt der Projektgruppe einträgt oder erreicht (etwa das Testprojekt); mit scope project zählt nur das eigene Programm. Dateien aus exclude (Globs relativ zum Projektordner, z. B.' +
    ' Fremd/**, oder Unit-Namen) werden nicht gemeldet. Die Dateiliste stammt aus dem Uses-Graphen der Projektgruppe und aus den .pas unterhalb des Projektordners; Units ohne uses-Klausel zählen also mit. ' +
    'Gemeldet am Kopf der .dpr, eine Meldung je Datei mit relativem Pfad. Nur projektweit (--check, Hintergrundprüfung) mit vollständig geladenen Projekten, nicht beim Tippen; Packages werden nicht geprüft' +
    '. Anders als unused-unit, das eingetragene Units ohne Verwendung meldet, meldet diese Regel Dateien, die gar nicht im Projekt stehen. Abhilfe: Datei löschen, in einen Ordner außerhalb des Projekts ver' +
    'schieben oder in exclude aufnehmen.",',
    '      "options": [',
    '        {',
    '          "name": "exclude",',
    '          "description": "Dateien, die nicht gemeldet werden: Globs relativ zum Projektordner (z. B. Fremd/**) oder Unit-Namen."',
    '        },',
    '        {',
    '          "name": "scope",',
    '          "description": "Ob Verwendungen in anderen Projekten der Gruppe zählen (projectGroup) oder nur das eigene Programm (project)."',
    '        }',
    '      ]',
    '    },',
    '{',
    '      "id": "project-unit-not-listed",',
    '      "name": "Erreichte Unit fehlt im Projekt",',
    '      "description": "Ein Programm oder eine DLL erreicht über uses (interface oder implementation, auch über mehrere Stufen) eine Unit aus dem Projektordner, die weder in der uses-Liste der .dpr noch' +
    ' als DCCReference in der .dproj steht. Der Compiler findet sie nur über den Projektordner oder den Suchpfad; die IDE zeigt sie nicht in der Projektverwaltung, ihre Refactorings übergehen sie, und ein ' +
    'Umzug des Projekts bricht den Bau. Nicht gemeldet werden Units aus Suchpfaden außerhalb des Projektordners, Bibliotheken und der Installation sowie Units, die nur in inaktiven $IFDEF-Zweigen verwendet' +
    ' werden. Gemeldet in der .dpr am uses-Eintrag, mit dem die Kette beginnt; die Meldung nennt die Kette. Nur projektweit (--check, Hintergrundprüfung), nicht beim Tippen; Packages deckt implicit-package' +
    '-import ab. Die Schnellkorrektur trägt die Unit in .dpr und .dproj ein."',
    '    },',
    '{',
    '      "id": "search-path-invalid",',
    '      "name": "Doppelter oder nicht vorhandener Suchpfad in der .dproj",',
    '      "description": "Ein Eintrag in DCC_UnitSearchPath, DCC_IncludePath, DCC_ResourcePath oder DCC_ObjPath der .dproj steht doppelt oder nennt einen Ordner, den es nicht gibt. Doppelte Pfade verlangs' +
    'amen den Bau und verschleiern, welche Unit gewinnt; tote Pfade bleiben nach Umzügen stehen. Ausgewertet je Konfiguration und Plattform mit Vererbung (Base, dann Debug bzw. Release, dann deren Plattfor' +
    'mgruppe); doppelt heißt derselbe Ordner zweimal in der Kette, verglichen ohne Beachtung von Groß-/Kleinschreibung, Trenner / bzw. \\ und abschließendem Trenner, relativ zur .dproj. Eine Liste ohne $(D' +
    'CC_UnitSearchPath) ersetzt die geerbte. Der geerbte Wert selbst zählt nicht als Eintrag; Einträge mit Makros, die in der .dproj nicht gesetzt sind (etwa $(BDS) oder Umgebungsvariablen), werden nicht g' +
    'emeldet; ein fehlender Ordner mit $(Platform) oder $(Config) im Eintrag gilt als Bauausgabe (Dcu, Dcp), die erst beim Bau entsteht, und wird ebenfalls nicht gemeldet. Gemeldet am Kopf der Projektdatei' +
    ' mit Zeile der .dproj und den betroffenen Konfigurationen. Ohne .dproj still; nur projektweit, nicht beim Tippen. Die Schnellkorrektur entfernt den Eintrag samt Semikolon aus der .dproj.",',
    '      "options": [',
    '        {',
    '          "name": "paths",',
    '          "description": "Geprüfte Pfadlisten: DCC_UnitSearchPath, DCC_IncludePath, DCC_ResourcePath, DCC_ObjPath."',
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
    '      "id": "dunitx-test-without-assert",',
    '      "name": "DUnitX-Test ohne Assert",',
    '      "description": "Eine [Test]- oder [TestCase]-Methode, die keine Prüfung aufruft, weder selbst noch über ihre lokalen Routinen, Methoden derselben Klasse, Routinen der Unit oder freie Routinen an' +
    'derer Units, die der Symbolindex kennt (AssertTextPair aus einer gemeinsamen Testunit): Sie ist immer grün. Als Prüfung zählen Aufrufe nach assertPatterns (Vorgabe Assert.*, WillRaise*, Check*), Syste' +
    'm.Assert und Aufrufe an Klassen mit Assert im Namen (TRuleAssert.Reports). Tests mit [WillRaise] oder [Ignore] bleiben still. Sicherheit hoch. Korrekturen: Assert.Pass als Platzhalter einfügen oder zu' +
    'r Methode springen.",',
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
    '    }');

implementation

end.
