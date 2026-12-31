/// <summary>Code Lens über Klassen und Methoden (textDocument/codeLens, codeLens/resolve): Referenzzahl,
/// Implementierungen und Überschreibungen; gezählt wird erst bei resolve.</summary>
/// <remarks>
/// Code Lens über Klassen und Methoden (textDocument/codeLens, codeLens/resolve):
///   - "5 Referenzen" (erst bei codeLens/resolve gezählt, weil die Suche das Projekt liest),
///   - "überschreibt TControl.Paint" bei Methoden, die ein Vorfahr schon deklariert,
///   - "3 Nachfahren" bei Klassen und Interfaces,
///   - "behandelt WM_PAINT (… auch in TWinControl)" bei Klassen mit Message-Handlern,
///   - Code-Metriken über jeder implementierten Methode (#66, Einstellung codeLens.metrics):
///     "12 Zeilen · Tiefe 2 · zyklomatisch 4 · kognitiv 3 · 2 Parameter · Operanden 2 · 3 lokale · 1 Ausstiege";
///     über Klassen Member und mit Index die Vererbungstiefe ohne RTL und VCL (#939, #980); ohne Klickziel.
/// Ein Klick ruft atlas.showLocations im Editor auf (Argumente: URI, Position, Locations).</remarks>
unit Lsp.CodeLens;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Metrics.Contract,
  Lsp.Contract,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.References;

