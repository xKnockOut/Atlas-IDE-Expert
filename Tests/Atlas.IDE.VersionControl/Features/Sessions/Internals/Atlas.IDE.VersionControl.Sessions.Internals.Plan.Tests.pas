unit Atlas.IDE.VersionControl.Sessions.Internals.Plan.Tests;

// Tests für die Entscheidungen der Arbeitssitzung je Branch (#513): Einstellung lesen, beim Wechsel speichern,
// fragen oder wiederherstellen, im neuen Branch fehlende Dateien überspringen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionPlanTests = class
  public
    /// <summary>off, ask, auto ohne Groß-/Kleinschreibung; Unbekanntes und leer: ask.</summary>
    [Test]
    procedure ModeOfReadsSetting;
    /// <summary>Gespeichert wird nur mit Repository, eingeschalteter Funktion und bekanntem Branch.</summary>
    [Test]
    procedure SaveOnlyWithRepositoryAndBranch;
    /// <summary>off, ohne Repository, ohne Wechsel, losgelöster HEAD oder ohne Sitzung: nichts.</summary>
    [Test]
    procedure SwitchDoesNothingWhenOffOrNothingStored;
    /// <summary>ask fragt, auto stellt wieder her.</summary>
    [Test]
    procedure SwitchAsksOrRestores;
    /// <summary>Fehlende Dateien fallen weg; die aktive bleibt, wenn es sie gibt, sonst die erste.</summary>
    [Test]
    procedure RestorableSkipsMissingFiles;
    /// <summary>Gibt es keine Datei mehr, bleibt nichts zu öffnen.</summary>
    [Test]
    procedure RestorableEmptyWhenAllMissing;
    /// <summary>Geschlossen wird, was nicht in der Sitzung steht; Festgehaltenes bleibt offen.</summary>
    [Test]
    procedure ObsoleteLeavesSessionAndKeptFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Contract.Flow,
  Atlas.IDE.VersionControl.Sessions.Internals.Plan;

/// <summary>Offene Datei AFileName im Zustand AState.</summary>
function OpenFile(const AFileName: string; AState: TAtlasBranchOpenStates): TAtlasBranchOpenFile;
begin
  Result.FileName := AFileName;
  Result.State := AState;
end;

function SessionOf(const AFiles: array of string; const AActive: string): TAtlasBranchSession;
var
  mName: string;
  mFile: TAtlasBranchSessionFile;
begin
  Result := Default(TAtlasBranchSession);
  Result.ProjectGroup := 'App.groupproj';
  Result.Branch := 'main';
  for mName in AFiles do
  begin
    mFile := Default(TAtlasBranchSessionFile);
    mFile.FileName := mName;
    mFile.Line := Length(Result.Files) + 1;
    Result.Files := Result.Files + [mFile];
  end;
  Result.ActiveFile := AActive;
end;

function ExistsExceptB(const AFileName: string): Boolean;
begin
  Result := not SameText(AFileName, 'B.pas');
end;

function ExistsNone(const AFileName: string): Boolean;
begin
  Result := AFileName = '';
end;

{ TAtlasBranchSessionPlanTests }

procedure TAtlasBranchSessionPlanTests.ModeOfReadsSetting;
begin
  Assert.AreEqual(Ord(TAtlasBranchSessionMode.Off), Ord(TAtlasBranchSessionPlan.ModeOf('off')));
  Assert.AreEqual(Ord(TAtlasBranchSessionMode.Auto), Ord(TAtlasBranchSessionPlan.ModeOf(' AUTO ')));
  Assert.AreEqual(Ord(TAtlasBranchSessionMode.Ask), Ord(TAtlasBranchSessionPlan.ModeOf('ask')));
  Assert.AreEqual(Ord(TAtlasBranchSessionMode.Ask), Ord(TAtlasBranchSessionPlan.ModeOf('')));
  Assert.AreEqual(Ord(TAtlasBranchSessionMode.Ask), Ord(TAtlasBranchSessionPlan.ModeOf('immer')));
end;

