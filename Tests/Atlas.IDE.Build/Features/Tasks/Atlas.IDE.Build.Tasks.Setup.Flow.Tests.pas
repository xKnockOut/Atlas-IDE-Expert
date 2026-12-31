unit Atlas.IDE.Build.Tasks.Setup.Flow.Tests;

// Tests für den Ablauf der Projektaufgaben-Einrichtung (#2298) mit gefälschtem Dateisystem: Ziele und Arbeitsordner
// je nach Gruppe, wann die Schnellaktion erscheint, Schreiben nur neuer Namen, Rest der Datei unverändert,
// Fehler (nicht lesbar, ungültiges JSON, Schreiben scheitert), Vorschau.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupFlowTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FRoot: string;
    FProject: string;
    procedure Script(const ARelative, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Gruppe: Ziel ist die atlas.json des Projekts, der Arbeitsordner der Projektordner.</summary>
    [Test]
    procedure WithoutGroupTheProjectFileIsTheOnlyTarget;
    /// <summary>Mit Gruppe in einem anderen Ordner: Suche im Gruppenordner, Ziel Gruppe vor Projekt, cwd ${groupDir}.
    /// </summary>
    [Test]
    procedure WithGroupTheGroupFolderIsSearched;
    /// <summary>Gruppe und Projekt im selben Ordner: die Datei des Projekts.</summary>
    [Test]
    procedure GroupInTheProjectFolderIsTheProjectFile;
    [Test]
    procedure OfferedOnlyWithCandidatesAndWithoutTasks;
    /// <summary>Bestehende Aufgaben gleichen Namens bleiben unberührt, der Rest der Datei auch.</summary>
    [Test]
    procedure ExistingNamesAreNotOverwritten;
    /// <summary>Ein Name aus einer anderen Quelle (Gruppe, global) zählt als vorhanden.</summary>
    [Test]
    procedure NamesOfOtherSourcesCount;
    /// <summary>Nichts Neues: nichts schreiben.</summary>
    [Test]
    procedure NothingNewWritesNothing;
    /// <summary>Fehlt die Datei, entsteht sie.</summary>
    [Test]
    procedure MissingFileIsCreated;
    /// <summary>Eine vorhandene, nicht lesbare Datei wird nie ersetzt.</summary>
    [Test]
    procedure UnreadableFileIsNeverReplaced;
    [Test]
    procedure InvalidJsonIsReportedAndLeftAlone;
    [Test]
    procedure WriteFailureIsReported;
    [Test]
    procedure PreviewShowsOnlyNewEntries;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Setup.Flow,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json;

procedure TAtlasTaskSetupFlowTests.Setup;
begin
  FFake := TAtlasTaskSetupFake.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
  FProject := TAtlasTaskSetupFake.Path(FRoot, 'Kern/Kern.dproj');
end;

procedure TAtlasTaskSetupFlowTests.TearDown;
begin
  FreeAndNil(FFake);
  FRoot := '';
  FProject := '';
end;

procedure TAtlasTaskSetupFlowTests.Script(const ARelative, AText: string);
begin
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, ARelative), AText);
end;

procedure TAtlasTaskSetupFlowTests.WithoutGroupTheProjectFileIsTheOnlyTarget;
var
  mPlan: TAtlasTaskSetupPlan;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  Assert.AreEqual(TAtlasTaskSetupFake.Path(FRoot, 'Kern'), mPlan.Root);
  Assert.AreEqual(1, Integer(Length(mPlan.Targets)));
  Assert.AreEqual(TAtlasTaskSetupFake.Path(FRoot, 'Kern/atlas.json'), mPlan.Targets[0].FileName);
  Assert.IsTrue(mPlan.Targets[0].Origin = TAtlasTaskOrigin.Project);
  Assert.AreEqual(1, Integer(Length(mPlan.Candidates)));
  Assert.AreEqual('', mPlan.Candidates[0].Cwd);
end;

procedure TAtlasTaskSetupFlowTests.WithGroupTheGroupFolderIsSearched;
var
  mPlan: TAtlasTaskSetupPlan;
begin
  Script('Tools/Check-A.ps1', '');
  Script('Kern/Tools/Check-Nur-Projekt.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, TAtlasTaskSetupFake.Path(FRoot, 'Atlas.groupproj'), nil, FFake.Files);
  Assert.AreEqual(FRoot, mPlan.Root);
  Assert.AreEqual(2, Integer(Length(mPlan.Targets)));
  Assert.IsTrue(mPlan.Targets[0].Origin = TAtlasTaskOrigin.Group);
  Assert.AreEqual(TAtlasTaskSetupFake.Path(FRoot, 'atlas.json'), mPlan.Targets[0].FileName);
  Assert.IsTrue(mPlan.Targets[1].Origin = TAtlasTaskOrigin.Project);
  Assert.AreEqual(1, Integer(Length(mPlan.Candidates)));
  Assert.AreEqual('Check-A', mPlan.Candidates[0].Name);
  Assert.AreEqual('${groupDir}', mPlan.Candidates[0].Cwd);
end;

procedure TAtlasTaskSetupFlowTests.GroupInTheProjectFolderIsTheProjectFile;
var
  mPlan: TAtlasTaskSetupPlan;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, TAtlasTaskSetupFake.Path(FRoot, 'Kern/Kern.groupproj'), nil, FFake.Files);
  Assert.AreEqual(1, Integer(Length(mPlan.Targets)));
  Assert.IsTrue(mPlan.Targets[0].Origin = TAtlasTaskOrigin.Project);
  Assert.AreEqual('', mPlan.Candidates[0].Cwd);
end;

