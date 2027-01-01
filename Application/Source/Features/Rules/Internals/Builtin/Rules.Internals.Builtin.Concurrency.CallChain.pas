/// <summary>Aufrufketten vom Einstiegspunkt des Hauptthreads zu einer Routine mit blockierendem Aufruf.</summary>
/// <remarks>
/// Aufrufketten vom Einstiegspunkt des Hauptthreads zu einer Routine mit blockierendem Aufruf (#3635, Option maxDepth
/// von blocking-call-in-main-thread). Eine Regel meldet nur in der geprüften Datei, der Befund soll aber an der
/// blockierenden Stelle stehen: Die Suche läuft darum rückwärts, von der Routine der geprüften Datei über ihre
/// Aufrufer (THierarchies.IncomingCalls, derselbe Graph wie get_call_hierarchy) bis zu einem Einstiegspunkt.
///
/// - Breitensuche: Die erste Kette zum Einstiegspunkt ist die kürzeste, die übrigen Einstiegspunkte zählt Others.
/// - Die Kette bricht ab bei einem Aufruf in einer anonymen Methode (TTask.Run, CreateAnonymousThread, TParallel.For
///   laufen nicht im Hauptthread), bei Methoden einer Thread-Klasse, bei Zyklen und an den Obergrenzen.
/// - Aufrufe über ein Interface oder eine virtuelle Methode zählen nur, wenn der Index genau eine Umsetzung kennt;
///   die Kette ist dann Medium. Andere erschlossene Aufrufe (nicht eindeutige Überladung, unbekannter Typ) zählen
///   nicht.
/// - Gesucht wird in den Dateien der Projekte, die die Unit übersetzen (nur dort kann ein Einstiegspunkt sie
///   aufrufen), und zwar in denen, die den Namen der Routine laut Wortindex nennen. Ohne Projekt oder bei
///   unvollständigem Index gibt es keine Ketten (Usable).
/// - Das Parsen der Aufrufer-Dateien ist fast die ganze Laufzeit (gemessen an der eigenen Quelle: 20 bis 30 ms je
///   Datei). Darum bleibt ein Name, der in mehr als cMaxFiles Dateien steht, ungesehen, ebenso die Aufrufer, sobald
///   die Suche nach einer Routine cMaxScans Dateien gelesen hat; die Antwort zu einer Routine bleibt für den Lauf
///   gemerkt (dieselbe Hilfsroutine liegt oft auf den Wegen mehrerer blockierender Aufrufe).
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.CallChain;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Semantics.NameResolver,
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.EntryPoints,
  Rules.Internals.Builtin.PublicMembers.Files;

