unit Atlas.Common.Projects.BuildFingerprint.Tests;

// Fingerabdruck eines Builds (#569): Kopf aus den Projektoptionen, Vergleich, Umfang des Neubaus (Einheiten oder
// alles), Include-Dateien, abhängige Units und das Speichern als JSON; ohne Dateizugriff und ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBuildFingerprintTests = class
  public
    [Test]
    procedure EqualStatesGiveNoChange;
    [Test]
    procedure ChangedFileIsReported;
    [Test]
    procedure OlderContentWithOlderStampStillCounts;
    [Test]
    procedure AddedAndRemovedFilesAreReported;
    [Test]
    procedure UnknownBeforeStateGivesNoPlan;
    [Test]
    procedure ChangedUnitPullsInItsDependents;
    [Test]
    procedure ChangedIncludePullsInItsUnits;
    [Test]
    procedure ChangedDefineRebuildsEverything;
    [Test]
    procedure ChangedSwitchRebuildsEverything;
    [Test]
    procedure ChangedSearchPathRebuildsEverything;
    [Test]
    procedure ChangedCompilerRebuildsEverything;
    [Test]
    procedure NothingChangedPlansNothing;
    /// <summary>Gespeicherte Änderung, die der Make am Zeitstempel erkennt: kein Neubau, kein Grund.</summary>
    [Test]
    procedure ChangeTheMakeSeesPlansNothing;
    [Test]
    procedure ChangeTheMakeMissesPullsInDependents;
    [Test]
    procedure OptionChangeCountsEvenIfTheMakeSeesFiles;
    [Test]
    procedure RemovedFileAlwaysCounts;
    [Test]
    procedure HeaderReadsDefinesAndSwitchesFromTheProject;
    [Test]
    procedure JsonRoundTripKeepsTheState;
    [Test]
    procedure ForeignJsonIsRejected;
    [Test]
    procedure HeaderReadsAssertions;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options,
  Atlas.Common.Projects.BuildFingerprint;

function UnitFile(const AName, AHash: string): TFingerprintFile;
begin
  Result := Default(TFingerprintFile);
  Result.Path := 'C:\P\' + AName + '.pas';
  Result.UnitName := AName;
  Result.Hash := AHash;
end;

function IncludeFile(const AName, AHash: string; const AUsedBy: TArray<string>): TFingerprintFile;
begin
  Result := Default(TFingerprintFile);
  Result.Path := 'C:\P\' + AName;
  Result.Hash := AHash;
  Result.UsedBy := AUsedBy;
end;

function State(const AFiles: TArray<TFingerprintFile>): TBuildFingerprint;
begin
  Result := Default(TBuildFingerprint);
  Result.Compiler := '37.0';
  Result.Defines := ['DEBUG'];
  Result.SearchPaths := ['C:\Lib'];
  Result.Settings := [TPair<string, string>.Create('DCC_Optimize', 'false')];
  Result.Files := AFiles;
end;

function Dependents(const AUnit: string): TArray<string>;
begin
  Result := nil;
  if SameText(AUnit, 'Base') then
  begin
    Result := ['Mid', 'Top'];
  end
  else if SameText(AUnit, 'Mid') then
  begin
    Result := ['Top'];
  end;
end;

function Contains(const AValues: TArray<string>; const AValue: string): Boolean;
var
  mValue: string;
begin
  Result := False;
  for mValue in AValues do
  begin
    Result := Result or SameText(mValue, AValue);
  end;
end;

{ TBuildFingerprintTests }

procedure TBuildFingerprintTests.EqualStatesGiveNoChange;
var
  mState: TBuildFingerprint;
begin
  mState := State([UnitFile('A', '1'), UnitFile('B', '2')]);
  Assert.AreEqual(0, Integer(Length(TBuildFingerprints.Compare(mState, mState))));
end;

procedure TBuildFingerprintTests.ChangedFileIsReported;
var
  mChanges: TArray<TFingerprintChange>;
begin
  mChanges := TBuildFingerprints.Compare(State([UnitFile('A', '1')]), State([UnitFile('A', '9')]));
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Kind = TFingerprintChangeKind.FileChanged);
  Assert.AreEqual('1', mChanges[0].Before);
  Assert.AreEqual('9', mChanges[0].After);
end;

procedure TBuildFingerprintTests.OlderContentWithOlderStampStillCounts;
var
  mPlan: TFingerprintPlan;
begin
  // Der Vergleich kennt keine Zeitstempel: Ein anderer Inhalt zählt, auch wenn die Datei älter wirkt.
  mPlan := TBuildFingerprints.Plan(State([UnitFile('A', 'neu')]), State([UnitFile('A', 'alt')]), Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.Units);
  Assert.IsTrue(Contains(mPlan.Units, 'A'));
end;

procedure TBuildFingerprintTests.AddedAndRemovedFilesAreReported;
var
  mChanges: TArray<TFingerprintChange>;
