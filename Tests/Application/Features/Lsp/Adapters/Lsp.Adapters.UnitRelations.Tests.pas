unit Lsp.Adapters.UnitRelations.Tests;

// Tests der Unit-Beziehungen im LSP-Server (#593): atlas/unitRelations mit
// Tiefe, Generation und ungenutzten Einträgen, der Befehl atlas.unitRelations,
// Verschieben zwischen interface- und implementation-uses über
// atlas.server.moveUses und Entfernen nur ungenutzter Einträge über
// atlas.server.removeUses; Kosten einer interface-Änderung über
// atlas.interfaceCost und nur im implementation gebrauchte interface-Einträge
// (#554); je Projekt ein Graph und interfaceCost ohne Warten auf den Aufbau
// (#3075).

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesService,
  Lsp.Adapters.UnitRelations;

type
  [TestFixture]
  TLspUnitRelationsTests = class
  private
    FTexts: TDictionary<string, string>;
    FIndex: ISymbolIndex;
    FGraph: TUsesGraphService;
    FRelations: TLspUnitRelations;
    FOptionsAsked: Integer;
    /// <summary>A und B liegen in Projekt P1, C und D in P2 (eigene Wurzel).</summary>
    FTwoProjects: Boolean;
    function Relations(const AName: string): TJSONValue;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RequestAnswersWithGenerationAndDepth;
    [Test]
    procedure CommandTakesDepthOption;
    [Test]
    procedure RequestNeedsUri;
    [Test]
    procedure MovesBetweenSections;
    [Test]
    procedure MoveRejectsWrongTargets;
    /// <summary>#3447: Kein Verschieben, wenn danach ein gleichnamiger Bezeichner aus einer anderen Unit käme.
    /// </summary>
    [Test]
    procedure MoveRejectsChangedResolution;
    [Test]
    procedure RemovesOnlyUnusedEntries;
    [Test]
    procedure MarksEntriesNeededOnlyInImplementation;
    [Test]
    procedure CostCommandAnswersRecompileCount;
    [Test]
    procedure UseUnitInfoListsInUsesAndCycles;
    [Test]
    procedure ProjectsKeepTheirGraphs;
    [Test]
    procedure CostDoesNotWaitForTheGraph;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.UnitRelations.Tests,
  Atlas.Text.Json,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Architecture.Contract;

const
  /// <summary>So lange wartet ein Test höchstens auf den Hintergrund des Uses-Graphen.</summary>
  cGraphWaitMs = 30000;

function FileOf(const AName: string): string;
begin
  Result := UsesUnit(AName, nil, nil).FileName;
end;

/// <summary>Text nach den Edits des WorkspaceEdit aus der Antwort {"edit": …}.</summary>
function Applied(const AText: string; AAnswer: TJSONValue): string;
var
  mChanges: TJSONObject;
  mItem: TJSONValue;
  mEdits: TArray<TTextEdit>;
  mEdit: TTextEdit;
begin
  mChanges := (AAnswer as TJSONObject).GetValue<TJSONObject>('edit.changes');
  Assert.AreEqual(1, Integer(mChanges.Count), 'eine Datei');
  mEdits := nil;
  for mItem in mChanges.Pairs[0].JsonValue as TJSONArray do
  begin
    mEdit := Default(TTextEdit);
    mEdit.Range.StartPos.Line := mItem.GetValue<Integer>('range.start.line');
    mEdit.Range.StartPos.Character := mItem.GetValue<Integer>('range.start.character');
    mEdit.Range.EndPos.Line := mItem.GetValue<Integer>('range.end.line');
    mEdit.Range.EndPos.Character := mItem.GetValue<Integer>('range.end.character');
    mEdit.NewText := mItem.GetValue<string>('newText');
    mEdits := mEdits + [mEdit];
  end;
  Result := TTextChanges.Apply(AText, mEdits);
end;

{ TLspUnitRelationsTests }

procedure TLspUnitRelationsTests.Setup;
var
  mTexts: TDictionary<string, string>;
  mSelf_: TLspUnitRelationsTests;

  procedure Add(const AName: string; const AInterface, AImplementation: TArray<string>);
  begin
    FIndex.AddUnit(UsesUnit(AName, AInterface, AImplementation));
    FTexts.AddOrSetValue(FileOf(AName), UnitSource(AName, AInterface, AImplementation));
  end;