type
  /// <summary>Ein Glied der Kette: eine Routine und die Stelle, an der sie das nächste Glied aufruft.</summary>
  TChainLink = record
    /// <summary>Name wie im Quelltext: TfrmExport.btnExportClick bzw. WarteAufDienst.</summary>
    Routine: string;
    FileName: string;
    /// <summary>Aufrufstelle des nächsten Glieds; beim letzten Glied leer (der Aufrufer setzt die blockierende Stelle).
    /// </summary>
    Site: TTextRange;
  end;

  /// <summary>Kürzeste Kette vom Einstiegspunkt zur blockierenden Routine.</summary>
  TBlockingChain = record
    /// <summary>Einstiegspunkt zuerst, die Routine mit dem blockierenden Aufruf zuletzt.</summary>
    Links: TArray<TChainLink>;
    /// <summary>Ein Glied ruft über ein Interface oder eine virtuelle Methode mit genau einer Umsetzung auf.</summary>
    Medium: Boolean;
    /// <summary>Weitere Einstiegspunkte, die dieselbe Routine erreichen.</summary>
    Others: Integer;
    /// <summary>Die Suche endete an einer Obergrenze: Others ist mindestens so groß.</summary>
    Truncated: Boolean;
  end;

  /// <summary>Sucht Aufrufketten für die Routinen der geprüften Datei; ein Objekt je Lauf der Regel, gibt seine
  /// Bäume und Antworten mit sich frei.</summary>
  TBlockingCallChains = class
  public const
    /// <summary>Obergrenze der Zwischenschritte (Routinen, die selbst kein Einstiegspunkt sind), die eine Suche
    /// verfolgt.</summary>
    cMaxSteps = 40;
    /// <summary>So viele Dateien (außer der geprüften) hält der Lauf geparst.</summary>
    cMaxFacts = 24;
    /// <summary>Nennen mehr Dateien den Namen einer Routine, ist er zu verbreitet: Die Suche sieht seine Aufrufer
    /// nicht an (jede Datei wäre zu parsen).</summary>
    cMaxFiles = 16;
    /// <summary>So viele Dateien liest die Suche nach einer Routine höchstens auf der Suche nach Aufrufern (die
    /// Summe über alle Schritte); danach bleiben die übrigen Aufrufer ungesehen. Begrenzt die Arbeit je Routine, das
    /// Parsen der Dateien ist fast die ganze Laufzeit der Suche.</summary>
    cMaxScans = 24;
  private
    FContext: TRuleContext;
    FMaxDepth: Integer;
    FKinds: TMainThreadEntries;
    // Ancestry und Thread-Klassen der geprüften Datei; gehören dem Aufrufer.
    FOwnAncestry: TAncestry;
    FOwnThreads: TArray<string>;
    FResolver: TNameResolver;
    FFiles: TArray<string>;
    FUsable: Boolean;
    FUsableKnown: Boolean;
    FCandidates: TPublicMemberFiles;
    FTexts: TDictionary<string, string>;
    FFacts: TObjectDictionary<string, TObject>;
    FCalls: TObjectDictionary<string, TObject>;
    FRead: TDocumentReadText;
    /// <summary>Text der Datei AFileName: die geprüfte Datei, schon gelesene oder aus dem Projekt; False, wenn er
    /// fehlt.</summary>
    function TextOf(const AFileName: string; out AText: string): Boolean;
    /// <summary>Dateien, in denen AName laut Wortindex stehen kann; ohne Auskunft alle Dateien des
    /// Suchbereichs.</summary>
    function FilesNaming(const AName: string): TArray<string>;
    /// <summary>Lassen sich Aufrufketten suchen (Tiefe, Index, Projektdateien)? Liest dabei einmal die Projekte der
    /// Gruppe.</summary>
    function ReadUsable: Boolean;
    /// <summary>Namensauflösung über den Index, beim ersten Aufruf angelegt.</summary>
    function Resolver: TNameResolver;
  public
    /// <summary>AOwnAncestry und AOwnThreads gehören der geprüften Datei und müssen den Lauf überdauern.</summary>
    constructor Create(const AContext: TRuleContext; AMaxDepth: Integer; AKinds: TMainThreadEntries;
      AOwnAncestry: TAncestry; const AOwnThreads: TArray<string>);
    destructor Destroy; override;
    /// <summary>Kann der Lauf Ketten suchen: Projektdateien und Index vorhanden, die Datei gehört zu einem Projekt,
    /// alle Projekte sind geladen und indiziert?</summary>
    function Usable: Boolean;
    /// <summary>Kürzeste Kette vom Einstiegspunkt zur Routine ARoutine (RoutineDecl mit Rumpf in der Syntaxbaum der
    /// geprüften Datei); False, wenn kein Einstiegspunkt innerhalb von maxDepth Aufrufebenen erreicht wird.</summary>
    function Find(ARoutine: TSyntaxNode; out AChain: TBlockingChain): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.ReferenceConfidence,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Trees,
  Atlas.Common.Semantics.References.Settings;

