unit Atlas.IDE.Build.GroupOrder.Hosting.Service.Tests;

// Prüfung der Kompilierreihenfolge (#557) gegen gefälschte Dienste der IDE und einen gefälschten Server: Meldungen,
// Rückfrage, Schreiben.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasGroupOrderServiceTests = class
  private
    FMessages: TList<string>;
    FRequests: TList<string>;
    FAnswers: TList<string>;
    FWritten: string;
    FConfirm: Boolean;
    FAsked: Integer;
    FGroup: string;
    FServer: Boolean;
    function Check(AInteractive: Boolean): Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CorrectGroupIsSilentWithoutCommand;
    [Test]
    procedure CorrectGroupReportsResultOnCommand;
    [Test]
    procedure WrongOrderIsReportedWithoutAsking;
    [Test]
    procedure CommandOffersDependencyAndWritesGroup;
    [Test]
    procedure DeclinedFixWritesNothing;
    [Test]
    procedure CycleIsReportedWithPath;
    [Test]
    procedure NoGroupReturnsMinusOne;
    [Test]
    procedure NoGroupIsReportedOnCommandOnly;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure MissingServerReturnsMinusOne;
    [Test]
    procedure FailedWriteIsReported;
  end;

implementation

uses
  Atlas.IDE.Build.GroupOrder.Contract,
  Atlas.IDE.Build.GroupOrder.Hosting.Service;

const
  cGroupFile = 'C:\Work\Grp\Grp.groupproj';
  cClean = '{"group":"x","members":[],"findings":[],"applied":0}';
  cWrong = '{"findings":[{"kind":"wrongOrder","projectName":"Windows","packageName":"Common",' +
    '"projectInclude":"Windows.dproj","packageInclude":"Common.dproj","cycle":[]}]}';
  cCycle = '{"findings":[{"kind":"cycle","projectName":"A","packageName":"B","cycle":["A","B","A"]}]}';
  cFixed = '{"findings":[],"applied":1,"fixedText":"<Project>fixed</Project>"}';

procedure TAtlasGroupOrderServiceTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FRequests := TList<string>.Create;
  FAnswers := TList<string>.Create;
  FWritten := '';
  FConfirm := True;
  FAsked := 0;
  FGroup := cGroupFile;
  FServer := True;
end;

procedure TAtlasGroupOrderServiceTests.TearDown;
begin
  FreeAndNil(FAnswers);
  FreeAndNil(FRequests);
  FreeAndNil(FMessages);
  FWritten := '';
  FGroup := '';
end;

function TAtlasGroupOrderServiceTests.Check(AInteractive: Boolean): Integer;
var
  mServices: TAtlasGroupOrderServices;
  mTest: TAtlasGroupOrderServiceTests;
  mService: TAtlasGroupOrderService;
  mResult: Integer;
begin
  mTest := Self;
  mServices := Default(TAtlasGroupOrderServices);
  mServices.GroupFile :=
    function: string
    begin
      Result := mTest.FGroup;
    end;
  mServices.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := mTest.FServer;
      if Result then
      begin
        mTest.FRequests.Add(AArguments);
        ADone(mTest.FAnswers[mTest.FRequests.Count - 1]);
      end;
    end;
  mServices.WriteText :=
    function(AFileName, AText: string): Boolean
    begin
      mTest.FWritten := AText;
      Result := AText <> '';
    end;
  mServices.Message :=
    procedure(AText: string)
    begin
      mTest.FMessages.Add(AText);
    end;
  mServices.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(mTest.FAsked);
      Result := mTest.FConfirm;
    end;
  mServices.Defer :=
    procedure(AAction: TProc)
    begin
      AAction();
    end;
  mResult := -99;
  mService := TAtlasGroupOrderService.Create(mServices);
  try
    mService.Check(AInteractive,
      procedure(ACount: Integer)
      begin
        mResult := ACount;
      end);
  finally
    mService.Free;
  end;
  Result := mResult;
end;

procedure TAtlasGroupOrderServiceTests.CorrectGroupIsSilentWithoutCommand;
begin
  FAnswers.Add(cClean);
  Assert.AreEqual(0, Check(False));
  Assert.AreEqual(0, Integer(FMessages.Count));
end;

procedure TAtlasGroupOrderServiceTests.CorrectGroupReportsResultOnCommand;
begin
  FAnswers.Add(cClean);
  Assert.AreEqual(0, Check(True));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('Grp', FMessages[0]) > 0);
end;

procedure TAtlasGroupOrderServiceTests.WrongOrderIsReportedWithoutAsking;
begin
  FAnswers.Add(cWrong);
  Assert.AreEqual(1, Check(False));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('Windows', FMessages[0]) > 0);
  Assert.IsTrue(Pos('Common', FMessages[0]) > 0);
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual('', FWritten);
end;

procedure TAtlasGroupOrderServiceTests.CommandOffersDependencyAndWritesGroup;
begin
  FAnswers.Add(cWrong);
  FAnswers.Add(cFixed);
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(2, Integer(FRequests.Count));
  Assert.IsTrue(Pos('"apply"', FRequests[0]) = 0);
  Assert.IsTrue(Pos('"project":"Windows.dproj","dependency":"Common.dproj"', FRequests[1]) > 0);
  Assert.AreEqual('<Project>fixed</Project>', FWritten);
  Assert.AreEqual(2, Integer(FMessages.Count));
end;

procedure TAtlasGroupOrderServiceTests.DeclinedFixWritesNothing;
begin
  FAnswers.Add(cWrong);
  FConfirm := False;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(1, Integer(FRequests.Count));
  Assert.AreEqual('', FWritten);
end;

procedure TAtlasGroupOrderServiceTests.CycleIsReportedWithPath;
begin
  FAnswers.Add(cCycle);
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('A → B → A', FMessages[0]) > 0);
end;

procedure TAtlasGroupOrderServiceTests.NoGroupReturnsMinusOne;
begin
  FGroup := '';
  Assert.AreEqual(-1, Check(False));
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasGroupOrderServiceTests.NoGroupIsReportedOnCommandOnly;
begin
  FGroup := '';
  Check(False);
  Assert.AreEqual(0, Integer(FMessages.Count));
  Check(True);
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasGroupOrderServiceTests.UnreadableAnswerIsReported;
begin
  FAnswers.Add('kein JSON');
  Assert.AreEqual(-1, Check(False));
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasGroupOrderServiceTests.MissingServerReturnsMinusOne;
begin
  FServer := False;
  Assert.AreEqual(-1, Check(True));
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasGroupOrderServiceTests.FailedWriteIsReported;
begin
  FAnswers.Add(cWrong);
  FAnswers.Add('{"findings":[],"applied":0}');
  Check(True);
  Assert.AreEqual('', FWritten);
  Assert.AreEqual(2, Integer(FMessages.Count));
end;

end.
