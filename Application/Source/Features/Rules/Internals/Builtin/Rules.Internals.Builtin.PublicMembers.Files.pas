/// <summary>Dateien und Syntaxbäume für unused-public-member: Kandidaten nach dem Wortindex, Bäume je Lauf und Namen je
/// Datei für die Suche ohne Namensauflösung.</summary>
/// <remarks>
/// Welche Dateien des Suchbereichs muss unused-public-member für ein Symbol ansehen, und welche Syntaxbäume hat sie
/// schon? Gemessen (08.12.2026, 150 Units, kalter Lauf): Die Regel fragte für jedes öffentliche Symbol jede Datei
/// des Projekts einzeln, ob der Name darin vorkommt, und parste jede Datei mit Treffer für jedes Symbol neu. Beides
/// zusammen war fast die ganze Laufzeit der Regel.
///
/// Der Wortindex des Index (ISymbolIndex.UsageFiles) nennt die Dateien mit dem Namen direkt. Dateien, über die er
/// nichts sagt (nicht im Index, ohne gezählte Verwendungen, mit Include-Dateien), bleiben immer Kandidaten; der
/// Aufrufer prüft jeden Kandidaten weiter wie bisher. Die Bäume hält TPublicMemberTrees für einen Lauf, höchstens
/// cMaxTrees Stück (zuletzt gebrauchte bleiben).
///
/// Was die Regel ohne Namensauflösung in anderen Dateien sucht (String-Literale 'Name', Objekt- und Ereignisnamen in
/// Formularen), liefert TPublicMemberNames je Datei einmal ausgewertet; der Vorrat liegt zwischen den Prüfläufen im
/// Gedächtnis der Regeln (ICheckMemory), so teilen ihn die Units eines Projektprüflaufs. Gemessen
/// (15.12.2026, Nachbau mit 800 Formularen): Vorher durchsuchte die Regel für jedes Mitglied, das außerhalb seiner
/// Unit nicht vorkam, den ganzen Text jeder Unit und jedes Formulars des Projekts mit ContainsText (eine Kopie je
/// Datei in Großbuchstaben) und baute bei Treffern das Formularmodell neu; das war über die Hälfte der Zeit der
/// Regel.</remarks>
unit Rules.Internals.Builtin.PublicMembers.Files;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Welche Dateien des Suchbereichs unused-public-member für ein Symbol ansehen muss, nach dem Wortindex.
  /// </summary>
  TPublicMemberFiles = class
  private
    FFiles: TArray<string>;
    // TPathKeys.KeyOf(Datei) → Platz in FFiles; nil, bis die erste Anfrage kommt.
    FByKey: TDictionary<string, Integer>;
    // Plätze der Dateien, über die der Wortindex nichts sagt.
    FUncertain: TArray<Integer>;
    /// <summary>Plätze der Dateien nach Schlüssel und die Dateien, über die der Wortindex nichts sagt.</summary>
    procedure Prepare(const AIndex: ISymbolIndex);
    /// <summary>Trägt jede Datei mit ihrer Stelle in AByKey ein und merkt in FUncertain die, deren Verwendungen AIndex
    /// nicht vollständig kennt.</summary>
    procedure FillPlaces(const AIndex: ISymbolIndex; AByKey: TDictionary<string, Integer>);
    /// <summary>Plätze der Dateien, in denen der Wortindex AName nennt, in ASeen eintragen.</summary>
    procedure AddFilesOf(const AIndex: ISymbolIndex; const AName: string; ASeen: TDictionary<Integer, Boolean>);
  public
    /// <summary>Kandidaten unter den Dateien AFiles.</summary>
    constructor Create(const AFiles: TArray<string>);
    destructor Destroy; override;
    /// <summary>Plätze (aufsteigend) der Dateien in AFiles, in denen einer der Namen ANames stehen kann. False:
    /// Der Wortindex kann es nicht sagen (AIndex nil, Name wird nicht gezählt); dann alle Dateien ansehen. AIndex ist
    /// bei jeder Anfrage derselbe Stand: Was er über die Dateien sagt, wird bei der ersten gemerkt.</summary>
    function Candidates(const AIndex: ISymbolIndex; const ANames: TArray<string>;
      out AIndexes: TArray<Integer>): Boolean;
  end;

  /// <summary>Syntaxbäume eines Laufs, höchstens cMaxTrees Stück; zuletzt gebrauchte bleiben.</summary>
  TPublicMemberTrees = class
  public const
    /// <summary>Höchstzahl gehaltener Syntaxbäume.</summary>
    cMaxTrees = 32;
  private
    FTrees: TObjectDictionary<string, TSyntaxTree>;
    // Schlüssel in der Reihenfolge des letzten Gebrauchs, ältester zuerst.
    FOrder: TList<string>;
  public
    /// <summary>Leere Liste ohne Syntaxbäume.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Syntaxbaum zu AText der Datei AFile, je Lauf einmal geparst; gehört dieser Liste.</summary>
    function Get(const AFile, AText: string): TSyntaxTree;
    /// <summary>Zahl der gehaltenen Syntaxbäume.</summary>
    function Count: Integer;
  end;

  /// <summary>Namen einer Datei in Großbuchstaben (UpperCase), nur lesen.</summary>
  IPublicMemberNames = interface
    ['{8B1D4E72-3C5A-4F09-9E61-D2A7B0C4F815}']
    /// <summary>Steht AUpperName (Großbuchstaben) unter den Namen der Datei?</summary>
    function Contains(const AUpperName: string): Boolean;
  end;

  /// <summary>Namen je Datei für die Suche ohne Namensauflösung: Ein Eintrag gilt, solange der Text der Datei derselbe
  /// ist (Prüfsumme und Länge). Sind es mehr als cMaxFiles Dateien, beginnt der Vorrat von vorn. Threadsicher: Alle
  /// Prüfthreads teilen einen Vorrat im Gedächtnis der Regeln (ICheckMemory.Shared, P-07); ausgewertet wird außerhalb
  /// der Sperre, die Namensmengen ändern sich danach nicht mehr.</summary>
  TPublicMemberNames = class
  public const
    /// <summary>Höchstzahl gehaltener Dateien, bevor der Vorrat von vorn beginnt.</summary>
    cMaxFiles = 8192;
    /// <summary>Schlüssel im Gedächtnis der Regeln.</summary>
    cMemoryKey = 'unused-public-member:names';
  private type
    TEntry = record
      Print: string;
      Names: IPublicMemberNames;
    end;
    TBuild = reference to function(const AText: string): IPublicMemberNames;
  private
    FLock: TObject;
    FFiles: TDictionary<string, TEntry>;
    /// <summary>Die Namen zu AKey, wenn sie zu APrint gehören.</summary>
    function Find(const AKey, APrint: string; out ANames: IPublicMemberNames): Boolean;
    /// <summary>Namen zum Schlüssel AKey, neu gebaut mit ABuild nur, wenn sich der Text AText geändert hat.</summary>
    function Shared(const AKey, AText: string; const ABuild: TBuild): IPublicMemberNames;
  public
    /// <summary>Leerer Vorrat.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>String-Literale (samt Hochkommas) der Unit AFile mit dem Text AText.</summary>
    function Literals(const AFile, AText: string): IPublicMemberNames;
    /// <summary>Name des Formulars, Namen seiner Objekte und Werte seiner Ereignisse (wie TFormModel.Occurrences)
    /// in der Formulardatei AFile mit dem Text AText; leer bei binären Formularen.</summary>
    function FormNames(const AFile, AText: string): IPublicMemberNames;
    /// <summary>Zahl der gehaltenen Dateien.</summary>
    function Count: Integer;
  end;

  /// <summary>Liest den Text einer Datei; False, wenn sie nicht lesbar ist.</summary>
  TPublicMemberRead = reference to function(const AFile: string; out AText: string): Boolean;

  /// <summary>Namen je Datei für einen Prüflauf: Text und Prüfsumme je Datei nur beim ersten Zugriff, nicht je
  /// Mitglied (P-06). Die Texte ändern sich innerhalb eines Laufs nicht. ANames gehört dem Aufrufer.</summary>
  TPublicMemberRunNames = class
  private
    FNames: TPublicMemberNames;
    FRead: TPublicMemberRead;
    // Datei, wie der Aufrufer sie nennt, zu ihren Namen; nil: nicht lesbar.
    FLiterals: TDictionary<string, IPublicMemberNames>;
    FForms: TDictionary<string, IPublicMemberNames>;
    /// <summary>Namen der Formulardatei AFile, beim ersten Zugriff gelesen; nil, wenn sie nicht lesbar ist.</summary>
    function FormNamesOf(const AFile: string): IPublicMemberNames;
  public
    /// <summary>Lauf über den Vorrat ANames (gehört dem Aufrufer); ARead liest den Text einer Datei.</summary>
    constructor Create(ANames: TPublicMemberNames; const ARead: TPublicMemberRead);
    destructor Destroy; override;
    /// <summary>Steht das String-Literal AUpperName (samt Hochkommas, Großbuchstaben) in der Unit AFile?</summary>
    function InLiterals(const AFile, AUpperName: string): Boolean;
    /// <summary>Steht AUpperName (Großbuchstaben) unter den Namen der Formulardatei AFile?</summary>
    function InForm(const AFile, AUpperName: string): Boolean;
    /// <summary>Ist die Formulardatei AFile lesbar?</summary>
    function FormReadable(const AFile: string): Boolean;
  end;

