unit Lsp.InterfaceChange.Tests;

// Tests des Befehls atlas.interfaceChange (#2636): Vergleich mit der Baseline je Datei, vereinigte Kosten
// nur für Dateien mit geändertem interface, Zeitschätzung aus Messungen (je Unit und je Zeile), kein
// Warten auf den Graphen (pending) und fehlerhafte Argumente.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesService,
  Lsp.InterfaceChange,
  Lsp.UnitRelations;

type
  [TestFixture]
  TLspInterfaceChangeTests = class
  private
    FTexts: TDictionary<string, string>;
    FIndex: ISymbolIndex;
    FGraph: TUsesGraphService;
    FCommand: TLspInterfaceChange;
    function AskOnce(const AFiles, AMeasures: string): TJSONObject;
    /// <summary>Fragt; fehlt der Graph noch, wartet der Test auf den Hintergrund und fragt erneut.</summary>
    function Ask(const AFiles, AMeasures: string): TJSONObject;
    function Baseline(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ImplementationChangeCostsNothing;
    [Test]
    procedure InterfaceChangeCountsUnion;
    [Test]
    procedure WithoutBaselineKindIsUnknown;
    [Test]
    procedure EstimateFromMeasuresByUnits;
    [Test]
    procedure EstimateFromMeasuresByLines;
    [Test]
    procedure PendingWithoutGraphStillGivesSignatures;
    [Test]
    procedure RejectsMissingArgument;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.InterfaceChange,
  Atlas.Text.Json;

const
  /// <summary>So lange wartet ein Test höchstens auf den Hintergrund des Uses-Graphen.</summary>
  cGraphWaitMs = 30000;

function FileOf(const AName: string): string;
begin
  Result := UsesUnit(AName, nil, nil).FileName;
end;

function SourceOf(const AName: string; const AInterface, AImplementation: TArray<string>;
  const ABody: string): string;
begin
  Result := 'unit ' + AName + ';'#10'interface'#10;
  if AInterface <> nil then
  begin
    Result := Result + 'uses ' + string.Join(', ', AInterface) + ';'#10;
  end;
  Result := Result + 'procedure Run' + AName + ';'#10'implementation'#10;
  if AImplementation <> nil then
  begin
    Result := Result + 'uses ' + string.Join(', ', AImplementation) + ';'#10;
  end;
  Result := Result + 'procedure Run' + AName + ';'#10'begin'#10'  ' + ABody + #10'end;'#10'end.';
end;

procedure TLspInterfaceChangeTests.Setup;
var
  mTexts: TDictionary<string, string>;

  procedure Add(const AName: string; const AInterface, AImplementation: TArray<string>);
  begin
    FIndex.AddUnit(UsesUnit(AName, AInterface, AImplementation));
    FTexts.AddOrSetValue(FileOf(AName), SourceOf(AName, AInterface, AImplementation, 'Writeln(1);'));
  end;

begin
  FTexts := TDictionary<string, string>.Create;
  FIndex := TSymbolIndex.Create;
  // B → A (interface), C → B (interface), D → A (implementation).
  Add('A', nil, nil);
  Add('B', ['A'], nil);
  Add('C', ['B'], nil);
  Add('D', nil, ['A']);
  FGraph := TUsesGraphService.Create(FIndex, TUsesGraphOptions.Default, TUsesGraphService.cProjectCapacity);
  mTexts := FTexts;
  FCommand := TLspInterfaceChange.Create(FGraph,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mTexts.TryGetValue(AFileName, AText);
    end,
    function(const AFileName: string): TUsesGraphOptions
    begin
      Result := TUsesGraphOptions.Default;
    end);
end;

procedure TLspInterfaceChangeTests.TearDown;
begin
  FCommand.Free;
  FCommand := nil;
  FGraph.Free;
  FGraph := nil;
  FIndex := nil;
  FTexts.Free;
  FTexts := nil;
end;

function TLspInterfaceChangeTests.Baseline(const AName: string): string;
begin
  Result := TInterfaceChanges.Signature(FTexts[FileOf(AName)]);
end;

function TLspInterfaceChangeTests.AskOnce(const AFiles, AMeasures: string): TJSONObject;
var
  mArguments: TJSONArray;
  mObject: TJSONObject;
  mAnswer: TJSONValue;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('files', TJsonRead.Parse(AFiles));
  if AMeasures <> '' then
  begin
    mObject.AddPair('measures', TJsonRead.Parse(AMeasures));
  end;
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mObject);
    mAnswer := FCommand.Execute(mArguments);
  finally
    mArguments.Free;
  end;
  Result := mAnswer as TJSONObject;
end;

function TLspInterfaceChangeTests.Ask(const AFiles, AMeasures: string): TJSONObject;
begin
  Result := AskOnce(AFiles, AMeasures);
  if Result.GetValue('pending') <> nil then
  begin
    Result.Free;
    Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
    Result := AskOnce(AFiles, AMeasures);
  end;
end;

/// <summary>Feld AName des AIndex-ten Eintrags von "files".</summary>
function FileValue(AAnswer: TJSONObject; AIndex: Integer; const AName: string): string;
begin
  Result := (AAnswer.GetValue<TJSONArray>('files').Items[AIndex] as TJSONObject).GetValue<string>(AName);
end;

function Entry(const AName, ABaseline: string): string;
begin
  Result := '{"uri":' + TJsonText.Quote(FileOf(AName)) + ',"baseline":' + TJsonText.Quote(ABaseline) + '}';
end;

procedure TLspInterfaceChangeTests.ImplementationChangeCostsNothing;
var
  mBaseline: string;
  mAnswer: TJSONObject;
