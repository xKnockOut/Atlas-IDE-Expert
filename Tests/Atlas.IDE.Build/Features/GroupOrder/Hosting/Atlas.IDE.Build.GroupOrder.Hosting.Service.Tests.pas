unit Atlas.IDE.Build.GroupOrder.Hosting.Service.Tests;

// Prüfung der Kompilierreihenfolge (#557) gegen gefälschte Dienste der IDE und einen gefälschten Server: Meldungen,
// Rückfrage, Schreiben.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Build.GroupOrder.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasGroupOrderServiceTests = class
  private
    FMessages: TList<string>;
    FRequests: TList<string>;
    FAnswers: TList<string>;
    FWritten: string;
    FWrittenFile: string;
    FConfirm: Boolean;
    FAsked: Integer;
    FGroup: string;
    FServer: Boolean;
    FOutputDirs: Boolean;
    function Services: TAtlasGroupOrderServices;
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
    /// <summary>Öffnet und baut der Benutzer vor der Antwort eine andere Gruppe, bleibt die Korrektur bei der
    /// Gruppe, die gefragt hat (#4555).</summary>
    [Test]
    procedure FixGoesToTheCheckedGroupAfterASwitch;
    [Test]
    procedure OutputDirsAreRequestedOnlyWhenEnabled;
    [Test]
    procedure SharedDcuFolderIsReportedWithDifference;
    [Test]
    procedure SharedFileIsReported;
    [Test]
    procedure OutputDirsCountAsFindings;
    /// <summary>#4600: Ohne laufenden Server meldet der Befehl das; die Prüfung nach einem Compile schweigt.</summary>
    [Test]
    procedure MissingServerIsReportedOnCommandOnly;
  end;

implementation

uses
  Atlas.IDE.Build.GroupOrder.Providers.View,
  Atlas.IDE.Build.GroupOrder.Hosting.Service;

const
  cGroupFile = 'C:\Work\Grp\Grp.groupproj';
  cOtherGroup = 'C:\Work\Neu\Neu.groupproj';
  cClean = '{"group":"x","members":[],"findings":[],"applied":0}';
  cWrong = '{"findings":[{"kind":"wrongOrder","projectName":"Windows","packageName":"Common",' +
    '"projectInclude":"Windows.dproj","packageInclude":"Common.dproj","cycle":[]}]}';
  cCycle = '{"findings":[{"kind":"cycle","projectName":"A","packageName":"B","cycle":["A","B","A"]}]}';
  cDcu = '{"findings":[],"outputDirs":[{"kind":"sharedDcu","target":"C:\\Work\\Output\\Dcu",' +
    '"a":{"projectName":"Server","config":"Debug","platform":"Win32"},' +
    '"b":{"projectName":"Tests","config":"Debug","platform":"Win32"},' +
    '"differences":[{"kind":"defines","onlyA":[],"onlyB":["TESTING"]}]}]}';
  cFile = '{"findings":[],"outputDirs":[{"kind":"sharedFile","target":"C:\\Bin\\App.exe",' +
    '"a":{"projectName":"App","config":"Debug","platform":"Win32"},' +
    '"b":{"projectName":"App2","config":"Debug","platform":"Win32"},"differences":[]}]}';
  cFixed = '{"findings":[],"applied":1,"fixedText":"<Project>fixed</Project>"}';

procedure TAtlasGroupOrderServiceTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FRequests := TList<string>.Create;
  FAnswers := TList<string>.Create;
  FWritten := '';
  FWrittenFile := '';
  FConfirm := True;
  FAsked := 0;
  FGroup := cGroupFile;
  FServer := True;
  FOutputDirs := False;
end;

procedure TAtlasGroupOrderServiceTests.TearDown;
begin
  FreeAndNil(FAnswers);
  FreeAndNil(FRequests);
  FreeAndNil(FMessages);
  FWritten := '';
  FWrittenFile := '';
  FGroup := '';
end;

function TAtlasGroupOrderServiceTests.Services: TAtlasGroupOrderServices;
var
  mTest: TAtlasGroupOrderServiceTests;