implementation

uses
  System.Hash,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Index.Usages,
  Atlas.Common.Pascal.TreeCache;

type
  TNameSet = class(TInterfacedObject, IPublicMemberNames)
  private
    FNames: TDictionary<string, Boolean>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const AName: string);
    function Contains(const AUpperName: string): Boolean;
  end;

{ TNameSet }

constructor TNameSet.Create;
begin
  inherited Create;
  FNames := TDictionary<string, Boolean>.Create;
end;

destructor TNameSet.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

procedure TNameSet.Add(const AName: string);
begin
  FNames.AddOrSetValue(UpperCase(AName), True);
end;

function TNameSet.Contains(const AUpperName: string): Boolean;
begin
  Result := FNames.ContainsKey(AUpperName);
end;

/// <summary>Fingerabdruck des Texts: Prüfsumme und Länge, ohne den Text zu kopieren. Eine Prüfsumme reicht: Sie
/// läuft je Prüflauf über jede Datei des Projekts, und ein Zusammenstoß kostet höchstens einen Hinweis.</summary>
function PrintOf(const AText: string): string;
begin
  Result := IntToStr(THashBobJenkins.GetHashValue(AText)) + ':' + IntToStr(Length(AText));
end;

function BuildLiterals(const AText: string): IPublicMemberNames;
var
  mSet: TNameSet;
  mToken: TPascalToken;