begin
  mChanges := TBuildFingerprints.Compare(State([UnitFile('A', '1'), UnitFile('B', '2')]),
    State([UnitFile('A', '1'), UnitFile('C', '3')]));
  Assert.AreEqual(2, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Kind = TFingerprintChangeKind.FileAdded);
  Assert.IsTrue(mChanges[1].Kind = TFingerprintChangeKind.FileRemoved);
end;

procedure TBuildFingerprintTests.UnknownBeforeStateGivesNoPlan;
var
  mPlan: TFingerprintPlan;
begin
  mPlan := TBuildFingerprints.Plan(Default(TBuildFingerprint), State([UnitFile('A', '1')]), Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.None);
end;

procedure TBuildFingerprintTests.ChangedUnitPullsInItsDependents;
var
  mPlan: TFingerprintPlan;
begin
  mPlan := TBuildFingerprints.Plan(State([UnitFile('Base', '1'), UnitFile('Mid', '2')]),
    State([UnitFile('Base', '9'), UnitFile('Mid', '2')]), Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.Units);
  Assert.AreEqual(3, Integer(Length(mPlan.Units)));
  Assert.IsTrue(Contains(mPlan.Units, 'Base'));
  Assert.IsTrue(Contains(mPlan.Units, 'Mid'));
  Assert.IsTrue(Contains(mPlan.Units, 'Top'));
end;

procedure TBuildFingerprintTests.ChangedIncludePullsInItsUnits;
var
  mPlan: TFingerprintPlan;
begin
  mPlan := TBuildFingerprints.Plan(State([IncludeFile('Defs.inc', '1', ['Mid'])]),
    State([IncludeFile('Defs.inc', '2', ['Mid'])]), Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.Units);
  Assert.IsTrue(Contains(mPlan.Units, 'Mid'));
  Assert.IsTrue(Contains(mPlan.Units, 'Top'));
end;

procedure TBuildFingerprintTests.ChangedDefineRebuildsEverything;
var
  mAfter: TBuildFingerprint;
  mPlan: TFingerprintPlan;
begin
  mAfter := State(nil);
  mAfter.Defines := ['DEBUG', 'TRACE'];
  mPlan := TBuildFingerprints.Plan(State(nil), mAfter, Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.All);
  Assert.AreEqual('TRACE', mPlan.Changes[0].Name);
end;

procedure TBuildFingerprintTests.ChangedSwitchRebuildsEverything;
var
  mAfter: TBuildFingerprint;
  mPlan: TFingerprintPlan;
begin
  mAfter := State(nil);
  mAfter.Settings := [TPair<string, string>.Create('DCC_Optimize', 'true')];
  mPlan := TBuildFingerprints.Plan(State(nil), mAfter, Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.All);
  Assert.IsTrue(mPlan.Changes[0].Kind = TFingerprintChangeKind.Setting);
  Assert.AreEqual('DCC_Optimize', mPlan.Changes[0].Name);
end;

procedure TBuildFingerprintTests.ChangedSearchPathRebuildsEverything;
var
  mAfter: TBuildFingerprint;
begin
  mAfter := State(nil);
  mAfter.SearchPaths := ['C:\Lib', 'C:\Neu'];
  Assert.IsTrue(TBuildFingerprints.Plan(State(nil), mAfter, Dependents).Scope = TFingerprintScope.All);
end;

procedure TBuildFingerprintTests.ChangedCompilerRebuildsEverything;
var
  mAfter: TBuildFingerprint;
  mPlan: TFingerprintPlan;
begin
  mAfter := State(nil);
  mAfter.Compiler := '38.0';
  mPlan := TBuildFingerprints.Plan(State(nil), mAfter, Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.All);
  Assert.IsTrue(mPlan.Changes[0].Kind = TFingerprintChangeKind.Compiler);
end;

procedure TBuildFingerprintTests.NothingChangedPlansNothing;
var
  mState: TBuildFingerprint;
  mPlan: TFingerprintPlan;
begin
  mState := State([UnitFile('A', '1')]);
  mPlan := TBuildFingerprints.Plan(mState, mState, Dependents);
  Assert.IsTrue(mPlan.Scope = TFingerprintScope.None);
  Assert.AreEqual(0, Integer(Length(mPlan.Units)));
end;

function MakeSeesAll(const AChange: TFingerprintChange): Boolean;
begin
  Result := True;
end;

function MakeSeesNothing(const AChange: TFingerprintChange): Boolean;
begin
  Result := False;
end;

procedure TBuildFingerprintTests.ChangeTheMakeSeesPlansNothing;
var
  mPlan: TFingerprintPlan;
begin
  mPlan := TBuildFingerprints.PlanFor(State([UnitFile('Base', '1'), IncludeFile('Defs.inc', '1', ['Mid'])]),
    State([UnitFile('Base', '2'), IncludeFile('Defs.inc', '2', ['Mid']), UnitFile('Neu', '1')]), Dependents,
    MakeSeesAll);
  Assert.AreEqual(Ord(TFingerprintScope.None), Ord(mPlan.Scope));
  Assert.AreEqual(0, Integer(Length(mPlan.Changes)));
  Assert.AreEqual(0, Integer(Length(mPlan.Units)));
