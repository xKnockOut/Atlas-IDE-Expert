unit Atlas.IDE.Build.DcuCheck.Hosting.Service.Tests;

// Prüfung auf veraltete und fremde .dcu (#552) gegen gefälschte Dienste der IDE und einen gefälschten Server:
// Meldungen, Rückfrage, Papierkorb, Neubau, Auslöser nach Compilerfehlern.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DcuCheck.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDcuCheckServiceTests = class
  private
    FMessages: TList<string>;
    FRequests: TList<string>;
    FRecycled: TList<string>;
    FAnswer: string;
    FConfirm: Boolean;
    FAsked: Integer;
    FProject: string;
    FServer: Boolean;
    FRecycleWorks: Boolean;
    FRebuilt: Integer;
    FRebuildWorks: Boolean;
    FEnabled: Boolean;
    procedure FakeProject(var AServices: TAtlasDcuServices);
    procedure FakeActions(var AServices: TAtlasDcuServices);
    procedure FakeDialogs(var AServices: TAtlasDcuServices);
    function Services: TAtlasDcuServices;
    function Check(AInteractive: Boolean): Integer;
    procedure Finish(const AMessages: TArray<TAtlasCompilerMessage>; ASucceeded, ABackground: Boolean);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CleanProjectIsSilentAfterACompile;
    [Test]
    procedure CleanProjectReportsOnCommand;
    [Test]
    procedure UncheckedHeaderIsSaidOnCommand;
    [Test]
    procedure DuplicateIsReportedWithFilesAndDates;
    [Test]
    procedure StaleIsReportedWithSourceAndDates;
    [Test]
    procedure ForeignIsReportedWithBothHeaders;
    [Test]
    procedure AutomaticCheckOnlyReportsAndHints;
    [Test]
    procedure CommandAsksThenRecyclesAndRebuilds;
    [Test]
    procedure DeclinedRecyclesNothing;
    [Test]
    procedure InstallFilesAreNeverOffered;
    [Test]
    procedure FileOfSeveralFindingsIsOfferedOnce;
    [Test]
    procedure FailedRecycleIsReportedAndSkipsTheRebuild;
    [Test]
    procedure FailedRebuildIsReported;
    [Test]
    procedure NoProjectReturnsMinusOne;
    [Test]
    procedure NoProjectIsReportedOnCommandOnly;
    [Test]
    procedure MissingServerReturnsMinusOne;
    [Test]
    procedure UnreadableAnswerIsReported;
    [Test]
    procedure ArgumentsCarryTheFoldersOfTheProject;
    [Test]
    procedure TriggerFindsF2051F2063AndF2084;
    [Test]
    procedure TriggerIgnoresOtherMessages;
    [Test]
    procedure UnitOfMessageReadsBothLanguages;
    [Test]
    procedure FailedCompileWithF2051ChecksTheNamedUnit;
    [Test]
    procedure SuccessfulCompileChecksNothing;
    [Test]
    procedure BackgroundCheckChecksNothing;
    [Test]
    procedure DisabledSettingChecksNothing;
  end;

implementation

uses
  Atlas.IDE.Build.DcuCheck.Hosting.Service;

const
  cProject = 'C:\Work\App\App.dproj';
  cClean = '{"folders":4,"files":120,"foreignChecked":true,"findings":[]}';
  cCleanNoHeader = '{"folders":4,"files":120,"foreignChecked":false,"findings":[]}';
  cDuplicate = '{"folders":3,"files":9,"foreignChecked":true,"findings":[{"kind":"duplicate","unit":"Foo","files":[' +
    '{"file":"C:\\Libs\\A\\Foo.dcu","name":"Foo.dcu","date":"2026-01-02 03:04:05","role":"search",' +
    '"removable":true},{"file":"C:\\Libs\\B\\Foo.dcu","name":"Foo.dcu","date":"2026-05-06 07:08:09",' +
    '"role":"search","removable":false}]}]}';
  cStale = '{"findings":[{"kind":"stale","unit":"Bar","files":[{"file":"C:\\Libs\\A\\Bar.dcu","name":"Bar.dcu",' +
    '"date":"2026-01-02 03:04:05","role":"library","removable":true}],"source":"C:\\Libs\\A\\Bar.pas",' +
    '"sourceDate":"2026-09-09 09:09:09"}]}';
  cForeign = '{"findings":[{"kind":"foreign","unit":"Baz","files":[{"file":"C:\\Out\\Baz.dcu","name":"Baz.dcu",' +
    '"date":"2026-01-02 03:04:05","role":"output","removable":true}],"header":"4F4C4430","reference":"4E455731"}]}';
  cInstall = '{"findings":[{"kind":"duplicate","unit":"System.Foo","files":[' +
    '{"file":"C:\\Delphi\\lib\\System.Foo.dcu","name":"System.Foo.dcu","date":"2026-01-02 03:04:05",' +
    '"role":"install","removable":true},' +
    '{"file":"C:\\Libs\\A\\System.Foo.dcu","name":"System.Foo.dcu","date":"2026-01-02 03:04:05","role":"search",' +
    '"removable":true}]}]}';
  cTwoFindings = '{"findings":[{"kind":"duplicate","unit":"Foo","files":[{"file":"C:\\Libs\\A\\Foo.dcu",' +
    '"name":"Foo.dcu","date":"d","role":"search","removable":true},{"file":"C:\\Libs\\B\\Foo.dcu","name":"Foo.dcu",' +
    '"date":"d","role":"search","removable":false}]},{"kind":"stale","unit":"Foo","files":[' +
    '{"file":"C:\\Libs\\A\\Foo.dcu","name":"Foo.dcu","date":"d","role":"search","removable":true}],' +
    '"source":"C:\\Libs\\A\\Foo.pas","sourceDate":"d2"}]}';

procedure TAtlasDcuCheckServiceTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FRequests := TList<string>.Create;
  FRecycled := TList<string>.Create;
  FAnswer := cClean;
  FConfirm := True;
  FAsked := 0;
  FProject := cProject;
  FServer := True;
  FRecycleWorks := True;
  FRebuilt := 0;
  FRebuildWorks := True;
  FEnabled := True;
end;

procedure TAtlasDcuCheckServiceTests.TearDown;
begin
  FreeAndNil(FRecycled);
  FreeAndNil(FRequests);
  FreeAndNil(FMessages);
  FAnswer := '';
  FProject := '';
end;

procedure TAtlasDcuCheckServiceTests.FakeProject(var AServices: TAtlasDcuServices);
var
  mTest: TAtlasDcuCheckServiceTests;
begin
  mTest := Self;
  AServices.Context :=
    function(AProjectFile: string): TAtlasDcuContext
    begin
      Result := Default(TAtlasDcuContext);
      Result.Project := mTest.FProject;
      if (AProjectFile <> '') and (mTest.FProject <> '') then
      begin
        Result.Project := AProjectFile;
      end;
      Result.Configuration := 'Debug';
      Result.Platform := 'Win32';
      Result.OutputFolder := 'C:\Work\App\Win32\Debug';
      Result.SearchFolders := ['C:\Libs\A', 'C:\Libs\B'];
      Result.LibraryFolders := ['C:\Delphi\lib'];
      Result.InstallFolder := 'C:\Delphi';
    end;
  AServices.Enabled :=
    function: Boolean
    begin
      Result := mTest.FEnabled;
    end;
  AServices.Run :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := mTest.FServer;
      if Result then
      begin
        mTest.FRequests.Add(AArguments);
        ADone(mTest.FAnswer);
      end;
    end;
end;

procedure TAtlasDcuCheckServiceTests.FakeActions(var AServices: TAtlasDcuServices);
var
  mTest: TAtlasDcuCheckServiceTests;
begin
  mTest := Self;
  AServices.Recycle :=
    function(AFile: string): Boolean
    begin
      Result := mTest.FRecycleWorks;
      if Result then
      begin
        mTest.FRecycled.Add(AFile);
      end;
    end;
  AServices.Rebuild :=
    function(const AContext: TAtlasDcuContext; out AReason: string): Boolean
    begin
      Inc(mTest.FRebuilt);
      AReason := 'busy';
      Result := mTest.FRebuildWorks;
    end;
end;

procedure TAtlasDcuCheckServiceTests.FakeDialogs(var AServices: TAtlasDcuServices);
var
  mTest: TAtlasDcuCheckServiceTests;
begin
  mTest := Self;
  AServices.Message :=
    procedure(AText: string)
    begin
      mTest.FMessages.Add(AText);
    end;
  AServices.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(mTest.FAsked);
      Result := mTest.FConfirm;
    end;
  AServices.Defer :=
    procedure(AAction: TProc)
    begin
      AAction();
    end;
end;

function TAtlasDcuCheckServiceTests.Services: TAtlasDcuServices;
begin
  Result := Default(TAtlasDcuServices);
  FakeProject(Result);
  FakeActions(Result);
  FakeDialogs(Result);
end;

function TAtlasDcuCheckServiceTests.Check(AInteractive: Boolean): Integer;
var
  mService: TAtlasDcuCheckService;
  mResult: Integer;
begin
  mResult := -99;
  mService := TAtlasDcuCheckService.Create(Services);
  try
    mService.Check(AInteractive, '', nil,
      procedure(ACount: Integer)
      begin
        mResult := ACount;
      end);
  finally
    mService.Free;
  end;
  Result := mResult;
end;

procedure TAtlasDcuCheckServiceTests.Finish(const AMessages: TArray<TAtlasCompilerMessage>; ASucceeded,
  ABackground: Boolean);
