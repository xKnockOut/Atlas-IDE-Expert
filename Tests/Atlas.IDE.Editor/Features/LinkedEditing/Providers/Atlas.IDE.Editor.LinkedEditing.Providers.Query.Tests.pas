unit Atlas.IDE.Editor.LinkedEditing.Providers.Query.Tests;

// Tests für die Anfrage von „Bezeichner live mitziehen“ (TAtlasLinkedEditingQuery) über einen gefälschten Puffer und
// eine gefälschte Sitzung: gefragt wird erst, wenn der Cursor auf einem Bezeichner ruht, und nur, wenn die letzte
// Antwort die Stelle nicht abdeckt; Verwerfen, Vergessen und Beenden.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.LinkedEditing.Contract,
  Atlas.Tests.EditSurfaceFake,
  Atlas.Tests.LspSessionFake;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasLinkedEditingQueryTests = class
  private
    FServer: TAtlasLspSessionFake;
    FFake: TAtlasEditSurfaceFake;
    FSurface: IAtlasEditSurface;
    FQuery: IAtlasLinkedEditingQuery;
    /// <summary>ACount Takte über dem Puffer.</summary>
    procedure Watch(ACount: Integer);
    /// <summary>Wartet, bis eine gültige Antwort da ist.</summary>
    function Answered: Boolean;
    /// <summary>Hat der Dienst schon gefragt?</summary>
    function Asked: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AsksWhenCaretRestsOnIdentifier;
    [Test]
    procedure AsksOnlyAfterTwoRestingTicks;
    [Test]
    procedure MovingCaretStartsCountingAgain;
    [Test]
    procedure NoQuestionAwayFromIdentifiers;
    [Test]
    procedure NoQuestionForReadOnlyOrMissingBuffer;
    [Test]
    procedure CoveredCaretIsNotAskedAgain;
    [Test]
    procedure DroppedAnswerIsNotAskedAgainAtSamePlace;
    [Test]
    procedure ForgottenAnswerIsAskedAgain;
    [Test]
    procedure OnlyLatestAnswerCounts;
    [Test]
    procedure NoServerGivesNoCandidate;
    [Test]
    procedure ServerErrorGivesNoCandidate;
    [Test]
    procedure ShutdownDropsPendingAnswer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Editor.LinkedEditing.Providers.Query,
  Atlas.Plugin.Lsp.Session,
  Atlas.Tests.Wait;

const
  cFile = 'C:\Projekt\Unit1.pas';
  cText = 'begin'#10'  Count := Count + 1;'#10'  ;'#10'end;';
  cReply = '"result":{"ranges":[{"start":{"line":1,"character":2},"end":{"line":1,"character":7}},' +
    '{"start":{"line":1,"character":11},"end":{"line":1,"character":16}}],' +
    '"atlasConflicts":[{"name":"Total","detail":"Variable Total"}]}';

function QueryOf(ASession: TLspSession): IAtlasLinkedEditingQuery;
begin
  Result := TAtlasLinkedEditingQuery.New(
    function: TLspSession
    begin
      Result := ASession;
    end);
end;

{ TAtlasLinkedEditingQueryTests }

procedure TAtlasLinkedEditingQueryTests.Setup;
begin
  FServer := TAtlasLspSessionFake.Create(cReply);
  FFake := TAtlasEditSurfaceFake.Create(cFile, cText);
  FSurface := FFake;
  FFake.Caret(1, 4);
  FQuery := QueryOf(FServer.Session);
end;

procedure TAtlasLinkedEditingQueryTests.TearDown;
begin
  FQuery.Shutdown;
  // Die Antwort einer verworfenen Anfrage kann noch eingereiht sein und hielte ihre Werte bis zum nächsten Test.
  CheckSynchronize(0);
  FQuery := nil;
  FFake := nil;
  FSurface := nil;
  FreeAndNil(FServer);
end;

procedure TAtlasLinkedEditingQueryTests.Watch(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    FQuery.Watch(FSurface);
  end;
end;

function TAtlasLinkedEditingQueryTests.Answered: Boolean;
begin
  Result := TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FQuery.Candidate.Valid;
    end);
end;

function TAtlasLinkedEditingQueryTests.Asked: Boolean;
begin
  // Shutdown wartet laufende Anfragen ab; danach ist Sent endgültig.
  FQuery.Shutdown;
  Result := FServer.Sent <> '';
end;