type
  TCodeLensKind = (References, Overrides, Descendants, Messages, Metrics);

  /// <summary>Grenzwerte für die Metrik-Linsen der Datei AUri; False = Metrik-Linsen aus.</summary>
  TCodeLensMetricsFunc = reference to function(const AUri: string; out ALimits: TMetricLimits): Boolean;

  TCodeLensLocation = record
    FileName: string;
    Range: TTextRange;
  end;

  /// <summary>Vorfahr, dessen Routine eine Methode überschreibt.</summary>
  TCodeLensOverride = record
    /// <summary>Name des Vorfahren.</summary>
    Owner: string;
    /// <summary>Deklaration der Routine im Vorfahren.</summary>
    Target: TCodeLensLocation;
  end;

  /// <summary>Unit, deren Linsen gesucht werden, samt allem, was zum Auflösen der Namen nötig ist.</summary>
  TCodeLensSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    FileName: string;
    /// <summary>Quelltext anderer Units; darf nil sein.</summary>
    ReadText: TReferenceReadText;
  end;

  TCodeLensEntry = record
    Kind: TCodeLensKind;
    /// <summary>Name des Symbols; die Linse steht über dieser Zeile.</summary>
    Range: TTextRange;
    /// <summary>'' bis codeLens/resolve (nur References).</summary>
    Title: string;
    Targets: TArray<TCodeLensLocation>;
  end;

  TLspCodeLens = class(TProjectFeature)
  public const
    cLensMethod = 'textDocument/codeLens';
    cResolveMethod = 'codeLens/resolve';
    cShowLocationsCommand = 'atlas.showLocations';
  private
    FNamespaces: TArray<string>;
    FMetricsFor: TCodeLensMetricsFunc;
    FInheritanceDepths: ILspInheritanceDepths;
    /// <summary>Neue Namensauflösung über Index und EnsureUnit mit den aktuellen Namespaces; der Aufrufer gibt sie
    /// frei.</summary>
    function NewResolver: TNameResolver;
    /// <summary>Vererbungstiefe der Datei über InheritanceDepths; leer ohne.</summary>
    function DepthsOf(const AFileName, AText: string): TArray<TStructureMetrics>;
    /// <summary>Beantwortet textDocument/codeLens (Arbeitsthread): die Lens-Einträge des Dokuments, noch ohne
    /// Zählung.</summary>
    function HandleLens(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Beantwortet codeLens/resolve (Arbeitsthread): zählt Referenzen bzw. Implementierungen für den Eintrag
    /// aus AParams und setzt dessen Titel.</summary>
    function HandleResolve(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Code Lens über AStore und AIndex; AReadText und AFiles liefern Text und Dateien des Projekts für die
    /// Referenzsuche, AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider); overload;
    /// <summary>Registriert textDocument/codeLens und codeLens/resolve als nebenläufige Anfragen.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Capability codeLensProvider mit resolveProvider = true; der Aufrufer übernimmt das Objekt.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>Alle Linsen der Datei; Referenzen noch ohne Titel.</summary>
    class function Lenses(const ASource: TCodeLensSource): TArray<TCodeLensEntry>; static;
    /// <summary>Metrik-Linse über dem Namen jeder implementierten Methode (#66), über jeder Klasse (Member), über
    /// dem Unit-Namen (Zeilen) und über dem ersten uses (Units im uses, #939); der Aufbau zuerst.</summary>
    class function MetricLenses(ATree: TSyntaxTree; const ALimits: TMetricLimits): TArray<TCodeLensEntry>;
      overload; static;
    /// <summary>Wie oben, dazu die Vererbungstiefe jeder Klasse mit eigenen Vorfahren aus ADepths (#980).</summary>
    class function MetricLenses(ATree: TSyntaxTree; const ALimits: TMetricLimits;
      const ADepths: TArray<TStructureMetrics>): TArray<TCodeLensEntry>; overload; static;
    /// <summary>Nächster Vorfahr von AType, der die Routine AName deklariert (auch für die Zeilenleiste #768);
    /// AFound nennt ihn und die Deklaration. False, wenn keiner im Index steht.</summary>
    class function OverriddenAncestor(AResolver: TNameResolver; const AIndex: ISymbolIndex;
      const ACurrent: TUnitIndex; const AType: TIndexSymbol; const AName: string;
      out AFound: TCodeLensOverride): Boolean; static;
    /// <summary>Zählt die Referenzen auf das Symbol der Linse.</summary>
    class function ResolveReferences(const ASource: TCodeLensSource; const AEntry: TCodeLensEntry;
      const AFiles: TArray<string>; const ACancellation: IJsonRpcCancellationToken): TCodeLensEntry; overload; static;
    /// <summary>Wie oben ohne Abbruch (ACancellation = nil).</summary>
    class function ResolveReferences(const ASource: TCodeLensSource; const AEntry: TCodeLensEntry;
      const AFiles: TArray<string>): TCodeLensEntry; overload; static;
    /// <summary>CodeLens des LSP; ohne Titel mit data für codeLens/resolve. Der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function ToJson(const AEntry: TCodeLensEntry; const AFileName: string): TJSONObject; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Einstellung und Grenzwerte der Metrik-Linsen; nil = keine.</summary>
    property MetricsFor: TCodeLensMetricsFunc read FMetricsFor write FMetricsFor;
    /// <summary>Vererbungstiefe in der Metrik-Linse (#980); nil = ohne.</summary>
    property InheritanceDepths: ILspInheritanceDepths read FInheritanceDepths write FInheritanceDepths;
  end;

implementation

uses
  Atlas.Common.Semantics.Namespaces,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Extractor,
  Lsp.Internals.MessageHandlers,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Metrics.Calculator,
  Atlas.Common.Metrics.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Numbers,
  Atlas.Text.PathKeys;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCodeLensText = (Overrides, FieldTextDocumentUriMissing, FieldDataOfTheLens, Descendant, Descendants, Reference,
    References);

const
  cTexts: array[TCodeLensText] of TAtlasText = (
    (De: 'überschreibt %s.'; En: 'overrides %s.'),
    (De: 'Feld "textDocument.uri" fehlt'; En: 'Field "textDocument.uri" missing'),
    (De: 'Feld "data" der Linse fehlt oder ist unvollständig'; En: 'Field "data" of the lens missing or incomplete'),
    (De: 'Nachfahre'; En: 'descendant'),
    (De: 'Nachfahren'; En: 'descendants'),
    (De: 'Referenz'; En: 'reference'),
    (De: 'Referenzen'; En: 'references'));

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cLensTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType];
  cMaxDepth = 32;

function PositionKey(const APosition: TTextPosition): string;
begin
  Result := IntToStr(APosition.Line) + ':' + IntToStr(APosition.Character);
end;

function Location(const AFileName: string; const ARange: TTextRange): TCodeLensLocation;
begin
  Result.FileName := AFileName;
  Result.Range := ARange;
end;

/// <summary>Nächster Vorfahr, der AName deklariert; False, wenn keiner im Index steht.</summary>
function FindOverridden(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ACurrent: TUnitIndex;
  const AType: TIndexSymbol; const AName: string; out AFound: TCodeLensOverride): Boolean;
var
  mAncestors: TArray<string>;
  mFromUnit, mOwnerUnit: TUnitIndex;
  mAncestor: TResolvedSymbol;
  mSymbol: TIndexSymbol;
  mDepth: Integer;
  mName: string;
begin
  Result := False;
  mFromUnit := ACurrent;
  mAncestors := AType.Ancestors;
  for mDepth := 1 to cMaxDepth do
  begin
    if Length(mAncestors) = 0 then
    begin
      Exit;
    end;
    mName := mAncestors[0];
    if (Pos('<', mName) > 0) or not AResolver.ResolveTypeFrom(mFromUnit, mName, mAncestor) or
      not UnitOfFile(AIndex, ACurrent, mAncestor.FileName, mOwnerUnit) then
    begin
      Exit;
    end;
    for mSymbol in mOwnerUnit.Symbols do
    begin
      if (mSymbol.Kind in cRoutineKinds) and SameText(mSymbol.Container, mAncestor.QualifiedName) and
        SameText(mSymbol.Name, AName) then
      begin
        AFound.Owner := mAncestor.Name;
        AFound.Target := Location(mOwnerUnit.FileName, mSymbol.SelectionRange);
        Exit(True);
      end;
    end;
    mFromUnit := mOwnerUnit;
    mAncestors := mAncestor.Ancestors;
  end;
end;

function IsRoutineKeyword(const AToken: TPascalToken): Boolean;
const
  cKeywords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
var
  mKeyword: string;
begin
  for mKeyword in cKeywords do
  begin
    if AToken.IsKeyword(mKeyword) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Namen in Köpfen von Implementierungen (procedure TFoo.Bar): keine Verwendungen.</summary>
function HeaderNames(ATree: TSyntaxTree): TDictionary<string, Boolean>;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mBack: Integer;
begin
  Result := TDictionary<string, Boolean>.Create;
  mTokens := ATree.Tokens;
  for mIndex := 2 to High(mTokens) do
  begin
    if not (mTokens[mIndex - 1].IsSymbol('.') and (mTokens[mIndex].Kind = TPascalTokenKind.Identifier)) then
    begin
      Continue;
    end;
    mBack := mIndex - 2;
    while (mBack >= 2) and (mTokens[mBack].Kind = TPascalTokenKind.Identifier) and mTokens[mBack - 1].IsSymbol('.') do
    begin
      Dec(mBack, 2);
    end;
    if (mBack >= 1) and (mTokens[mBack].Kind = TPascalTokenKind.Identifier) and
      IsRoutineKeyword(mTokens[mBack - 1]) then
    begin
      Result.AddOrSetValue(PositionKey(mTokens[mIndex].StartPos), True);
    end;
  end;
end;

{ TLspCodeLens }

constructor TLspCodeLens.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, AIndex, AReadText, AFiles, AEnsureUnit);
end;

