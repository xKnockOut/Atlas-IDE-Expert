unit Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction.Tests;

// Tests für den zweiten Schritt der Aktionen, die Mitglieder herauslösen oder verschieben: Vorschau, Übernehmen,
// Meldungen und der Sprung zum Ziel über IAtlasRefactoringEditor. Der Server antwortet aus einem festen Text.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasClassExtractionActionTests = class
  private
    FServices: TAtlasRefactoringServices;
    FMessages: TArray<string>;
    FLog: TArray<string>;
    /// <summary>Dienste mit einer Vorschau, die mit AConfirm antwortet.</summary>
    procedure UseServices(AConfirm: Boolean);
    /// <summary>Führt AStep mit der Antwort AReply des Servers aus.</summary>
    procedure Complete(const AStep: TAtlasClassExtractionStep; const AReply: string);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AppliesReportsAndJumpsToTheLine;
    [Test]
    procedure TextsCanNameTheCount;
    [Test]
    procedure WithoutLineJumpsToTheStart;
    [Test]
    procedure NothingCountedEndsWithoutPreview;
    [Test]
    procedure DeclinedPreviewChangesNothing;
    [Test]
    procedure ServerErrorIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Notifications.Center,
  Atlas.Tests.LspSessionFake,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.TestSupport;

const
  cTargetUri = 'file:///C:/P/Ziel.pas';
  cEdit = '"edit":{"changes":{"file:///C:/P/A.pas":[{"range":{"start":{"line":1,"character":0},' +
    '"end":{"line":1,"character":0}},"newText":"x"}]}}';
  cReply = '"result":{' + cEdit + ',"warnings":["Sichtbarkeit"],"moved":3,"line":7,"file":"' + cTargetUri + '"}';
  cNothingMoved = '"result":{' + cEdit + ',"warnings":[],"moved":0,"line":7,"file":"' + cTargetUri + '"}';

/// <summary>Schritt mit den Texten von „Basisklasse herauslösen“ und Sprung in die Zeile.</summary>
function NameStep: TAtlasClassExtractionStep;
begin
  Result := Default(TAtlasClassExtractionStep);
  Result.Command := 'atlas.server.test';
  Result.TimeoutMs := 1000;
  Result.CountKey := 'moved';
  Result.JumpToLine := True;
  Result.Failed := TAtlasRefactoringTextId.ExtractSuperFailed;
  Result.Nothing := TAtlasRefactoringTextId.ExtractSuperNothing;
  Result.PreviewHint := TAtlasRefactoringTextId.ExtractSuperPreviewHint;
  Result.Apply := TAtlasRefactoringTextId.ExtractIntfApply;
  Result.Done := TAtlasRefactoringTextId.ExtractSuperDone;
end;

/// <summary>Schritt mit den Texten von „Mitglied verschieben“, die den Zählwert nennen.</summary>
function CountStep: TAtlasClassExtractionStep;
begin
  Result := NameStep;
  Result.CountInTexts := True;
  Result.PreviewHint := TAtlasRefactoringTextId.MoveMemberPreviewHint;
  Result.Done := TAtlasRefactoringTextId.MoveMemberDone;
end;

{ TAtlasClassExtractionActionTests }

procedure TAtlasClassExtractionActionTests.UseServices(AConfirm: Boolean);
var
  mLog: TProc<string>;
begin
  mLog :=
    procedure(AText: string)
    begin
      FLog := FLog + [AText];
    end;
  FServices := Default(TAtlasRefactoringServices);
  FServices.CodeEdits := TTestCodeEdits.Create(AConfirm, mLog);
  FServices.Editor := TTestRefactoringEditor.Create(mLog);
end;

procedure TAtlasClassExtractionActionTests.Complete(const AStep: TAtlasClassExtractionStep; const AReply: string);
var
  mFake: TAtlasLspSessionFake;
  mChoice: TAtlasClassExtractionChoice;
