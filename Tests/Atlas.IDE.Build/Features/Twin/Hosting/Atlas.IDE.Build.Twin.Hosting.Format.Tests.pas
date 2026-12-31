/// <summary>Texte des Fensters „Bau-Zwilling“ aus dem Stand eines Laufs.</summary>
/// <remarks>
/// Texte des Fensters „Bau-Zwilling“ (#2303): Kopfzeile, laufender Schritt, Statuszeile, Statusfeld, Zellen der
/// Projekte und Meldungen, Kopieren.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Format.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinFormatTests = class
  private
    FState: TAtlasTwinRunState;
    FNow: TDateTime;
    FSavedLanguage: TAtlasLanguage;
    /// <summary>Zeile von „Atlas.Search“ für Win64/Debug im Zustand AState.</summary>
    class function Row(AState: TAtlasMatrixState): TAtlasMatrixRow; static;
    /// <summary>Zeile eines Testlaufs mit APassed von ATotal Tests, die übrigen rot.</summary>
    class function TestRow(APassed, ATotal: Integer): TAtlasMatrixRow; static;
    /// <summary>Meldung der Art ASeverity in Zeile 212.</summary>
    class function Message(ASeverity: TAtlasCompilerSeverity; const ACode, AText: string): TAtlasCompilerMessage;
      static;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeadNamesProjectStateAndProfile;
    [Test]
    procedure HeadWithoutRunSaysNotBuilt;
    [Test]
    procedure HeadWithoutRevisionNamesTheSavedState;
    [Test]
    procedure StepNamesWhatIsRunning;
    [Test]
    procedure StepWithoutTargetNamesTheActivePlatform;
    [Test]
    procedure StatusSummarisesTheFinishedRun;
    [Test]
    procedure StatusOfACleanRunStaysShort;
    [Test]
    procedure StatusNamesSkippedTestsApart;
    [Test]
    procedure StatusWhileRunningShowsTheTime;
    [Test]
    procedure StatusNamesTheCancelledRun;
    [Test]
    procedure FieldFollowsTheRun;
    [Test]
    procedure FieldIsEmptyBeforeTheFirstRun;
    [Test]
    procedure FieldHintNamesStepOrResult;
    [Test]
    procedure ClockShowsMinutesAndHours;
    [Test]
    procedure ProjectCellsNameResultAndDuration;
    [Test]
    procedure OpenRowsHaveNoCounts;
    [Test]
    procedure TestRowCountsPassedTests;
    [Test]
    procedure MessageCellsNameKindFileAndCode;
    [Test]
    procedure RedTestIsNoCompilerError;
    [Test]
    procedure NoteExplainsMissingMessages;
    [Test]
    procedure CopiedTextHasOneLinePerMessage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Hosting.Format,
  Atlas.Tests.MatrixRows;

const
  cHash = 'a7340db1c0de0000000000000000000000000001';

procedure TAtlasTwinFormatTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(14, 34, 0, 0);
  FState := Default(TAtlasTwinRunState);
  FState.Project := 'Atlas.groupproj';
  FState.StartedAt := FNow - EncodeTime(0, 8, 10, 0);
  FState.FinishedAt := FNow - EncodeTime(0, 2, 0, 0);
end;

procedure TAtlasTwinFormatTests.TearDown;
begin
  TAtlasStrings.Language := FSavedLanguage;
  FState := Default(TAtlasTwinRunState);
end;

class function TAtlasTwinFormatTests.Row(AState: TAtlasMatrixState): TAtlasMatrixRow;
begin
  Result := TMatrixRows.Project('Atlas.Search.dproj', AState);
end;

class function TAtlasTwinFormatTests.TestRow(APassed, ATotal: Integer): TAtlasMatrixRow;
begin
  Result := Row(TAtlasMatrixState.Succeeded);
  Result.Combo.Project := 'Atlas.Tests.dproj';
  Result.IsTestRun := True;
  Result.TestsPassed := APassed;
  Result.TestsTotal := ATotal;
  if APassed < ATotal then
  begin
    Result.State := TAtlasMatrixState.Failed;
    Result.Errors := ATotal - APassed;
  end;
end;

