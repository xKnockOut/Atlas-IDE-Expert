/// <summary>Kosten der tatsächlichen Änderung beim Speichern (atlas.interfaceChange, #2636): ob sich der interface-Teil
/// geändert hat und welche Units dann neu übersetzt werden.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung beim Speichern (#2636) im LSP-Server.
///
/// Befehl atlas.interfaceChange (nebenläufig): ein Argument
///   {"files": [{"uri": Datei, "baseline": Fingerabdruck beim letzten Übersetzen oder ""}],
///    "measures": [{"durationMs", "units", "lines"}] (gemessene Builds, neueste zuletzt),
///    "limit": Zahl der genannten Namen (Vorgabe cDefaultLimit)}
/// Antwort {"files": [{"file", "signature", "kind"}], "interfaceFiles": Zahl der Dateien mit geändertem
///   interface, "recompileCount", "units", "estimate" (TInterfaceChanges.EstimateToJson), "graph",
///   "generation"}. "kind" ist unknown (ohne Baseline oder Fingerabdruck), unchanged, implementation oder
///   interface; "signature" der jetzige Fingerabdruck, den das Plugin als neue Baseline hält, sobald ein
///   Build ihn übersetzt hat. Zählt nur die Dateien mit "interface" (die Neuübersetzungen mehrerer Dateien
///   werden vereinigt). Wartet nie auf den Graphen (#3075): fehlt er, kommt "pending": true statt der Kosten;
///   die Fingerabdrücke stehen trotzdem in der Antwort.
/// Die Zeilen der neu übersetzten Units zählt der Server nur, wenn eine Messung Zeilen nennt; je Datei merkt
/// er sich die Zahl, bis sich ihr Hash im Graphen ändert.</remarks>
unit Lsp.Adapters.InterfaceChange;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Architecture.InterfaceChange,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  TLspInterfaceChange = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.interfaceChange';
    cDefaultLimit = 10;
    /// <summary>Mehr Units zählt der Server nicht Zeile für Zeile; die Schätzung geht dann je Unit.</summary>
    cMaxCountedFiles = 3000;
  private
    FGraph: TUsesGraphService;
    FReader: TUsesTextReader;
    FOptionsFor: TLspUnitRelationsOptionsFunc;
    FLock: TObject;
    FLines: TDictionary<string, Int64>;
    /// <summary>Summe der Zeilen der Dateien AFiles; 0, wenn es mehr als cMaxCountedFiles sind.</summary>
    function LinesOf(AGraph: TUsesGraph; const AFiles: TArray<string>): Int64;
    /// <summary>Zeilen von AFileName, zwischengespeichert nach Datei und Inhalts-Hash im Graphen (unter
    /// FLock).</summary>
    function CountLines(AGraph: TUsesGraph; const AFileName: string): Int64;
    /// <summary>Ordnet jede Datei aus AFiles ein (Änderung im interface-Teil oder nur im Rumpf) und schreibt die Liste
    /// in AAnswer; AChanged nennt die Dateien mit Schnittstellenänderung.</summary>
    procedure Evaluate(AFiles: TJSONArray; AAnswer: TJSONObject; out AChanged: TArray<string>);
    /// <summary>Schreibt die Zahl und Namen der neu zu übersetzenden Units (höchstens ALimit), ihre Zeilen und die
    /// geschätzte Zeit aus AMeasures in AAnswer.</summary>
    procedure AddCost(AGraph: TUsesGraph; const AChanged: TArray<string>; ALimit: Integer;
      const AMeasures: TArray<TRecompileMeasure>; AAnswer: TJSONObject);
  public
    /// <summary>AGraph gehört dem Aufrufer.</summary>
    constructor Create(AGraph: TUsesGraphService; const AReader: TUsesTextReader;
      const AOptionsFor: TLspUnitRelationsOptionsFunc);
    destructor Destroy; override;
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.interfaceChange [Objekt].</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Diagnostics.RequestScope,
  Atlas.Text.Json,
  Atlas.Text.Locked,
  Atlas.Common.Architecture.Contract;

{ TLspInterfaceChange }

constructor TLspInterfaceChange.Create(AGraph: TUsesGraphService; const AReader: TUsesTextReader;
  const AOptionsFor: TLspUnitRelationsOptionsFunc);
begin
  inherited Create;
  FGraph := AGraph;
  FReader := AReader;
  FOptionsFor := AOptionsFor;
  FLock := TAtlasSharedLock.New;
  FLines := TDictionary<string, Int64>.Create(256);
end;

destructor TLspInterfaceChange.Destroy;
begin
  FLines.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TLspInterfaceChange.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspInterfaceChange.CountLines(AGraph: TUsesGraph; const AFileName: string): Int64;
var
  mText, mKey: string;
  mNode, mIndex: Integer;
begin
  Result := 0;
  mNode := AGraph.IndexOfFile(AFileName);
  mKey := AFileName;
  if mNode >= 0 then
  begin
    mKey := AFileName + '|' + AGraph.Node(mNode).Hash;
  end;
  System.TMonitor.Enter(FLock);
  try
    if FLines.TryGetValue(mKey, Result) then
    begin
      Exit;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if not (Assigned(FReader) and FReader(AFileName, mText)) or (mText = '') then
  begin
    Exit(0);
  end;
  Result := 1;
  for mIndex := 1 to Length(mText) do
  begin
    if mText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
  System.TMonitor.Enter(FLock);
  try
    FLines.AddOrSetValue(mKey, Result);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLspInterfaceChange.LinesOf(AGraph: TUsesGraph; const AFiles: TArray<string>): Int64;