procedure TAtlasLinkedEditingQueryTests.AsksWhenCaretRestsOnIdentifier;
begin
  Watch(3);
  Assert.IsTrue(Answered, 'keine Antwort');
  Assert.AreEqual(cFile, FQuery.Candidate.FileName);
  Assert.AreEqual(cText, FQuery.Candidate.Text);
  Assert.AreEqual(2, Integer(Length(FQuery.Candidate.Ranges)));
  Assert.AreEqual(11, FQuery.Candidate.Ranges[1].Character);
  Assert.AreEqual('Total', FQuery.Candidate.Conflicts[0].Name);
  Assert.Contains(FServer.Sent, '"character":4');
end;

procedure TAtlasLinkedEditingQueryTests.AsksOnlyAfterTwoRestingTicks;
begin
  Watch(2);
  Assert.IsFalse(Asked, 'erst ein Takt ohne Bewegung');
end;

procedure TAtlasLinkedEditingQueryTests.MovingCaretStartsCountingAgain;
begin
  Watch(2);
  FFake.Caret(1, 5);
  Watch(2);
  Assert.IsFalse(Asked, 'Cursor bewegt');
end;

procedure TAtlasLinkedEditingQueryTests.NoQuestionAwayFromIdentifiers;
begin
  FFake.Caret(2, 3);
  Watch(5);
  Assert.IsFalse(Asked, 'hinter dem Semikolon');
end;

procedure TAtlasLinkedEditingQueryTests.NoQuestionForReadOnlyOrMissingBuffer;
begin
  FFake.ReadOnly := True;
  Watch(5);
  FQuery.Watch(nil);
  Assert.IsFalse(Asked);
end;

procedure TAtlasLinkedEditingQueryTests.CoveredCaretIsNotAskedAgain;
begin
  Watch(3);
  Assert.IsTrue(Answered);
  FFake.Caret(1, 12);
  Watch(5);
  Assert.IsTrue(FQuery.Candidate.Valid, 'Antwort gilt auch am zweiten Vorkommen');
  Assert.IsTrue(Asked);
  Assert.Contains(FServer.Sent, '"character":4', 'nur die erste Stelle gefragt');
end;

procedure TAtlasLinkedEditingQueryTests.DroppedAnswerIsNotAskedAgainAtSamePlace;
begin
  Watch(3);
  Assert.IsTrue(Answered);
  FQuery.Drop;
  Assert.IsFalse(FQuery.Candidate.Valid);
  Watch(5);
  FQuery.Shutdown;
  CheckSynchronize(0);
  Assert.IsFalse(FQuery.Candidate.Valid, 'Stelle ist schon gefragt');
end;

procedure TAtlasLinkedEditingQueryTests.ForgottenAnswerIsAskedAgain;
begin
  Watch(3);
  Assert.IsTrue(Answered);
  FQuery.Forget;
  Assert.IsFalse(FQuery.Candidate.Valid);
  // Neu gefragt wird erst nach einer Bewegung: Der Ruhezähler läuft weiter.
  FFake.Caret(1, 5);
  Watch(1);
  FFake.Caret(1, 4);
  Watch(3);
  Assert.IsTrue(Answered, 'dieselbe Stelle noch einmal gefragt');
end;

procedure TAtlasLinkedEditingQueryTests.OnlyLatestAnswerCounts;
begin
  Watch(3);
  FFake.TypeText(cText + #10, 1, 13);
  Watch(3);
  Assert.IsTrue(Answered);
  Assert.AreEqual(cText + #10, FQuery.Candidate.Text, 'Antwort zur ersten Anfrage verworfen');
end;

procedure TAtlasLinkedEditingQueryTests.NoServerGivesNoCandidate;
begin
  FQuery.Shutdown;
  FQuery := QueryOf(nil);
  Watch(5);
  FQuery.Prune;
  Assert.IsFalse(FQuery.Candidate.Valid);
end;

procedure TAtlasLinkedEditingQueryTests.ServerErrorGivesNoCandidate;
var
  mServer: TAtlasLspSessionFake;
begin
  mServer := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    FQuery.Shutdown;
    FQuery := QueryOf(mServer.Session);
    Watch(3);
    Assert.IsFalse(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := FQuery.Candidate.Valid;
      end, 200));
    FQuery.Shutdown;
    Assert.AreNotEqual('', mServer.Sent, 'gefragt');
  finally
    mServer.Free;
  end;
end;

procedure TAtlasLinkedEditingQueryTests.ShutdownDropsPendingAnswer;
begin
  Watch(3);
  Assert.IsTrue(Asked);
  CheckSynchronize(0);
  Assert.IsFalse(FQuery.Candidate.Valid, 'nach dem Beenden verworfen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLinkedEditingQueryTests);

end.