constructor TLspCodeLens.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider);
begin
  Create(AStore, AIndex, AReadText, AFiles, nil);
end;

function TLspCodeLens.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspCodeLens.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspCodeLens.NewResolver: TNameResolver;
begin
  Result := TNameResolver.Create(FIndex, FEnsureUnit);
  Result.Namespaces := Namespaces;
end;

function TLspCodeLens.HandleLens(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mSource: TCodeLensSource;
  mEntry: TCodeLensEntry;
  mLimits: TMetricLimits;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TCodeLensText.FieldTextDocumentUriMissing].Text);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, mCancellation);
  ACancellation.ThrowIfCancellationRequested;
  mSource.Index := FIndex;
  mSource.Tree := mShared.Tree;
  mSource.FileName := TDocumentUris.ToPath(mUri);
  mSource.ReadText := FReadText;
  mSource.Resolver := NewResolver;
  try
    Result := TJSONArray.Create;
    for mEntry in Lenses(mSource) do
    begin
      TJSONArray(Result).AddElement(ToJson(mEntry, mSource.FileName));
    end;
    if Assigned(FMetricsFor) and FMetricsFor(mUri, mLimits) then
    begin
      for mEntry in MetricLenses(mSource.Tree, mLimits, DepthsOf(mSource.FileName, mDocument.Text)) do
      begin
        TJSONArray(Result).AddElement(ToJson(mEntry, mSource.FileName));
      end;
    end;
  finally
    mSource.Resolver.Free;
  end;