begin
  mBaseline := Baseline('A');
  FTexts.AddOrSetValue(FileOf('A'), SourceOf('A', nil, nil, 'Writeln(2);'));
  mAnswer := Ask('[' + Entry('A', mBaseline) + ']', '');
  try
    Assert.AreEqual('implementation', FileValue(mAnswer, 0, 'kind'));
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('interfaceFiles'));
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('recompileCount'));
    Assert.AreNotEqual(mBaseline, FileValue(mAnswer, 0, 'signature'), 'neue Baseline nach dem Build');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.InterfaceChangeCountsUnion;
var
  mBaselineA, mBaselineB: string;
  mAnswer: TJSONObject;
begin
  mBaselineA := Baseline('A');
  mBaselineB := Baseline('B');
  FTexts.AddOrSetValue(FileOf('A'), StringReplace(FTexts[FileOf('A')], 'procedure RunA;', 'procedure RunA(X: Integer);',
    [rfReplaceAll]));
  FTexts.AddOrSetValue(FileOf('B'), StringReplace(FTexts[FileOf('B')], 'procedure RunB;', 'procedure RunB(X: Integer);',
    [rfReplaceAll]));
  mAnswer := Ask('[' + Entry('A', mBaselineA) + ',' + Entry('B', mBaselineB) + ']', '');
  try
    Assert.AreEqual('interface', FileValue(mAnswer, 0, 'kind'));
    Assert.AreEqual('interface', FileValue(mAnswer, 1, 'kind'));
    Assert.AreEqual(2, mAnswer.GetValue<Integer>('interfaceFiles'));
    // A: B, C, D; B: C; vereinigt B, C, D.
    Assert.AreEqual(3, mAnswer.GetValue<Integer>('recompileCount'));
    Assert.AreEqual('B', mAnswer.GetValue<TJSONArray>('units').Items[0].Value);
    Assert.IsFalse(mAnswer.GetValue<Boolean>('estimate.known'), 'ohne Messung keine Zeit');
    Assert.IsNull(mAnswer.GetValue('pending'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.WithoutBaselineKindIsUnknown;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('[' + Entry('A', '') + ']', '');
  try
    Assert.AreEqual('unknown', FileValue(mAnswer, 0, 'kind'));
    Assert.AreEqual(Baseline('A'), FileValue(mAnswer, 0, 'signature'), 'Fingerabdruck trotzdem');
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('recompileCount'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.EstimateFromMeasuresByUnits;
var
  mBaseline: string;
  mAnswer: TJSONObject;
begin
  mBaseline := Baseline('A');
  FTexts.AddOrSetValue(FileOf('A'), StringReplace(FTexts[FileOf('A')], 'procedure RunA;', 'procedure RunA(X: Integer);',
    [rfReplaceAll]));
  // 100 ms je Unit, drei Units: 300 ms.
  mAnswer := Ask('[' + Entry('A', mBaseline) + ']', '[{"durationMs":1000,"units":10},{"durationMs":2000,"units":20}]');
  try
    Assert.IsTrue(mAnswer.GetValue<Boolean>('estimate.known'));
    Assert.AreEqual('units', mAnswer.GetValue<string>('estimate.basis'));
    Assert.AreEqual(300, mAnswer.GetValue<Integer>('estimate.milliseconds'));
    Assert.AreEqual('low', mAnswer.GetValue<string>('estimate.level'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.EstimateFromMeasuresByLines;
var
  mBaseline, mText: string;
  mAnswer: TJSONObject;
  mLines: Integer;
begin
  mBaseline := Baseline('A');
  FTexts.AddOrSetValue(FileOf('A'), StringReplace(FTexts[FileOf('A')], 'procedure RunA;', 'procedure RunA(X: Integer);',
    [rfReplaceAll]));
  // Zeilen der vier Units A, B, C, D wie der Server sie zählt (Zeilenumbrüche + 1).
  mLines := 0;
  for mText in FTexts.Values do
  begin
    mLines := mLines + Length(mText.Split([#10]));
  end;
  mAnswer := Ask('[' + Entry('A', mBaseline) + ']', '[{"durationMs":' + IntToStr(mLines * 10) + ',"units":4,"lines":' +
    IntToStr(mLines) + '}]');
  try
    Assert.AreEqual('lines', mAnswer.GetValue<string>('estimate.basis'));
    Assert.AreEqual(mLines * 10, mAnswer.GetValue<Integer>('estimate.milliseconds'), '10 ms je Zeile über alle vier');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.PendingWithoutGraphStillGivesSignatures;
var
  mBaseline: string;
  mAnswer: TJSONObject;
begin
  mBaseline := Baseline('A');
  FTexts.AddOrSetValue(FileOf('A'), StringReplace(FTexts[FileOf('A')], 'procedure RunA;', 'procedure RunA(X: Integer);',
    [rfReplaceAll]));
  // Der Dienst baut den Graphen erst im Hintergrund: die erste Antwort wartet nicht darauf.
  mAnswer := AskOnce('[' + Entry('A', mBaseline) + ']', '');
  try
    Assert.AreEqual('interface', FileValue(mAnswer, 0, 'kind'));
    Assert.IsTrue(mAnswer.GetValue<Boolean>('pending'), 'Graph fehlt noch');
    Assert.AreEqual('pending', mAnswer.GetValue<string>('graph'));
    Assert.IsNull(mAnswer.GetValue('recompileCount'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspInterfaceChangeTests.RejectsMissingArgument;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        FCommand.Execute(mArguments).Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspInterfaceChangeTests);

end.