begin
  mSet := TNameSet.Create;
  Result := mSet;
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if mToken.Kind = TPascalTokenKind.StringLiteral then
    begin
      mSet.Add(mToken.Text);
    end;
  end;
end;

function BuildFormNames(const AText: string): IPublicMemberNames;
var
  mSet: TNameSet;
  mModel: TFormModel;
  mComponent: TFormComponent;
  mEvent: TFormEvent;
begin
  mSet := TNameSet.Create;
  Result := mSet;
  mModel := TFormModel.Create(AText);
  try
    if mModel.Binary or (mModel.Document = nil) then
    begin
      Exit;
    end;
    if mModel.Document.Root <> nil then
    begin
      mSet.Add(mModel.Document.Root.Name);
    end;
    for mComponent in mModel.Components do
    begin
      mSet.Add(mComponent.Obj.Name);
    end;
    for mEvent in mModel.Events do
    begin
      mSet.Add(mEvent.Event.Value);
    end;
  finally
    mModel.Free;
  end;
end;

{ TPublicMemberNames }

constructor TPublicMemberNames.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FFiles := TDictionary<string, TEntry>.Create;
end;

destructor TPublicMemberNames.Destroy;
begin
  FFiles.Free;
  FLock.Free;
  inherited Destroy;
end;

