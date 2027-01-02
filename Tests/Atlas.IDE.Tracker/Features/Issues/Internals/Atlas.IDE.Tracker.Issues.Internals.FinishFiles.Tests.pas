/// <summary>Tests zu den Befunden der geänderten Dateien bei der Prüfung beim Beenden (#2053): Reihenfolge, Zahl der
/// Anfragen, Wiederholung und Ende.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishFiles.Tests;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.FinishFiles;

type
  /// <summary>Tests von TAtlasFinishFiles; der Test antwortet selbst.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishFilesTests = class
  private
    FFiles: TAtlasFinishFiles;
    /// <summary>Rückrufe der Anfragen in ihrer Reihenfolge.</summary>
    FAsked: TList<TProc<string>>;
    /// <summary>Antwort, die sofort kommt; '' = der Test antwortet später.</summary>
    FAtOnce: string;
    FServer: Boolean;
    FPostponed: Integer;
    FFinished: Integer;
    /// <summary>ACount geänderte Quelltexte und eine Textdatei prüfen.</summary>
    procedure Start(ACount: Integer);
    /// <summary>Die AIndex-te Anfrage mit AJson beantworten.</summary>
    procedure Answer(AIndex: Integer; const AJson: string);
    /// <summary>Codes der Befunde, mit „|“ getrennt.</summary>
    function Codes: string;
  public
    /// <summary>Server erreichbar, nichts gefragt.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Dateien und Rückrufe freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne geänderte Quelltexte ist sofort alles vollständig.</summary>
    [Test]
    procedure NothingToAskIsComplete;
    /// <summary>Höchstens vier Anfragen zugleich; die Befunde stehen in der Reihenfolge der Dateien.</summary>
    [Test]
    procedure AsksFourFilesAtOnce;
    /// <summary>Unvollständige Antworten warten auf Retry; schon Gefundenes bleibt.</summary>
    [Test]
    procedure IncompleteFilesWaitForRetry;
    /// <summary>Antwortet der Server sofort, endet die Prüfung genau einmal.</summary>
    [Test]
    procedure AnswersAtOnce;
    /// <summary>Lässt sich nichts fragen, endet die Prüfung unvollständig.</summary>
    [Test]
    procedure RefusedFilesAreIncomplete;
    /// <summary>Geänderte Include-Dateien fragt die Prüfung nicht, zählt sie aber (#4307).</summary>
    [Test]
    procedure IncludesAreCounted;
  end;

implementation

uses
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

/// <summary>Antwort mit der Ergebnis-Id AResultId und, außer bei '', einem Befund ACode.</summary>
function AnswerJson(const AResultId, ACode: string): string;
var
  mItem: string;
begin
  mItem := '';
  if ACode <> '' then
  begin
    mItem := '{"range":{"start":{"line":2,"character":0},"end":{"line":2,"character":4}},"severity":2,"code":"' +
      ACode + '","source":"atlas","message":""}';
  end;
  Result := Format('{"kind":"full","resultId":"%s","items":[%s]}', [AResultId, mItem]);
end;

{ TAtlasFinishFilesTests }

procedure TAtlasFinishFilesTests.SetUp;
begin
  FFiles := nil;
  FAsked := TList<TProc<string>>.Create;
  FAtOnce := '';
  FServer := True;
  FPostponed := 0;
  FFinished := 0;
end;

procedure TAtlasFinishFilesTests.TearDown;
begin
  FreeAndNil(FFiles);
  FreeAndNil(FAsked);
  FAtOnce := '';
end;

procedure TAtlasFinishFilesTests.Start(ACount: Integer);
var
  mAnswer: TAtlasChangedAnswer;
  mHooks: TAtlasFinishFilesHooks;
  mIndex: Integer;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  SetLength(mAnswer.Files, ACount + 1);
  mAnswer.Files[ACount].FileName := '/src/Notiz.txt';
  mAnswer.Files[ACount].Whole := True;
  for mIndex := 0 to ACount - 1 do
  begin
    mAnswer.Files[mIndex].FileName := Format('/src/A%d.pas', [mIndex + 1]);
    mAnswer.Files[mIndex].Whole := True;
  end;
  mHooks.Ask :=
    function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer and (AMethod = TAtlasFinishRequests.cDiagnostics);
      if not Result then
      begin
        Exit;
      end;
      FAsked.Add(ADone);
      if FAtOnce <> '' then
      begin
        ADone(FAtOnce);
      end;
    end;
  mHooks.Postponed :=
    procedure
    begin
      Inc(FPostponed);
    end;
  mHooks.Finished :=
    procedure
    begin
      Inc(FFinished);
    end;
  FFiles := TAtlasFinishFiles.Create(mAnswer, mHooks);
  FFiles.Ask;