class function TAtlasTwinFormatTests.Message(ASeverity: TAtlasCompilerSeverity; const ACode, AText: string):
  TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.FileName := 'Src/Atlas.Search.pas';
  Result.Line := 212;
  Result.Code := ACode;
  Result.Text := AText;
end;

procedure TAtlasTwinFormatTests.HeadNamesProjectStateAndProfile;
begin
  FState.Way := TAtlasTwinWay.SecondIde;
  FState.Revision := cHash;
  FState.Changed := 3;
  FState.Unsaved := 1;
  Assert.AreEqual('Atlas.groupproj · Stand a7340db + 3 geänderte Dateien (1 ungespeichert) · Profil AtlasBuild',
    TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
  FState.Changed := 1;
  FState.Unsaved := 0;
  Assert.AreEqual('Atlas.groupproj · Stand a7340db + 1 geänderte Datei · Profil AtlasBuild',
    TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
  FState.Changed := 0;
  FState.Revision := '4711';
  Assert.AreEqual('Atlas.groupproj · Stand 4711 · Profil AtlasBuild', TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
  FState.Way := TAtlasTwinWay.Compiler;
  Assert.AreEqual('Atlas.groupproj · Stand 4711 · MSBuild', TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
end;

procedure TAtlasTwinFormatTests.HeadWithoutRunSaysNotBuilt;
begin
  FState.StartedAt := 0;
  FState.FinishedAt := 0;
  Assert.AreEqual('Atlas.groupproj · noch nicht gebaut', TAtlasTwinFormat.Head(FState, 'AtlasBuild'),
    'womit gebaut wird, steht noch nicht fest');
  FState.Project := '';
  Assert.AreEqual('kein Projekt geöffnet', TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
end;

procedure TAtlasTwinFormatTests.HeadWithoutRevisionNamesTheSavedState;
begin
  Assert.AreEqual('Atlas.groupproj · gespeicherter Stand', TAtlasTwinFormat.Head(FState, 'AtlasBuild'));
  FState.Phase := TAtlasTwinPhase.Copying;
  Assert.AreEqual('Atlas.groupproj', TAtlasTwinFormat.Head(FState, 'AtlasBuild'),
    'beim Kopieren steht der Stand noch nicht fest');
end;

procedure TAtlasTwinFormatTests.StepNamesWhatIsRunning;
begin
  Assert.AreEqual('', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Copying;
  Assert.AreEqual('Arbeitsstand kopieren …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Target;
  FState.StepTarget := 'Win64/Debug';
  FState.Target := 1;
  FState.Targets := 2;
  Assert.AreEqual('Ziel 1 von 2: Win64/Debug …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Project;
  FState.Step := 'Atlas.Search';
  FState.Done := 2;
  FState.Total := 7;
  Assert.AreEqual('Projekt 3 von 7: Atlas.Search, Win64/Debug …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Tests;
  Assert.AreEqual('Tests: Atlas.Search, Win64/Debug …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.CopyInUse;
  Assert.AreEqual('Wartet, bis eine andere IDE die Kopie des Arbeitsstands freigibt …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Waiting;
  Assert.AreEqual('Ziel 1 von 2: Win64/Debug, wartet auf den eigenen Build …', TAtlasTwinFormat.Step(FState));
end;

procedure TAtlasTwinFormatTests.StepWithoutTargetNamesTheActivePlatform;
begin
  // Ohne build.twin.targets baut das Skript, was im Projekt eingestellt ist.
  FState.Phase := TAtlasTwinPhase.Target;
  FState.StepTarget := '';
  FState.Target := 1;
  FState.Targets := 1;
  Assert.AreEqual('Ziel 1 von 1: eingestellte Plattform …', TAtlasTwinFormat.Step(FState));
  FState.Phase := TAtlasTwinPhase.Project;
  FState.Step := 'Atlas.Search';
  FState.Total := 7;
  Assert.AreEqual('Projekt 1 von 7: Atlas.Search, eingestellte Plattform …', TAtlasTwinFormat.Step(FState));
end;

procedure TAtlasTwinFormatTests.StatusSummarisesTheFinishedRun;
var
  mFailed, mWarned: TAtlasMatrixRow;
begin
  mFailed := Row(TAtlasMatrixState.Failed);
  mFailed.Errors := 2;
  mWarned := Row(TAtlasMatrixState.Succeeded);
  mWarned.Warnings := 1;
  mWarned.Hints := 1;
  FState.Rows := [Row(TAtlasMatrixState.Succeeded), mFailed, Row(TAtlasMatrixState.Skipped), mWarned,
    TestRow(8913, 8914)];
  Assert.AreEqual('Gebaut um 14:32 (vor 2 min) in 6:10 · 1 von 4 mit 0/0/0, 2 Fehler, 1 Warnung, 1 Hinweis, ' +
    '1 übersprungen · Tests: 1 von 8.914 rot', TAtlasTwinFormat.Status(FState, FNow));
end;

procedure TAtlasTwinFormatTests.StatusOfACleanRunStaysShort;
begin
  FState.Rows := [Row(TAtlasMatrixState.Succeeded), TestRow(8914, 8914)];
  FNow := FState.FinishedAt;
  Assert.AreEqual('Gebaut um 14:32 (gerade eben) in 6:10 · 1 von 1 mit 0/0/0 · Tests: 8.914 bestanden',
    TAtlasTwinFormat.Status(FState, FNow));
end;

procedure TAtlasTwinFormatTests.StatusNamesSkippedTestsApart;
const
  cStart = 'Gebaut um 14:32 (vor 2 min) in 6:10 · 1 von 1 mit 0/0/0 · ';
var
  mTests: TAtlasMatrixRow;
begin
  // Zwei bestanden, einer mit [Ignore]: Der Lauf ist gelungen.
  mTests := TestRow(2, 3);
  mTests.State := TAtlasMatrixState.Succeeded;
  mTests.Errors := 0;
  FState.Rows := [Row(TAtlasMatrixState.Succeeded), mTests];
  Assert.AreEqual(cStart + 'Tests: 2 bestanden, 1 übersprungen', TAtlasTwinFormat.Status(FState, FNow));
  Assert.AreEqual('Zwilling ✓ · vor 2 min', TAtlasTwinFormat.Field(FState, FNow));
  // Einer bestanden, einer rot, einer übersprungen.
  mTests := TestRow(1, 3);
  mTests.Errors := 1;
  FState.Rows := [Row(TAtlasMatrixState.Succeeded), mTests];
  Assert.AreEqual(cStart + 'Tests: 1 von 3 rot, 1 übersprungen', TAtlasTwinFormat.Status(FState, FNow));
end;

procedure TAtlasTwinFormatTests.StatusWhileRunningShowsTheTime;
begin
  FState.Phase := TAtlasTwinPhase.Target;
  FState.FinishedAt := 0;
  Assert.AreEqual('Läuft seit 8:10 · die eigene IDE bleibt frei', TAtlasTwinFormat.Status(FState, FNow));
  FState := Default(TAtlasTwinRunState);
  Assert.AreEqual('Kein Lauf in dieser Sitzung', TAtlasTwinFormat.Status(FState, FNow));
end;

procedure TAtlasTwinFormatTests.StatusNamesTheCancelledRun;
begin
  FState.Cancelled := True;
  FState.Rows := [Row(TAtlasMatrixState.Succeeded), Row(TAtlasMatrixState.Cancelled)];
  Assert.AreEqual('Abgebrochen um 14:32 (vor 2 min) nach 6:10 · 1 von 2 mit 0/0/0, 1 abgebrochen',
    TAtlasTwinFormat.Status(FState, FNow));
end;

procedure TAtlasTwinFormatTests.FieldFollowsTheRun;
begin
  FState.Rows := [Row(TAtlasMatrixState.Succeeded)];
  Assert.AreEqual('Zwilling ✓ · vor 2 min', TAtlasTwinFormat.Field(FState, FNow));
  FState.Rows := [Row(TAtlasMatrixState.Failed), Row(TAtlasMatrixState.Skipped), TestRow(1, 2)];
  Assert.AreEqual('Zwilling ✗ 3 · vor 2 min', TAtlasTwinFormat.Field(FState, FNow));
  FState.Rows := nil;
  Assert.AreEqual('Zwilling ✗ · vor 2 min', TAtlasTwinFormat.Field(FState, FNow));
  FState.Phase := TAtlasTwinPhase.Copying;
  Assert.AreEqual('Zwilling: Arbeitsstand kopieren …', TAtlasTwinFormat.Field(FState, FNow));
  FState.Phase := TAtlasTwinPhase.Project;
  FState.Step := 'Atlas.Search';
  FState.Done := 2;
  FState.Total := 7;
  Assert.AreEqual('Zwilling: 3/7 Atlas.Search', TAtlasTwinFormat.Field(FState, FNow));
end;

procedure TAtlasTwinFormatTests.FieldIsEmptyBeforeTheFirstRun;
begin
  FState := Default(TAtlasTwinRunState);
  FState.Error := 'kein Skript';
  Assert.AreEqual('', TAtlasTwinFormat.Field(FState, FNow));
end;

procedure TAtlasTwinFormatTests.FieldHintNamesStepOrResult;
begin
  FState.Rows := nil;
  Assert.AreEqual('Bau-Zwilling: ' + TAtlasTwinFormat.Status(FState, FNow) + '. Klick öffnet das Fenster.',
    TAtlasTwinFormat.FieldHint(FState, FNow));
  FState.Phase := TAtlasTwinPhase.Project;
  FState.Step := 'Atlas.Search';
  FState.StepTarget := 'Win64/Debug';
  FState.Done := 2;
  FState.Total := 7;
  Assert.AreEqual('Bau-Zwilling: Projekt 3 von 7: Atlas.Search, Win64/Debug. Klick öffnet das Fenster.',
    TAtlasTwinFormat.FieldHint(FState, FNow));
end;

procedure TAtlasTwinFormatTests.ClockShowsMinutesAndHours;
begin
  Assert.AreEqual('0:38', TAtlasTwinFormat.Clock(38000));
  Assert.AreEqual('1:04', TAtlasTwinFormat.Clock(64000));
  Assert.AreEqual('1:02:03', TAtlasTwinFormat.Clock(3723000));
  Assert.AreEqual('0:00', TAtlasTwinFormat.Clock(-5));
end;

procedure TAtlasTwinFormatTests.ProjectCellsNameResultAndDuration;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := Row(TAtlasMatrixState.Succeeded);
  mRow.DurationMs := 38000;
  Assert.AreEqual('Atlas.Search', TAtlasTwinFormat.ProjectCell(mRow));
  Assert.AreEqual('Win64/Debug', TAtlasTwinFormat.TargetCell(mRow));
  Assert.AreEqual('0/0/0', TAtlasTwinFormat.ResultCell(mRow));
  Assert.AreEqual('0:38', TAtlasTwinFormat.DurationCell(mRow));
  mRow.Warnings := 1;
  mRow.Hints := 2;
  Assert.AreEqual('0/1/2', TAtlasTwinFormat.ResultCell(mRow));
  mRow.State := TAtlasMatrixState.Failed;
  Assert.AreEqual('fehlgeschlagen', TAtlasTwinFormat.ResultCell(mRow));
  mRow.Errors := 2;
  Assert.AreEqual('2 Fehler', TAtlasTwinFormat.ResultCell(mRow));
end;

procedure TAtlasTwinFormatTests.OpenRowsHaveNoCounts;
begin
  Assert.AreEqual('wartet', TAtlasTwinFormat.ResultCell(Row(TAtlasMatrixState.Pending)));
  Assert.AreEqual('', TAtlasTwinFormat.DurationCell(Row(TAtlasMatrixState.Pending)));
  Assert.AreEqual('baut …', TAtlasTwinFormat.ResultCell(Row(TAtlasMatrixState.Building)));
  FState.StepStartedAt := FNow - EncodeTime(0, 0, 7, 0);
  Assert.AreEqual('0:07', TAtlasTwinFormat.DurationCell(Row(TAtlasMatrixState.Building), FState, FNow));
  Assert.AreEqual('', TAtlasTwinFormat.DurationCell(Row(TAtlasMatrixState.Pending), FState, FNow));
  Assert.AreEqual('übersprungen', TAtlasTwinFormat.ResultCell(Row(TAtlasMatrixState.Skipped)));
  Assert.AreEqual('nicht gebaut', TAtlasTwinFormat.ResultCell(Row(TAtlasMatrixState.NotBuilt)));
  Assert.AreEqual('abgebrochen', TAtlasTwinFormat.ResultCell(Row(TAtlasMatrixState.Cancelled)));
end;

procedure TAtlasTwinFormatTests.TestRowCountsPassedTests;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TestRow(8913, 8914);
  Assert.AreEqual('Tests: Atlas.Tests', TAtlasTwinFormat.ProjectCell(mRow));
  Assert.AreEqual('8.913 von 8.914 bestanden', TAtlasTwinFormat.ResultCell(mRow));
  mRow.State := TAtlasMatrixState.NotBuilt;
  Assert.AreEqual('kein Ergebnis', TAtlasTwinFormat.ResultCell(mRow));
  mRow.State := TAtlasMatrixState.Building;
  Assert.AreEqual('läuft …', TAtlasTwinFormat.ResultCell(mRow));
end;

procedure TAtlasTwinFormatTests.MessageCellsNameKindFileAndCode;
var
  mMessage: TAtlasCompilerMessage;
begin
  mMessage := Message(TAtlasCompilerSeverity.Error, 'E2003', 'Undeklarierter Bezeichner');
  Assert.AreEqual('Fehler', TAtlasTwinFormat.KindCell(Row(TAtlasMatrixState.Failed), mMessage));
  Assert.AreEqual('Atlas.Search.pas', TAtlasTwinFormat.FileCell(mMessage));
  Assert.AreEqual('212', TAtlasTwinFormat.LineCell(mMessage));
  Assert.AreEqual('E2003 Undeklarierter Bezeichner', TAtlasTwinFormat.TextCell(mMessage));
  mMessage.Text := 'E2003 Undeklarierter Bezeichner';
  Assert.AreEqual('E2003 Undeklarierter Bezeichner', TAtlasTwinFormat.TextCell(mMessage), 'der Code steht einmal da');
  mMessage.Line := 0;
  Assert.AreEqual('', TAtlasTwinFormat.LineCell(mMessage));
end;

procedure TAtlasTwinFormatTests.RedTestIsNoCompilerError;
begin
  Assert.AreEqual('Test', TAtlasTwinFormat.KindCell(TestRow(1, 2), Message(TAtlasCompilerSeverity.Error, '', 'rot')));
end;

procedure TAtlasTwinFormatTests.NoteExplainsMissingMessages;
var
  mRow: TAtlasMatrixRow;
begin
  Assert.AreEqual('Keine Meldungen.', TAtlasTwinFormat.MessagesNote(Row(TAtlasMatrixState.Succeeded)));
  Assert.AreEqual('Noch kein Ergebnis.', TAtlasTwinFormat.MessagesNote(Row(TAtlasMatrixState.Building)));
  mRow := Row(TAtlasMatrixState.Skipped);
  mRow.Reason := 'Atlas.Common';
  Assert.AreEqual('Nicht gebaut: Atlas.Search braucht Atlas.Common, und das ist fehlgeschlagen.',
    TAtlasTwinFormat.MessagesNote(mRow));
  mRow := Row(TAtlasMatrixState.NotBuilt);
  mRow.Reason := 'nicht offen';
  Assert.AreEqual('Nicht gebaut: nicht offen', TAtlasTwinFormat.MessagesNote(mRow));
  mRow.IsTestRun := True;
  Assert.AreEqual('Kein Testergebnis: nicht offen', TAtlasTwinFormat.MessagesNote(mRow));
  Assert.AreEqual('Meldungen von Atlas.Search · Win64/Debug',
    TAtlasTwinFormat.MessagesCaption(Row(TAtlasMatrixState.Succeeded)));
end;

procedure TAtlasTwinFormatTests.CopiedTextHasOneLinePerMessage;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := Row(TAtlasMatrixState.Failed);
  mRow.Messages := [Message(TAtlasCompilerSeverity.Info, '', 'Compiling'),
    Message(TAtlasCompilerSeverity.Error, 'E2003', 'Undeklariert'),
    Message(TAtlasCompilerSeverity.Warning, 'W1036', 'nicht initialisiert')];
  Assert.AreEqual('Src/Atlas.Search.pas(212): Fehler: E2003 Undeklariert' + sLineBreak +
    'Src/Atlas.Search.pas(212): Warnung: W1036 nicht initialisiert' + sLineBreak, TAtlasTwinFormat.CopyText(mRow));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinFormatTests);

end.
