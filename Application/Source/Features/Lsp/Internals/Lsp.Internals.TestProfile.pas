/// <summary>Steckbrief eines Tests (#2627): Units und Methoden, die ein Test über die ausgehenden Aufrufe bis zu einer
/// Tiefe erreicht (umgekehrt zu „getestet von“).</summary>
/// <remarks>
/// Steckbrief eines Tests (#2627, statische Fassung): Was läuft durch diesen Test? Die umgekehrte Frage zu „getestet
/// von“ (#1778): Der Server folgt den Aufrufen vorwärts vom Rumpf der Testmethode (ausgehende Aufrufe der
/// Aufrufhierarchie, THierarchies.OutgoingCalls) Ebene für Ebene bis zur Tiefe und liefert die erreichten Units und
/// Methoden.
/// - Ausgeblendet werden Testunits (Name nach testUnits.pattern oder Unit des Testprogramms) und alles ohne Quelltext
///   im Index (RTL, VCL); Hilfsroutinen der Testunits werden trotzdem durchlaufen, damit ein Test, der über einen
///   Helfer in die Anwendung ruft, sie berührt.
/// - Jede Methode erscheint nur einmal, auf ihrer kleinsten Ebene; Zyklen enden daran. Grenzen: Höchstzahl der
///   Methoden und ein Zeitlimit, jede erreichte steht in der Antwort.
/// - Die Analyse ist statisch: Über virtuelle Methoden und Interfaces überschätzt sie, was läuft (das Plugin nennt
///   sie so).
///
/// LSP: atlas/testProfile {textDocument, text?, position {line, character} (irgendwo in der Testmethode), depth?}.
/// Antwort: format, found, test, depth, methods (Anzahl), units [{unit, uri, methods [{name, line, character,
/// level}]}], limits.</remarks>
unit Lsp.Internals.TestProfile;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References;

type
  /// <summary>Eine Methode, die der Test erreicht.</summary>
  TTestProfileMethod = record
    /// <summary>TFoo.Bar bzw. Bar bei Routinen.</summary>
    Name: string;
    /// <summary>Zeile und Spalte des Namens im Kopf, 0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>1 = ruft der Test selbst auf, 2 und mehr = über andere Routinen.</summary>
    Level: Integer;
  end;

  TTestProfileUnit = record
    UnitName: string;
    FileName: string;
    Methods: TArray<TTestProfileMethod>;
  end;

  TTestProfileRequest = record
    /// <summary>1–5, außerhalb wird begrenzt.</summary>
    Depth: Integer;
    /// <summary>Höchstzahl der Methoden; 0 = TTestProfile.cMaxMethods.</summary>
    MaxMethods: Integer;
    /// <summary>Zeitlimit in ms; 0 = ohne.</summary>
    TimeoutMs: Integer;
    /// <summary>Testunits, die nicht zählen.</summary>
    Tests: TImpactTestScope;
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  TTestProfileResult = record
    /// <summary>An der Stelle steht eine Routine mit Rumpf.</summary>
    Found: Boolean;
    /// <summary>Unit.Fixture.Methode.</summary>
    TestName: string;
    Depth: Integer;
    Units: TArray<TTestProfileUnit>;
    /// <summary>Erreichte Grenzen (Count, Time); die Tiefe ist gewollt, keine Grenze.</summary>
    Limits: TImpactLimits;
    /// <summary>Zahl der Methoden über alle Units.</summary>
    function MethodCount: Integer;
  end;

  TTestProfile = class
  public const
    cMethod = 'atlas/testProfile';
    cMaxMethods = 2000;
    cDefaultTimeoutMs = 10000;
  public
    /// <summary>Methoden, die die Testmethode an ALine/ACharacter (0-basiert) von AFileName (Text AText) bis zur
    /// Tiefe erreicht.</summary>
    class function Determine(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AFileName, AText: string;
      ALine, ACharacter: Integer; const ARequest: TTestProfileRequest;
      const ACancellation: IJsonRpcCancellationToken): TTestProfileResult; static;
    /// <summary>Antwort; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AResult: TTestProfileResult): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Diagnostics,
  Atlas.Common.Documents.Uris,
  Atlas.Text.Lines.Contract,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.Hierarchies;

const
  cFormat = 1;

{ TTestProfileResult }

function TTestProfileResult.MethodCount: Integer;
var
  mUnit: TTestProfileUnit;
begin
  Result := 0;
  for mUnit in Units do
  begin
    Inc(Result, Length(mUnit.Methods));
  end;
end;