begin
  FTexts := TDictionary<string, string>.Create;
  FIndex := TSymbolIndex.Create;
  // A ↔ B im interface, A → C im implementation; D verwendet A im implementation.
  Add('A', ['B'], ['C']);
  Add('B', ['A'], nil);
  Add('C', nil, nil);
  Add('D', nil, ['A']);
  FGraph := TUsesGraphService.Create(FIndex, TUsesGraphOptions.Default, TUsesGraphService.cProjectCapacity);
  FTwoProjects := False;
  mTexts := FTexts;
  mSelf_ := Self;
  FOptionsAsked := 0;
  FRelations := TLspUnitRelations.Create(FGraph,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mTexts.TryGetValue(AFileName, AText);
    end, nil,
    function(const AFileName: string): TArray<string>
    begin
      Result := nil;
    end,
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      AContext := Default(TUsesContext);
      // B liefert TB (nur im Test des Entfernens verwendet), C nichts.
      AContext.Info :=
        function(const AUnitName: string): TUsesUnitInfo
        begin
          Result := Default(TUsesUnitInfo);
          Result.Known := True;
          if SameText(AUnitName, 'B') then
          begin
            Result.Names := ['TB'];
          end;
        end;
      Result := True;
    end,
    function(const AFileName: string): TUsesGraphOptions
    begin
      Inc(mSelf_.FOptionsAsked);
      Result := TUsesGraphOptions.Default;
      if mSelf_.FTwoProjects then
      begin
        Result.Root := 'P1';
        if SameText(AFileName, FileOf('C')) or SameText(AFileName, FileOf('D')) then
        begin
          Result.Root := 'P2';
        end;
      end;
    end);
end;

procedure TLspUnitRelationsTests.TearDown;
begin
  FRelations.Free;
  FRelations := nil;
  FGraph.Free;
  FGraph := nil;
  FIndex := nil;
  FTexts.Free;
  FTexts := nil;
end;

procedure TLspUnitRelationsTests.RequestAnswersWithGenerationAndDepth;
var
  mParams: TJSONObject;
  mAnswer: TJSONValue;
  mUses_: TJSONArray;
begin
  mParams := TJSONObject.Create;
  try
    // Pfad statt URI: unter FPC/Linux führt die URI nicht auf denselben Windows-Pfad zurück.
    mParams.AddPair('uri', FileOf('A'));
    mAnswer := FRelations.Request(mParams);
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('found'));
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('depth'), 'Vorgabe: direkt');
      Assert.AreEqual(FIndex.Generation, mAnswer.GetValue<Int64>('generation'));
      Assert.IsTrue(FOptionsAsked > 0, 'Optionen je Datei');
      Assert.AreEqual(1, Integer(Length(FGraph.CachedRoots)), 'ein Graph für die Optionen der Datei');
      mUses_ := mAnswer.GetValue<TJSONArray>('uses');
      Assert.AreEqual(2, Integer(mUses_.Count));
      Assert.IsTrue(mUses_.Items[0].GetValue<Boolean>('cycle'), 'A ↔ B');
      Assert.IsTrue(mUses_.Items[1].GetValue<Boolean>('unused'), 'C liefert nichts');
      Assert.AreEqual(2, mAnswer.GetValue<TJSONArray>('usedBy').Count);
      Assert.AreEqual(2, mAnswer.GetValue<Integer>('recompileCount'), 'B und D');
    finally
      mAnswer.Free;
    end;
  finally
    mParams.Free;
  end;
end;

procedure TLspUnitRelationsTests.CommandTakesDepthOption;
var
  mArgs: TJSONArray;
  mOptions: TJSONObject;
  mAnswer: TJSONValue;
