unit Atlas.IDE.Rules.Baseline.Providers.Update.Tests;

// Tests der Baseline-Befehle (#97, #530) über die Dienste der Shell: Rückfrage bei Einträgen ohne Datei, Befehl an den
// Server, Meldungen und Weitergabe an Projektverlauf und Einrichtung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.Baseline.Providers.Update;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesBaselineUpdateTests = class
  private
    FFolder: string;
    FProject: string;
    FEnabled: Boolean;
    FServer: Boolean;
    FStarted: Boolean;
    FConfirm: Boolean;
    FHasBuild: Boolean;
    FMessageCount: Integer;
    FCommand: string;
    FParallel: Boolean;
    FAnswer: TProc<string>;
    FMessages: TArray<string>;
    FWarnings: TArray<string>;
    FQuestions: TArray<string>;
    FRecorded: Integer;
    FMeasured: Integer;
    FDone: TArray<string>;
    function Services: TAtlasBaselineUpdateServices;
    function Asked(AParallel: Boolean): TAtlasBaselineAsk;
    function Subject: TAtlasRulesBaselineUpdate;
    function Done: TAtlasBaselineUpdateDone;
    function BaselineFile: string;
    procedure WriteBaseline(const AEntry: string);
    procedure RunUpdate;
    procedure RunCompilerMessages;
    function AnswerFor(const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UpdateDoesNothingWhenOff;
    [Test]
    procedure UpdateWithoutProjectOrServerTellsSo;
    [Test]
    procedure UpdateStartsTheSharedCommand;
    [Test]
    procedure UpdateAsksBeforeDroppingOrphans;
    [Test]
    procedure BusyServerGivesTheReason;
    [Test]
    procedure AnswerReportsAndRecords;
    /// <summary>#758: Datei außerhalb des Projektordners: nur der Stand im Projektordner, Einrichtung bekommt den
    /// Grund.</summary>
    [Test]
    procedure AnswerFromOtherFolderIsOnlyMeasured;
    [Test]
    procedure UnreadableAnswerFails;
    [Test]
    procedure CompilerMessagesNeedABuildAndMessages;
    [Test]
    procedure CompilerMessagesRunInParallelAndReport;
    [Test]
    procedure CompilerMessagesFailWithoutServerOrAnswer;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Verdict,
  Atlas.Plugin.Projects.Baseline,
  Atlas.IDE.Rules.Baseline.Contract,
  Atlas.IDE.Rules.Baseline.Internals.UpdateTexts;

{ TAtlasRulesBaselineUpdateTests }

procedure TAtlasRulesBaselineUpdateTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-baseline-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  FEnabled := True;
  FServer := True;
  FStarted := True;
  FConfirm := True;
  FHasBuild := True;
  FMessageCount := 1;
  FParallel := False;
  FRecorded := 0;
  FMeasured := 0;
end;

function TAtlasRulesBaselineUpdateTests.BaselineFile: string;
begin
  Result := FFolder + '\atlas-baseline.json';
end;

procedure TAtlasRulesBaselineUpdateTests.TearDown;
begin
  System.SysUtils.DeleteFile(BaselineFile);
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
  FCommand := '';
  FAnswer := nil;
  FMessages := nil;
  FWarnings := nil;
  FQuestions := nil;
  FDone := nil;
end;

function TAtlasRulesBaselineUpdateTests.Asked(AParallel: Boolean): TAtlasBaselineAsk;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      FCommand := ACommand;
      FParallel := AParallel;
      if FStarted then
      begin
        FAnswer := ADone;
      end;
      Result := FStarted;
    end;
end;

function TAtlasRulesBaselineUpdateTests.Services: TAtlasBaselineUpdateServices;
begin
  Result := Default(TAtlasBaselineUpdateServices);
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.ServerReady :=
    function: Boolean
    begin
      Result := FServer;
    end;
  Result.Ask := Asked(False);
  Result.AskParallel := Asked(True);
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
  Result.Warning :=
    procedure(AText: string)
    begin
      FWarnings := FWarnings + [AText];
    end;
  Result.Confirm :=
    function(AText: string): Boolean
    begin
      FQuestions := FQuestions + [AText];
      Result := FConfirm;
    end;
  Result.Messages :=
    function(const AProject: string; out AMessages: TArray<TAtlasCompilerMessage>): Boolean
    begin
      AMessages := nil;
      SetLength(AMessages, FMessageCount);
      Result := FHasBuild;
    end;
  Result.Recorded :=
    procedure(const AProject: string; const AState: TAtlasBaselineState; const AUpdate: TAtlasBaselineUpdate)
    begin
      Inc(FRecorded);
    end;
  Result.Measured :=
    procedure(const AProject: string; const AState: TAtlasBaselineState)
    begin
      Inc(FMeasured);
    end;
end;

function TAtlasRulesBaselineUpdateTests.Subject: TAtlasRulesBaselineUpdate;
begin
  Result := TAtlasRulesBaselineUpdate.Create(Services);
end;

function TAtlasRulesBaselineUpdateTests.Done: TAtlasBaselineUpdateDone;
begin
  Result :=
    procedure(ASucceeded: Boolean; ATotal, AFiles: Integer; const AReason: string)
    begin
      FDone := FDone + [Format('%s|%d|%d|%s', [BoolToStr(ASucceeded, True), ATotal, AFiles, AReason])];
    end;
end;

procedure TAtlasRulesBaselineUpdateTests.WriteBaseline(const AEntry: string);
begin
  // Mit „\“ wie TAtlasProjectBaselines: Unter Linux heißt die Datei dann so und liegt neben dem Ordner.
  TFile.WriteAllText(BaselineFile, '{"version": 1, "findings": [' + AEntry + ']}');
end;

procedure TAtlasRulesBaselineUpdateTests.RunUpdate;
var
  mCommands: IAtlasBaselineCommands;
begin
  mCommands := Subject;
  mCommands.UpdateActiveProject;
end;

procedure TAtlasRulesBaselineUpdateTests.RunCompilerMessages;
var
  mCommands: IAtlasBaselineCommands;
begin
  mCommands := Subject;
  mCommands.AddCompilerMessages;
end;

function TAtlasRulesBaselineUpdateTests.AnswerFor(const AFileName: string): string;
begin
  Result := Format('{"file": "%s", "total": 7, "files": 3, "added": 2, "removed": 1, "unchanged": 5, ' +
    '"orphaned": {"count": 1, "entries": [{"path": "Alt.pas", "count": 4}]}}', [AFileName.Replace('\', '\\')]);
end;

procedure TAtlasRulesBaselineUpdateTests.UpdateDoesNothingWhenOff;
begin
  FEnabled := False;
  RunUpdate;
  RunCompilerMessages;
  Assert.AreEqual('', FCommand);
  Assert.AreEqual(0, Integer(Length(FWarnings)));
end;

procedure TAtlasRulesBaselineUpdateTests.UpdateWithoutProjectOrServerTellsSo;
begin
  FServer := False;
  RunUpdate;
  FProject := '';
  RunUpdate;
  Assert.AreEqual('', FCommand);
  Assert.AreEqual(2, Integer(Length(FWarnings)));
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed), FWarnings[0]);
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateNoProject), FWarnings[1]);
end;

