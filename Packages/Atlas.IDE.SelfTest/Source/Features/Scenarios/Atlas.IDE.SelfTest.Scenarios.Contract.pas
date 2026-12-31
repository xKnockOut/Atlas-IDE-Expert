/// <summary>Szenarien des Selbsttests: Werte und Schnittstellen zwischen Lesen, Abgleichen, Ablauf, Fenster und
/// Bericht.</summary>
/// <remarks>
/// Szenarien des Selbsttests (#3638): die Werte, die zwischen Lesen, Abgleichen, Ablauf, Fenster und Bericht wandern.
/// Ein Szenario ist eine Kennung mit Titel und Bereich, einer Stelle in einer Datei des Demo-Projekts, Schritten
/// (Atlas-Befehl, Taste, Warten auf einen Prüfpunkt, Modul ab- und anmelden, Störung) und Erwartungen an Prüfpunkte
/// (Atlas.IDE.Base.Foundation.SelfTest). Ein Szenario mit Fehler in seiner Datei wird nicht abgebrochen, sondern als
/// Invalid gemeldet (Invalid trägt den Grund). Das Ergebnis eines Szenarios nennt Erwartetes und Erhaltenes als Daten,
/// nicht als Satz: Fenster (Sprache der Oberfläche), Bericht und MCP-Werkzeug formulieren es selbst. Nur Werte, keine
/// Abläufe.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.SelfTest;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Schritts: Atlas-Befehl ausführen, Taste drücken, auf einen Prüfpunkt warten, eine Bedingung
  /// eine Zeit lang halten, ein Modul ab- oder anmelden (#3926), eine Störung auslösen (#4013), die
  /// Messung von hang.max neu beginnen (#4381).</summary>
  TAtlasScenarioStepKind = (Command, Key, WaitFor, Hold, Unload, Load, Fault, Restart);

  /// <summary>Vergleich eines Prüfpunkts mit der Vorgabe: Text enthalten (bei einer Liste in einem Eintrag),
  /// gleich (Text oder ganze Liste), Eintrag der Liste gleich, Anzahl (Einträge, bei Text 0 oder 1) gleich,
  /// mindestens, leer, nicht leer, Zahl kleiner als bzw. mindestens (ein Text als Zahl, bei einer Liste die
  /// Anzahl).</summary>
  TAtlasScenarioCompare = (Contains, Same, HasItem, CountIs, CountAtLeast, IsEmpty, NotEmpty, Below, AtLeast);

  /// <summary>Wie ein Szenario seine Stelle in der Datei angibt: gar nicht (Schreibmarke bleibt), Zeile und
  /// Spalte oder „hinter Text“.</summary>
  TAtlasScenarioPlaceKind = (None, Position, AfterText);

  /// <summary>Stand eines Szenarios: noch nicht gelaufen, läuft, bestanden, fehlgeschlagen, Handschritt,
  /// ungültig (Fehler in der Datei).</summary>
  TAtlasScenarioOutcome = (NotRun, Running, Passed, Failed, Manual, Invalid);

  /// <summary>Woran ein Szenario scheiterte: nichts, Prüfpunkt hatte einen anderen Wert, Prüfpunkt wurde nie
  /// bereit, Erwartung erfüllt, aber nach der Höchstzeit, Ausnahme im Protokoll, Schritt nicht ausführbar, Lauf
  /// abgebrochen.</summary>
  TAtlasScenarioFailureKind = (None, Mismatch, NotReady, TooSlow, LogException, StepFailed, Aborted);
{$SCOPEDENUMS OFF}

  /// <summary>Bedingung an einen Prüfpunkt: Probe (Kennung, z. B. completion.items), Argument ('' ohne), die Art
  /// des Vergleichs und die Vorgabe. Text gilt für Contains, Same (als Text) und HasItem; Same mit Liste
  /// (SameList) vergleicht Texts; Number gilt für CountIs, CountAtLeast, Below und AtLeast.</summary>
  TAtlasScenarioCondition = record
    Probe: string;
    Argument: string;
    Compare: TAtlasScenarioCompare;
    Text: string;
    SameList: Boolean;
    Texts: TArray<string>;
    Number: Integer;
  end;

  /// <summary>Ein Schritt. Command trägt je nach Kind die Kennung des Atlas-Befehls (Befehlsliste in Base), das
  /// Tastenkürzel als Text („Ctrl+Space“), die Kennung des Moduls (Unload, Load) oder den Namen der Störung. WaitFor
  /// wartet, bis Condition gilt, höchstens TimeoutMs (0 = Vorgabe des Szenarios). Hold: Condition muss ForMs lang
  /// gelten und scheitert, sobald sie es nicht tut. WholePackage: Unload entlädt das Package, statt das Modul nur
  /// abzumelden. Fault sind die Angaben der Störung.</summary>
  TAtlasScenarioStep = record
    Kind: TAtlasScenarioStepKind;
    Command: string;
    Condition: TAtlasScenarioCondition;
    TimeoutMs: Integer;
    ForMs: Integer;
    WholePackage: Boolean;
    Fault: TAtlasFault;
  end;

  /// <summary>Erwartung am Ende der Schritte: Condition muss gelten, in höchstens MaxMs nach dem letzten
  /// Schritt (0 = keine Höchstzeit; gewartet wird dann bis zur Zeitgrenze des Szenarios).</summary>
  TAtlasScenarioExpectation = record
    Condition: TAtlasScenarioCondition;
    MaxMs: Integer;
  end;

  /// <summary>Stelle in der Datei des Szenarios. Position: Line und Column (beide ab 1); AfterText: Cursor
  /// direkt hinter dem Vorkommen Occurrence (ab 1) von Text.</summary>
  TAtlasScenarioPlace = record
    Kind: TAtlasScenarioPlaceKind;
    Line: Integer;
    Column: Integer;
    Text: string;
    Occurrence: Integer;
  end;

  /// <summary>Ein Szenario. Project und FileName stehen so, wie die Szenariodatei sie nennt (Project relativ zum
  /// Ordner der Szenariodatei, FileName relativ zum Ordner des Projekts). Ein Invalid ungleich '' nennt den Grund eines
  /// Fehlers in der Datei; die übrigen Felder sind dann so weit gefüllt, wie die Datei es hergab. SourceFile und
  /// SourceLine zeigen auf die Szenariodatei (Zeile der Kennung, ab 1; 0 = unbekannt). ForEachModule: Aus dem Szenario
  /// wird je angemeldetem Modul eins (TAtlasScenarioModules), ohne die in ExcludedModules. ReadyTimeoutMs: So lange
  /// wartet das Szenario höchstens auf „Atlas ist bereit“; 0 = Vorgabe des Ablaufs.</summary>
  TAtlasScenario = record
    Id: string;
    Title: string;
    Area: string;
    Project: string;
    FileName: string;
    Place: TAtlasScenarioPlace;
    Steps: TArray<TAtlasScenarioStep>;
    Expectations: TArray<TAtlasScenarioExpectation>;
    NoLogException: Boolean;
    TimeoutMs: Integer;
    ReadyTimeoutMs: Integer;
    Manual: Boolean;
    ManualText: string;
    ForEachModule: Boolean;
    ExcludedModules: TArray<string>;
    Invalid: string;
    SourceFile: string;
    SourceLine: Integer;
  end;

  /// <summary>Ein Satz von Szenarien aus einer Datei (z. B. Rauchtests). Id wählt ATLAS_SELFTEST. Project und
  /// TimeoutMs sind die Vorgaben der Szenarien des Satzes, ReadyTimeoutMs gilt für alle (0 = Vorgabe des
  /// Ablaufs).</summary>
  TAtlasScenarioSet = record
    Id: string;
    Title: string;
    SourceFile: string;
    Project: string;
    TimeoutMs: Integer;
    ReadyTimeoutMs: Integer;
    Scenarios: TArray<TAtlasScenario>;
  end;

  /// <summary>Warum ein Szenario scheiterte, als Daten: Kind, Probe (Kennung), Compare, ExpectedText und
  /// ActualText (Vorgabe und Wert, Listen als „[a, b]“), ElapsedMs seit dem letzten Schritt, MaxMs der
  /// Erwartung, Message (Ausnahme, Schritt oder Protokollzeile im Klartext) und StepNumber (ab 1) bei einem
  /// Schritt.</summary>
  TAtlasScenarioFailure = record
    Kind: TAtlasScenarioFailureKind;
    Probe: string;
    Compare: TAtlasScenarioCompare;
    ExpectedText: string;
    ActualText: string;
    ElapsedMs: Integer;
    MaxMs: Integer;
    Message: string;
    StepNumber: Integer;
  end;

  /// <summary>Ergebnis eines Szenarios. DurationMs: Dauer des Laufs; StepNumber von StepCount: wo das Szenario
  /// stand (0 vor dem ersten Schritt), StepText nennt den Schritt; LogExcerpt: die Zeilen des atlas.log seit
  /// Beginn des Szenarios, höchstens die letzten, bei Ausnahme im Protokoll.</summary>
  TAtlasScenarioResult = record
    Id: string;
    Outcome: TAtlasScenarioOutcome;
    DurationMs: Integer;
    Failure: TAtlasScenarioFailure;
    StepNumber: Integer;
    StepCount: Integer;
    StepText: string;
    LogExcerpt: TArray<string>;
  end;

  /// <summary>Eine Taste: Code ist der Code der virtuellen Taste von Windows (VK_…), dazu die gehaltenen
  /// Umschalttasten. Den Text („Ctrl+Space“) liest Atlas.IDE.SelfTest.Scenarios.Internals.Keys.</summary>
  TAtlasScenarioKey = record
    Code: Word;
    Ctrl: Boolean;
    Shift: Boolean;
    Alt: Boolean;
  end;

  /// <summary>Was ein Szenario an der IDE stört: Module ab- und wieder anmelden (#3926), Störungen auslösen (#4013),
  /// und am Ende alles zurück (SPI; der Adapter des Moduls bedient die Verträge von Base, Tests eine Attrappe). Alles
  /// läuft im Hauptthread. Fehler kommen als Rückgabe False mit Text in AError, nie als Ausnahme.</summary>
  IAtlasScenarioDisruption = interface
    ['{54C8BA60-5FB3-4707-8F8A-2F2C01342E5B}']
    /// <summary>Kennungen der Module, die sich ab- und anmelden lassen; leer, wenn Base das nicht anbietet.
    /// </summary>
    function Modules: TArray<string>;
    /// <summary>Meldet das Modul AModuleId ab; AWholePackage entlädt stattdessen sein Package.</summary>
    function UnloadModule(const AModuleId: string; AWholePackage: Boolean; out AError: string): Boolean;
    /// <summary>Meldet das Modul AModuleId wieder an bzw. lädt sein Package.</summary>
    function LoadModule(const AModuleId: string; out AError: string): Boolean;
    /// <summary>Löst AFault aus: sofort (Server) oder beim nächsten passenden Aufruf.</summary>
    function InjectFault(const AFault: TAtlasFault; out AError: string): Boolean;
    /// <summary>Stellt den Ausgangszustand her: offene Störungen verwerfen, abgemeldete Module anmelden, was durch
    /// Störungen abgeschaltet wurde, wieder einschalten. AError nennt, was nicht gelang.</summary>
    function Restore(out AError: string): Boolean;
  end;

  /// <summary>Was der Ablauf von der laufenden IDE braucht (SPI; der Adapter des Moduls bedient die Open Tools API,
  /// die Befehle und Tasten der Module und die Prüfpunkte, Tests eine Attrappe). Alles läuft im Hauptthread und
  /// kehrt sofort zurück: Wartet etwas, fragt der Ablauf später noch einmal. Fehler meldet die Methode als
  /// Rückgabe False mit Text in AError, nie als Ausnahme (eine Ausnahme bricht nur das Szenario ab).</summary>
  IAtlasScenarioHost = interface
    ['{7B0E2A6D-5C41-4B8E-9F3A-2D6C8E41A0B7}']
    /// <summary>Zeit in Millisekunden, nur steigend (nicht die Uhrzeit); der Ablauf misst damit alle Zeiten.
    /// </summary>
    function NowMs: Int64;
    /// <summary>Ist Atlas bereit (Server läuft und hat indiziert)? Sonst False und der Grund in der Sprache der
    /// Oberfläche, z. B. „Server indexiert (62 %)“.</summary>
    function IsReady(out AReason: string): Boolean;
    /// <summary>Datei AFilePath im Editor öffnen (vorher das Projekt AProjectPath, wenn es nicht schon offen ist;
    /// '' = kein Projekt nötig). AText ist der Text der Editoransicht.</summary>
    function OpenFile(const AProjectPath, AFilePath: string; out AText, AError: string): Boolean;
    /// <summary>Schreibmarke der obersten Editoransicht auf Zeile und Zeichenindex (beide ab 0) setzen.</summary>
    function MoveCaret(ALine, ACharacter: Integer; out AError: string): Boolean;
    /// <summary>Atlas-Befehl AId (Befehlsliste in Base) auslösen.</summary>
    function RunCommand(const AId: string; out AError: string): Boolean;
    /// <summary>Taste AKey („Ctrl+Space“) im Editor drücken.</summary>
    function PressKey(const AKey: TAtlasScenarioKey; out AError: string): Boolean;
    /// <summary>Meldet ein laufendes Modul den Prüfpunkt AId?</summary>
    function HasProbe(const AId: string): Boolean;
    /// <summary>Prüfpunkt AId mit Argument AArgument lesen; nicht bereit, wenn es ihn nicht gibt.</summary>
    function ReadProbe(const AId, AArgument: string): TAtlasSelfTestValue;
    /// <summary>Stand des Protokolls atlas.log (Zahl der Zeilen oder Bytes, nur steigend).</summary>
    function LogMark: Int64;
    /// <summary>Zeilen, die seit AMark im Protokoll dazukamen.</summary>
    function LogLinesSince(AMark: Int64): TArray<string>;
    /// <summary>Module und Störungen; nie nil.</summary>
    function Disruption: IAtlasScenarioDisruption;
  end;

  /// <summary>Was die Sitzung des Selbsttests sonst von der IDE braucht (SPI; der Adapter des Moduls bedient die Open
  /// Tools API, das Dateisystem und den Zeitgeber, Tests eine Attrappe). Alles läuft im Hauptthread.</summary>
  IAtlasSelfTestEnvironment = interface
    ['{5D2C8F13-6B4A-47E0-A1C9-3E7B90D2F4A8}']
    /// <summary>Ordner der Szenariodateien (Tests\Ide\Scenarios neben der Projektgruppe); '' unbekannt.</summary>
    function ScenarioFolder: string;
    /// <summary>Version von Atlas („2.5.0“); '' unbekannt.</summary>
    function AtlasVersion: string;
    /// <summary>Uhrzeit jetzt in Ortszeit (für „heute 15:42“) und in UTC (für den Bericht).</summary>
    function Now: TDateTime;
    /// <summary>Uhrzeit jetzt in UTC (für den Bericht).</summary>
    function NowUtc: TDateTime;
    /// <summary>Fragt nach der Datei für den Bericht (Vorschlag ADefaultName); False bei Abbruch.</summary>
    function ChooseReportFile(const ADefaultName: string; out AFileName: string): Boolean;
    /// <summary>Schreibt den Bericht atomar (ganz oder gar nicht); bei Fehler False und der Grund in AError.</summary>
    function WriteReport(const AFileName, AText: string; out AError: string): Boolean;
    /// <summary>Öffnet AFileName im Editor an Zeile ALine (ab 1; 0 = Anfang).</summary>
    procedure OpenAt(const AFileName: string; ALine: Integer);
    /// <summary>Die Sitzung will während eines Laufs regelmäßig (etwa alle 100 ms) Tick aufgerufen bekommen.</summary>
    procedure SetTicking(AOn: Boolean);
    /// <summary>Ordner, in den der Lauf ohne Bedienung seinen Bericht legt (%LOCALAPPDATA%\Atlas\selftest).</summary>
    function ReportFolder: string;
    /// <summary>Hat die IDE ihr Hauptfenster und nimmt Befehle an? Davor beginnt der Lauf ohne Bedienung nicht.
    /// </summary>
    function IdeReady: Boolean;
    /// <summary>Beendet die IDE regulär (am Ende des Laufs ohne Bedienung).</summary>
    procedure CloseIde;
  end;

  /// <summary>Ein Lauf über eine Liste von Szenarien, ohne eigene Schleife und ohne Zeitgeber: Der Aufrufer ruft
  /// Advance in kurzen Abständen im Hauptthread auf (API; angeboten über IAtlasScenarioService.NewRun).</summary>
  IAtlasScenarioRun = interface
    ['{8F6D2B71-93C4-4E0A-B5D8-1A7C40E96F32}']
    /// <summary>Wer den Lauf beobachtet: AOnScenarioStarted und AOnScenarioFinished bekommen den Index in der Liste,
    /// AOnFinished meldet das Ende (auch nach Stop). nil löst den Beobachter.</summary>
    procedure Observe(const AOnScenarioStarted, AOnScenarioFinished: TProc<Integer>; const AOnFinished: TProc);
    /// <summary>Lauf beginnen (oder von vorn, wenn er zu Ende war); ohne Wirkung, solange er läuft.</summary>
    procedure Start;
    /// <summary>So weit weitermachen, wie es ohne Warten geht. Gibt zurück, ob der Lauf noch läuft.</summary>
    function Advance: Boolean;
    /// <summary>Lauf abbrechen: Das laufende Szenario scheitert, die übrigen bleiben ohne Lauf.</summary>
    procedure Stop;
    /// <summary>Ergebnisse in der Reihenfolge der Szenarien; noch nicht gelaufene stehen auf NotRun.</summary>
    function Results: TArray<TAtlasScenarioResult>;
    /// <summary>Index des laufenden Szenarios (-1 vor dem Start).</summary>
    function Index: Integer;
    /// <summary>Wartet der Lauf darauf, dass Atlas bereit wird? Der Grund steht in WaitReason.</summary>
    function Waiting: Boolean;
    /// <summary>Warum Atlas noch nicht bereit ist, in der Sprache der Oberfläche; '' ohne Warten.</summary>
    function WaitReason: string;
  end;

  /// <summary>Was die Szenarien der Shell anbieten: Sätze lesen, die Datei eines Szenarios finden, einen Lauf beginnen
  /// (API; umgesetzt in Atlas.IDE.SelfTest.Scenarios.Providers.Service).</summary>
  IAtlasScenarioService = interface
    ['{2C95E1A4-7D38-4F6B-9A0E-C3B81F5D7264}']
    /// <summary>Alle Sätze (*.json) im Ordner AFolder, nach Dateiname geordnet; ohne Ordner leer. Szenarien „je Modul“
    /// sind auf AModules aufgeteilt (Kennungen der Module, die sich abmelden lassen).</summary>
    function ReadSets(const AFolder: string; const AModules: TArray<string>): TArray<TAtlasScenarioSet>;
    /// <summary>Voller Pfad der Datei eines Szenarios; '' ohne Datei.</summary>
    function FilePath(const AScenario: TAtlasScenario): string;
    /// <summary>Neuer Lauf über AScenarios in ihrer Reihenfolge; er beginnt erst mit Start.</summary>
    function NewRun(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>): IAtlasScenarioRun;
  end;

implementation

end.
