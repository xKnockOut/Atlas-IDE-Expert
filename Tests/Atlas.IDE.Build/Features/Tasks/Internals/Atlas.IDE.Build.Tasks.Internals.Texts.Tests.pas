unit Atlas.IDE.Build.Tasks.Internals.Texts.Tests;

// Tests für die Texte der Projektaufgaben (#900): Dauer, Kopfzeilen je
// Ausgang, Meldung beim Abbruch vor dem Build, letztes Ergebnis, verworfene
// Einträge in beiden Sprachen (#1458).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskTextsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DurationAndFindings;
    [Test]
    procedure HeaderPerOutcome;
    /// <summary>Auslöser nach dem Speichern (#2299): „nach Speichern von A.pas“, mehrere Dateien mit „(+n weitere)“,
    /// in der Kopfzeile hinter dem Ergebnis, in beiden Sprachen.</summary>
    [Test]
    procedure SaveTriggerNamesTheFilesAndAppearsInTheHeader;
    [Test]
    procedure BlockedNamesErrorsOrExitCode;
    [Test]
    procedure LastResultAndDescription;
    [Test]
    procedure IssueInBothLanguages;
    /// <summary>Herkunft der Aufgabe (#2297): Name in beiden Sprachen und in der Beschreibung der Palette.</summary>
    [Test]
    procedure OriginNamesInBothLanguages;
    /// <summary>Meldung zu einem verworfenen Eintrag nennt die Datei, bei der Gruppe die Datei neben ihr.</summary>
    [Test]
    procedure IssueLineNamesTheFile;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTasksTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Matchers,
  Atlas.IDE.Build.Tasks.Internals.Runs,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.Tasks.Internals.Texts;

function Run(AOutcome: TAtlasTaskOutcome; AExitCode, AErrors: Integer): TAtlasTaskRun;
var
  mIndex: Integer;
  mFinding: TAtlasTaskFinding;
begin
  Result := Default(TAtlasTaskRun);
  Result.Name := 'Delphi-12-Prüfung';
  Result.Outcome := AOutcome;
  Result.ExitCode := AExitCode;
  Result.DurationMs := 2340;
  Result.Cwd := 'C:\Proj';
  for mIndex := 1 to AErrors do
  begin
    mFinding := Default(TAtlasTaskFinding);
    mFinding.FileName := 'C:\Proj\Kunde.pas';
    mFinding.Line := mIndex;
    Result.Findings := Result.Findings + [mFinding];
  end;
end;

{ TAtlasTaskTextsTests }

procedure TAtlasTaskTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTaskTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTaskTextsTests.DurationAndFindings;
begin
  Assert.AreEqual('0,4 s', TAtlasTaskTexts.Duration(420));
  Assert.AreEqual('59,9 s', TAtlasTaskTexts.Duration(59999));
  Assert.AreEqual('2:05 min', TAtlasTaskTexts.Duration(125000));
  Assert.AreEqual('0,0 s', TAtlasTaskTexts.Duration(-5));
  Assert.AreEqual('keine Befunde', TAtlasTaskTexts.Findings(0));
  Assert.AreEqual('1 Befund', TAtlasTaskTexts.Findings(1));
  Assert.AreEqual('3 Befunde', TAtlasTaskTexts.Findings(3));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('2.3 s', TAtlasTaskTexts.Duration(2340));
end;

procedure TAtlasTaskTextsTests.HeaderPerOutcome;
var
  mItem: TAtlasTaskRun;
begin
  Assert.AreEqual('Delphi-12-Prüfung: Exit-Code 1, 2,3 s, 2 Befunde',
    TAtlasTaskTexts.Header(Run(TAtlasTaskOutcome.Finished, 1, 2), 600));
  Assert.AreEqual('Delphi-12-Prüfung: nach 600 s abgebrochen (Zeitlimit), keine Befunde',
    TAtlasTaskTexts.Header(Run(TAtlasTaskOutcome.TimedOut, -1, 0), 600));
  Assert.AreEqual('Delphi-12-Prüfung: abgebrochen, 1 Befund',
    TAtlasTaskTexts.Header(Run(TAtlasTaskOutcome.Cancelled, -1, 1), 600));
  mItem := Run(TAtlasTaskOutcome.ProgramMissing, -1, 0);
  mItem.Error := 'pwsh';
  Assert.AreEqual('Delphi-12-Prüfung: Programm „pwsh“ nicht gefunden (gesucht in C:\Proj und in PATH)',
    TAtlasTaskTexts.Header(mItem, 600), 'klare Meldung mit Pfad');
  mItem := Run(TAtlasTaskOutcome.StartFailed, -1, 0);
  mItem.Error := 'Zugriff verweigert';
  Assert.AreEqual('Delphi-12-Prüfung: Start fehlgeschlagen: Zugriff verweigert', TAtlasTaskTexts.Header(mItem, 600));
  mItem.Error := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.BatchArgument, ['50%TEMP%']);
  Assert.AreEqual('Delphi-12-Prüfung: Start fehlgeschlagen: „50%TEMP%“ lässt sich nicht sicher an cmd.exe ' +
    'übergeben (", %, Steuerzeichen; bei „cmd /c“ auch & | < > ^ aus Variablen)', TAtlasTaskTexts.Header(mItem, 600), 'nennt das Argument');
  Assert.AreEqual('▶ Delphi-12-Prüfung läuft: pwsh Tools/Check-Delphi12.ps1',
    TAtlasTaskTexts.Running('Delphi-12-Prüfung', 'pwsh Tools/Check-Delphi12.ps1'));