procedure TAtlasRulesBaselineUpdateTests.UpdateStartsTheSharedCommand;
begin
  RunUpdate;
  Assert.AreEqual(TAtlasProjectBaselines.cCommand, FCommand);
  Assert.IsFalse(FParallel);
  Assert.AreEqual(0, Integer(Length(FQuestions)), 'ohne Baseline keine Rückfrage');
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateRunning), FWarnings[0]);
end;

procedure TAtlasRulesBaselineUpdateTests.UpdateAsksBeforeDroppingOrphans;
begin
  WriteBaseline('{"path": "Weg.pas", "rule": "no-with", "count": 2}');
  FConfirm := False;
  RunUpdate;
  Assert.AreEqual(1, Integer(Length(FQuestions)));
  Assert.Contains(FQuestions[0], 'Weg.pas');
  Assert.AreEqual('', FCommand, 'abgelehnt');
  FConfirm := True;
  RunUpdate;
  Assert.AreEqual(TAtlasProjectBaselines.cCommand, FCommand);
end;

procedure TAtlasRulesBaselineUpdateTests.BusyServerGivesTheReason;
var
  mSource: IAtlasBaselineCommands;
begin
  FStarted := False;
  mSource := Subject;
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateBusy),
    mSource.StartUpdate(FProject, nil));
  FServer := False;
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed),
    mSource.StartUpdate(FProject, nil));