var
  mFile: string;
begin
  Result := 0;
  if Length(AFiles) > cMaxCountedFiles then
  begin
    Exit(0);
  end;
  for mFile in AFiles do
  begin
    Result := Result + CountLines(AGraph, mFile);
  end;
end;

procedure TLspInterfaceChange.Evaluate(AFiles: TJSONArray; AAnswer: TJSONObject; out AChanged: TArray<string>);
var
  mItem: TJSONValue;
  mList: TJSONArray;
  mEntry: TJSONObject;
  mFileName, mText, mSignature: string;
  mKind: TInterfaceChangeKind;
begin
  AChanged := nil;
  mList := TJSONArray.Create;
  AAnswer.AddPair('files', mList);
  if AFiles = nil then
  begin
    Exit;
  end;
  for mItem in AFiles do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mFileName := TDocumentUris.PathOrSelf(Trim(TJsonRead.Text(TJSONObject(mItem), 'uri')));
    if mFileName = '' then
    begin
      Continue;
    end;
    mText := '';
    mSignature := '';
    if Assigned(FReader) and FReader(mFileName, mText) then
    begin
      mSignature := TInterfaceChanges.Signature(mText);
    end;
    mKind := TInterfaceChanges.Compare(TJsonRead.Text(TJSONObject(mItem), 'baseline'), mSignature);
    mEntry := TJSONObject.Create;
    mEntry.AddPair('file', mFileName);
    mEntry.AddPair('signature', mSignature);
    mEntry.AddPair('kind', TInterfaceChanges.KindName(mKind));
    mList.AddElement(mEntry);
    if mKind = TInterfaceChangeKind.InterfaceChanged then
    begin
      AChanged := AChanged + [mFileName];
    end;
  end;
end;

procedure TLspInterfaceChange.AddCost(AGraph: TUsesGraph; const AChanged: TArray<string>; ALimit: Integer;
  const AMeasures: TArray<TRecompileMeasure>; AAnswer: TJSONObject);
var
  mCost: TInterfaceChangeCost;
  mNames: TJSONArray;
  mName: string;
  mLines: Int64;
  mMeasure: TRecompileMeasure;
  mCountLines: Boolean;
begin
  mCost := TInterfaceChanges.Cost(AGraph, AChanged, ALimit);
  AAnswer.AddPair('recompileCount', TJSONNumber.Create(mCost.RecompileCount));
  mNames := TJSONArray.Create;
  for mName in mCost.Units do
  begin
    mNames.Add(mName);
  end;
  AAnswer.AddPair('units', mNames);
  mCountLines := False;
  for mMeasure in AMeasures do
  begin
    mCountLines := mCountLines or (mMeasure.Lines > 0);
  end;
  mLines := 0;
  if mCountLines then
  begin
    mLines := LinesOf(AGraph, mCost.AllFiles);
  end;
  AAnswer.AddPair('estimate', TInterfaceChanges.EstimateToJson(
    TInterfaceChanges.Estimate(AMeasures, mCost.RecompileCount, mLines)));
end;

function TLspInterfaceChange.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mArgument: TJSONObject;
  mAnswer: TJSONObject;
  mChanged: TArray<string>;
  mMeasures: TArray<TRecompileMeasure>;
  mLimit: Integer;
  mRead: TUsesGraphRead;
  mOptions: TUsesGraphOptions;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, 'atlas.interfaceChange: object argument expected');
  end;
  mArgument := TJSONObject(AArguments.Items[0]);
  mAnswer := TJSONObject.Create;
  try
    Evaluate(TJsonRead.Items(mArgument, 'files'), mAnswer, mChanged);
    mAnswer.AddPair('interfaceFiles', TJSONNumber.Create(Length(mChanged)));
    mMeasures := TInterfaceChanges.MeasuresFromJson(TJsonRead.Value(mArgument, 'measures'));
    mLimit := TJsonRead.IntOr(mArgument, 'limit', cDefaultLimit);
    mRead.Kind := TUsesGraphReadKind.Pending;
    mRead.Generation := -1;
    if Length(mChanged) = 0 then
    begin
      // Nichts im interface geändert: der Graph wird nicht gebraucht.
      mAnswer.AddPair('recompileCount', TJSONNumber.Create(0));
      mAnswer.AddPair('units', TJSONArray.Create);
      mAnswer.AddPair('estimate', TInterfaceChanges.EstimateToJson(Default(TRecompileEstimate)));
      Result := mAnswer;
      Exit;
    end;
    mOptions := FGraph.Options;
    if Assigned(FOptionsFor) then
    begin
      mOptions := FOptionsFor(mChanged[0]);
    end;
    mOptions.IncludeLibrary := True;
    // Beim Speichern gefragt: nie auf den Aufbau warten (#3075).
    mRead := FGraph.TryRead(mOptions,
      procedure(const AGraph: TUsesGraph)
      begin
        AddCost(AGraph, mChanged, mLimit, mMeasures, mAnswer);
      end);
    TRequestDiagnostics.Note('usesGraph', mRead.KindName);
    if mAnswer.GetValue('recompileCount') = nil then
    begin
      mAnswer.AddPair('pending', TJSONBool.Create(True));
    end;
    mAnswer.AddPair('graph', mRead.KindName);
    mAnswer.AddPair('generation', TJSONNumber.Create(mRead.Generation));
    Result := mAnswer;
  except
    mAnswer.Free;
    raise;
  end;
end;

end.