function TPublicMemberNames.Find(const AKey, APrint: string; out ANames: IPublicMemberNames): Boolean;
var
  mEntry: TEntry;
begin
  ANames := nil;
  System.TMonitor.Enter(FLock);
  try
    Result := FFiles.TryGetValue(AKey, mEntry) and (mEntry.Print = APrint);
    if Result then
    begin
      ANames := mEntry.Names;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TPublicMemberNames.Shared(const AKey, AText: string; const ABuild: TBuild): IPublicMemberNames;
var
  mEntry: TEntry;
begin
  mEntry.Print := PrintOf(AText);
  if Find(AKey, mEntry.Print, Result) then
  begin
    Exit;
  end;
  // Außerhalb der Sperre: Werten zwei Threads dieselbe Datei zugleich aus, gilt die zuletzt abgelegte Menge.
  Result := ABuild(AText);
  mEntry.Names := Result;
  System.TMonitor.Enter(FLock);
  try
    if (FFiles.Count >= cMaxFiles) and not FFiles.ContainsKey(AKey) then
    begin
      FFiles.Clear;
    end;
    FFiles.AddOrSetValue(AKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TPublicMemberNames.Literals(const AFile, AText: string): IPublicMemberNames;
begin
  Result := Shared('L|' + TPathKeys.KeyOf(AFile), AText, BuildLiterals);
end;

function TPublicMemberNames.FormNames(const AFile, AText: string): IPublicMemberNames;
begin
  Result := Shared('F|' + TPathKeys.KeyOf(AFile), AText, BuildFormNames);
end;

function TPublicMemberNames.Count: Integer;
begin
  Result := TTextLocked.CountMonitored<string, TEntry>(FLock, FFiles);
end;

{ TPublicMemberRunNames }

constructor TPublicMemberRunNames.Create(ANames: TPublicMemberNames; const ARead: TPublicMemberRead);
begin
  inherited Create;
  FNames := ANames;
  FRead := ARead;
  FLiterals := TDictionary<string, IPublicMemberNames>.Create;
  FForms := TDictionary<string, IPublicMemberNames>.Create;
end;

destructor TPublicMemberRunNames.Destroy;
begin
  FForms.Free;
  FLiterals.Free;
  FRead := nil;
  inherited Destroy;
end;

function TPublicMemberRunNames.InLiterals(const AFile, AUpperName: string): Boolean;
var
  mFound: IPublicMemberNames;
  mText: string;
begin
  if not FLiterals.TryGetValue(AFile, mFound) then
  begin
    mFound := nil;
    if FRead(AFile, mText) then
    begin
      mFound := FNames.Literals(AFile, mText);
    end;
    FLiterals.Add(AFile, mFound);
  end;
  Result := (mFound <> nil) and mFound.Contains(AUpperName);
end;

function TPublicMemberRunNames.FormNamesOf(const AFile: string): IPublicMemberNames;
var
  mText: string;
begin
  if FForms.TryGetValue(AFile, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if FRead(AFile, mText) then
  begin
    Result := FNames.FormNames(AFile, mText);
  end;
  FForms.Add(AFile, Result);
end;

function TPublicMemberRunNames.InForm(const AFile, AUpperName: string): Boolean;
var
  mFound: IPublicMemberNames;
begin
  mFound := FormNamesOf(AFile);
  Result := (mFound <> nil) and mFound.Contains(AUpperName);
end;

function TPublicMemberRunNames.FormReadable(const AFile: string): Boolean;
begin
  Result := FormNamesOf(AFile) <> nil;
end;

{ TPublicMemberFiles }

constructor TPublicMemberFiles.Create(const AFiles: TArray<string>);
begin
  inherited Create;
  FFiles := AFiles;
end;

destructor TPublicMemberFiles.Destroy;
begin
  FByKey.Free;
  inherited;
end;

procedure TPublicMemberFiles.Prepare(const AIndex: ISymbolIndex);
var
  mByKey: TDictionary<string, Integer>;
begin
  FreeAndNil(FByKey);
  FUncertain := nil;
  mByKey := TDictionary<string, Integer>.Create(Length(FFiles));
  try
    FillPlaces(AIndex, mByKey);
    // Erst die fertige Zuordnung: Nach einer Ausnahme baut der nächste Aufruf sie neu.
    FByKey := mByKey;
    mByKey := nil;
  finally
    mByKey.Free;
  end;
end;

procedure TPublicMemberFiles.FillPlaces(const AIndex: ISymbolIndex; AByKey: TDictionary<string, Integer>);
var
  mPlace: Integer;
  mUnit: TUnitIndex;
  mKey: string;
begin
  for mPlace := 0 to High(FFiles) do
  begin
    mKey := TPathKeys.KeyOf(FFiles[mPlace]);
    if not AByKey.ContainsKey(mKey) then
    begin
      AByKey.Add(mKey, mPlace);
    end;
    // Bezeichner aus Include-Dateien stehen nicht in den Verwendungen der Unit.
    if not AIndex.UsagesCounted(FFiles[mPlace]) or not AIndex.FindFile(FFiles[mPlace], mUnit) or
      (mUnit.Includes <> nil) then
    begin
      FUncertain := FUncertain + [mPlace];
    end;
  end;
end;

procedure TPublicMemberFiles.AddFilesOf(const AIndex: ISymbolIndex; const AName: string;
  ASeen: TDictionary<Integer, Boolean>);
var
  mFile: string;
  mPlace: Integer;
begin
  for mFile in AIndex.UsageFiles(AName) do
  begin
    if FByKey.TryGetValue(mFile, mPlace) then
    begin
      ASeen.AddOrSetValue(mPlace, True);
    end;
  end;
end;

function TPublicMemberFiles.Candidates(const AIndex: ISymbolIndex; const ANames: TArray<string>;
  out AIndexes: TArray<Integer>): Boolean;
var
  mName: string;
  mSeen: TDictionary<Integer, Boolean>;
  mPlace: Integer;
begin
  AIndexes := nil;
  if AIndex = nil then
  begin
    Exit(False);
  end;
  for mName in ANames do
  begin
    if (mName <> '') and not TIndexUsages.Counted(mName) then
    begin
      Exit(False);
    end;
  end;
  if FByKey = nil then
  begin
    Prepare(AIndex);
  end;
  mSeen := TDictionary<Integer, Boolean>.Create;
  try
    for mPlace in FUncertain do
    begin
      mSeen.AddOrSetValue(mPlace, True);
    end;
    for mName in ANames do
    begin
      if mName <> '' then
      begin
        AddFilesOf(AIndex, mName, mSeen);
      end;
    end;
    AIndexes := mSeen.Keys.ToArray;
  finally
    mSeen.Free;
  end;
  TArray.Sort<Integer>(AIndexes);
  Result := True;
end;

{ TPublicMemberTrees }

constructor TPublicMemberTrees.Create;
begin
  inherited Create;
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues], cMaxTrees + 1);
  FOrder := TList<string>.Create;
end;

destructor TPublicMemberTrees.Destroy;
begin
  FOrder.Free;
  FTrees.Free;
  inherited;
end;

function TPublicMemberTrees.Get(const AFile, AText: string): TSyntaxTree;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFile);
  if FTrees.TryGetValue(mKey, Result) then
  begin
    FOrder.Remove(mKey);
    FOrder.Add(mKey);
    Exit;
  end;
  if FTrees.Count >= cMaxTrees then
  begin
    FTrees.Remove(FOrder[0]);
    FOrder.Delete(0);
  end;
  Result := TSyntaxTreeCache.Parse(AText);
  FTrees.Add(mKey, Result);
  FOrder.Add(mKey);
end;

function TPublicMemberTrees.Count: Integer;
begin
  Result := FTrees.Count;
end;

end.