end;

procedure TAtlasTaskTextsTests.SaveTriggerNamesTheFilesAndAppearsInTheHeader;
var
  mItem: TAtlasTaskRun;
begin
  Assert.AreEqual('', TAtlasTaskTexts.SaveTrigger(nil), 'ohne Dateien kein Auslöser');
  Assert.AreEqual('nach Speichern von Main.pas', TAtlasTaskTexts.SaveTrigger(TArray<string>.Create('C:\A\Main.pas')));
  Assert.AreEqual('nach Speichern von Main.pas (+2 weitere)',
    TAtlasTaskTexts.SaveTrigger(TArray<string>.Create('C:\A\Main.pas', 'C:\A\B.pas', 'C:\A\C.pas')));
  mItem := Run(TAtlasTaskOutcome.Finished, 1, 2);
  mItem.Trigger := TAtlasTaskTexts.SaveTrigger(TArray<string>.Create('C:\A\Main.pas'));
  Assert.AreEqual('Delphi-12-Prüfung: Exit-Code 1, 2,3 s, 2 Befunde, nach Speichern von Main.pas',
    TAtlasTaskTexts.Header(mItem, 600));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('after saving Main.pas (+1 more)',
    TAtlasTaskTexts.SaveTrigger(TArray<string>.Create('C:\A\Main.pas', 'C:\A\B.pas')));
  mItem.Trigger := TAtlasTaskTexts.SaveTrigger(TArray<string>.Create('C:\A\Main.pas'));
  Assert.AreEqual('Delphi-12-Prüfung: exit code 1, 2.3 s, 2 findings, after saving Main.pas',
    TAtlasTaskTexts.Header(mItem, 600));
end;

procedure TAtlasTaskTextsTests.BlockedNamesErrorsOrExitCode;
begin
  Assert.AreEqual('Delphi-12-Prüfung: 2 Fehler, Build abgebrochen',
    TAtlasTaskTexts.Blocked(Run(TAtlasTaskOutcome.Finished, 1, 2)), 'Text aus dem Issue');
  Assert.AreEqual('Delphi-12-Prüfung: Exit-Code 3, Build abgebrochen',
    TAtlasTaskTexts.Blocked(Run(TAtlasTaskOutcome.Finished, 3, 0)));
  Assert.AreEqual('Delphi-12-Prüfung: nicht gelaufen, Build abgebrochen',
    TAtlasTaskTexts.Blocked(Run(TAtlasTaskOutcome.ProgramMissing, -1, 0)));
end;

procedure TAtlasTaskTextsTests.LastResultAndDescription;
var
  mLast: TAtlasTaskLastRun;
  mTask: TAtlasTaskDefinition;
begin
  Assert.AreEqual('noch nicht gelaufen', TAtlasTaskTexts.LastResult(Default(TAtlasTaskLastRun), False));
  mLast := TAtlasTaskLastRun.From(Run(TAtlasTaskOutcome.Finished, 0, 0));
  mLast.FinishedAt := EncodeDateTime(2026, 10, 23, 14, 3, 0, 0);
  Assert.AreEqual('bestanden 14:03', TAtlasTaskTexts.LastResult(mLast, True));
  mLast.ExitCode := 2;
  Assert.AreEqual('Exit-Code 2 14:03', TAtlasTaskTexts.LastResult(mLast, True));
  mLast.Counts.Errors := 4;
  Assert.AreEqual('4 Fehler 14:03', TAtlasTaskTexts.LastResult(mLast, True), 'Fehler vor dem Exit-Code');
  mLast.Outcome := TAtlasTaskOutcome.TimedOut;
  Assert.AreEqual('nicht gelaufen 14:03', TAtlasTaskTexts.LastResult(mLast, True));
  mTask := Default(TAtlasTaskDefinition);
  mTask.Command := 'pwsh';
  mTask.Args := TArray<string>.Create('Tools/Check-Delphi12.ps1');
  mTask.Group := TAtlasTaskGroup.Check;
  Assert.AreEqual('Prüfung · pwsh Tools/Check-Delphi12.ps1 · bestanden 14:03 · Projekt',
    TAtlasTaskTexts.Description(mTask, 'bestanden 14:03'));
  mTask.Origin := TAtlasTaskOrigin.Group;
  Assert.AreEqual('Prüfung · pwsh Tools/Check-Delphi12.ps1 · bestanden 14:03 · Gruppe',
    TAtlasTaskTexts.Description(mTask, 'bestanden 14:03'));
  Assert.AreEqual('Sonstiges', TAtlasTaskTexts.GroupName(TAtlasTaskGroup.Other));
