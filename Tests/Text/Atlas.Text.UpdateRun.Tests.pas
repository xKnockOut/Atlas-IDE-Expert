unit Atlas.Text.UpdateRun.Tests;

// Tests des Ablaufs zwischen Plugin und AtlasUpdate.exe (#1519): Aufruf mit
// Argumenten, state.json und result.json.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextUpdateRunTests = class
  public
    [Test]
    procedure ParsesArguments;
    [Test]
    procedure WaitPidOutsideCardinalIsZero;
    [Test]
    procedure ArgumentsRoundTrip;
    [Test]
    procedure StageRoundTrip;
    [Test]
    procedure BrokenStateIsFailed;
    [Test]
    procedure OutcomeRoundTrip;
    [Test]
    procedure NamesOfPhases;
    [Test]
    procedure JoinsWindowsPaths;
    /// <summary>AtlasUpdate --help zeigt die Hilfe, statt die Installation zu beginnen.</summary>
    [Test]
    procedure HelpIsRecognizedAnywhere;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.UpdateRun;

{ TTextUpdateRunTests }

procedure TTextUpdateRunTests.ParsesArguments;
var
  mArgs: TUpdateArguments;
begin
  mArgs := TUpdateArguments.Parse(TArray<string>.Create('apply', '--version', '2.0.1', '--ide', '37.0',
    '--platform', 'Win64', '--select', 'Atlas.IDE.Base,Atlas.IDE.Debugger', '--wait-pid', '1234',
    '--new-modules', 'skip', '--unbekannt', 'x'));
  Assert.AreEqual('apply', mArgs.Command);
  Assert.AreEqual('2.0.1', mArgs.Version);
  Assert.AreEqual('Win64', mArgs.Platform);
  Assert.AreEqual(2, Integer(Length(mArgs.Select)));
  Assert.AreEqual('Atlas.IDE.Debugger', mArgs.Select[1]);
  Assert.AreEqual(Cardinal(1234), mArgs.WaitPid);
  Assert.AreEqual<TUpdateNewModules>(TUpdateNewModules.Skip, mArgs.NewModules);
end;

procedure TTextUpdateRunTests.WaitPidOutsideCardinalIsZero;
var
  mArgs: TUpdateArguments;
begin
  mArgs := TUpdateArguments.Parse(TArray<string>.Create('apply', '--wait-pid', '-1'));
  Assert.AreEqual(Cardinal(0), mArgs.WaitPid);
  mArgs := TUpdateArguments.Parse(TArray<string>.Create('apply', '--wait-pid', '4294967296'));
  Assert.AreEqual(Cardinal(0), mArgs.WaitPid);
  mArgs := TUpdateArguments.Parse(TArray<string>.Create('apply', '--wait-pid', '4294967295'));
  Assert.AreEqual(High(Cardinal), mArgs.WaitPid);
  mArgs := TUpdateArguments.Parse(TArray<string>.Create('apply', '--wait-pid', 'x'));
  Assert.AreEqual(Cardinal(0), mArgs.WaitPid);
end;

procedure TTextUpdateRunTests.ArgumentsRoundTrip;
var
  mArgs, mCopy: TUpdateArguments;
begin
  mArgs := Default(TUpdateArguments);
  mArgs.Command := 'prepare';
  mArgs.ManifestUrl := 'https://example.org/atlas-version.json';
  mArgs.RegistryKey := 'Software\Embarcadero\Mein Profil\37.0';
  mArgs.Target := 'C:\Program Files\Atlas\';
  mArgs.Previous := '2.0.0';
  mArgs.NewModules := TUpdateNewModules.Install;
  mCopy := TUpdateArguments.Parse(mArgs.ToArgs);
  Assert.AreEqual(mArgs.ManifestUrl, mCopy.ManifestUrl);
  Assert.AreEqual(mArgs.RegistryKey, mCopy.RegistryKey);
  Assert.AreEqual(mArgs.Target, mCopy.Target);
  Assert.AreEqual('2.0.0', mCopy.Previous);
  Assert.AreEqual<TUpdateNewModules>(TUpdateNewModules.Install, mCopy.NewModules);
  Assert.IsFalse(mCopy.AllowSource);
  Assert.IsTrue(mArgs.CommandLine.StartsWith('prepare '));
  Assert.IsFalse(mArgs.CommandLine.Contains('allow-source'));
  mArgs.AllowSource := True;
  Assert.IsTrue(TUpdateArguments.Parse(mArgs.ToArgs).AllowSource);
  Assert.IsFalse(TUpdateArguments.Parse(TArray<string>.Create('prepare', '--allow-source', 'no')).AllowSource);
end;

procedure TTextUpdateRunTests.StageRoundTrip;
var
  mStage, mCopy: TUpdateStage;