type
  /// <summary>Was die Suche je Datei braucht: Baum, Vorfahren, Einstiegspunkte.</summary>
  TChainFileFacts = class
  public
    Tree: TSyntaxTree;
    OwnsTree: Boolean;
    Ancestry: TAncestry;
    OwnsAncestry: Boolean;
    Entries: TMainThreadEntryPoints;
    destructor Destroy; override;
  end;

  /// <summary>Wo die Aufrufer einer Routine stehen können und, sobald gefragt, wer sie aufruft; für den ganzen Lauf
  /// gemerkt, denn dieselbe Routine liegt oft auf den Wegen mehrerer blockierender Aufrufe.</summary>
  TChainCalls = class
  public
    Files: TArray<string>;
    Done: Boolean;
    Calls: TArray<THierarchyCall>;
  end;

  /// <summary>Ein Schritt der Breitensuche: eine Routine, die (über Parent) zur blockierenden führt.</summary>
  TChainStep = record
    Item: THierarchyItem;
    /// <summary>Platz des Schritts, den dieser aufruft; -1 bei der blockierenden Routine.</summary>
    Parent: Integer;
    /// <summary>Stelle in dieser Routine, die den Schritt Parent aufruft.</summary>
    Site: TTextRange;
    /// <summary>Der Aufruf von Parent geht über ein Interface oder eine virtuelle Methode mit einer Umsetzung.
    /// </summary>
    Medium: Boolean;
    Level: Integer;
  end;

  /// <summary>Eine Suche für eine Routine.</summary>
  TChainSearch = class
  private
    FOwner: TBlockingCallChains;
    FSteps: TList<TChainStep>;
    FSeen: TDictionary<string, Boolean>;
    FEntries: TList<Integer>;
    FTruncated: Boolean;
    // Die Aufrufer einer Routine blieben ungesehen (zu viele Dateien): Es kann weitere Einstiegspunkte geben.
    FPartial: Boolean;
    // Dateien, die die Suche bisher nach Aufrufern durchsucht hat (auch aus dem Gedächtnis des Laufs gezählt).
    FScans: Integer;
    function FactsOf(const AFileName: string): TChainFileFacts;
    function ItemKey(const AItem: THierarchyItem): string;
    function CallsOf(const AItem: THierarchyItem): TArray<THierarchyCall>;
    function Site(const ACall: THierarchyCall; ABody: TSyntaxNode; out ASite: TTextRange): Boolean;
    function Medium(const ACall: THierarchyCall; out AMedium: Boolean): Boolean;
    procedure Take(AParent: Integer; const ACall: THierarchyCall);
    procedure Expand(AStep: Integer);
    function Build(var AChain: TBlockingChain): Boolean;
  public
    constructor Create(AOwner: TBlockingCallChains);
    destructor Destroy; override;
    function Run(ARoutine: TSyntaxNode; var AChain: TBlockingChain): Boolean;
  end;

{ TChainFileFacts }

destructor TChainFileFacts.Destroy;
begin
  Entries.Free;
  if OwnsAncestry then
  begin
    Ancestry.Free;
  end;
  if OwnsTree then
  begin
    Tree.Free;
  end;
  inherited;
end;

/// <summary>Liegt APosition in einer anonymen Methode in ABody?</summary>
function InAnonymousMethod(ABody: TSyntaxNode; const APosition: TTextPosition): Boolean;
var
  mNode: TSyntaxNode;
  mRange: TTextRange;
begin
  for mNode in TSyntaxNode.PreOrder(ABody) do
  begin
    if mNode.Kind = TSyntaxKind.AnonymousMethod then
    begin
      mRange := TTextRange.Create(mNode.StartPos, mNode.EndPos);
      if mRange.Contains(APosition) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

{ TBlockingCallChains }

constructor TBlockingCallChains.Create(const AContext: TRuleContext; AMaxDepth: Integer; AKinds: TMainThreadEntries;
  AOwnAncestry: TAncestry; const AOwnThreads: TArray<string>);
begin
  inherited Create;
  FContext := AContext;
  FMaxDepth := AMaxDepth;
  FKinds := AKinds;
  FOwnAncestry := AOwnAncestry;
  FOwnThreads := AOwnThreads;
  FTexts := TDictionary<string, string>.Create;
  FFacts := TObjectDictionary<string, TObject>.Create([doOwnsValues]);
  FCalls := TObjectDictionary<string, TObject>.Create([doOwnsValues]);
  FRead := TextOf;
end;

destructor TBlockingCallChains.Destroy;
begin
  FRead := nil;
  FCalls.Free;
  FFacts.Free;
  FTexts.Free;
  FCandidates.Free;
  FResolver.Free;
  inherited;
end;

function TBlockingCallChains.TextOf(const AFileName: string; out AText: string): Boolean;
begin
  if TPathKeys.Same(AFileName, FContext.FileName) then
  begin
    AText := FContext.Text;
    Exit(True);
  end;
  if FTexts.TryGetValue(TPathKeys.KeyOf(AFileName), AText) then
  begin
    Exit(True);
  end;
  Result := FContext.ProjectFiles.ReadText(AFileName, AText);
  if Result then
  begin
    FTexts.Add(TPathKeys.KeyOf(AFileName), AText);
  end;