procedure TAtlasBranchSessionPlanTests.SaveOnlyWithRepositoryAndBranch;
begin
  Assert.IsTrue(TAtlasBranchSessionPlan.ShouldSave(TAtlasBranchSessionMode.Ask, True, 'main'));
  Assert.IsTrue(TAtlasBranchSessionPlan.ShouldSave(TAtlasBranchSessionMode.Auto, True, 'main'));
  Assert.IsFalse(TAtlasBranchSessionPlan.ShouldSave(TAtlasBranchSessionMode.Off, True, 'main'), 'off');
  Assert.IsFalse(TAtlasBranchSessionPlan.ShouldSave(TAtlasBranchSessionMode.Ask, False, 'main'), 'ohne Repository');
  Assert.IsFalse(TAtlasBranchSessionPlan.ShouldSave(TAtlasBranchSessionMode.Ask, True, ' '), 'ohne Branch');
end;

procedure TAtlasBranchSessionPlanTests.SwitchDoesNothingWhenOffOrNothingStored;
begin
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.None),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Off, True, 'main', 'feature/x', True)), 'off');
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.None),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, False, 'main', 'feature/x', True)),
    'ohne Repository');
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.None),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, True, 'main', 'main', True)),
    'kein Wechsel');
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.None),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, True, 'main', '', True)), 'losgelöst');
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.None),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, True, 'main', 'feature/x', False)),
    'ohne Sitzung');
end;

procedure TAtlasBranchSessionPlanTests.SwitchAsksOrRestores;
begin
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.Ask),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Ask, True, 'feature/x', 'main', True)));
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.Restore),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, True, 'feature/x', 'main', True)));
  Assert.AreEqual(Ord(TAtlasBranchSessionAction.Restore),
    Ord(TAtlasBranchSessionPlan.OnSwitch(TAtlasBranchSessionMode.Auto, True, '', 'main', True)),
    'aus losgelöstem HEAD');
end;

procedure TAtlasBranchSessionPlanTests.RestorableSkipsMissingFiles;
var
  mResult: TAtlasBranchSession;
begin
  mResult := TAtlasBranchSessionPlan.Restorable(SessionOf(['A.pas', 'B.pas', 'C.pas'], 'C.pas'), ExistsExceptB);
  Assert.AreEqual(2, Integer(Length(mResult.Files)));
  Assert.AreEqual('A.pas', mResult.Files[0].FileName);
  Assert.AreEqual('C.pas', mResult.Files[1].FileName);
  Assert.AreEqual(3, mResult.Files[1].Line, 'Cursor bleibt');
  Assert.AreEqual('C.pas', mResult.ActiveFile);
  mResult := TAtlasBranchSessionPlan.Restorable(SessionOf(['B.pas', 'C.pas'], 'B.pas'), ExistsExceptB);
  Assert.AreEqual('C.pas', mResult.ActiveFile, 'aktive fehlt: erste');
end;

procedure TAtlasBranchSessionPlanTests.RestorableEmptyWhenAllMissing;
var
  mResult: TAtlasBranchSession;
begin
  mResult := TAtlasBranchSessionPlan.Restorable(SessionOf(['A.pas'], 'A.pas'), ExistsNone);
  Assert.AreEqual(0, Integer(Length(mResult.Files)));
  Assert.AreEqual('', mResult.ActiveFile);
  Assert.AreEqual('main', mResult.Branch);
end;

procedure TAtlasBranchSessionPlanTests.ObsoleteLeavesSessionAndKeptFiles;
var
  mOpen: TArray<TAtlasBranchOpenFile>;
begin
  mOpen := TArray<TAtlasBranchOpenFile>.Create(OpenFile('a.pas', []), OpenFile('Fremd.pas', []),
    OpenFile('Geaendert.pas', [TAtlasBranchOpenState.Modified]), OpenFile('App.dpr', [TAtlasBranchOpenState.Project]),
    OpenFile('Neu.pas', [TAtlasBranchOpenState.NeverSaved]), OpenFile('Noch.pas', []));
  Assert.AreEqual('Fremd.pas|Noch.pas', string.Join('|',
    TAtlasBranchSessionPlan.Obsolete(mOpen, SessionOf(['A.pas', 'B.pas'], 'A.pas'))));
  Assert.IsTrue(TAtlasBranchSessionPlan.Obsolete(nil, SessionOf(['A.pas'], 'A.pas')) = nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionPlanTests);

end.