begin
  FMessages := nil;
  FLog := nil;
  mChoice := Default(TAtlasClassExtractionChoice);
  mChoice.Title := 'Titel';
  mChoice.Name := 'TBasis';
  mChoice.ApplyArguments := '[]';
  mFake := TAtlasLspSessionFake.Create(AReply);
  try
    TAtlasIdeClassExtraction.Complete(FServices, mFake.Session, AStep, mChoice, Default(TAtlasUnopenedPolicy),
      procedure(AText: string)
      begin
        FMessages := FMessages + [AText];
      end);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasClassExtractionActionTests.TearDown;
begin
  // Ein gemeldeter Fehler legt die gemeinsame Zentrale der Meldungen an.
  TAtlasNotificationCenter.ReleaseDefault;
  FServices := Default(TAtlasRefactoringServices);
  FMessages := nil;
  FLog := nil;
end;

procedure TAtlasClassExtractionActionTests.AppliesReportsAndJumpsToTheLine;
begin
  UseServices(True);
  Complete(NameStep, cReply);
  Assert.AreEqual(4, Integer(Length(FLog)), 'Abgleich, Vorschau, Übernehmen, Sprung');
  Assert.AreEqual('sync', FLog[0]);
  Assert.AreEqual('confirm Titel', FLog[1]);
  Assert.AreEqual('apply ' + TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractIntfApply), FLog[2]);
  Assert.AreEqual(TLspSession.UriToPath(cTargetUri) + ':7:0', FLog[3]);
  Assert.AreEqual(2, Integer(Length(FMessages)), 'Ergebnis und Hinweis des Servers');
  Assert.AreEqual(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractSuperDone, ['TBasis', 2, 1]),
    FMessages[0]);
  Assert.AreEqual(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractIntfWarning, ['Sichtbarkeit']),
    FMessages[1]);
end;

procedure TAtlasClassExtractionActionTests.TextsCanNameTheCount;
begin
  UseServices(True);
  Complete(CountStep, cReply);
  Assert.AreEqual(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveMemberDone, [3, 2, 1]), FMessages[0]);
end;

procedure TAtlasClassExtractionActionTests.WithoutLineJumpsToTheStart;
var
  mStep: TAtlasClassExtractionStep;
begin
  UseServices(True);
  mStep := NameStep;
  mStep.JumpToLine := False;
  Complete(mStep, cReply);
  Assert.AreEqual(TLspSession.UriToPath(cTargetUri) + ':0:0', FLog[High(FLog)]);
end;

procedure TAtlasClassExtractionActionTests.NothingCountedEndsWithoutPreview;
var
  mStep: TAtlasClassExtractionStep;
begin
  UseServices(True);
  Complete(NameStep, cNothingMoved);
  Assert.AreEqual(1, Integer(Length(FLog)), 'nur der Abgleich');
  Assert.AreEqual(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractSuperNothing), FMessages[0]);
  // Ohne Zählwert entscheidet nur die Änderung selbst.
  mStep := NameStep;
  mStep.CountKey := '';
  Complete(mStep, cNothingMoved);
  Assert.AreEqual(4, Integer(Length(FLog)), 'ohne Zählwert');
end;

procedure TAtlasClassExtractionActionTests.DeclinedPreviewChangesNothing;
begin
  UseServices(False);
  Complete(NameStep, cReply);
  Assert.AreEqual(2, Integer(Length(FLog)), 'Abgleich und Vorschau');
  Assert.AreEqual(0, Integer(Length(FMessages)));
end;

procedure TAtlasClassExtractionActionTests.ServerErrorIsReported;
begin
  UseServices(True);
  Complete(NameStep, '"error":{"code":-32603,"message":"Name vergeben"}');
  Assert.AreEqual(1, Integer(Length(FLog)), 'nur der Abgleich');
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.IsTrue(FMessages[0].Contains('Name vergeben'), FMessages[0]);
end;

end.