procedure TAtlasTaskSetupFlowTests.OfferedOnlyWithCandidatesAndWithoutTasks;
begin
  Assert.IsFalse(TAtlasTaskSetup.Offered(TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files)), 'ohne Kandidaten');
  Script('Kern/Tools/Check-A.ps1', '');
  Assert.IsTrue(TAtlasTaskSetup.Offered(TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files)), 'mit Kandidaten');
  Assert.IsFalse(TAtlasTaskSetup.Offered(TAtlasTaskSetup.Scan(FProject, '', TArray<string>.Create('Eigene'),
    FFake.Files)), 'es gibt schon eine Aufgabe');
end;

procedure TAtlasTaskSetupFlowTests.ExistingNamesAreNotOverwritten;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
  mTarget, mOld, mNew: string;
  mHead: Integer;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  Script('Kern/Tools/Check-B.ps1', '');
  mTarget := TAtlasTaskSetupFake.Path(FRoot, 'Kern/atlas.json');
  mOld := '{' + #10 + '  "tasks": [' + #10 + '    { "name": "check-a", "command": "meins", "group": "build" }' + #10 +
    '  ],' + #10 + '  "x": 1' + #10 + '}' + #10;
  FFake.Add(mTarget, mOld);
  mPlan := TAtlasTaskSetup.Scan(FProject, '', TAtlasTaskSetupJson.TaskNames(mOld), FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, False, FFake.Files);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(1, Integer(Length(mResult.Written)));
  Assert.AreEqual('Check-B', mResult.Written[0]);
  Assert.AreEqual(1, Integer(Length(mResult.Skipped)));
  Assert.AreEqual('Check-A', mResult.Skipped[0]);
  mNew := FFake.Text(mTarget);
  // Alles bis hinter den vorhandenen Eintrag ist unverändert.
  mHead := Pos('"group": "build" }', mOld) + Length('"group": "build" }') - 1;
  Assert.AreEqual(Copy(mOld, 1, mHead), Copy(mNew, 1, mHead));
  Assert.IsTrue(Pos('  ],' + #10 + '  "x": 1' + #10 + '}' + #10, mNew) > 0, 'Schluss unverändert');
  Assert.AreEqual(1, FFake.Writes);
end;

procedure TAtlasTaskSetupFlowTests.NamesOfOtherSourcesCount;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, '', TArray<string>.Create('CHECK-A'), FFake.Files);
  Assert.AreEqual(0, mPlan.NewCount);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, False, FFake.Files);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(0, Integer(Length(mResult.Written)));
  Assert.AreEqual(1, Integer(Length(mResult.Skipped)));
end;

procedure TAtlasTaskSetupFlowTests.NothingNewWritesNothing;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
begin
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, nil, False, FFake.Files);
  Assert.IsTrue(mResult.Succeeded);
  Assert.AreEqual(0, FFake.Writes);
  Assert.IsFalse(FFake.Has(mPlan.Targets[0].FileName));
end;

procedure TAtlasTaskSetupFlowTests.MissingFileIsCreated;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, True, FFake.Files);
  Assert.IsTrue(mResult.Succeeded);
  Assert.IsTrue(FFake.Has(mPlan.Targets[0].FileName));
  Assert.IsTrue(Pos('"beforeBuild": "warn"', FFake.Text(mPlan.Targets[0].FileName)) > 0);
end;

procedure TAtlasTaskSetupFlowTests.UnreadableFileIsNeverReplaced;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  FFake.AddUnreadable(TAtlasTaskSetupFake.Path(FRoot, 'Kern/atlas.json'));
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, False, FFake.Files);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsTrue(mResult.Unreadable);
  Assert.AreEqual(0, FFake.Writes);
end;

procedure TAtlasTaskSetupFlowTests.InvalidJsonIsReportedAndLeftAlone;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
  mTarget: string;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  mTarget := TAtlasTaskSetupFake.Path(FRoot, 'Kern/atlas.json');
  FFake.Add(mTarget, '{ "tasks": [ ');
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, False, FFake.Files);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsTrue(mResult.JsonError = TAtlasTaskJsonError.Syntax);
  Assert.AreEqual(0, Integer(Length(mResult.Written)));
  Assert.AreEqual('{ "tasks": [ ', FFake.Text(mTarget));
  Assert.AreEqual(0, FFake.Writes);
end;

procedure TAtlasTaskSetupFlowTests.WriteFailureIsReported;
var
  mPlan: TAtlasTaskSetupPlan;
  mResult: TAtlasTaskSetupResult;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  FFake.FailWrites := True;
  mPlan := TAtlasTaskSetup.Scan(FProject, '', nil, FFake.Files);
  mResult := TAtlasTaskSetup.Apply(mPlan, 0, mPlan.Candidates, False, FFake.Files);
  Assert.IsFalse(mResult.Succeeded);
  Assert.IsTrue(mResult.JsonError = TAtlasTaskJsonError.None);
  Assert.AreEqual('Zugriff verweigert', mResult.FileError);
  Assert.AreEqual(0, Integer(Length(mResult.Written)));
end;

procedure TAtlasTaskSetupFlowTests.PreviewShowsOnlyNewEntries;
var
  mPlan: TAtlasTaskSetupPlan;
  mText: string;
begin
  Script('Kern/Tools/Check-A.ps1', '');
  Script('Kern/Tools/Check-B.ps1', '');
  mPlan := TAtlasTaskSetup.Scan(FProject, '', TArray<string>.Create('Check-A'), FFake.Files);
  mText := TAtlasTaskSetup.Preview(mPlan, mPlan.Candidates, False);
  Assert.IsTrue(Pos('"name": "Check-B"', mText) > 0);
  Assert.IsFalse(Pos('"name": "Check-A"', mText) > 0);
  Assert.IsFalse(Pos(#13, mText) > 0, 'Vorschau mit LF');
end;

end.
