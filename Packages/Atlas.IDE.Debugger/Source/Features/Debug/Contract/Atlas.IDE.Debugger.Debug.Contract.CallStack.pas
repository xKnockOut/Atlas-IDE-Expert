/// <summary>Rahmen des Aufrufstapels und seine Ansicht als Datentypen und Logik für das Hosting.</summary>
/// <remarks>
/// Rahmen des Aufrufstapels eines angehaltenen Threads (#517) als Datentyp für Logik und Hosting (#3093). Die
/// IDE-Schicht liest sie über IOTAThread (GetCallHeader, GetCallPos); was Atlas aus ihnen ableitet (oberster Rahmen
/// mit Quelltext, Routine aus der Kopfzeile), rechnet Atlas.IDE.Debugger.Debug.Internals.CallStack. Das Hosting erreicht diese
/// Logik über TAtlasDebugCallStackLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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

  /// <summary>Routine ohne Parameterliste und Adresse aus einer Kopfzeile der IDE.</summary>
  TAtlasDebugRoutineOf = reference to function(const AHeader: string): string;
  /// <summary>Index eines Rahmens; -1 ohne.</summary>
  TAtlasDebugFrameIndex = reference to function(const AFrames: TAtlasDebugFrames): Integer;

  /// <summary>Gemerkte Stapel je Stelle (Vergleich mit dem vorigen Halt an derselben Stelle).</summary>
  IAtlasDebugStackHistory = interface
    ['{2E8A51C7-0D6B-4F93-A4E2-9C17B3D85F20}']
    /// <summary>Stapel zu seiner Stelle merken; ohne Stelle nichts.</summary>
    procedure Remember(const AStack: TAtlasDebugStackView);
    /// <summary>Gemerkter Stapel zur Stelle AKey; False ohne.</summary>
    function Previous(const AKey: string; out AStack: TAtlasDebugStackView): Boolean;
    /// <summary>Alle gemerkten Stapel vergessen.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Stellen.</summary>
    function Count: Integer;
  end;

  /// <summary>Neue, leere Stapelhistorie.</summary>
  TAtlasDebugStackHistoryFactory = reference to function: IAtlasDebugStackHistory;

  /// <summary>Ordnerliste aus debug.ownCodeFolders: durch „;“ oder Zeilen getrennt, ohne leere und doppelte
  /// (Groß/klein egal), ohne abschließenden Trenner.</summary>
  TAtlasDebugOwnCodeParseFolders = reference to function(const AText: string): TArray<string>;

  /// <summary>Eigener Code aus AFolders (normalisiert, ohne doppelte).</summary>
  TAtlasDebugOwnCodeNew = reference to function(const AFolders: TArray<string>): TAtlasDebugOwnCode;

  /// <summary>Ordner dazunehmen (Projektordner); doppelte entfallen.</summary>
  TAtlasDebugOwnCodeAddFolder = reference to procedure(var AOwnCode: TAtlasDebugOwnCode; const AFolder: string);

  /// <summary>Liegt APath (vollständiger Pfad) unter einem der Ordner? '' ist nie eigener Code.</summary>
  TAtlasDebugOwnCodeIsOwnFile = reference to function(const AOwnCode: TAtlasDebugOwnCode; const APath: string): Boolean;

  /// <summary>Rahmen für den Ort im Exception-Verlauf: mit AJustMyCode der erste eigene, sonst (und ohne
  /// eigenen) der erste mit Quelltext; -1 ohne.</summary>
  TAtlasDebugOwnCodeLocationIndex = reference to function(const AFrames: TAtlasDebugFrames;
    AJustMyCode: Boolean): Integer;

  /// <summary>Rahmen, zu dem Atlas nach einer Exception springt; -1 = kein Sprung (aus, kein eigener Rahmen,
  /// oder die IDE zeigt schon eigenen Code).</summary>
  TAtlasDebugOwnCodeJumpIndex = reference to function(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean): Integer;

  /// <summary>Nach einem Hineinspringen mit „Bis zur Rückkehr“ fortsetzen? AReturns: schon so oft in Folge.
  /// </summary>
  TAtlasDebugOwnCodeShouldReturn = reference to function(AJustMyCode, AStepping: Boolean;
    const AFrames: TAtlasDebugFrames; AReturns: Integer): Boolean;

  /// <summary>Zeilen der Stapelanzeige. Ohne AJustMyCode jeder Rahmen einzeln und nicht abgeschwächt.
  /// AExpanded: Startindizes aufgeklappter Gruppen.</summary>
  TAtlasDebugOwnCodeRows = reference to function(const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean;
    const AExpanded: TArray<Integer>): TAtlasDebugStackRows;

  /// <summary>Argumente des Serverbefehls als JSON: [uri, line] (Zeile ab 0).</summary>
  TAtlasCallStackParamsArguments = reference to function(const AUri: string; ALine: Integer): string;

  /// <summary>Antwort des Servers; False ohne format 1.</summary>
  TAtlasCallStackParamsReadAnswer = reference to function(const AText: string; out ARoutine: string;
    out ADeclared: TAtlasCallStackDeclaredList): Boolean;

  /// <summary>Namen und Typen zuordnen: gleiche Anzahl, oder bei einer Methode (AMethod) ein Wert mehr vorn
  /// (Self). Sonst bleibt AParams unverändert; Result: zugeordnet.</summary>
  TAtlasCallStackParamsCombine = reference to function(var AParams: TAtlasCallStackParamList;
    const ADeclared: TAtlasCallStackDeclaredList; AMethod: Boolean): Boolean;

  /// <summary>Was Atlas für AParam auswertet; '' = nichts. Im obersten Rahmen (ATop) der Name, sonst bei einer
  /// Adresse mit bekanntem Typ eine Typumwandlung der Adresse (unabhängig vom gewählten Rahmen).</summary>
  TAtlasCallStackParamsExpressionFor = reference to function(const AParam: TAtlasCallStackParam; ATop: Boolean): string;

  /// <summary>Wert lesbar machen: String in Anführungszeichen (AStringType), lange Werte gekürzt.</summary>
  TAtlasCallStackParamsValueText = reference to function(const AValue: string; AStringType: Boolean): string;

  /// <summary>Objekt: Klasse und Namensfeld („TKunde 'Meier'“); ohne Namen nur die Klasse mit Adresse.</summary>
  TAtlasCallStackParamsObjectText = reference to function(const AClassName, ANameValue, AAddress: string): string;

  /// <summary>Ist ATypeName ein String-Typ (string, AnsiString, …)?</summary>
  TAtlasCallStackParamsIsStringType = reference to function(const ATypeName: string): Boolean;

  /// <summary>Sieht das Ergebnis einer Auswertung wie ein Objekt bzw. Record aus („(FName: …)“)?</summary>
  TAtlasCallStackParamsIsStructure = reference to function(const AValue: string): Boolean;

  /// <summary>Routine mit Parametern („Unit1.TForm1.Import(Anzahl = 5)“).</summary>
  TAtlasDebugStackEntryText = reference to function(const AEntry: TAtlasDebugStackEntry): string;

  /// <summary>„Unit1.pas:42“; '' ohne Quelltext.</summary>
  TAtlasDebugStackEntryLocation = reference to function(const AEntry: TAtlasDebugStackEntry): string;

  /// <summary>Ein Parameter geändert?</summary>
  TAtlasDebugStackEntryParamsChanged = reference to function(const AEntry: TAtlasDebugStackEntry): Boolean;

  TAtlasDebugStackViewFromFrames = reference to function(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView;

  /// <summary>Stelle des Halts: Datei und Zeile des obersten Rahmens mit Quelltext; '' ohne.</summary>
  TAtlasDebugStackViewKey = reference to function(const AStack: TAtlasDebugStackView): string;

  /// <summary>Zeilen der Anzeige; Bibliotheksrahmen gruppiert, AExpanded: aufgeklappte Gruppen.</summary>
  TAtlasDebugStackViewRows = reference to function(const AStack: TAtlasDebugStackView;
    const AExpanded: TArray<Integer>): TAtlasDebugStackRows;

  /// <summary>Treffer unter den Rahmen der Zeile ARow.</summary>
  TAtlasDebugStackViewHits = reference to function(const AStack: TAtlasDebugStackView; const ARow: TAtlasDebugStackRow;
    const AQuery: string): Integer;

  /// <summary>Bibliothek einer Gruppe (VCL, RTL, FMX, Windows, …); '' bei gemischten Units.</summary>
  TAtlasDebugStackViewArea = reference to function(const AStack: TAtlasDebugStackView;
    const ARow: TAtlasDebugStackRow): string;

  /// <summary>Erste und letzte Routine einer Gruppe („A … B“, bei einem Rahmen nur A).</summary>
  TAtlasDebugStackViewHint = reference to function(const AStack: TAtlasDebugStackView;
    const ARow: TAtlasDebugStackRow): string;

  /// <summary>Text zum Kopieren: AMarkdown als Liste mit `Unit.pas:Zeile`, AOwnOnly nur eigene Rahmen.</summary>
  TAtlasDebugStackViewCopyText = reference to function(const AStack: TAtlasDebugStackView; AMarkdown,
    AOwnOnly: Boolean): string;

  /// <summary>Rahmen mit Quelltext, deren Parameter Atlas benennen soll: in sichtbaren Zeilen, noch ohne Namen.
  /// </summary>
  TAtlasDebugStackViewUnnamed = reference to function(const AStack: TAtlasDebugStackView;
    const ARows: TAtlasDebugStackRows): TArray<Integer>;

  /// <summary>Markiert, was sich gegenüber APrevious geändert hat (von unten her verglichen).</summary>
  TAtlasDebugStackViewCompareWith = reference to procedure(var AStack: TAtlasDebugStackView;
    const APrevious: TAtlasDebugStackView);

  /// <summary>Herkunft einer eingereihten Methode (#859) hinter dem Eintrag AAfter einfügen: Überschrift
  /// ACaption, dann AFrames ohne die Bibliotheksrahmen unter dem letzten eigenen (Nachrichtenschleife,
  /// Thread-Start). Ohne Einträge davor (AAfter außerhalb) nichts.</summary>
  TAtlasDebugStackViewInsertOrigin = reference to procedure(var AStack: TAtlasDebugStackView; AAfter: Integer;
    const ACaption: string; const AFrames: TAtlasDebugFrames);

  /// <summary>Stapel noch nicht da: ARetries hochzählen; True, solange höchstens AMax Versuche.</summary>
  TAtlasCallStackFlowRetry = reference to function(var ARetries: Integer; AMax: Integer): Boolean;

  /// <summary>Zählt die Antwort ARequest für Rahmen AFrame noch: jüngste Anfrage (ACurrent), es wird auf sie
  /// gewartet (AWaiting) und der Rahmen besteht in AStack?</summary>
  TAtlasCallStackFlowAccepts = reference to function(ARequest, ACurrent: Integer; AWaiting: Boolean; AFrame: Integer;
    const AStack: TAtlasDebugStackView): Boolean;

  /// <summary>Nächster auszuwertender Parameter in den sichtbaren Rahmen ARows: Rahmen AFrame, Parameter AParam.
  /// </summary>
  TAtlasCallStackFlowNextParam = reference to function(const AStack: TAtlasDebugStackView;
    const ARows: TAtlasDebugStackRows; out AFrame, AParam: Integer): Boolean;

  /// <summary>Objekt: Namensfeld fragen, wenn der Wert eine Adresse ist (ARaw) oder im obersten Rahmen.</summary>
  TAtlasCallStackFlowAsksName = reference to function(const ARaw: string; AFrame: Integer): Boolean;

  /// <summary>Namensfeld nur, wenn die Auswertung gelang (AOk) und es ein String ist.</summary>
  TAtlasCallStackFlowNameOf = reference to function(AOk: Boolean; const AName: string): string;

  /// <summary>Lässt sich Rahmen AIndex öffnen (vorhanden, mit Quelltext)?</summary>
  TAtlasCallStackFlowCanOpen = reference to function(const AStack: TAtlasDebugStackView; AIndex: Integer): Boolean;


  TAtlasDebugStackViewFrames = reference to function(const AStack: TAtlasDebugStackView): TAtlasDebugFrames;

  /// <summary>Logik des Aufrufstapels für das Hosting.</summary>
  TAtlasDebugCallStackLogic = record
    /// <summary>Neue, leere Stapelhistorie (TAtlasDebugStackHistory).</summary>
    NewStackHistory: TAtlasDebugStackHistoryFactory;
    /// <summary>Routine aus der Kopfzeile („Unit1.TForm1.Button1Click(Self=$02A3F2C0)“ →
    /// „Unit1.TForm1.Button1Click“).</summary>
    RoutineOf: TAtlasDebugRoutineOf;
    /// <summary>Index des obersten Rahmens mit Quelltext; -1 ohne.</summary>
    FirstWithSource: TAtlasDebugFrameIndex;
    /// <summary>Ordnerliste aus debug.ownCodeFolders: durch „;“ oder Zeilen getrennt, ohne leere und doppelte
    /// (Groß/klein egal), ohne abschließenden Trenner.</summary>
    ParseOwnFolders: TAtlasDebugOwnCodeParseFolders;
    /// <summary>Ordner dazunehmen (Projektordner); doppelte entfallen.</summary>
    AddOwnFolder: TAtlasDebugOwnCodeAddFolder;
    /// <summary>Eigener Code aus AFolders (normalisiert, ohne doppelte).</summary>
    NewOwnCode: TAtlasDebugOwnCodeNew;
    /// <summary>Liegt APath (vollständiger Pfad) unter einem der Ordner? '' ist nie eigener Code.</summary>
    IsOwnFile: TAtlasDebugOwnCodeIsOwnFile;
    /// <summary>Rahmen für den Ort im Exception-Verlauf: mit AJustMyCode der erste eigene, sonst (und ohne
    /// eigenen) der erste mit Quelltext; -1 ohne.</summary>
    LocationIndex: TAtlasDebugOwnCodeLocationIndex;
    /// <summary>Rahmen, zu dem Atlas nach einer Exception springt; -1 = kein Sprung (aus, kein eigener Rahmen,
    /// oder die IDE zeigt schon eigenen Code).</summary>
    JumpIndex: TAtlasDebugOwnCodeJumpIndex;
    /// <summary>Nach einem Hineinspringen mit „Bis zur Rückkehr“ fortsetzen? AReturns: schon so oft in Folge.
    /// </summary>
    ShouldReturn: TAtlasDebugOwnCodeShouldReturn;
    /// <summary>Zeilen der Stapelanzeige. Ohne AJustMyCode jeder Rahmen einzeln und nicht abgeschwächt.
    /// AExpanded: Startindizes aufgeklappter Gruppen.</summary>
    OwnRows: TAtlasDebugOwnCodeRows;
    /// <summary>Argumente des Serverbefehls als JSON: [uri, line] (Zeile ab 0).</summary>
    ParamArguments: TAtlasCallStackParamsArguments;
    /// <summary>Antwort des Servers; False ohne format 1.</summary>
    ReadParamAnswer: TAtlasCallStackParamsReadAnswer;
    /// <summary>Namen und Typen zuordnen: gleiche Anzahl, oder bei einer Methode (AMethod) ein Wert mehr vorn
    /// (Self). Sonst bleibt AParams unverändert; Result: zugeordnet.</summary>
    CombineParams: TAtlasCallStackParamsCombine;
    /// <summary>Was Atlas für AParam auswertet; '' = nichts. Im obersten Rahmen (ATop) der Name, sonst bei einer
    /// Adresse mit bekanntem Typ eine Typumwandlung der Adresse (unabhängig vom gewählten Rahmen).</summary>
    ParamExpression: TAtlasCallStackParamsExpressionFor;
    /// <summary>Wert lesbar machen: String in Anführungszeichen (AStringType), lange Werte gekürzt.</summary>
    ParamValueText: TAtlasCallStackParamsValueText;
    /// <summary>Objekt: Klasse und Namensfeld („TKunde 'Meier'“); ohne Namen nur die Klasse mit Adresse.</summary>
    ParamObjectText: TAtlasCallStackParamsObjectText;
    /// <summary>Ist ATypeName ein String-Typ (string, AnsiString, …)?</summary>
    IsStringType: TAtlasCallStackParamsIsStringType;
    /// <summary>Sieht das Ergebnis einer Auswertung wie ein Objekt bzw. Record aus („(FName: …)“)?</summary>
    IsStructure: TAtlasCallStackParamsIsStructure;
    /// <summary>Routine mit Parametern („Unit1.TForm1.Import(Anzahl = 5)“).</summary>
    EntryText: TAtlasDebugStackEntryText;
    /// <summary>„Unit1.pas:42“; '' ohne Quelltext.</summary>
    EntryLocation: TAtlasDebugStackEntryLocation;
    /// <summary>Ein Parameter geändert?</summary>
    EntryParamsChanged: TAtlasDebugStackEntryParamsChanged;
    StackFromFrames: TAtlasDebugStackViewFromFrames;
    /// <summary>Stelle des Halts: Datei und Zeile des obersten Rahmens mit Quelltext; '' ohne.</summary>
    StackKey: TAtlasDebugStackViewKey;
    /// <summary>Zeilen der Anzeige; Bibliotheksrahmen gruppiert, AExpanded: aufgeklappte Gruppen.</summary>
    StackRows: TAtlasDebugStackViewRows;
    /// <summary>Treffer unter den Rahmen der Zeile ARow.</summary>
    StackHits: TAtlasDebugStackViewHits;
    /// <summary>Bibliothek einer Gruppe (VCL, RTL, FMX, Windows, …); '' bei gemischten Units.</summary>
    StackArea: TAtlasDebugStackViewArea;
    /// <summary>Erste und letzte Routine einer Gruppe („A … B“, bei einem Rahmen nur A).</summary>
    StackHint: TAtlasDebugStackViewHint;
    /// <summary>Text zum Kopieren: AMarkdown als Liste mit `Unit.pas:Zeile`, AOwnOnly nur eigene Rahmen.</summary>
    StackCopyText: TAtlasDebugStackViewCopyText;
    /// <summary>Rahmen mit Quelltext, deren Parameter Atlas benennen soll: in sichtbaren Zeilen, noch ohne Namen.
    /// </summary>
    StackUnnamed: TAtlasDebugStackViewUnnamed;
    /// <summary>Markiert, was sich gegenüber APrevious geändert hat (von unten her verglichen).</summary>
    CompareStacks: TAtlasDebugStackViewCompareWith;
    /// <summary>Herkunft einer eingereihten Methode (#859) hinter dem Eintrag AAfter einfügen: Überschrift
    /// ACaption, dann AFrames ohne die Bibliotheksrahmen unter dem letzten eigenen (Nachrichtenschleife,
    /// Thread-Start). Ohne Einträge davor (AAfter außerhalb) nichts.</summary>
    InsertOrigin: TAtlasDebugStackViewInsertOrigin;
    /// <summary>Stapel noch nicht da: ARetries hochzählen; True, solange höchstens AMax Versuche.</summary>
    RetryRead: TAtlasCallStackFlowRetry;
    /// <summary>Zählt die Antwort ARequest für Rahmen AFrame noch: jüngste Anfrage (ACurrent), es wird auf sie
    /// gewartet (AWaiting) und der Rahmen besteht in AStack?</summary>
    AcceptsParam: TAtlasCallStackFlowAccepts;
    /// <summary>Nächster auszuwertender Parameter in den sichtbaren Rahmen ARows: Rahmen AFrame, Parameter AParam.
    /// </summary>
    NextParam: TAtlasCallStackFlowNextParam;
    /// <summary>Objekt: Namensfeld fragen, wenn der Wert eine Adresse ist (ARaw) oder im obersten Rahmen.</summary>
    AsksName: TAtlasCallStackFlowAsksName;
    /// <summary>Namensfeld nur, wenn die Auswertung gelang (AOk) und es ein String ist.</summary>
    NameOf: TAtlasCallStackFlowNameOf;
    /// <summary>Lässt sich Rahmen AIndex öffnen (vorhanden, mit Quelltext)?</summary>
    CanOpenFrame: TAtlasCallStackFlowCanOpen;
    StackFrames: TAtlasDebugStackViewFrames;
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