end;

procedure TBuildFingerprintTests.ChangeTheMakeMissesPullsInDependents;
var
  mPlan: TFingerprintPlan;
begin
  mPlan := TBuildFingerprints.PlanFor(State([UnitFile('Base', '1')]), State([UnitFile('Base', '2')]), Dependents,
    MakeSeesNothing);
  Assert.AreEqual(Ord(TFingerprintScope.Units), Ord(mPlan.Scope));
  Assert.AreEqual(3, Integer(Length(mPlan.Units)));
end;

procedure TBuildFingerprintTests.OptionChangeCountsEvenIfTheMakeSeesFiles;
var
  mAfter: TBuildFingerprint;
  mPlan: TFingerprintPlan;
begin
  mAfter := State([UnitFile('Base', '2')]);
  mAfter.Defines := ['DEBUG', 'TRACE'];
  mPlan := TBuildFingerprints.PlanFor(State([UnitFile('Base', '1')]), mAfter, Dependents, MakeSeesAll);
  Assert.AreEqual(Ord(TFingerprintScope.All), Ord(mPlan.Scope));
  Assert.AreEqual(1, Integer(Length(mPlan.Changes)), 'nur das Symbol, nicht die Unit');
end;

procedure TBuildFingerprintTests.RemovedFileAlwaysCounts;
var
  mPlan: TFingerprintPlan;
begin
  // Ohne Quelltext nimmt der Make die alte .dcu weiter: das sieht er nicht.
  mPlan := TBuildFingerprints.PlanFor(State([UnitFile('Base', '1'), UnitFile('Mid', '1')]),
    State([UnitFile('Mid', '1')]), Dependents, MakeSeesAll);
  Assert.AreEqual(Ord(TFingerprintScope.Units), Ord(mPlan.Scope));
  Assert.AreEqual(Ord(TFingerprintChangeKind.FileRemoved), Ord(mPlan.Changes[0].Kind));
end;

procedure TBuildFingerprintTests.HeaderReadsDefinesAndSwitchesFromTheProject;
const
  cText = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform>' +
    '<DCC_Define>ZED;ALPHA;$(DCC_Define)</DCC_Define><DCC_Optimize>false</DCC_Optimize></PropertyGroup></Project>';
var
  mInfo: TProjectInfo;
  mHeader: TBuildFingerprint;
begin
  mInfo := TProjectOptions.ReadAll('C:\P\P.dproj', cText, False)[0];
  mHeader := TBuildFingerprints.Header(mInfo, ' 37.0 ');
  Assert.AreEqual('37.0', mHeader.Compiler);
  Assert.AreEqual('ALPHA', mHeader.Defines[0]);
  Assert.AreEqual('ZED', mHeader.Defines[1]);
  Assert.IsTrue(Length(mHeader.Settings) > 1);
  Assert.AreEqual('DCC_Alignment', mHeader.Settings[0].Key);
end;

procedure TBuildFingerprintTests.JsonRoundTripKeepsTheState;
var
  mState, mBack: TBuildFingerprint;
begin
  mState := State([UnitFile('A', '1'), IncludeFile('Defs.inc', '2', ['A', 'B'])]);
  Assert.IsTrue(TBuildFingerprints.FromJson(TBuildFingerprints.ToJson(mState), mBack));
  Assert.AreEqual(0, Integer(Length(TBuildFingerprints.Compare(mState, mBack))));
  Assert.AreEqual(2, Integer(Length(mBack.Files[1].UsedBy)));
  Assert.AreEqual('37.0', mBack.Compiler);
end;

procedure TBuildFingerprintTests.ForeignJsonIsRejected;
var
  mState: TBuildFingerprint;
begin
  Assert.IsFalse(TBuildFingerprints.FromJson('', mState));
  Assert.IsFalse(TBuildFingerprints.FromJson('[1]', mState));
  Assert.IsFalse(TBuildFingerprints.FromJson('{"format":99}', mState));
  Assert.IsFalse(mState.Known);
end;

procedure TBuildFingerprintTests.HeaderReadsAssertions;
const
  cText = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform>' +
    '<DCC_AssertionsAtRuntime>false</DCC_AssertionsAtRuntime></PropertyGroup></Project>';
var
  mPair: TPair<string, string>;
  mValue: string;
begin
  mValue := '';
  for mPair in TBuildFingerprints.Header(TProjectOptions.ReadAll('C:\P\P.dproj', cText, False)[0], '37.0').Settings do
  begin
    if mPair.Key = 'DCC_AssertionsAtRuntime' then
    begin
      mValue := mPair.Value;
    end;
  end;
  Assert.AreEqual('false', mValue);
end;

end.