end;

function NewEntry(AKind: TCodeLensKind; const ARange: TTextRange; const ATitle: string): TCodeLensEntry;
begin
  Result := Default(TCodeLensEntry);
  Result.Kind := AKind;
  Result.Range := ARange;
  Result.Title := ATitle;
end;

/// <summary>Nachfahren einer Klasse oder eines Interfaces.</summary>
procedure AddDescendantLens(const AIndex: ISymbolIndex; const ASymbol: TIndexSymbol; AList: TList<TCodeLensEntry>);
var
  mDescendants: TArray<TSymbolLocation>;
  mDescendant: TSymbolLocation;
  mEntry: TCodeLensEntry;
begin
  mDescendants := AIndex.Descendants(ASymbol.QualifiedName);
  if Length(mDescendants) = 0 then
  begin
    Exit;
  end;
  mEntry := NewEntry(TCodeLensKind.Descendants, ASymbol.SelectionRange,
    TTextNumbers.Counted(Length(mDescendants), cTexts[TCodeLensText.Descendant].Text, cTexts[TCodeLensText.Descendants].Text));
  for mDescendant in mDescendants do
  begin
    mEntry.Targets := mEntry.Targets + [Location(mDescendant.FileName, mDescendant.Symbol.SelectionRange)];
  end;
  AList.Add(mEntry);
end;

/// <summary>Nachrichtenbehandlung einer Klasse auf oberster Ebene.</summary>
procedure AddMessageLens(const ASource: TCodeLensSource; const ASymbol: TIndexSymbol; AList: TList<TCodeLensEntry>);
var
  mReadText: TReferenceReadText;
  mOverview: TMessageOverview;
  mHandler: TMessageHandler;
  mEntry: TCodeLensEntry;
begin
  mReadText := ASource.ReadText;
  mOverview := TMessageHandlers.Overview(ASource.Resolver, ASource.Tree, ASource.FileName, ASymbol.Name,
    function(const AName: string; out AText: string): Boolean
    begin
      Result := Assigned(mReadText) and mReadText(AName, AText);
    end);
  if not mOverview.Found then
  begin
    Exit;
  end;
  mEntry := NewEntry(TCodeLensKind.Messages, ASymbol.SelectionRange, mOverview.Title);
  for mHandler in mOverview.Own do
  begin
    mEntry.Targets := mEntry.Targets + [Location(mHandler.FileName, mHandler.SelectionRange)];
  end;
  AList.Add(mEntry);
end;

procedure AddTypeLenses(const ASource: TCodeLensSource; const ASymbol: TIndexSymbol; AList: TList<TCodeLensEntry>);
begin
  AList.Add(NewEntry(TCodeLensKind.References, ASymbol.SelectionRange, ''));
  if ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType] then
  begin
    AddDescendantLens(ASource.Index, ASymbol, AList);
  end;
  if (ASymbol.Kind = TIndexSymbolKind.ClassType) and (ASymbol.Container = '') then
  begin
    AddMessageLens(ASource, ASymbol, AList);
  end;