end;

procedure TAtlasFinishFilesTests.Answer(AIndex: Integer; const AJson: string);
var
  mDone: TProc<string>;
begin
  mDone := FAsked[AIndex];
  mDone(AJson);
end;

function TAtlasFinishFilesTests.Codes: string;
var
  mCodes: TArray<string>;
  mFinding: TAtlasFinishFinding;
begin
  mCodes := nil;
  for mFinding in FFiles.Items do
  begin
    mCodes := mCodes + TArray<string>.Create(mFinding.RuleId);
  end;
  Result := string.Join('|', mCodes);
end;

procedure TAtlasFinishFilesTests.NothingToAskIsComplete;
begin
  Start(0);
  Assert.AreEqual(Integer(0), Integer(FAsked.Count), 'die Textdatei hat keine Befunde');
  Assert.AreEqual(1, FFinished);
  Assert.IsTrue(FFiles.Complete);
end;

procedure TAtlasFinishFilesTests.IncludesAreCounted;
var
  mAnswer: TAtlasChangedAnswer;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  SetLength(mAnswer.Files, 4);
  mAnswer.Files[0].FileName := '/src/Geändert.inc';
  mAnswer.Files[0].Whole := True;
  mAnswer.Files[1].FileName := '/src/NurGelöscht.inc';
  mAnswer.Files[2].FileName := '/src/A.pas';
  mAnswer.Files[2].Whole := True;
  mAnswer.Files[3].FileName := '/src/Notiz.txt';
  mAnswer.Files[3].Whole := True;
  FFiles := TAtlasFinishFiles.Create(mAnswer, Default(TAtlasFinishFilesHooks));
  Assert.AreEqual(1, FFiles.Includes);
end;

procedure TAtlasFinishFilesTests.AsksFourFilesAtOnce;
begin
  Start(5);
  Assert.AreEqual(Integer(4), Integer(FAsked.Count));
  Answer(1, AnswerJson('7', 'zwei'));
  Assert.AreEqual(Integer(5), Integer(FAsked.Count), 'die fünfte rückt nach');
  Answer(4, AnswerJson('7', 'fuenf'));
  Answer(0, AnswerJson('7', 'eins'));
  Answer(2, AnswerJson('7', ''));
  Assert.IsFalse(FFiles.Complete);
  Assert.AreEqual(0, FFinished);
  Answer(3, AnswerJson('7', ''));
  Assert.IsTrue(FFiles.Complete);
  Assert.AreEqual(1, FFinished);
  Assert.AreEqual('eins|zwei|fuenf', Codes);
end;

procedure TAtlasFinishFilesTests.IncompleteFilesWaitForRetry;
begin
  Start(2);
  Answer(0, AnswerJson('7:partial', 'eins'));
  Answer(1, AnswerJson('7', ''));
  Assert.AreEqual(1, FPostponed);
  Assert.AreEqual(0, FFinished);
  Assert.AreEqual('eins', Codes);
  FFiles.Retry;
  Assert.AreEqual(Integer(3), Integer(FAsked.Count), 'nur die unvollständige');
  Answer(2, '');
  Assert.AreEqual(2, FPostponed);
  Assert.AreEqual('eins', Codes, 'eine fehlende Antwort nimmt nichts zurück');
  FFiles.Retry;
  Answer(3, AnswerJson('8', ''));
  Assert.AreEqual('', Codes, 'die vollständige Antwort gilt');
  Assert.IsTrue(FFiles.Complete);
  Assert.AreEqual(1, FFinished);
end;

procedure TAtlasFinishFilesTests.AnswersAtOnce;
begin
  FAtOnce := AnswerJson('7', 'x');
  Start(6);
  Assert.AreEqual(Integer(6), Integer(FAsked.Count));
  Assert.AreEqual('x|x|x|x|x|x', Codes);
  Assert.AreEqual(1, FFinished);
end;

procedure TAtlasFinishFilesTests.RefusedFilesAreIncomplete;
begin
  FServer := False;
  Start(3);
  Assert.AreEqual(1, FFinished);
  Assert.IsFalse(FFiles.Complete);
  Assert.AreEqual('', Codes);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishFilesTests);

end.