begin
  mTest := Self;
  Result := Default(TAtlasGroupOrderServices);
  Result.Logic := TAtlasGroupOrderReader.Create;
  Result.GroupFile :=
    function: string
    begin
      Result := mTest.FGroup;
    end;
  Result.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := mTest.FServer;
      if Result then
      begin
        mTest.FRequests.Add(AArguments);
        ADone(mTest.FAnswers[mTest.FRequests.Count - 1]);
      end;
    end;
  Result.OutputDirs :=
    function: Boolean
    begin
      Result := mTest.FOutputDirs;
    end;
  Result.WriteText :=
    function(AFileName, AText: string): Boolean
    begin
      mTest.FWritten := AText;
      mTest.FWrittenFile := AFileName;
      Result := AText <> '';
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      mTest.FMessages.Add(AText);
    end;
  Result.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(mTest.FAsked);
      Result := mTest.FConfirm;
    end;
  Result.Defer :=
    procedure(AAction: TProc)
    begin
      AAction();
    end;
end;

function TAtlasGroupOrderServiceTests.Check(AInteractive: Boolean): Integer;
var
  mService: TAtlasGroupOrderService;
  mResult: Integer;
begin
  mResult := -99;
  mService := TAtlasGroupOrderService.Create(Services);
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

procedure TAtlasGroupOrderServiceTests.FixGoesToTheCheckedGroupAfterASwitch;
var
  mServices: TAtlasGroupOrderServices;
  mService: TAtlasGroupOrderService;
  mPending: TList<TProc<string>>;
begin
  mPending := TList<TProc<string>>.Create;
  mServices := Services;
  mServices.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      FRequests.Add(AArguments);
      mPending.Add(ADone);
      Result := True;
    end;
  mService := TAtlasGroupOrderService.Create(mServices);
  try
    mService.Check(True);
    // Vor der Antwort: Die andere Gruppe wird gebaut und dabei geprüft.
    FGroup := cOtherGroup;
    mService.Check(False);
    mPending[0](cWrong);
    mService.Check(False);
    mPending[2](cFixed);
    Assert.IsTrue(Pos('Grp.groupproj', FRequests[2]) > 0, FRequests[2]);
    Assert.AreEqual(cGroupFile, FWrittenFile);
    Assert.IsTrue(Pos('Grp.groupproj', FMessages[1]) > 0, FMessages[1]);
  finally
    mService.Free;
    mPending.Free;
  end;
end;

procedure TAtlasGroupOrderServiceTests.OutputDirsAreRequestedOnlyWhenEnabled;
begin
  FAnswers.Add(cClean);
  Check(False);
  Assert.IsTrue(Pos('outputDirs', FRequests[0]) = 0);
  FRequests.Clear;
  FAnswers.Clear;
  FAnswers.Add(cClean);
  FOutputDirs := True;
  Check(False);
  Assert.IsTrue(Pos('"outputDirs":true', FRequests[0]) > 0);
end;

procedure TAtlasGroupOrderServiceTests.SharedDcuFolderIsReportedWithDifference;
begin
  FAnswers.Add(cDcu);
  FOutputDirs := True;
  Assert.AreEqual(1, Check(False));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('Server', FMessages[0]) > 0);
  Assert.IsTrue(Pos('Tests', FMessages[0]) > 0);
  Assert.IsTrue(Pos('Output\Dcu', FMessages[0]) > 0);
  Assert.IsTrue(Pos('TESTING', FMessages[0]) > 0);
  Assert.IsTrue(Pos('Debug, Win32', FMessages[0]) > 0);
end;

procedure TAtlasGroupOrderServiceTests.SharedFileIsReported;
begin
  FAnswers.Add(cFile);
  FOutputDirs := True;
  Assert.AreEqual(1, Check(False));
  Assert.IsTrue(Pos('App.exe', FMessages[0]) > 0);
end;

procedure TAtlasGroupOrderServiceTests.OutputDirsCountAsFindings;
begin
  // Eine saubere Reihenfolge, aber ein Ausgabefund: Der Befehl meldet kein „in Ordnung“.
  FAnswers.Add(cDcu);
  FOutputDirs := True;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.AreEqual(0, FAsked);
end;

procedure TAtlasGroupOrderServiceTests.MissingServerIsReportedOnCommandOnly;
begin
  FServer := False;
  Check(False);
  Assert.AreEqual(0, Integer(FMessages.Count));
  Check(True);
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('Server', FMessages[0]) + Pos('server', FMessages[0]) > 0, FMessages[0]);
end;

end.