end;

procedure AddRoutineLenses(const ASource: TCodeLensSource; const ACurrent: TUnitIndex;
  const AType, ASymbol: TIndexSymbol; AList: TList<TCodeLensEntry>);
var
  mFound: TCodeLensOverride;
  mEntry: TCodeLensEntry;
begin
  AList.Add(NewEntry(TCodeLensKind.References, ASymbol.SelectionRange, ''));
  if FindOverridden(ASource.Resolver, ASource.Index, ACurrent, AType, ASymbol.Name, mFound) then
  begin
    mEntry := NewEntry(TCodeLensKind.Overrides, ASymbol.SelectionRange,
      cTexts[TCodeLensText.Overrides].Fmt([mFound.Owner]) + ASymbol.Name);
    mEntry.Targets := [mFound.Target];
    AList.Add(mEntry);
  end;
end;

/// <summary>Typen der Unit, die Linsen bekommen, nach großgeschriebenem qualifiziertem Namen.</summary>
function LensTypes(const ACurrent: TUnitIndex): TDictionary<string, TIndexSymbol>;
var
  mSymbol: TIndexSymbol;
begin
  Result := TDictionary<string, TIndexSymbol>.Create;
  for mSymbol in ACurrent.Symbols do
  begin
    if mSymbol.Kind in cLensTypeKinds then
    begin
      Result.AddOrSetValue(UpperCase(mSymbol.QualifiedName), mSymbol);
    end;
  end;
end;

procedure TLspCodeLens.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  ADispatcher.RegisterConcurrentRequest(cLensMethod, HandleLens);
  ADispatcher.RegisterConcurrentRequest(cResolveMethod, HandleResolve);
end;

class function TLspCodeLens.Capability: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('resolveProvider', TJSONBool.Create(True));
end;

class function TLspCodeLens.Lenses(const ASource: TCodeLensSource): TArray<TCodeLensEntry>;
var
  mCurrent: TUnitIndex;
  mSymbol, mTypeSymbol: TIndexSymbol;
  mTypes: TDictionary<string, TIndexSymbol>;
  mHeaders: TDictionary<string, Boolean>;
  mList: TList<TCodeLensEntry>;
begin
  mCurrent := TIndexExtractor.Extract(ASource.Tree, ASource.FileName);
  mList := TList<TCodeLensEntry>.Create;
  mTypes := LensTypes(mCurrent);
  // Rümpfe (procedure TFoo.Bar) bekommen keine eigene Linse.
  mHeaders := HeaderNames(ASource.Tree);
  try
    for mSymbol in mCurrent.Symbols do
    begin
      if mHeaders.ContainsKey(PositionKey(mSymbol.SelectionRange.StartPos)) then
      begin
        Continue;
      end;
      if mSymbol.Kind in cLensTypeKinds then
      begin
        AddTypeLenses(ASource, mSymbol, mList);
      end
      else if (mSymbol.Kind in cRoutineKinds) and (mSymbol.Container <> '') and
        mTypes.TryGetValue(UpperCase(mSymbol.Container), mTypeSymbol) then
      begin
        AddRoutineLenses(ASource, mCurrent, mTypeSymbol, mSymbol, mList);
      end;
    end;
    Result := mList.ToArray;
  finally
    mHeaders.Free;
    mTypes.Free;
    mList.Free;
  end;
end;

class function TLspCodeLens.MetricLenses(ATree: TSyntaxTree; const ALimits: TMetricLimits): TArray<TCodeLensEntry>;
var
  mRoutine: TRoutineMetrics;
  mItem: TStructureMetrics;
  mEntry: TCodeLensEntry;