end;

// Quelltexte aller Projekte der Gruppe, die geprüfte Datei zuerst.
function SourceFilesOf(const AFileName: string; const AProjects: TArray<TGroupProject>): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mProject: TGroupProject;
  mSource: string;
  mFiles: TList<string>;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  mFiles := TList<string>.Create;
  try
    mFiles.Add(AFileName);
    mSeen.Add(TPathKeys.KeyOf(AFileName), True);
    for mProject in AProjects do
    begin
      for mSource in mProject.Sources do
      begin
        if not mSeen.ContainsKey(TPathKeys.KeyOf(mSource)) then
        begin
          mSeen.Add(TPathKeys.KeyOf(mSource), True);
          mFiles.Add(mSource);
        end;
      end;
    end;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
    mSeen.Free;
  end;
end;

// Die Projekte der Gruppe werden hier einmal gelesen (ProjectsOf prüft jede Quelle jedes Projekts).
function TBlockingCallChains.ReadUsable: Boolean;
var
  mReason: string;
  mProjects: TArray<TGroupProject>;
begin
  Result := False;
  if (FMaxDepth <= 0) or (FContext.ProjectFiles = nil) or (FContext.Index = nil) or (FContext.FileName = '') or
    (FContext.Tree = nil) then
  begin
    Exit;
  end;
  // Nur die Projekte, die die Datei übersetzen: Nur dort kann ein Einstiegspunkt sie aufrufen.
  mProjects := FContext.ProjectFiles.ProjectsOf(FContext.FileName, False);
  Result := (mProjects <> nil) and FContext.ProjectFiles.Complete(mReason);
  if Result then
  begin
    FFiles := SourceFilesOf(FContext.FileName, mProjects);
  end;
end;

function TBlockingCallChains.Usable: Boolean;
begin
  if not FUsableKnown then
  begin
    FUsableKnown := True;
    FUsable := ReadUsable;
  end;
  Result := FUsable;
end;

function TBlockingCallChains.Resolver: TNameResolver;
begin
  if FResolver = nil then
  begin
    FResolver := TNameResolver.Create(FContext.Index);
  end;
  Result := FResolver;
end;

// Dateien, in denen AName laut Wortindex stehen kann; ohne Auskunft alle Dateien des Suchbereichs.
function TBlockingCallChains.FilesNaming(const AName: string): TArray<string>;
var
  mPlaces: TArray<Integer>;
  mPlace: Integer;
begin
  if FCandidates = nil then
  begin
    FCandidates := TPublicMemberFiles.Create(FFiles);
  end;
  if not FCandidates.Candidates(FContext.Index, [AName], mPlaces) then
  begin
    Exit(FFiles);
  end;
  SetLength(Result, Length(mPlaces));
  for mPlace := 0 to High(mPlaces) do
  begin
    Result[mPlace] := FFiles[mPlaces[mPlace]];
  end;
end;

function TBlockingCallChains.Find(ARoutine: TSyntaxNode; out AChain: TBlockingChain): Boolean;
var
  mSearch: TChainSearch;
begin
  AChain := Default(TBlockingChain);
  if not Usable then
  begin
    Exit(False);
  end;
  mSearch := TChainSearch.Create(Self);
  try
    Result := mSearch.Run(ARoutine, AChain);
  finally
    mSearch.Free;
  end;
end;

{ TChainSearch }

constructor TChainSearch.Create(AOwner: TBlockingCallChains);
begin
  inherited Create;
  FOwner := AOwner;
  FSteps := TList<TChainStep>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
  FEntries := TList<Integer>.Create;
end;

destructor TChainSearch.Destroy;
begin
  FEntries.Free;
  FSeen.Free;
  FSteps.Free;
  inherited;
end;

function TChainSearch.ItemKey(const AItem: THierarchyItem): string;
begin
  Result := TPathKeys.KeyOf(AItem.FileName) + '|' + IntToStr(AItem.SelectionRange.StartPos.Line) + ':' +
    IntToStr(AItem.SelectionRange.StartPos.Character);
