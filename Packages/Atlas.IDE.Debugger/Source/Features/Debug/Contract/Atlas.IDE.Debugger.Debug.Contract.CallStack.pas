/// <summary>Rahmen des Aufrufstapels und seine Ansicht als Datentypen und Logik für das Hosting.</summary>
/// <remarks>
/// Rahmen des Aufrufstapels eines angehaltenen Threads (#517) als Datentyp für Logik und Hosting (#3093). Die
/// IDE-Schicht liest sie über IOTAThread (GetCallHeader, GetCallPos); was Atlas aus ihnen ableitet (oberster Rahmen
/// mit Quelltext, Routine aus der Kopfzeile), rechnet Atlas.IDE.Debugger.Debug.Internals.CallStack. Das Hosting
/// erreicht diese Logik über IAtlasDebugCallStackLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.CallStack;

interface

const
  /// <summary>Höchstens so viele Rahmen liest die IDE-Schicht.</summary>
  cAtlasDebugMaxFrames = 64;
  /// <summary>Serverbefehl für die Parameter einer Routine (Aufrufstapel mit Parametern, #864).</summary>
  cAtlasCallStackParamsCommand = 'atlas.server.routineParameters';

type
  TAtlasDebugFrame = record
    /// <summary>Kopfzeile wie im Fenster Aufrufstack der IDE.</summary>
    Header: string;
    /// <summary>Datei ('' = ohne Quelltext).</summary>
    FileName: string;
    /// <summary>Zeile, 1-basiert; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Eigener Code (#578): Datei im Projekt oder in debug.ownCodeFolders; setzt die IDE-Schicht.
    /// </summary>
    Own: Boolean;
    /// <summary>Rahmen mit der Kopfzeile der IDE (AHeader) und der Stelle im Quelltext ('' und 0 ohne
    /// Quelltext).</summary>
    class function Create(const AHeader, AFileName: string; ALine: Integer): TAtlasDebugFrame; static;
    /// <summary>Datei und Zeile bekannt?</summary>
    function HasSource: Boolean;
  end;

  TAtlasDebugFrames = TArray<TAtlasDebugFrame>;

  {$SCOPEDENUMS ON}
  /// <summary>Art einer Zeile der Stapelanzeige: ein Rahmen oder eine Gruppe von Bibliotheksrahmen.</summary>
  TAtlasDebugStackRowKind = (Frame, LibraryGroup);
  {$SCOPEDENUMS OFF}

  /// <summary>Zeile der Stapelanzeige: ein Rahmen oder mehrere zusammengefasste Bibliotheksrahmen.</summary>
  TAtlasDebugStackRow = record
    Kind: TAtlasDebugStackRowKind;
    /// <summary>Index des (ersten) Rahmens.</summary>
    First: Integer;
    /// <summary>Anzahl der Rahmen (1 bei Kind = Frame).</summary>
    Count: Integer;
    /// <summary>Abgeschwächt zeichnen (Bibliotheksrahmen bzw. Gruppe).</summary>
    Faded: Boolean;
  end;

  TAtlasDebugStackRows = TArray<TAtlasDebugStackRow>;

  TAtlasDebugOwnCode = record
  public const
    /// <summary>So oft setzt Atlas nach einem Hineinspringen höchstens „Bis zur Rückkehr“ fort.</summary>
    cMaxReturns = 16;
    /// <summary>Ab so vielen Bibliotheksrahmen in Folge fasst die Anzeige zusammen.</summary>
    cGroupFrom = 2;
  public
    Folders: TArray<string>;
  end;

  TAtlasCallStackParam = record
    /// <summary>Name aus der Deklaration bzw. aus „Name=Wert“; '' = unbekannt.</summary>
    Name: string;
    /// <summary>Typ laut Deklaration; '' = unbekannt.</summary>
    TypeName: string;
    /// <summary>Wert aus dem Rahmentext der IDE.</summary>
    Raw: string;
    /// <summary>Lesbarer Wert nach der Auswertung; '' = Raw zeigen.</summary>
    Value: string;
    /// <summary>Ausgewertet (auch erfolglos): nicht noch einmal fragen.</summary>
    Done: Boolean;
    /// <summary>Anders als beim letzten Halt an derselben Stelle.</summary>
    Changed: Boolean;
  end;

  TAtlasCallStackParamList = TArray<TAtlasCallStackParam>;

  /// <summary>Deklarierter Parameter laut Server.</summary>
  TAtlasCallStackDeclared = record
    Name: string;
    TypeName: string;
  end;

  TAtlasCallStackDeclaredList = TArray<TAtlasCallStackDeclared>;

  TAtlasDebugStackEntry = record
    Frame: TAtlasDebugFrame;
    Params: TAtlasCallStackParamList;
    /// <summary>Namen sind geklärt (Antwort des Servers da, oder es gibt nichts zu fragen).</summary>
    Named: Boolean;
    /// <summary>Neu oder eine andere Routine als beim letzten Halt.</summary>
    Changed: Boolean;
    /// <summary>Gehört zur Herkunft einer eingereihten Methode (#859), nicht zum Stapel des Threads.</summary>
    Origin: Boolean;
    /// <summary>Überschrift statt Rahmen (Herkunft); '' bei Rahmen.</summary>
    Caption: string;
  end;

  TAtlasDebugStackEntries = TArray<TAtlasDebugStackEntry>;

  TAtlasDebugStackView = record
  public
    Entries: TAtlasDebugStackEntries;
    /// <summary>Anzahl der Einträge der Ansicht.</summary>
    function Count: Integer;
  end;

  /// <summary>Gemerkte Stapel je Stelle (Vergleich mit dem vorigen Halt an derselben Stelle).</summary>
  IAtlasDebugStackHistory = interface
    ['{2E8A51C7-0D6B-4F93-A4E2-9C17B3D85F20}']
    /// <summary>Stapel zu seiner Stelle merken; ohne Stelle nichts.</summary>
    procedure Remember(const AStack: TAtlasDebugStackView);
    /// <summary>Wie Remember, aber nur, wenn mit ACurrent ein anderer Halt gilt als mit AShown, dem des Stapels: Der
    /// laufende Halt ist nicht der vorige.</summary>
    procedure RememberStop(const AStack: TAtlasDebugStackView; AShown, ACurrent: Integer);
    /// <summary>Gemerkter Stapel zur Stelle AKey; False ohne.</summary>
    function Previous(const AKey: string; out AStack: TAtlasDebugStackView): Boolean;
    /// <summary>Alle gemerkten Stapel vergessen.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Stellen.</summary>
    function Count: Integer;
  end;

  /// <summary>Gemerkte Suche nach den Quelltexten der Rahmen, auch erfolglose (#4573).</summary>
  IAtlasDebugSourceCache = interface
    ['{7D41B6E8-52C9-4A3F-9E07-B1F8C6A2D354}']
    /// <summary>Ergebnis der Suche nach AFileName; APath = '': gesucht und nicht gefunden. False, wenn noch nicht
    /// gesucht wurde.</summary>
    function TryGet(const AFileName: string; out APath: string): Boolean;
    /// <summary>Merkt das Ergebnis der Suche nach AFileName; APath = '': nicht gefunden.</summary>
    procedure Put(const AFileName, APath: string);
    /// <summary>Beginnt die Sitzung ANumber (IAtlasDebugPhases.SessionNumber): True und alles vergessen, wenn es
    /// eine andere ist als beim letzten Aufruf.</summary>
    function EnterSession(ANumber: Integer): Boolean;
    /// <summary>Vergisst alle Ergebnisse.</summary>
    procedure Clear;
  end;

  /// <summary>Logik des Aufrufstapels für das Hosting.</summary>
  IAtlasDebugCallStackLogic = interface
    ['{530E3D72-2B79-4D7E-8877-AD07EC3B204D}']
    /// <summary>Neue, leere Stapelhistorie (TAtlasDebugStackHistory).</summary>
    function NewStackHistory: IAtlasDebugStackHistory;
    /// <summary>Neuer, leerer Speicher für gesuchte Quelltexte (TAtlasDebugSourceCache).</summary>
    function NewSourceCache: IAtlasDebugSourceCache;
    /// <summary>Routine aus der Kopfzeile („Unit1.TForm1.Button1Click(Self=$02A3F2C0)“ →
    /// „Unit1.TForm1.Button1Click“).</summary>
    function RoutineOf(const AHeader: string): string;
    /// <summary>Index des obersten Rahmens mit Quelltext; -1 ohne.</summary>
    function FirstWithSource(const AFrames: TAtlasDebugFrames): Integer;
    /// <summary>Ordnerliste aus debug.ownCodeFolders: durch „;“ oder Zeilen getrennt, ohne leere und doppelte
    /// (Groß/klein egal), ohne abschließenden Trenner.</summary>
    function ParseOwnFolders(const AText: string): TArray<string>;
    /// <summary>Ordner dazunehmen (Projektordner); doppelte entfallen.</summary>
    procedure AddOwnFolder(var AOwnCode: TAtlasDebugOwnCode; const AFolder: string);
    /// <summary>Eigener Code aus AFolders (normalisiert, ohne doppelte).</summary>
    function NewOwnCode(const AFolders: TArray<string>): TAtlasDebugOwnCode;
    /// <summary>Liegt APath (vollständiger Pfad) unter einem der Ordner? '' ist nie eigener Code.</summary>
    function IsOwnFile(const AOwnCode: TAtlasDebugOwnCode; const APath: string): Boolean;
    /// <summary>Rahmen für den Ort im Exception-Verlauf: mit AJustMyCode der erste eigene, sonst (und ohne
    /// eigenen) der erste mit Quelltext; -1 ohne.</summary>
    function LocationIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
    /// <summary>Rahmen, zu dem Atlas nach einer Exception springt; -1 = kein Sprung (aus, kein eigener Rahmen,
    /// oder die IDE zeigt schon eigenen Code).</summary>
    function JumpIndex(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;
    /// <summary>Nach einem Hineinspringen mit „Bis zur Rückkehr“ fortsetzen? AReturns: schon so oft in Folge.
    /// </summary>
    function ShouldReturn(AJustMyCode, AStepping: Boolean; const AFrames: TAtlasDebugFrames;
      AReturns: Integer): Boolean;
    /// <summary>Zeilen der Stapelanzeige. Ohne AJustMyCode jeder Rahmen einzeln und nicht abgeschwächt.
    /// AExpanded: Startindizes aufgeklappter Gruppen.</summary>
    function OwnRows(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean;
      const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
    /// <summary>Argumente des Serverbefehls als JSON: [uri, line] (Zeile ab 0).</summary>
    function ParamArguments(const AUri: string; ALine: Integer): string;
    /// <summary>Antwort des Servers; False ohne format 1.</summary>
    function ReadParamAnswer(const AText: string; out ARoutine: string;
      out ADeclared: TAtlasCallStackDeclaredList): Boolean;
    /// <summary>Namen und Typen zuordnen: gleiche Anzahl, oder bei einer Methode (AMethod) ein Wert mehr vorn
    /// (Self). Sonst bleibt AParams unverändert; Result: zugeordnet.</summary>
    function CombineParams(var AParams: TAtlasCallStackParamList; const ADeclared: TAtlasCallStackDeclaredList;
      AMethod: Boolean): Boolean;
    /// <summary>Was Atlas für AParam auswertet; '' = nichts. Im obersten Rahmen (ATop) der Name, sonst bei einer
    /// Adresse mit bekanntem Typ eine Typumwandlung der Adresse (unabhängig vom gewählten Rahmen).</summary>
    function ParamExpression(const AParam: TAtlasCallStackParam; ATop: Boolean): string;
    /// <summary>Wert lesbar machen: String in Anführungszeichen (AStringType), lange Werte gekürzt.</summary>
    function ParamValueText(const AValue: string; AStringType: Boolean): string;
    /// <summary>Objekt: Klasse und Namensfeld („TKunde 'Meier'“); ohne Namen nur die Klasse mit Adresse.</summary>
    function ParamObjectText(const AClassName, ANameValue, AAddress: string): string;
    /// <summary>Ist ATypeName ein String-Typ (string, AnsiString, …)?</summary>
    function IsStringType(const ATypeName: string): Boolean;
    /// <summary>Sieht das Ergebnis einer Auswertung wie ein Objekt bzw. Record aus („(FName: …)“)?</summary>
    function IsStructure(const AValue: string): Boolean;
    /// <summary>Routine mit Parametern („Unit1.TForm1.Import(Anzahl = 5)“).</summary>
    function EntryText(const AEntry: TAtlasDebugStackEntry): string;
    /// <summary>„Unit1.pas:42“; '' ohne Quelltext.</summary>
    function EntryLocation(const AEntry: TAtlasDebugStackEntry): string;
    /// <summary>Ein Parameter geändert?</summary>
    function EntryParamsChanged(const AEntry: TAtlasDebugStackEntry): Boolean;
    /// <summary>Ansicht mit je einem Eintrag je Rahmen, ohne Parameter und Gruppen.</summary>
    function StackFromFrames(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView;
    /// <summary>Stelle des Halts: Datei und Zeile des obersten Rahmens mit Quelltext; '' ohne.</summary>
    function StackKey(const AStack: TAtlasDebugStackView): string;
    /// <summary>Zeilen der Anzeige; Bibliotheksrahmen gruppiert, AExpanded: aufgeklappte Gruppen.</summary>
    function StackRows(const AStack: TAtlasDebugStackView; const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
    /// <summary>Treffer unter den Rahmen der Zeile ARow.</summary>
    function StackHits(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow;
      const AQuery: string): Integer;
    /// <summary>Bibliothek einer Gruppe (VCL, RTL, FMX, Windows, …); '' bei gemischten Units.</summary>
    function StackArea(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string;
    /// <summary>Erste und letzte Routine einer Gruppe („A … B“, bei einem Rahmen nur A).</summary>
    function StackHint(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow): string;
    /// <summary>Text zum Kopieren: AMarkdown als Liste mit `Unit.pas:Zeile`, AOwnOnly nur eigene Rahmen.</summary>
    function StackCopyText(const AStack: TAtlasDebugStackView; AMarkdown, AOwnOnly: Boolean): string;
    /// <summary>Rahmen mit Quelltext, deren Parameter Atlas benennen soll: in sichtbaren Zeilen, noch ohne Namen.
    /// </summary>
    function StackUnnamed(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows): TArray<Integer>;
    /// <summary>Markiert, was sich gegenüber APrevious geändert hat (von unten her verglichen).</summary>
    procedure CompareStacks(var AStack: TAtlasDebugStackView; const APrevious: TAtlasDebugStackView);
    /// <summary>Herkunft einer eingereihten Methode (#859) hinter dem Eintrag AAfter einfügen: Überschrift
    /// ACaption, dann AFrames ohne die Bibliotheksrahmen unter dem letzten eigenen (Nachrichtenschleife,
    /// Thread-Start). Ohne Einträge davor (AAfter außerhalb) nichts.</summary>
    procedure InsertOrigin(var AStack: TAtlasDebugStackView; AAfter: Integer; const ACaption: string;
      const AFrames: TAtlasDebugFrames);
    /// <summary>Stapel noch nicht da: ARetries hochzählen; True, solange höchstens AMax Versuche.</summary>
    function RetryRead(var ARetries: Integer; AMax: Integer): Boolean;
    /// <summary>Zählt die Antwort ARequest für Rahmen AFrame noch: jüngste Anfrage (ACurrent), es wird auf sie
    /// gewartet (AWaiting) und der Rahmen besteht in AStack?</summary>
    function AcceptsParam(ARequest, ACurrent: Integer; AWaiting: Boolean; AFrame: Integer;
      const AStack: TAtlasDebugStackView): Boolean;
    /// <summary>Nächster auszuwertender Parameter in den sichtbaren Rahmen ARows: Rahmen AFrame, Parameter AParam.
    /// </summary>
    function NextParam(const AStack: TAtlasDebugStackView; const ARows: TAtlasDebugStackRows;
      out AFrame, AParam: Integer): Boolean;
    /// <summary>Objekt: Namensfeld fragen, wenn der Wert eine Adresse ist (ARaw) oder im obersten Rahmen.</summary>
    function AsksName(const ARaw: string; AFrame: Integer): Boolean;
    /// <summary>Namensfeld nur, wenn die Auswertung gelang (AOk) und es ein String ist.</summary>
    function NameOf(AOk: Boolean; const AName: string): string;
    /// <summary>Lässt sich Rahmen AIndex öffnen (vorhanden, mit Quelltext)?</summary>
    function CanOpenFrame(const AStack: TAtlasDebugStackView; AIndex: Integer): Boolean;
    /// <summary>Höchstens AMax Rahmen aus AFrames für den Vertrag.</summary>
    function StackFrames(const AStack: TAtlasDebugStackView): TAtlasDebugFrames;
  end;

implementation

{ TAtlasDebugFrame }

class function TAtlasDebugFrame.Create(const AHeader, AFileName: string; ALine: Integer): TAtlasDebugFrame;
begin
  Result.Header := AHeader;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Own := False;
end;

function TAtlasDebugFrame.HasSource: Boolean;
begin
  Result := (FileName <> '') and (Line > 0);
end;

function TAtlasDebugStackView.Count: Integer;
begin
  Result := Length(Entries);
end;

end.