begin
  Result := nil;
  for mItem in TMetricsCalculator.Structure(ATree) do
  begin
    mEntry := Default(TCodeLensEntry);
    mEntry.Kind := TCodeLensKind.Metrics;
    mEntry.Range := mItem.NameRange;
    mEntry.Title := TMetricsReport.StructureLensPart(mItem.Kind, mItem.Value, ALimits);
    Result := Result + [mEntry];
  end;
  for mRoutine in TMetricsCalculator.Routines(ATree) do
  begin
    mEntry := Default(TCodeLensEntry);
    mEntry.Kind := TCodeLensKind.Metrics;
    mEntry.Range := mRoutine.NameRange;
    mEntry.Title := TMetricsReport.LensTitle(mRoutine.Values, ALimits);
    Result := Result + [mEntry];
  end;
end;

function TLspCodeLens.DepthsOf(const AFileName, AText: string): TArray<TStructureMetrics>;
begin
  Result := nil;
  if FInheritanceDepths <> nil then
  begin
    Result := FInheritanceDepths.Depths(AFileName, AText, FIndex);
  end;
end;

class function TLspCodeLens.MetricLenses(ATree: TSyntaxTree; const ALimits: TMetricLimits;
  const ADepths: TArray<TStructureMetrics>): TArray<TCodeLensEntry>;
var
  mItem: TStructureMetrics;
  mEntry: TCodeLensEntry;
begin
  Result := MetricLenses(ATree, ALimits);
  for mItem in ADepths do
  begin
    mEntry := Default(TCodeLensEntry);
    mEntry.Kind := TCodeLensKind.Metrics;
    mEntry.Range := mItem.NameRange;
    mEntry.Title := TMetricsReport.StructureLensPart(mItem, ALimits);
    Result := Result + [mEntry];
  end;
end;

class function TLspCodeLens.OverriddenAncestor(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ACurrent: TUnitIndex; const AType: TIndexSymbol; const AName: string;
  out AFound: TCodeLensOverride): Boolean;
begin
  Result := FindOverridden(AResolver, AIndex, ACurrent, AType, AName, AFound);
end;

class function TLspCodeLens.ResolveReferences(const ASource: TCodeLensSource; const AEntry: TCodeLensEntry;
  const AFiles: TArray<string>; const ACancellation: IJsonRpcCancellationToken): TCodeLensEntry;
var
  mFound: TReferenceLocation;
  mHeaders: TDictionary<string, Boolean>;
begin
  Result := AEntry;
  Result.Targets := nil;
  mHeaders := HeaderNames(ASource.Tree);
  try
    for mFound in TReferences.Find(ASource.Resolver, ASource.Index, ASource.Tree,
      TReferenceSearch.Create(ASource.FileName, AEntry.Range.StartPos, False, AFiles, ASource.ReadText),
      ACancellation) do
    begin
      if not (TPathKeys.Same(mFound.FileName, ASource.FileName) and
        mHeaders.ContainsKey(PositionKey(mFound.Range.StartPos))) then
      begin
        Result.Targets := Result.Targets + [Location(mFound.FileName, mFound.Range)];
      end;
    end;
  finally
    mHeaders.Free;
  end;
  Result.Title := TTextNumbers.Counted(Length(Result.Targets), cTexts[TCodeLensText.Reference].Text, cTexts[TCodeLensText.References].Text);
end;

class function TLspCodeLens.ResolveReferences(const ASource: TCodeLensSource; const AEntry: TCodeLensEntry;
  const AFiles: TArray<string>): TCodeLensEntry;
begin
  Result := ResolveReferences(ASource, AEntry, AFiles, nil);
end;