begin
  mStage := Default(TUpdateStage);
  mStage.Phase := TUpdatePhase.Ready;
  mStage.Progress := 100;
  mStage.Version := '2.0.1';
  mStage.FromSource := True;
  mStage.AskSelection := True;
  mStage.Warning := TUpdateErrors.cManifestUnsigned;
  mStage.Updater := 'C:\Staging\files\AtlasUpdate.exe';
  SetLength(mStage.Candidates, 2);
  mStage.Candidates[0].Name := 'Atlas.IDE.Base';
  mStage.Candidates[0].Required := True;
  mStage.Candidates[0].Selected := True;
  mStage.Candidates[1].Name := 'Atlas.IDE.Search';
  mStage.Candidates[1].IsNew := True;
  mCopy := TUpdateStage.FromJson(mStage.ToJson);
  Assert.AreEqual<TUpdatePhase>(TUpdatePhase.Ready, mCopy.Phase);
  Assert.AreEqual(100, mCopy.Progress);
  Assert.IsTrue(mCopy.FromSource);
  Assert.IsTrue(mCopy.AskSelection);
  Assert.AreEqual(mStage.Updater, mCopy.Updater);
  Assert.AreEqual(TUpdateErrors.cManifestUnsigned, mCopy.Warning);
  Assert.AreEqual(2, Integer(Length(mCopy.Candidates)));
  Assert.IsTrue(mCopy.Candidates[1].IsNew);
  Assert.IsFalse(mCopy.Candidates[1].Selected);
  Assert.AreEqual(1, Integer(Length(mCopy.SelectedNames)));
end;

procedure TTextUpdateRunTests.BrokenStateIsFailed;
begin
  Assert.AreEqual<TUpdatePhase>(TUpdatePhase.Failed, TUpdateStage.FromJson('{kaputt').Phase);
  Assert.AreEqual<TUpdatePhase>(TUpdatePhase.Failed, TUpdateStage.FromJson('').Phase);
end;

procedure TTextUpdateRunTests.OutcomeRoundTrip;
var
  mOutcome, mCopy: TUpdateOutcome;
begin
  mOutcome := Default(TUpdateOutcome);
  mOutcome.Kind := TUpdateOutcomeKind.RolledBack;
  mOutcome.Version := '2.0.1';
  mOutcome.Previous := '2.0.0';
  mOutcome.Reason := TUpdateErrors.cLocked;
  mOutcome.Detail := 'Win32\Atlas.IDE.Base370.bpl';
  mOutcome.Added := TArray<string>.Create('Atlas.IDE.Search');
  mCopy := TUpdateOutcome.FromJson(mOutcome.ToJson);
  Assert.AreEqual<TUpdateOutcomeKind>(TUpdateOutcomeKind.RolledBack, mCopy.Kind);
  Assert.AreEqual('2.0.0', mCopy.Previous);
  Assert.AreEqual(TUpdateErrors.cLocked, mCopy.Reason);
  Assert.AreEqual(mOutcome.Detail, mCopy.Detail);
  Assert.AreEqual('Atlas.IDE.Search', mCopy.Added[0]);
  Assert.AreEqual(0, Integer(Length(mCopy.Removed)));
end;

procedure TTextUpdateRunTests.NamesOfPhases;
var
  mPhase: TUpdatePhase;
  mValue: TUpdateNewModules;
begin
  for mPhase := Low(TUpdatePhase) to High(TUpdatePhase) do
  begin
    Assert.AreEqual<TUpdatePhase>(mPhase, TUpdateNames.ParsePhase(TUpdateNames.PhaseName(mPhase)));
  end;
  for mValue := Low(TUpdateNewModules) to High(TUpdateNewModules) do
  begin
    Assert.AreEqual<TUpdateNewModules>(mValue, TUpdateNames.ParseNewModules(TUpdateNames.NewModulesName(mValue)));
  end;
  Assert.AreEqual<TUpdateNewModules>(TUpdateNewModules.Ask, TUpdateNames.ParseNewModules('quatsch'));
  Assert.AreEqual<TUpdateOutcomeKind>(TUpdateOutcomeKind.Installed, TUpdateNames.ParseOutcome('installed'));
end;

procedure TTextUpdateRunTests.JoinsWindowsPaths;
begin
  Assert.AreEqual('C:\A\b.txt', TUpdateLayout.Join('C:\A', 'b.txt'));
  Assert.AreEqual('C:\A\b.txt', TUpdateLayout.Join('C:\A\', 'b.txt'));
  Assert.AreEqual('b.txt', TUpdateLayout.Join('', 'b.txt'));
end;

procedure TTextUpdateRunTests.HelpIsRecognizedAnywhere;
var
  mText: string;
begin
  for mText in TArray<string>.Create('--help', '-h', '-?', '/?', 'help', '--HELP') do
  begin
    Assert.IsTrue(TUpdateArguments.Parse(TArray<string>.Create(mText)).Help, mText);
  end;
  Assert.IsTrue(TUpdateArguments.Parse(TArray<string>.Create('install', '--help')).Help, 'hinter dem Befehl');
  Assert.IsFalse(TUpdateArguments.Parse(nil).Help, 'ohne Argumente');
  Assert.IsFalse(TUpdateArguments.Parse(TArray<string>.Create('install', '--target', 'help')).Help, 'Wert einer Option');
end;

end.