type
  /// <summary>Ein Lauf: Breitensuche über die ausgehenden Aufrufe.</summary>
  TProfileWalk = class
  private
    FResolver: TNameResolver;
    FIndex: ISymbolIndex;
    FRequest: TTestProfileRequest;
    FCancellation: IJsonRpcCancellationToken;
    FVisited: TDictionary<string, Boolean>;
    FUnitOf: TDictionary<string, Integer>;
    FUnits: TList<TTestProfileUnit>;
    FCount: Integer;
    FLimits: TImpactLimits;
    FWatch: TStopwatch;
    function KeyOf(const AItem: THierarchyItem): string;
    function UnitNameOf(const AItem: THierarchyItem): string;
    procedure Note(const AItem: THierarchyItem; ALevel: Integer);
    /// <summary>Grenze erreicht (Zahl der Methoden, Zeit)? Setzt sie in FLimits.</summary>
    function Exhausted: Boolean;
    function Step(const AFrontier: TArray<THierarchyItem>; ALevel: Integer): TArray<THierarchyItem>;
  public
    constructor Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ARequest: TTestProfileRequest;
      const ACancellation: IJsonRpcCancellationToken);
    destructor Destroy; override;
    /// <summary>Folgt den Aufrufen von AStart bis ADepth; liefert die Units nach Namen sortiert.</summary>
    function Run(const AStart: THierarchyItem; ADepth: Integer; out ALimits: TImpactLimits):
      TArray<TTestProfileUnit>;
  end;

/// <summary>Units nach Namen, bei gleichem Namen nach Datei: eindeutig, auch wenn die Sortierung nicht stabil ist.
/// </summary>
function CompareUnits(const ALeft, ARight: TTestProfileUnit): Integer;
begin
  Result := CompareText(ALeft.UnitName, ARight.UnitName);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.FileName, ARight.FileName);
  end;
end;

{ TProfileWalk }

constructor TProfileWalk.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ARequest: TTestProfileRequest; const ACancellation: IJsonRpcCancellationToken);
begin
  inherited Create;
  FResolver := AResolver;
  FIndex := AIndex;
  FRequest := ARequest;
  FCancellation := ACancellation;
  FVisited := TDictionary<string, Boolean>.Create;
  FUnitOf := TDictionary<string, Integer>.Create;
  FUnits := TList<TTestProfileUnit>.Create;
  if FRequest.MaxMethods <= 0 then
  begin
    FRequest.MaxMethods := TTestProfile.cMaxMethods;
  end;
end;

destructor TProfileWalk.Destroy;
begin
  FUnits.Free;
  FUnitOf.Free;
  FVisited.Free;
  inherited Destroy;
end;

function TProfileWalk.KeyOf(const AItem: THierarchyItem): string;
begin
  Result := TPathKeys.KeyOf(AItem.FileName) + '|' + AItem.QualifiedName + '|' +
    IntToStr(AItem.SelectionRange.StartPos.Line);
end;

function TProfileWalk.UnitNameOf(const AItem: THierarchyItem): string;
begin
  Result := AItem.UnitName;
  if Result = '' then
  begin
    Result := ChangeFileExt(ExtractFileName(AItem.FileName), '');
  end;
end;

procedure TProfileWalk.Note(const AItem: THierarchyItem; ALevel: Integer);
var
  mIndex: Integer;
  mUnit: TTestProfileUnit;
  mMethod: TTestProfileMethod;
begin
  mMethod := Default(TTestProfileMethod);
  mMethod.Name := AItem.QualifiedName;
  mMethod.Line := AItem.SelectionRange.StartPos.Line;
  mMethod.Character := AItem.SelectionRange.StartPos.Character;
  mMethod.Level := ALevel;
  if not FUnitOf.TryGetValue(TPathKeys.KeyOf(AItem.FileName), mIndex) then
  begin
    mUnit := Default(TTestProfileUnit);
    mUnit.UnitName := UnitNameOf(AItem);
    mUnit.FileName := AItem.FileName;
    mIndex := FUnits.Count;
    FUnits.Add(mUnit);
    FUnitOf.Add(TPathKeys.KeyOf(AItem.FileName), mIndex);
  end;
  mUnit := FUnits[mIndex];
  mUnit.Methods := mUnit.Methods + [mMethod];
  FUnits[mIndex] := mUnit;
  Inc(FCount);
end;

function TProfileWalk.Exhausted: Boolean;
begin
  if FCount >= FRequest.MaxMethods then
  begin
    Include(FLimits, TImpactLimit.Count);
  end;
  if (FRequest.TimeoutMs > 0) and (FWatch.ElapsedMilliseconds >= FRequest.TimeoutMs) then
  begin
    Include(FLimits, TImpactLimit.Time);
  end;
  Result := FLimits <> [];
end;

function TProfileWalk.Step(const AFrontier: TArray<THierarchyItem>; ALevel: Integer): TArray<THierarchyItem>;
var
  mItem, mCallee: THierarchyItem;
  mCall: THierarchyCall;
  mKey: string;