begin
  mArgs := TJsonBuild.Strings([FileOf('A')]);
  try
    mOptions := TJSONObject.Create;
    mOptions.AddPair('depth', TJSONNumber.Create(0));
    mArgs.AddElement(mOptions);
    mAnswer := FRelations.Execute(mArgs);
    try
      Assert.AreEqual(0, mAnswer.GetValue<Integer>('depth'));
      // B → A ist die Wurzel: wiederholt, nicht aufgeklappt.
      Assert.IsTrue(((mAnswer.GetValue<TJSONArray>('uses').Items[0] as TJSONObject).GetValue<TJSONArray>('children')
        .Items[0] as TJSONObject).GetValue<Boolean>('repeated'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspUnitRelationsTests.RequestNeedsUri;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        FRelations.Request(mParams).Free;
      end, EJsonRpcError);
    mParams.AddPair('uri', FileOf('A'));
    mParams.AddPair('depth', TJSONNumber.Create(-1));
    Assert.WillRaise(
      procedure
      begin
        FRelations.Request(mParams).Free;
      end, EJsonRpcError);
  finally
    mParams.Free;
  end;
end;

procedure TLspUnitRelationsTests.MovesBetweenSections;
var
  mArgs: TJSONArray;
  mAnswer: TJSONValue;
  mText: string;
begin
  mText := FTexts[FileOf('A')];
  mArgs := TJsonBuild.Strings([FileOf('A'), 'B', 'implementation']);
  try
    mAnswer := FRelations.Move(mArgs);
    try
      Assert.AreEqual('unit A;'#10'interface'#10#10'implementation'#10'uses'#10'  C, B;'#10'end.',
        Applied(mText, mAnswer));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJsonBuild.Strings([FileOf('A'), 'c', 'interface']);
  try
    mAnswer := FRelations.Move(mArgs);
    try
      Assert.AreEqual('unit A;'#10'interface'#10'uses'#10'  B, C;'#10'implementation'#10#10'end.',
        Applied(mText, mAnswer), 'Schreibweise aus dem Quelltext');
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspUnitRelationsTests.MoveRejectsWrongTargets;
var
  mEdits: TArray<TTextEdit>;
  mError: string;

  procedure Fails(const AValues: array of string);
  var
    mArgs: TJSONArray;
  begin
    mArgs := TJsonBuild.Strings(AValues);
    try
      Assert.WillRaise(
        procedure
        begin
          FRelations.Move(mArgs).Free;
        end, EJsonRpcError);
    finally
      mArgs.Free;
    end;
  end;

begin
  Assert.IsFalse(TLspUnitRelations.MoveEdits(FTexts[FileOf('A')], 'B', TUsesSection.Interface_, mEdits, mError));
  Assert.IsTrue(mError.Contains('interface'), mError);
  Assert.IsFalse(TLspUnitRelations.MoveEdits(FTexts[FileOf('A')], 'X', TUsesSection.Interface_, mEdits, mError));
  Assert.IsNull(mEdits);
  Fails([FileOf('A'), 'B', 'interface']);
  Fails([FileOf('A'), 'B', 'woanders']);
  Fails([FileOf('A'), 'B']);
  FTexts.AddOrSetValue('C:\Projekt\P.dpr', 'program P;'#10'uses'#10'  A;'#10'begin'#10'end.');
  Fails(['C:\Projekt\P.dpr', 'A', 'implementation']);
end;

procedure TLspUnitRelationsTests.MoveRejectsChangedResolution;
const
  cText = 'unit U;'#10'interface'#10'uses'#10'  Winapi.Windows, System.SysUtils;'#10'implementation'#10 +
    'procedure P;'#10'begin'#10'  DeleteFile(''a'');'#10'end;'#10'end.'#10;
var
  mDeclared: TUsesDeclaredFunc;
  mEdits: TArray<TTextEdit>;
  mError: string;
begin
  mDeclared :=
    function(const AUnitName: string): TArray<string>
    begin
      Result := nil;
      if SameText(AUnitName, 'Winapi.Windows') or SameText(AUnitName, 'System.SysUtils') then
      begin
        Result := TArray<string>.Create('DeleteFile');
      end;
    end;
  Assert.IsFalse(TLspUnitRelations.MoveEdits(cText, 'Winapi.Windows', TUsesSection.Implementation_, mDeclared,
    mEdits, mError));
  Assert.IsTrue(mError.Contains('DeleteFile'), mError);
  Assert.IsTrue(mError.Contains('System.SysUtils'), mError);
  // System.SysUtils liefert DeleteFile schon: verschieben geht.
  Assert.IsTrue(TLspUnitRelations.MoveEdits(cText, 'System.SysUtils', TUsesSection.Implementation_, mDeclared,
    mEdits, mError), mError);
  // Ohne Namen wie bisher.
  Assert.IsTrue(TLspUnitRelations.MoveEdits(cText, 'Winapi.Windows', TUsesSection.Implementation_, mEdits, mError),
    mError);
end;

procedure TLspUnitRelationsTests.RemovesOnlyUnusedEntries;
var
  mArgs: TJSONArray;
  mAnswer: TJSONValue;
  mText: string;
begin
  mText := 'unit A;'#10'interface'#10'uses'#10'  B;'#10'type'#10'  T = TB;'#10'implementation'#10'uses'#10'  C;'#10'end.';
  FTexts.AddOrSetValue(FileOf('A'), mText);
  mArgs := TJsonBuild.Strings([FileOf('A'), 'C']);
  try
    mAnswer := FRelations.Remove(mArgs);
    try
      Assert.IsFalse(Applied(mText, mAnswer).Contains('C;'), 'C entfernt');
      Assert.IsTrue(Applied(mText, mAnswer).Contains('  B;'), 'B bleibt');
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJsonBuild.Strings([FileOf('A'), 'B']);
  try
    Assert.WillRaise(
      procedure
      begin
        FRelations.Remove(mArgs).Free;
      end, EJsonRpcError, 'B wird verwendet');
  finally
    mArgs.Free;
  end;
end;

procedure TLspUnitRelationsTests.MarksEntriesNeededOnlyInImplementation;
var
  mParams: TJSONObject;
  mAnswer: TJSONValue;
  mUses_: TJSONArray;
begin
  // TB aus B wird nur in der implementation gebraucht: B lässt sich verschieben.
  FTexts.AddOrSetValue(FileOf('A'), 'unit A;'#10'interface'#10'uses'#10'  B;'#10'implementation'#10'uses'#10'  C;'#10 +
    'var'#10'  V: TB;'#10'end.');
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('uri', FileOf('A'));
    mAnswer := FRelations.Request(mParams);
    try
      mUses_ := mAnswer.GetValue<TJSONArray>('uses');
      Assert.AreEqual('B', mUses_.Items[0].GetValue<string>('name'));
      Assert.IsTrue(mUses_.Items[0].GetValue<Boolean>('onlyImplementation'));
      Assert.IsNull((mUses_.Items[0] as TJSONObject).GetValue('unused'));
      Assert.IsNull((mUses_.Items[1] as TJSONObject).GetValue('onlyImplementation'), 'C steht schon dort');
      Assert.IsTrue(mUses_.Items[1].GetValue<Boolean>('unused'));
    finally
      mAnswer.Free;
    end;
  finally
    mParams.Free;
  end;
end;

procedure TLspUnitRelationsTests.CostCommandAnswersRecompileCount;
var
  mArgs: TJSONArray;
  mAnswer: TJSONValue;
begin
  // Erst den Graphen bereitstellen: interfaceCost wartet nicht auf ihn (CostDoesNotWaitForTheGraph).
  Relations('A').Free;
  mArgs := TJsonBuild.Strings([FileOf('A')]);
  try
    mAnswer := FRelations.Cost(mArgs);
    try
      Assert.AreEqual('current', mAnswer.GetValue<string>('graph'));
      Assert.IsTrue(mAnswer.GetValue<Boolean>('found'));
      Assert.AreEqual('A', mAnswer.GetValue<string>('unit'));
      Assert.AreEqual(2, mAnswer.GetValue<Integer>('recompileCount'), 'B und D');
      Assert.AreEqual('B', mAnswer.GetValue<TJSONArray>('units').Items[0].Value);
      Assert.AreEqual('D', mAnswer.GetValue<TJSONArray>('units').Items[1].Value);
      Assert.AreEqual(FIndex.Generation, mAnswer.GetValue<Int64>('generation'));
      Assert.AreEqual(1, FGraph.Rebuilds, 'derselbe Graph wie atlas/unitRelations');
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJsonBuild.Strings([FileOf('C')]);
  try
    mAnswer := FRelations.Cost(mArgs);
    try
      // A verwendet C nur im implementation: A wird neu übersetzt, B und D nicht.
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('recompileCount'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJSONArray.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        FRelations.Cost(mArgs).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
  end;
end;

function TLspUnitRelationsTests.Relations(const AName: string): TJSONValue;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('uri', FileOf(AName));
    Result := FRelations.Request(mParams);
  finally
    mParams.Free;
  end;
end;

procedure TLspUnitRelationsTests.ProjectsKeepTheirGraphs;
begin
  FTwoProjects := True;
  // Reiterwechsel zwischen Units zweier Projekte: je Projekt einmal aufgebaut, danach nur gelesen.
  Relations('A').Free;
  Relations('C').Free;
  Relations('A').Free;
  Relations('D').Free;
  Relations('B').Free;
  Assert.AreEqual(2, FGraph.Rebuilds, 'ein Aufbau je Projekt');
  Assert.AreEqual(2, Integer(Length(FGraph.CachedRoots)));
  Assert.AreEqual('P1,P2', string.Join(',', FGraph.CachedRoots), 'zuletzt benutzt zuerst');
  Assert.AreEqual(0, FGraph.Updates, 'Index unverändert');
end;

procedure TLspUnitRelationsTests.CostDoesNotWaitForTheGraph;
var
  mArgs: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArgs := TJsonBuild.Strings([FileOf('A')]);
  try
    mAnswer := FRelations.Cost(mArgs);
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('pending'), 'Graph fehlt noch');
      Assert.AreEqual('pending', mAnswer.GetValue<string>('graph'));
      Assert.IsFalse(mAnswer.GetValue<Boolean>('found'));
      Assert.IsNull(mAnswer.FindValue('recompileCount'));
    finally
      mAnswer.Free;
    end;
    Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
    Assert.AreEqual(1, FGraph.Rebuilds, 'im Hintergrund aufgebaut');
    mAnswer := FRelations.Cost(mArgs);
    try
      Assert.IsNull(mAnswer.FindValue('pending'));
      Assert.AreEqual(2, mAnswer.GetValue<Integer>('recompileCount'), 'B und D');
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspUnitRelationsTests.UseUnitInfoListsInUsesAndCycles;
var
  mArgs: TJSONArray;
  mAnswer: TJSONValue;
  mCycles: TJSONArray;
begin
  mArgs := TJsonBuild.Strings([FileOf('A')]);
  try
    mAnswer := FRelations.UseUnitInfo(mArgs);
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('found'));
      Assert.AreEqual('A', mAnswer.GetValue<string>('unit'));
      // „schon in uses“: beide Listen aus dem Text.
      Assert.AreEqual(2, mAnswer.GetValue<TJSONArray>('inUses').Count);
      Assert.AreEqual('B', mAnswer.GetValue<TJSONArray>('inUses').Items[0].Value);
      Assert.AreEqual('C', mAnswer.GetValue<TJSONArray>('inUses').Items[1].Value);
      // B verwendet A im interface (Kreis, den der Compiler ablehnt), D nur im implementation.
      mCycles := mAnswer.GetValue<TJSONArray>('cycles');
      Assert.AreEqual(2, Integer(mCycles.Count));
      Assert.AreEqual('B', (mCycles.Items[0] as TJSONObject).GetValue<string>('name'));
      Assert.AreEqual('A → B → A', (mCycles.Items[0] as TJSONObject).GetValue('interfacePath').Value);
      Assert.AreEqual('D', (mCycles.Items[1] as TJSONObject).GetValue<string>('name'));
      Assert.IsNull((mCycles.Items[1] as TJSONObject).GetValue('interfacePath'));
      Assert.AreEqual('A → D → A', (mCycles.Items[1] as TJSONObject).GetValue('path').Value);
      Assert.AreEqual(FIndex.Generation, mAnswer.GetValue<Int64>('generation'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJsonBuild.Strings([FileOf('C')]);
  try
    mAnswer := FRelations.UseUnitInfo(mArgs);
    try
      Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('inUses').Count);
      // A, B und D erreichen C nur über das implementation-uses von A: überall nur ein Hinweis.
      mCycles := mAnswer.GetValue<TJSONArray>('cycles');
      Assert.AreEqual(3, Integer(mCycles.Count));
      Assert.AreEqual('C → B → A → C', (mCycles.Items[1] as TJSONObject).GetValue('path').Value);
      Assert.IsNull((mCycles.Items[1] as TJSONObject).GetValue('interfacePath'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
  mArgs := TJSONArray.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        FRelations.UseUnitInfo(mArgs).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspUnitRelationsTests);

end.
