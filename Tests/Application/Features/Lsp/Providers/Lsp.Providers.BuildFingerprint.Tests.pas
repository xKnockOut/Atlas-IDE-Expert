unit Lsp.Providers.BuildFingerprint.Tests;

// Fingerabdruck eines Builds im LSP-Server (#569): Befehl atlas.server.buildFingerprint mit Speichern und Vergleich,
// geänderte Unit samt Abhängigen, geänderte Include-Datei, geänderte Projektoption und der Hinweis, dass der Graph
// noch fehlt; Hashes aus einer Tabelle, der Cache in einem Wegwerfordner.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesService,
  Lsp.Providers.BuildFingerprint;

type
  [TestFixture]
  TLspBuildFingerprintTests = class
  private
    FTexts: TDictionary<string, string>;
    FHashes: TDictionary<string, string>;
    FIndex: ISymbolIndex;
    FGraph: TUsesGraphService;
    FCommand: TLspBuildFingerprint;
    FRoot: string;
    FStamps: TDictionary<string, Int64>;
    procedure Stamp(const AFileName: string; AStamp: Int64);
    function StoreThenChange(const AFileName, AHash: string): TJSONObject;
    function Run(const AMode: string): TJSONObject;
    function Contains(AAnswer: TJSONObject; const AName: string): Boolean;
    procedure AddUnit(const AName: string; const AInterface, AImplementation, AIncludes: TArray<string>);
    procedure SetProject(const AProps: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutStoredStateNothingIsPlanned;
    [Test]
    procedure UnchangedStateAfterStoreChangesNothing;
    [Test]
    procedure ChangedUnitPullsInItsDependents;
    [Test]
    procedure ChangedIncludePullsInTheUnitsThatIncludeIt;
    [Test]
    procedure ChangedDefineRebuildsEverything;
    [Test]
    procedure EverythingNamesAllUnitsWithSource;
    [Test]
    procedure ChangedUnitSendsNoSourceUnits;
    /// <summary>Bearbeitet und gespeichert: Die .pas ist neuer als die .dcu, der Make übersetzt sie selbst.</summary>
    [Test]
    procedure ChangedUnitNewerThanItsDcuPlansNothing;
    /// <summary>Anderer Inhalt mit älterem Zeitstempel (Branch-Wechsel): Das sieht der Make nicht.</summary>
    [Test]
    procedure ChangedUnitOlderThanItsDcuStillCounts;
    [Test]
    procedure ChangedIncludeNewerThanTheUnitDcuPlansNothing;
    [Test]
    procedure DcuIsLookedUpInTheOutputFolder;
    [Test]
    procedure UnitWithoutDcuIsNewWhenOtherDcusExist;
    [Test]
    procedure UnresolvedOutputFolderStillCounts;
    [Test]
    procedure MissingGraphIsPending;
    [Test]
    procedure ProjectIsRequired;
    /// <summary>#4601: Ließ sich eine Datei einmal nicht lesen, wird sie bei gleichem Zeitstempel und gleicher Größe wieder
    /// gelesen.</summary>
    [Test]
    procedure UnreadableFileIsReadAgain;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.Contract;

const
  cProject = 'C:\Projekt\P.dproj';
  /// <summary>So lange wartet ein Test höchstens auf den Hintergrund des Uses-Graphen.</summary>
  cGraphWaitMs = 30000;

function FileOf(const AName: string): string;
begin
  Result := UsesUnit(AName, nil, nil).FileName;
end;

function ProjectText(const AProps: string): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform>' + AProps + '</PropertyGroup></Project>';
end;

{ TLspBuildFingerprintTests }

procedure TLspBuildFingerprintTests.AddUnit(const AName: string; const AInterface, AImplementation,
  AIncludes: TArray<string>);
var
  mUnit: TUnitIndex;
begin
  mUnit := UsesUnit(AName, AInterface, AImplementation);
  mUnit.Includes := AIncludes;
  FIndex.AddUnit(mUnit);
  FHashes.AddOrSetValue(mUnit.FileName, 'h-' + AName);
end;

procedure TLspBuildFingerprintTests.SetProject(const AProps: string);
begin
  FTexts.AddOrSetValue(cProject, ProjectText(AProps));
end;

procedure TLspBuildFingerprintTests.Setup;
begin
  FTexts := TDictionary<string, string>.Create;
  FHashes := TDictionary<string, string>.Create;
  FIndex := TSymbolIndex.Create;
  FRoot := TPath.Combine(TPath.GetTempPath, 'atlas-fp-' + TGUID.NewGuid.ToString);
  FStamps := TDictionary<string, Int64>.Create;
  SetProject('');
  // C ← A (implementation), B ← A (interface), D ← B (implementation); A bindet Defs.inc ein.
  AddUnit('C', nil, nil, nil);
  AddUnit('B', nil, nil, nil);
  AddUnit('A', ['B'], ['C'], ['C:\Projekt\Defs.inc']);
  AddUnit('D', nil, ['A'], nil);
  FHashes.AddOrSetValue('C:\Projekt\Defs.inc', 'h-inc');
  FGraph := TUsesGraphService.Create(FIndex, TUsesGraphOptions.Default, TUsesGraphService.cProjectCapacity);
  FCommand := TLspBuildFingerprint.Create(FGraph, FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FTexts.TryGetValue(AFileName, AText);
    end,
    function(const AFileName: string): TUsesGraphOptions
    begin
      Result := TUsesGraphOptions.Default;
    end, FRoot,
    function(const AFileName: string): string
    begin
      if not FHashes.TryGetValue(AFileName, Result) then
      begin
        Result := '';
      end;
    end);
  FCommand.StampOf :=
    function(const AFileName: string; out AStamp: Int64): Boolean
    begin
      Result := FStamps.TryGetValue(LowerCase(AFileName.Replace('/', '\')), AStamp);
    end;
end;

procedure TLspBuildFingerprintTests.TearDown;
begin
  FCommand.Free;
  FCommand := nil;
  FGraph.Free;
  FGraph := nil;
  FIndex := nil;
  FHashes.Free;
  FHashes := nil;
  FStamps.Free;
  FStamps := nil;
  FTexts.Free;
  FTexts := nil;
  if TDirectory.Exists(FRoot) then
  begin
    TDirectory.Delete(FRoot, True);
  end;
  FRoot := '';
end;

function TLspBuildFingerprintTests.Run(const AMode: string): TJSONObject;
var
  mArgs: TJSONArray;
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('project', cProject);
  mObject.AddPair('compiler', '37.0');
  mObject.AddPair('mode', AMode);
  mArgs := TJSONArray.Create;
  try
    mArgs.AddElement(mObject);
    Result := FCommand.Execute(mArgs) as TJSONObject;
  finally
    mArgs.Free;
  end;
end;

procedure TLspBuildFingerprintTests.Stamp(const AFileName: string; AStamp: Int64);
begin
  FStamps.AddOrSetValue(LowerCase(AFileName), AStamp);
end;

/// <summary>Speichert den Stand, gibt AFileName den Inhalt AHash und fragt nach.</summary>
function TLspBuildFingerprintTests.StoreThenChange(const AFileName, AHash: string): TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  FHashes.AddOrSetValue(AFileName, AHash);
  Result := Run('check');
end;

function TLspBuildFingerprintTests.Contains(AAnswer: TJSONObject; const AName: string): Boolean;
var
  mItem: TJSONValue;
begin
  Result := False;
  for mItem in AAnswer.GetValue<TJSONArray>('units') do
  begin
    Result := Result or SameText(mItem.Value, AName);
  end;
end;

procedure TLspBuildFingerprintTests.WithoutStoredStateNothingIsPlanned;
var
  mAnswer: TJSONObject;
begin
  Run('check').Free;
  // Erste Antwort: Der Graph entsteht im Hintergrund; danach liegt er vor.
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  mAnswer := Run('check');
  try
    Assert.IsFalse(mAnswer.GetValue<Boolean>('pending'));
    Assert.IsFalse(mAnswer.GetValue<Boolean>('known'));
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
    Assert.AreEqual(5, mAnswer.GetValue<Integer>('files'), 'vier Units und eine Include-Datei');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.UnchangedStateAfterStoreChangesNothing;
var
  mAnswer: TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  mAnswer := Run('check');
  try
    Assert.IsTrue(mAnswer.GetValue<Boolean>('known'));
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('changeCount'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedUnitPullsInItsDependents;
var
  mAnswer: TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  // C bekommt einen anderen Inhalt (auch mit älterem Zeitstempel): A (implementation) und D (über A) kommen mit.
  FHashes.AddOrSetValue(FileOf('C'), 'h-C-alt');
  mAnswer := Run('check');
  try
    Assert.AreEqual('units', mAnswer.GetValue<string>('scope'));
    Assert.IsTrue(Contains(mAnswer, 'C'));
    Assert.IsTrue(Contains(mAnswer, 'A'));
    Assert.IsFalse(Contains(mAnswer, 'B'), 'B verwendet C nicht');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedIncludePullsInTheUnitsThatIncludeIt;
var
  mAnswer: TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  FHashes.AddOrSetValue('C:\Projekt\Defs.inc', 'h-inc-neu');
  mAnswer := Run('check');
  try
    Assert.AreEqual('units', mAnswer.GetValue<string>('scope'));
    Assert.IsTrue(Contains(mAnswer, 'A'));
    Assert.IsTrue(Contains(mAnswer, 'D'));
    Assert.AreEqual('fileChanged', mAnswer.GetValue<TJSONArray>('changes').Items[0].GetValue<string>('kind'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedDefineRebuildsEverything;
var
  mAnswer: TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  SetProject('<DCC_Define>NEU</DCC_Define>');
  mAnswer := Run('check');
  try
    Assert.AreEqual('all', mAnswer.GetValue<string>('scope'));
    Assert.AreEqual('defines', mAnswer.GetValue<TJSONArray>('changes').Items[0].GetValue<string>('kind'));
  finally
    mAnswer.Free;
  end;
end;

function NameListed(AList: TJSONArray; const AName: string): Boolean;
var
  mItem: TJSONValue;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem.Value, AName);
  end;
end;

procedure TLspBuildFingerprintTests.EverythingNamesAllUnitsWithSource;
var
  mAnswer: TJSONObject;
  mList: TJSONArray;
begin
  // F-12: Lose verwendet niemand; auch ihre .dcu darf das Plugin löschen, weil es den Quelltext gibt.
  AddUnit('Lose', nil, nil, nil);
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  SetProject('<DCC_Define>NEU</DCC_Define>');
  mAnswer := Run('check');
  try
    Assert.AreEqual('all', mAnswer.GetValue<string>('scope'));
    mList := mAnswer.GetValue<TJSONArray>('sourceUnits');
    Assert.IsNotNull(mList, 'bei scope all schickt der Server die Units mit Quelltext');
    Assert.AreEqual(5, mList.Count);
    Assert.IsTrue(NameListed(mList, 'A') and NameListed(mList, 'D') and NameListed(mList, 'Lose'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedUnitSendsNoSourceUnits;
var
  mAnswer: TJSONObject;
begin
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  FHashes.AddOrSetValue(FileOf('C'), 'h-C2');
  mAnswer := Run('check');
  try
    Assert.AreEqual('units', mAnswer.GetValue<string>('scope'));
    Assert.IsNull(mAnswer.FindValue('sourceUnits'), 'nur bei scope all');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedUnitNewerThanItsDcuPlansNothing;
var
  mAnswer: TJSONObject;
begin
  Stamp(FileOf('C'), 200);
  Stamp('C:\Projekt\C.dcu', 100);
  mAnswer := StoreThenChange(FileOf('C'), 'h-C-neu');
  try
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('changeCount'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedUnitOlderThanItsDcuStillCounts;
var
  mAnswer: TJSONObject;
begin
  Stamp(FileOf('C'), 100);
  Stamp('C:\Projekt\C.dcu', 200);
  mAnswer := StoreThenChange(FileOf('C'), 'h-C-alt');
  try
    Assert.AreEqual('units', mAnswer.GetValue<string>('scope'));
    Assert.IsTrue(Contains(mAnswer, 'C'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ChangedIncludeNewerThanTheUnitDcuPlansNothing;
var
  mAnswer: TJSONObject;
begin
  Stamp('C:\Projekt\Defs.inc', 200);
  Stamp('C:\Projekt\A.dcu', 100);
  mAnswer := StoreThenChange('C:\Projekt\Defs.inc', 'h-inc-neu');
  try
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.DcuIsLookedUpInTheOutputFolder;
var
  mAnswer: TJSONObject;
begin
  SetProject('<DCC_DcuOutput>.\Dcu</DCC_DcuOutput>');
  Stamp(FileOf('C'), 200);
  // Neben der Unit liegt eine neuere .dcu, die der Compiler nicht schreibt: Sie zählt nicht.
  Stamp('C:\Projekt\C.dcu', 300);
  Stamp('C:\Projekt\Dcu\C.dcu', 100);
  mAnswer := StoreThenChange(FileOf('C'), 'h-C-neu');
  try
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.UnitWithoutDcuIsNewWhenOtherDcusExist;
var
  mAnswer: TJSONObject;
begin
  // C hat noch keine .dcu, A schon: Der Ordner stimmt, der Make übersetzt C ohnehin.
  Stamp(FileOf('C'), 200);
  Stamp('C:\Projekt\A.dcu', 100);
  mAnswer := StoreThenChange(FileOf('C'), 'h-C-neu');
  try
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.UnresolvedOutputFolderStillCounts;
var
  mAnswer: TJSONObject;
begin
  // F-01 (Review 2.5.2): Ein Makro, das der Server nicht auflöst, führt in einen Ordner ohne .dcu. Dann ist
  // unbekannt, ob der Make die Unit sieht, und die Änderung zählt (im Zweifel False).
  SetProject('<DCC_DcuOutput>$(Unbekannt)\Dcu</DCC_DcuOutput>');
  Stamp(FileOf('C'), 200);
  Stamp('C:\Projekt\Dcu\C.dcu', 100);
  mAnswer := StoreThenChange(FileOf('C'), 'h-C-neu');
  try
    Assert.AreEqual('units', mAnswer.GetValue<string>('scope'));
    Assert.IsTrue(Contains(mAnswer, 'C'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.MissingGraphIsPending;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run('check');
  try
    Assert.IsTrue(mAnswer.GetValue<Boolean>('pending'), 'der Befehl wartet nie auf den Aufbau');
    Assert.AreEqual('none', mAnswer.GetValue<string>('scope'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildFingerprintTests.ProjectIsRequired;
var
  mArgs: TJSONArray;
begin
  mArgs := TJSONArray.Create;
  try
    mArgs.AddElement(TJSONObject.Create);
    Assert.WillRaise(
      procedure
      begin
        FCommand.Execute(mArgs).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
  end;
end;

procedure TLspBuildFingerprintTests.UnreadableFileIsReadAgain;
var
  mUnit: TUnitIndex;
  mStamp: TDateTime;
  mFind: TSearchRec;
  mAnswer: TJSONObject;
  mBytes: TBytes;
begin
  // Ein Ordner an der Stelle der Datei: vorhanden, aber nicht als Datei zu öffnen.
  mUnit := UsesUnit('Q', nil, nil);
  mUnit.FileName := TPath.Combine(FRoot, 'Q.pas');
  ForceDirectories(mUnit.FileName);
  mStamp := EncodeDate(2026, 5, 4);
  TDirectory.SetLastWriteTime(mUnit.FileName, mStamp);
  Assert.AreEqual(0, FindFirst(mUnit.FileName, faAnyFile, mFind));
  SetLength(mBytes, mFind.Size);
  FindClose(mFind);
  FIndex.AddUnit(mUnit);
  FreeAndNil(FCommand);
  FCommand := TLspBuildFingerprint.Create(FGraph, FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FTexts.TryGetValue(AFileName, AText);
    end,
    function(const AFileName: string): TUsesGraphOptions
    begin
      Result := TUsesGraphOptions.Default;
    end, TPath.Combine(FRoot, 'cache'), nil);
  Run('store').Free;
  Assert.IsTrue(FGraph.WaitIdle(cGraphWaitMs));
  Run('store').Free;
  TDirectory.Delete(mUnit.FileName);
  TFile.WriteAllBytes(mUnit.FileName, mBytes);
  TFile.SetLastWriteTime(mUnit.FileName, mStamp);
  mAnswer := Run('check');
  try
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('changeCount'));
  finally
    mAnswer.Free;
  end;
end;

end.