end;

procedure TAtlasTaskTextsTests.IssueInBothLanguages;
var
  mKind: TAtlasTaskIssueKind;
  mIssue: TAtlasTaskIssue;
begin
  mIssue := TAtlasTaskIssue.Create(TAtlasTaskIssueKind.KeyUnreadable, 'Lint', 'Q');
  Assert.AreEqual('Lint: Taste "Q" nicht lesbar', TAtlasTaskTexts.Issue(mIssue));
  Assert.AreEqual('tasks muss eine Liste sein',
    TAtlasTaskTexts.Issue(TAtlasTaskIssue.Create(TAtlasTaskIssueKind.TasksType, '')));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Lint: key "Q" not readable', TAtlasTaskTexts.Issue(mIssue));
  Assert.AreEqual('tasks[2]: not an object',
    TAtlasTaskTexts.Issue(TAtlasTaskIssue.Create(TAtlasTaskIssueKind.TaskType, 'tasks[2]')));
  // Jede Art hat einen Text, der die Stelle nennt (außer tasks selbst).
  for mKind := Low(TAtlasTaskIssueKind) to High(TAtlasTaskIssueKind) do
  begin
    mIssue := TAtlasTaskIssue.Create(mKind, 'Stelle', 'Wert');
    Assert.IsTrue((mKind = TAtlasTaskIssueKind.TasksType) or (Pos('Stelle: ', TAtlasTaskTexts.Issue(mIssue)) = 1),
      TAtlasTaskTexts.Issue(mIssue));
  end;
end;

/// <summary>Pfad einer Datei im Ordner „Code“ mit dem Trenner der Plattform.</summary>
function InCode(const AFileName: string): string;
begin
  Result := 'Code' + PathDelim + AFileName;
end;

procedure TAtlasTaskTextsTests.OriginNamesInBothLanguages;
begin
  Assert.AreEqual('Projekt', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Project));
  Assert.AreEqual('Gruppe', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Group));
  Assert.AreEqual('Global', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Global));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Project', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Project));
  Assert.AreEqual('Group', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Group));
  Assert.AreEqual('Global', TAtlasTaskTexts.OriginName(TAtlasTaskOrigin.Global));
end;

procedure TAtlasTaskTextsTests.IssueLineNamesTheFile;
var
  mIssue: TAtlasTaskIssue;
begin
  mIssue := TAtlasTaskIssue.Create(TAtlasTaskIssueKind.MissingCommand, 'Lint');
  Assert.AreEqual('Projektaufgaben (App.dproj): Lint: ohne command',
    TAtlasTaskTexts.IssueLine(TAtlasTaskTexts.ProjectFileLabel(InCode('App.dproj')), mIssue));
  Assert.AreEqual('Projektaufgaben (atlas.json der Gruppe Atlas.groupproj): Lint: ohne command',
    TAtlasTaskTexts.IssueLine(TAtlasTaskTexts.GroupFileLabel(InCode('Atlas.groupproj')), mIssue));
  Assert.AreEqual('Projektaufgaben (settings.json): Lint: ohne command',
    TAtlasTaskTexts.IssueLine(TAtlasTaskTexts.GlobalFileLabel, mIssue));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Project tasks (atlas.json of the group Atlas.groupproj): Lint: without command',
    TAtlasTaskTexts.IssueLine(TAtlasTaskTexts.GroupFileLabel(InCode('Atlas.groupproj')), mIssue));
end;

{ TAtlasTasksTextsTests }

procedure TAtlasTasksTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasTasksTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasTasksTextId) to High(TAtlasTasksTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTasksTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasTasksTexts.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTasksTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasTasksTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasTasksTextId) to High(TAtlasTasksTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasTasksTexts.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasTasksTexts.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskTextsTests);
  TDUnitX.RegisterTestFixture(TAtlasTasksTextsTests);

end.