class function TLspCodeLens.ToJson(const AEntry: TCodeLensEntry; const AFileName: string): TJSONObject;
var
  mCommand, mData: TJSONObject;
  mArguments, mLocations: TJSONArray;
  mTarget: TCodeLensLocation;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('range', TLspPositions.RangeToJson(AEntry.Range));
  if AEntry.Kind = TCodeLensKind.Metrics then
  begin
    // Nur Anzeige: ein leerer Befehl macht die Linse in VS Code zu reinem Text.
    mCommand := TJSONObject.Create;
    mCommand.AddPair('title', AEntry.Title);
    mCommand.AddPair('command', '');
    Result.AddPair('command', mCommand);
    Exit;
  end;
  if AEntry.Title = '' then
  begin
    mData := TJSONObject.Create;
    mData.AddPair('uri', TDocumentUris.FromPath(AFileName));
    mData.AddPair('line', TJSONNumber.Create(AEntry.Range.StartPos.Line));
    mData.AddPair('character', TJSONNumber.Create(AEntry.Range.StartPos.Character));
    mData.AddPair('endLine', TJSONNumber.Create(AEntry.Range.EndPos.Line));
    mData.AddPair('endCharacter', TJSONNumber.Create(AEntry.Range.EndPos.Character));
    Result.AddPair('data', mData);
    Exit;
  end;
  mLocations := TJSONArray.Create;
  for mTarget in AEntry.Targets do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('uri', TDocumentUris.FromPath(mTarget.FileName));
    mItem.AddPair('range', TLspPositions.RangeToJson(mTarget.Range));
    mLocations.AddElement(mItem);
  end;
  mArguments := TJSONArray.Create;
  mArguments.Add(TDocumentUris.FromPath(AFileName));
  mArguments.AddElement(TLspPositions.PositionToJson(AEntry.Range.StartPos));
  mArguments.AddElement(mLocations);
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', AEntry.Title);
  mCommand.AddPair('command', cShowLocationsCommand);
  mCommand.AddPair('arguments', mArguments);
  Result.AddPair('command', mCommand);
end;

/// <summary>Stelle APrefix.line/APrefix.character in data der Linse.</summary>
function DataPosition(AParams: TJSONObject; const ALine, ACharacter: string; out APosition: TTextPosition): Boolean;
var
  mLine, mCharacter: Integer;
begin
  Result := AParams.TryGetValue<Integer>(ALine, mLine) and AParams.TryGetValue<Integer>(ACharacter, mCharacter);
  if Result then
  begin
    APosition := TTextPosition.Create(mLine, mCharacter);
  end;
end;

/// <summary>Linse aus data von codeLens/resolve; EJsonRpcError, wenn data fehlt oder unvollständig ist.</summary>
function ResolveEntry(const AParams: TJSONValue; out AUri: string): TCodeLensEntry;
var
  mStart, mEnd: TTextPosition;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('data.uri', AUri) and
    DataPosition(TJSONObject(AParams), 'data.line', 'data.character', mStart) and
    DataPosition(TJSONObject(AParams), 'data.endLine', 'data.endCharacter', mEnd)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCodeLensText.FieldDataOfTheLens].Text);
  end;
  Result := NewEntry(TCodeLensKind.References, TTextRange.Create(mStart, mEnd), '');
end;

function TLspCodeLens.HandleResolve(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mSource: TCodeLensSource;
  mEntry: TCodeLensEntry;
  mFiles: TArray<string>;
begin
  mEntry := ResolveEntry(AParams, mUri);
  mSource := Default(TCodeLensSource);
  mSource.FileName := TDocumentUris.ToPath(mUri);
  mFiles := nil;
  if Assigned(FFiles) then
  begin
    mFiles := FFiles();
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    mEntry.Title := TTextNumbers.Counted(0, cTexts[TCodeLensText.Reference].Text, cTexts[TCodeLensText.References].Text);
    Exit(ToJson(mEntry, mSource.FileName));
  end;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, mCancellation);
  mSource.Index := FIndex;
  mSource.Tree := mShared.Tree;
  mSource.ReadText := FReadText;
  mSource.Resolver := NewResolver;
  try
    mEntry := ResolveReferences(mSource, mEntry, mFiles, ACancellation);
  finally
    mSource.Resolver.Free;
  end;
  Result := ToJson(mEntry, mSource.FileName);
end;

initialization
  TAtlasTextTables.Add('Lsp.CodeLens', cTexts);

end.