end;

// Baum, Vorfahren und Einstiegspunkte der Datei; nil, wenn sie sich nicht lesen lässt.
function TChainSearch.FactsOf(const AFileName: string): TChainFileFacts;
var
  mKey, mText: string;
  mObject: TObject;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FOwner.FFacts.TryGetValue(mKey, mObject) then
  begin
    Exit(TChainFileFacts(mObject));
  end;
  Result := TChainFileFacts.Create;
  if TPathKeys.Same(AFileName, FOwner.FContext.FileName) then
  begin
    Result.Tree := FOwner.FContext.Tree;
    Result.Ancestry := FOwner.FOwnAncestry;
    Result.Entries := TMainThreadEntryPoints.Create(Result.Ancestry, FOwner.FOwnThreads, FOwner.FKinds, Result.Tree);
  end
  else if FOwner.TextOf(AFileName, mText) then
  begin
    // Wenige fremde Bäume zugleich: Wer zu viele hält, gibt alle fremden frei (die geprüfte Datei bleibt).
    if FOwner.FFacts.Count >= TBlockingCallChains.cMaxFacts then
    begin
      FOwner.FFacts.Clear;
    end;
    Result.Tree := TSyntaxTreeCache.Parse(mText);
    Result.OwnsTree := True;
    Result.Ancestry := TAncestry.Create(FOwner.FContext.Index, TIndexExtractor.Extract(Result.Tree, AFileName));
    Result.OwnsAncestry := True;
    Result.Entries := TMainThreadEntryPoints.Create(Result.Ancestry, ThreadClasses(Result.Tree.Root), FOwner.FKinds,
      Result.Tree);
  end
  else
  begin
    FreeAndNil(Result);
    Exit;
  end;
  FOwner.FFacts.Add(mKey, Result);
end;

function TChainSearch.CallsOf(const AItem: THierarchyItem): TArray<THierarchyCall>;
var
  mKey: string;
  mObject: TObject;
  mEntry: TChainCalls;
begin
  mKey := ItemKey(AItem);
  if FOwner.FCalls.TryGetValue(mKey, mObject) then
  begin
    mEntry := TChainCalls(mObject);
  end
  else
  begin
    mEntry := TChainCalls.Create;
    mEntry.Files := FOwner.FilesNaming(AItem.Name);
    FOwner.FCalls.Add(mKey, mEntry);
  end;
  // Gezählt wird auch, was der Lauf schon weiß: Das Ergebnis einer Routine hängt nicht von der Reihenfolge ab.
  if (Length(mEntry.Files) > TBlockingCallChains.cMaxFiles) or
    (FScans + Length(mEntry.Files) > TBlockingCallChains.cMaxScans) then
  begin
    FPartial := True;
    Exit(nil);
  end;
  Inc(FScans, Length(mEntry.Files));
  if not mEntry.Done then
  begin
    mEntry.Calls := THierarchies.IncomingCalls(THierarchyCallSource.Create(FOwner.Resolver, FOwner.FContext.Index,
      FOwner.FRead, FOwner.FContext.SourceOf, nil), AItem, mEntry.Files, TReferenceSettings.Default);
    mEntry.Done := True;
  end;
  Result := mEntry.Calls;
end;

// Erste Aufrufstelle des Aufrufers außerhalb anonymer Methoden; False, wenn alle in einer stehen.
function TChainSearch.Site(const ACall: THierarchyCall; ABody: TSyntaxNode; out ASite: TTextRange): Boolean;
var
  mRange: TTextRange;
begin
  for mRange in ACall.Ranges do
  begin
    if not InAnonymousMethod(ABody, mRange.StartPos) then
    begin
      ASite := mRange;
      Exit(True);
    end;
  end;
  Result := False;
end;

// Zählt der Aufruf? Sichere immer; über Interface oder virtuelle Methode nur mit genau einer Umsetzung (AMedium).
function TChainSearch.Medium(const ACall: THierarchyCall; out AMedium: Boolean): Boolean;
begin
  AMedium := False;
  if ACall.Confidence.IsSure then
  begin
    Exit(True);
  end;
  AMedium := ACall.Confidence.Reason in [TReferenceReason.Interface_, TReferenceReason.Virtual];
  Result := AMedium and (ACall.Implementations = 1);
