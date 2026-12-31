unit Atlas.IDE.Build.Tasks.Providers.Texts.Tests;

// Tests für die Texte der Projektaufgaben, die nur die Shell zeigt: Register, Frage nach der Zustimmung, Auslöser und
// letztes Ergebnis.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Texts;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskShellTextsTests = class
  private
    FTexts: IAtlasTaskTexts;
    FLanguage: TAtlasLanguage;
    function Run: TAtlasTaskRun;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OutputTextsNameRunAndLines;
    /// <summary>Die Frage nennt Aufgabe, Befehl, Argumente und Ordner und je Auslöser einen anderen Grund.</summary>
    [Test]
    procedure TrustQuestionNamesTaskAndTrigger;
    [Test]
    procedure TrustCaptionsDiffer;
    [Test]
    procedure TriggerResultAndTasksOff;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Providers.Texts;

{ TAtlasTaskShellTextsTests }

procedure TAtlasTaskShellTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FTexts := TAtlasTaskShellTexts.Create;
end;

procedure TAtlasTaskShellTextsTests.TearDown;
begin
  FTexts := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasTaskShellTextsTests.Run: TAtlasTaskRun;
begin
  Result := Default(TAtlasTaskRun);
  Result.Name := 'Lint';
  Result.Outcome := TAtlasTaskOutcome.Finished;
  Result.FinishedAt := EncodeTime(14, 3, 0, 0);
end;

procedure TAtlasTaskShellTextsTests.OutputTextsNameRunAndLines;
var
  mTexts: TAtlasTaskOutputTexts;
begin
  mTexts := FTexts.Output;
  Assert.AreEqual('Atlas-Aufgaben', mTexts.Group());
  Assert.Contains(mTexts.Running('Lint', 'lint.exe --all'), 'lint.exe --all');
  Assert.Contains(mTexts.Header(Run, 0), 'Lint');
  Assert.Contains(mTexts.MoreLines(17), '17');
end;

procedure TAtlasTaskShellTextsTests.TrustQuestionNamesTaskAndTrigger;
var
  mTask: TAtlasTaskDefinition;
  mSave: string;
  mBuild: string;
  mStart: string;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.Command := 'lint.exe';
  mTask.Args := TArray<string>.Create('--all', '--fix');
  mTask.Cwd := 'src';
  mSave := FTexts.TrustQuestion(mTask, TAtlasTaskTrustKind.Save);
  mBuild := FTexts.TrustQuestion(mTask, TAtlasTaskTrustKind.BeforeBuild);
  mStart := FTexts.TrustQuestion(mTask, TAtlasTaskTrustKind.StartProfile);
  Assert.Contains(mSave, 'Lint');
  Assert.Contains(mSave, 'lint.exe');
  Assert.Contains(mSave, '--all --fix');
  Assert.Contains(mSave, 'src');
  Assert.AreNotEqual(mSave, mBuild);
  Assert.AreNotEqual(mSave, mStart);
  Assert.AreNotEqual(mBuild, mStart);
  Assert.AreNotEqual('', FTexts.TrustTitle);
end;

procedure TAtlasTaskShellTextsTests.TrustCaptionsDiffer;
var
  mCaptions: TAtlasTaskTrustCaptions;
begin
  mCaptions := FTexts.TrustCaptions;
  Assert.AreEqual('Erlauben', mCaptions[TAtlasTaskTrustAnswer.Allow]);
  Assert.AreEqual('Nicht jetzt', mCaptions[TAtlasTaskTrustAnswer.NotNow]);
  Assert.AreEqual('Für dieses Projekt nie', mCaptions[TAtlasTaskTrustAnswer.Never]);
end;

procedure TAtlasTaskShellTextsTests.TriggerResultAndTasksOff;
begin
  Assert.AreEqual('nach Speichern von A.pas', FTexts.SaveTrigger(TArray<string>.Create('A.pas')));
  Assert.AreEqual('bestanden 14:03', FTexts.LastResult(Run));
  Assert.AreNotEqual('', FTexts.TasksOff);
end;

end.