var
  mService: TAtlasDcuCheckService;
  mProject: TAtlasCompileProject;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := cProject;
  mProject.Background := ABackground;
  mService := TAtlasDcuCheckService.Create(Services);
  try
    mService.CompileFinished(AMessages, mProject, ASucceeded);
  finally
    mService.Free;
  end;
end;

function Msg(const ACode, AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Code := ACode;
  Result.Text := AText;
end;

procedure TAtlasDcuCheckServiceTests.CleanProjectIsSilentAfterACompile;
begin
  Assert.AreEqual(0, Check(False));
  Assert.AreEqual(0, Integer(FMessages.Count));
end;

procedure TAtlasDcuCheckServiceTests.CleanProjectReportsOnCommand;
begin
  Assert.AreEqual(0, Check(True));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('App.dproj', FMessages[0]) > 0);
  Assert.IsTrue(Pos('120', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.UncheckedHeaderIsSaidOnCommand;
begin
  FAnswer := cCleanNoHeader;
  Assert.AreEqual(0, Check(True));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('Kopf', FMessages[0]) + Pos('header', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.DuplicateIsReportedWithFilesAndDates;
begin
  FAnswer := cDuplicate;
  Assert.AreEqual(1, Check(False));
  Assert.IsTrue(Pos('Foo', FMessages[0]) > 0);
  Assert.IsTrue(Pos('C:\Libs\A\Foo.dcu', FMessages[0]) > 0);
  Assert.IsTrue(Pos('C:\Libs\B\Foo.dcu', FMessages[0]) > 0);
  Assert.IsTrue(Pos('2026-01-02 03:04:05', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.StaleIsReportedWithSourceAndDates;
begin
  FAnswer := cStale;
  Assert.AreEqual(1, Check(False));
  Assert.IsTrue(Pos('Bar.pas', FMessages[0]) > 0);
  Assert.IsTrue(Pos('2026-09-09 09:09:09', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.ForeignIsReportedWithBothHeaders;
begin
  FAnswer := cForeign;
  Assert.AreEqual(1, Check(False));
  Assert.IsTrue(Pos('4F4C4430', FMessages[0]) > 0);
  Assert.IsTrue(Pos('4E455731', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.AutomaticCheckOnlyReportsAndHints;
begin
  FAnswer := cDuplicate;
  Assert.AreEqual(1, Check(False));
  Assert.AreEqual(2, Integer(FMessages.Count), 'Befund und Hinweis auf den Befehl');
  Assert.AreEqual(0, FAsked);
  Assert.AreEqual(0, Integer(FRecycled.Count));
  Assert.AreEqual(0, FRebuilt);
end;

procedure TAtlasDcuCheckServiceTests.CommandAsksThenRecyclesAndRebuilds;
begin
  FAnswer := cDuplicate;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(1, Integer(FRecycled.Count));
  Assert.AreEqual('C:\Libs\A\Foo.dcu', FRecycled[0]);
  Assert.AreEqual(1, FRebuilt);
end;

procedure TAtlasDcuCheckServiceTests.DeclinedRecyclesNothing;
begin
  FAnswer := cDuplicate;
  FConfirm := False;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(0, Integer(FRecycled.Count));
  Assert.AreEqual(0, FRebuilt);
end;

procedure TAtlasDcuCheckServiceTests.InstallFilesAreNeverOffered;
begin
  FAnswer := cInstall;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, Integer(FRecycled.Count));
  Assert.AreEqual('C:\Libs\A\System.Foo.dcu', FRecycled[0], 'nur die Kopie außerhalb des Installationsordners');
end;

procedure TAtlasDcuCheckServiceTests.FileOfSeveralFindingsIsOfferedOnce;
begin
  FAnswer := cTwoFindings;
  Assert.AreEqual(2, Check(True));
  Assert.AreEqual(1, Integer(FRecycled.Count));
  Assert.AreEqual(1, FAsked, 'eine Frage für alle Dateien');
end;

procedure TAtlasDcuCheckServiceTests.FailedRecycleIsReportedAndSkipsTheRebuild;
begin
  FAnswer := cDuplicate;
  FRecycleWorks := False;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(0, FRebuilt, 'ohne verschobene Datei kein Neubau');
  Assert.IsTrue(Pos('Foo.dcu', FMessages[FMessages.Count - 1]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.FailedRebuildIsReported;
begin
  FAnswer := cDuplicate;
  FRebuildWorks := False;
  Assert.AreEqual(1, Check(True));
  Assert.AreEqual(1, FRebuilt);
  Assert.IsTrue(Pos('busy', FMessages[FMessages.Count - 1]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.NoProjectReturnsMinusOne;
begin
  FProject := '';
  Assert.AreEqual(-1, Check(False));
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasDcuCheckServiceTests.NoProjectIsReportedOnCommandOnly;
begin
  FProject := '';
  Check(False);
  Assert.AreEqual(0, Integer(FMessages.Count));
  Check(True);
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasDcuCheckServiceTests.MissingServerReturnsMinusOne;
begin
  FServer := False;
  Assert.AreEqual(-1, Check(True));
  Assert.AreEqual(0, Integer(FMessages.Count));
end;

procedure TAtlasDcuCheckServiceTests.UnreadableAnswerIsReported;
begin
  FAnswer := 'kein Json';
  Assert.AreEqual(-1, Check(False));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.IsTrue(Pos('App.dproj', FMessages[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.ArgumentsCarryTheFoldersOfTheProject;
begin
  Check(False);
  Assert.AreEqual(1, Integer(FRequests.Count));
  Assert.IsTrue(Pos('"outputFolder":"C:\\Work\\App\\Win32\\Debug"', FRequests[0]) > 0);
  Assert.IsTrue(Pos('"searchPaths":["C:\\Libs\\A", "C:\\Libs\\B"]', FRequests[0]) > 0);
  Assert.IsTrue(Pos('"installFolder":"C:\\Delphi"', FRequests[0]) > 0);
  Assert.IsTrue(Pos('"units":[]', FRequests[0]) > 0);
end;

procedure TAtlasDcuCheckServiceTests.TriggerFindsF2051F2063AndF2084;
var
  mUnits: TArray<string>;
begin
  Assert.IsTrue(TAtlasDcuCheckService.Trigger([Msg('F2051', 'Unit Vcl.Forms was compiled with a different version ' +
    'of System.Classes.TComponent'), Msg('F2051', 'Unit Vcl.Forms was compiled with a different version of X'),
    Msg('F2063', 'Could not compile used unit ''Data.DB''')], mUnits));
  Assert.AreEqual(2, Integer(Length(mUnits)), 'ohne Doppelte');
  Assert.AreEqual('Vcl.Forms', mUnits[0]);
  Assert.AreEqual('Data.DB', mUnits[1]);
  Assert.IsTrue(TAtlasDcuCheckService.Trigger([Msg('F2084', 'Internal Error: AV004')], mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits)), 'F2084 nennt keine Unit: das ganze Projekt');
end;

procedure TAtlasDcuCheckServiceTests.TriggerIgnoresOtherMessages;
var
  mUnits: TArray<string>;
begin
  Assert.IsFalse(TAtlasDcuCheckService.Trigger([Msg('E2003', 'Undeclared identifier'), Msg('W1000', 'x')], mUnits));
  Assert.IsFalse(TAtlasDcuCheckService.Trigger(nil, mUnits));
end;

procedure TAtlasDcuCheckServiceTests.UnitOfMessageReadsBothLanguages;
begin
  Assert.AreEqual('Foo', TAtlasDcuCheckService.UnitOfMessage('F2051',
    'Unit Foo wurde mit einer anderen Version von Bar kompiliert'));
  Assert.AreEqual('Data.DB', TAtlasDcuCheckService.UnitOfMessage('F2063',
    'Verwendete Unit ''Data.DB'' kann nicht kompiliert werden'));
  Assert.AreEqual('', TAtlasDcuCheckService.UnitOfMessage('F2051', 'ohne Namen'));
  Assert.AreEqual('', TAtlasDcuCheckService.UnitOfMessage('F2063', 'ohne Anführungszeichen'));
  Assert.AreEqual('', TAtlasDcuCheckService.UnitOfMessage('E2003', 'Unit Foo'));
end;

procedure TAtlasDcuCheckServiceTests.FailedCompileWithF2051ChecksTheNamedUnit;
begin
  FAnswer := cDuplicate;
  Finish([Msg('F2051', 'Unit Foo was compiled with a different version of Bar')], False, False);
  Assert.AreEqual(1, Integer(FRequests.Count));
  Assert.IsTrue(Pos('"units":["Foo"]', FRequests[0]) > 0);
  Assert.AreEqual(0, FAsked, 'nach einem Compilerfehler keine Rückfrage');
end;

procedure TAtlasDcuCheckServiceTests.SuccessfulCompileChecksNothing;
begin
  Finish([Msg('F2051', 'Unit Foo was compiled with a different version of Bar')], True, False);
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasDcuCheckServiceTests.BackgroundCheckChecksNothing;
begin
  Finish([Msg('F2051', 'Unit Foo was compiled with a different version of Bar')], False, True);
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

procedure TAtlasDcuCheckServiceTests.DisabledSettingChecksNothing;
begin
  FEnabled := False;
  Finish([Msg('F2051', 'Unit Foo was compiled with a different version of Bar')], False, False);
  Assert.AreEqual(0, Integer(FRequests.Count));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDcuCheckServiceTests);

end.