end;

// Nimmt den Aufrufer ACall des Schritts AParent auf: Einstiegspunkt (Ziel der Suche) oder weiterer Schritt.
procedure TChainSearch.Take(AParent: Integer; const ACall: THierarchyCall);
var
  mFacts: TChainFileFacts;
  mBody: TSyntaxNode;
  mStep: TChainStep;
  mEntry: Boolean;
begin
  if FSeen.ContainsKey(ItemKey(ACall.Item)) then
  begin
    Exit;
  end;
  mFacts := FactsOf(ACall.Item.FileName);
  if mFacts = nil then
  begin
    Exit;
  end;
  mBody := THierarchies.BodyOf(mFacts.Tree, ACall.Item);
  if (mBody = nil) or mFacts.Entries.IsThreadMethod(mBody) or not Medium(ACall, mStep.Medium) or
    not Site(ACall, mBody, mStep.Site) then
  begin
    Exit;
  end;
  // Erst jetzt gilt der Aufrufer als besucht: Zählt dieser Aufruf nicht (etwa in einem Task), kann er die Routine über
  // eine andere weiter im Hauptthread erreichen.
  FSeen.Add(ItemKey(ACall.Item), True);
  // Ein Einstiegspunkt beendet den Weg: Wer ihn aufruft, ist für die Kette ohne Belang. Er zählt auch über der
  // Obergrenze, weitere Zwischenschritte nicht.
  mEntry := mFacts.Entries.IsEntry(mBody);
  if not mEntry and (FSteps.Count >= TBlockingCallChains.cMaxSteps) then
  begin
    FTruncated := True;
    Exit;
  end;
  mStep.Item := ACall.Item;
  mStep.Parent := AParent;
  mStep.Level := FSteps[AParent].Level + 1;
  FSteps.Add(mStep);
  if mEntry then
  begin
    FEntries.Add(FSteps.Count - 1);
  end;
end;

procedure TChainSearch.Expand(AStep: Integer);
var
  mCall: THierarchyCall;
begin
  for mCall in CallsOf(FSteps[AStep].Item) do
  begin
    Take(AStep, mCall);
  end;
end;

// Kette vom ersten gefundenen Einstiegspunkt (dem kürzesten Weg) zur blockierenden Routine.
function TChainSearch.Build(var AChain: TBlockingChain): Boolean;
var
  mAt: Integer;
  mStep: TChainStep;
  mLink: TChainLink;
begin
  Result := FEntries.Count > 0;
  if not Result then
  begin
    Exit;
  end;
  AChain.Links := nil;
  AChain.Medium := False;
  mAt := FEntries[0];
  while mAt >= 0 do
  begin
    mStep := FSteps[mAt];
    mLink.Routine := mStep.Item.QualifiedName;
    mLink.FileName := mStep.Item.FileName;
    mLink.Site := Default(TTextRange);
    if mStep.Parent >= 0 then
    begin
      mLink.Site := mStep.Site;
    end;
    AChain.Links := AChain.Links + [mLink];
    AChain.Medium := AChain.Medium or mStep.Medium;
    mAt := mStep.Parent;
  end;
  AChain.Others := FEntries.Count - 1;
  AChain.Truncated := FTruncated or FPartial;
end;

function TChainSearch.Run(ARoutine: TSyntaxNode; var AChain: TBlockingChain): Boolean;
var
  mStart: TChainStep;
  mAt: Integer;
begin
  mStart := Default(TChainStep);
  mStart.Item := THierarchies.RoutineOf(FOwner.FContext.Tree, FOwner.FContext.FileName, ARoutine);
  mStart.Parent := -1;
  FSteps.Add(mStart);
  FSeen.Add(ItemKey(mStart.Item), True);
  mAt := 0;
  // Ein Einstiegspunkt wird nicht erweitert; die Ebenen darüber nur bis maxDepth.
  while mAt < FSteps.Count do
  begin
    if (FSteps[mAt].Level < FOwner.FMaxDepth) and not FEntries.Contains(mAt) then
    begin
      Expand(mAt);
    end;
    Inc(mAt);
  end;
  Result := Build(AChain);
end;

end.