begin
  Result := nil;
  for mItem in AFrontier do
  begin
    for mCall in THierarchies.OutgoingCalls(THierarchyCallSource.Create(FResolver, FIndex, FRequest.ReadText,
      FRequest.SourceOf, FCancellation), mItem) do
    begin
      // Grenze vor jeder weiteren Methode: Die Zahl geht nie über das Höchstmaß.
      if Exhausted then
      begin
        Exit;
      end;
      mCallee := mCall.Item;
      mKey := KeyOf(mCallee);
      // Ohne Quelltext im Index (RTL, VCL) gibt es nichts zu zeigen und nichts weiterzuverfolgen.
      if (mCallee.FileName = '') or FVisited.ContainsKey(mKey) or not THierarchies.IsRoutine(mCallee) then
      begin
        Continue;
      end;
      FVisited.Add(mKey, True);
      // Hilfsroutinen der Testunits zählen nicht, ihre Aufrufe aber schon.
      if not FRequest.Tests.Contains(UnitNameOf(mCallee)) then
      begin
        Note(mCallee, ALevel);
      end;
      Result := Result + [mCallee];
    end;
  end;
end;

function TProfileWalk.Run(const AStart: THierarchyItem; ADepth: Integer; out ALimits: TImpactLimits):
  TArray<TTestProfileUnit>;
var
  mFrontier: TArray<THierarchyItem>;
  mLevel: Integer;
begin
  FWatch := TStopwatch.StartNew;
  FVisited.Add(KeyOf(AStart), True);
  mFrontier := TArray<THierarchyItem>.Create(AStart);
  mLevel := 1;
  while (mLevel <= ADepth) and (Length(mFrontier) > 0) and not Exhausted do
  begin
    mFrontier := Step(mFrontier, mLevel);
    Inc(mLevel);
  end;
  Exhausted;
  ALimits := FLimits;
  Result := FUnits.ToArray;
  TArray.Sort<TTestProfileUnit>(Result, TComparer<TTestProfileUnit>.Construct(CompareUnits));
end;

{ TTestProfile }

class function TTestProfile.Determine(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AFileName, AText: string; ALine, ACharacter: Integer; const ARequest: TTestProfileRequest;
  const ACancellation: IJsonRpcCancellationToken): TTestProfileResult;
var
  mTree: TSyntaxTree;
  mStart: THierarchyItem;
  mWalk: TProfileWalk;
begin
  Result := Default(TTestProfileResult);
  Result.Depth := TImpactAnalysis.ClampDepth(ARequest.Depth);
  mTree := TSyntaxTreeCache.ParseFile(AFileName, AText, ARequest.SourceOf);
  try
    Result.Found := THierarchies.RoutineAt(mTree, AFileName, TTextPosition.Create(ALine, ACharacter), mStart);
    if Result.Found then
    begin
      mStart.UnitName := TIndexExtractor.Extract(mTree, AFileName).UnitName;
    end;
  finally
    mTree.Free;
  end;
  if not Result.Found then
  begin
    Exit;
  end;
  Result.TestName := mStart.UnitName + '.' + mStart.QualifiedName;
  mWalk := TProfileWalk.Create(AResolver, AIndex, ARequest, ACancellation);
  try
    Result.Units := mWalk.Run(mStart, Result.Depth, Result.Limits);
  finally
    mWalk.Free;
  end;
end;

function MethodJson(const AMethod: TTestProfileMethod): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AMethod.Name);
  Result.AddPair('line', TJSONNumber.Create(AMethod.Line));
  Result.AddPair('character', TJSONNumber.Create(AMethod.Character));
  Result.AddPair('level', TJSONNumber.Create(AMethod.Level));
end;

function UnitJson(const AUnit: TTestProfileUnit): TJSONObject;
var
  mMethods: TJSONArray;
  mMethod: TTestProfileMethod;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unit', AUnit.UnitName);
  Result.AddPair('uri', TDocumentUris.FromPath(AUnit.FileName));
  mMethods := TJSONArray.Create;
  Result.AddPair('methods', mMethods);
  for mMethod in AUnit.Methods do
  begin
    mMethods.AddElement(MethodJson(mMethod));
  end;
end;

class function TTestProfile.ToJson(const AResult: TTestProfileResult): TJSONObject;
var
  mUnits, mLimits: TJSONArray;
  mUnit: TTestProfileUnit;
  mLimit: TImpactLimit;
begin
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(cFormat));
  Result.AddPair('found', TJSONBool.Create(AResult.Found));
  Result.AddPair('test', AResult.TestName);
  Result.AddPair('depth', TJSONNumber.Create(AResult.Depth));
  Result.AddPair('methods', TJSONNumber.Create(AResult.MethodCount));
  mUnits := TJSONArray.Create;
  Result.AddPair('units', mUnits);
  for mUnit in AResult.Units do
  begin
    mUnits.AddElement(UnitJson(mUnit));
  end;
  mLimits := TJSONArray.Create;
  Result.AddPair('limits', mLimits);
  for mLimit := Low(TImpactLimit) to High(TImpactLimit) do
  begin
    if mLimit in AResult.Limits then
    begin
      mLimits.Add(TImpactAnalysis.LimitName(mLimit));
    end;
  end;
end;

end.