end;

procedure TAtlasRulesBaselineUpdateTests.AnswerReportsAndRecords;
var
  mSource: IAtlasBaselineCommands;
begin
  mSource := Subject;
  Assert.AreEqual('', mSource.StartUpdate(FProject, Done()));
  FAnswer(AnswerFor(TPath.Combine(FFolder, 'atlas-baseline.json')));
  Assert.AreEqual(1, FRecorded);
  Assert.AreEqual(0, FMeasured);
  Assert.AreEqual('True|7|3|', FDone[0]);
  Assert.AreEqual(3, Integer(Length(FMessages)), 'Einträge ohne Datei, eine Zeile, Zähler');
  Assert.Contains(FMessages[1], 'Alt.pas');
end;

procedure TAtlasRulesBaselineUpdateTests.AnswerFromOtherFolderIsOnlyMeasured;
var
  mSource: IAtlasBaselineCommands;
begin
  mSource := Subject;
  mSource.StartUpdate(FProject, Done());
  FAnswer(AnswerFor(TPath.Combine(TPath.Combine(FFolder, 'Oben'), 'atlas-baseline.json')));
  Assert.AreEqual(0, FRecorded);
  Assert.AreEqual(1, FMeasured);
  Assert.AreEqual('False|0|0|' + TAtlasRulesBaselineStrings.Text(
    TAtlasRulesBaselineTextId.WelcomeSetupBaselineElsewhere), FDone[0]);
end;

procedure TAtlasRulesBaselineUpdateTests.UnreadableAnswerFails;
var
  mSource: IAtlasBaselineCommands;
  mFailed: string;
begin
  mFailed := TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed);
  mSource := Subject;
  mSource.StartUpdate(FProject, Done());
  FAnswer('');
  Assert.AreEqual(mFailed, FWarnings[0]);
  Assert.AreEqual('False|0|0|' + mFailed, FDone[0]);
  Assert.AreEqual(0, FRecorded + FMeasured);
end;

procedure TAtlasRulesBaselineUpdateTests.CompilerMessagesNeedABuildAndMessages;
begin
  FHasBuild := False;
  RunCompilerMessages;
  Assert.AreEqual(0, Integer(Length(FWarnings)), 'ohne Build still');
  FHasBuild := True;
  FMessageCount := 0;
  RunCompilerMessages;
  Assert.AreEqual(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineNone, ['App.dproj']),
    FWarnings[0]);
  FProject := '';
  RunCompilerMessages;
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineNoProject), FWarnings[1]);
  Assert.AreEqual('', FCommand);
end;

procedure TAtlasRulesBaselineUpdateTests.CompilerMessagesRunInParallelAndReport;
begin
  RunCompilerMessages;
  Assert.AreEqual(TAtlasBuildVerdicts.cAddCommand, FCommand);
  Assert.IsTrue(FParallel);
  FAnswer('{"file": "b.json", "total": 4, "added": 1, "removed": 0, "unchanged": 3, "skipped": 2}');
  Assert.AreEqual(2, Integer(Length(FMessages)), 'Zähler und ausgelassene Meldungen');
  Assert.AreEqual(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineSkipped, [2]),
    FMessages[1]);
end;

procedure TAtlasRulesBaselineUpdateTests.CompilerMessagesFailWithoutServerOrAnswer;
var
  mFailed: string;
begin
  mFailed := TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineFailed);
  RunCompilerMessages;
  FAnswer('');
  FServer := False;
  RunCompilerMessages;
  Assert.AreEqual(2, Integer(Length(FWarnings)));
  Assert.AreEqual(mFailed, FWarnings[0]);
  Assert.AreEqual(mFailed, FWarnings[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesBaselineUpdateTests);

end.
