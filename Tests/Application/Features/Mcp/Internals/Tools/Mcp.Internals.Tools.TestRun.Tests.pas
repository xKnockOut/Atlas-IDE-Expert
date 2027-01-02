unit Mcp.Internals.Tools.TestRun.Tests;

// run_tests und get_last_tests über den eingerichteten MCP-Server an einem kleinen Projekt
// (Atlas.Tests.McpProject): Wahl des Testprojekts (einziges DUnitX-Projekt, Name, Pfad), fehlende Test-EXE,
// unbekannte Plattform, unlesbares Projekt und get_last_tests ohne abgelegte Läufe. Der Testlauf selbst mit einem
// Prozess, der den XML-Bericht schreibt, statt einer echten Test-EXE.

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Process.Contract,
  Atlas.Tests.McpProject,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpTestRunToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne DUnitX-Projekt im Ordner nennt run_tests den Grund.</summary>
    [Test]
    procedure WithoutTestProjectNamesReason;
    /// <summary>Das einzige DUnitX-Projekt wird gewählt; ohne gebaute EXE nennt der Fehler ihren Pfad.</summary>
    [Test]
    procedure PicksOnlyTestProjectAndNeedsExe;
    /// <summary>project als Pfad mit Ordner; unbekannte Plattform, ein Projekt ohne DUnitX und ein unlesbares sind
    /// Fehler.</summary>
    [Test]
    procedure ProjectPathPlatformAndUnreadableProject;
  end;

  /// <summary>Testprogramm, das ACount Zeilen ausgibt und AReport als XML-Bericht schreibt.</summary>
  TFakeTestProgram = class(TInterfacedObject, IProcessRunner)
  private
    FReport: string;
    FCount: Integer;
    FCancelled: TEvent;
    FArguments: string;
  public
    /// <summary>Leerer Bericht: Das Programm schreibt keinen. ACount -1: Es hängt, bis Cancel kommt.</summary>
    constructor Create(const AReport: string; ACount: Integer);
    destructor Destroy; override;
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    procedure Cancel;
    /// <summary>Argumente des Aufrufs, mit Leerzeichen getrennt.</summary>
    property Arguments: string read FArguments;
  end;

  [TestFixture]
  TMcpTestRunProcessTests = class
  private
    FProject: TTestMcpProject;
    FBench: TMcpToolBench;
    FProgram: TFakeTestProgram;
    /// <summary>Hält FProgram am Leben.</summary>
    FProgramRef: IProcessRunner;
    /// <summary>run_tests über einen Server, dessen Testprogramm AProgram ist.</summary>
    procedure Use(AProgram: TFakeTestProgram);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FailedTestIsReported;
    /// <summary>Ohne XML-Bericht (Absturz, falsche Vorlage) nennt die Antwort die letzten Zeilen der Ausgabe.
    /// </summary>
    [Test]
    procedure MissingReportShowsLastLines;
    [Test]
    procedure HangingProgramIsCancelled;
    /// <summary>Bricht der Client die Anfrage ab, endet das Testprogramm sofort statt erst am Zeitlimit.</summary>
    [Test]
    procedure CancelledRequestEndsProgram;
    [Test]
    procedure BuildNeedsRunningIde;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.PendingRequests,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.TestRun;

const
  cTestDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Pruefung.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cTestProgram = 'program Pruefung;'#13#10'uses'#13#10'  DUnitX.TestFramework;'#13#10'begin'#13#10'end.'#13#10;

{ TMcpTestRunToolTests }

procedure TMcpTestRunToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
end;

procedure TMcpTestRunToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpTestRunToolTests.WithoutTestProjectNamesReason;
begin
  FProject.Start;
  Assert.Contains(FProject.Error('run_tests', '{}'), 'DUnitX');
  Assert.IsNotEmpty(FProject.Text('get_last_tests', '{}'), 'ohne abgelegte Läufe ein Hinweis');
end;

procedure TMcpTestRunToolTests.PicksOnlyTestProjectAndNeedsExe;
var
  mText: string;
begin
  FProject.WriteFile('Tests/Pruefung.dproj', cTestDproj);
  FProject.WriteFile('Tests/Pruefung.dpr', cTestProgram);
  FProject.Start;
  mText := FProject.Error('run_tests', '{"timeoutSeconds":5,"tests":["A.B"]}');
  Assert.Contains(mText, 'Pruefung', 'das einzige DUnitX-Projekt');
  Assert.Contains(mText, 'Win32');
  Assert.Contains(FProject.Error('run_tests', '{"project":"Pruefung"}'), 'Pruefung', 'nach Name');
end;

procedure TMcpTestRunToolTests.ProjectPathPlatformAndUnreadableProject;
begin
  FProject.WriteFile('Kaputt.dproj', 'kein XML');
  FProject.WriteFile('Tests/Pruefung.dproj', cTestDproj);
  FProject.WriteFile('Tests/Pruefung.dpr', cTestProgram);
  FProject.Start;
  Assert.Contains(FProject.Error('run_tests', '{"project":"./Lauf.dproj"}'), 'Lauf');
  Assert.Contains(FProject.Error('run_tests', '{"project":"./Tests/Pruefung.dproj","platform":"Win99"}'), 'Win99');
  Assert.Contains(FProject.Error('run_tests', '{"project":"Kaputt.dproj"}'), 'Kaputt');
end;

{ TFakeTestProgram }

constructor TFakeTestProgram.Create(const AReport: string; ACount: Integer);
begin
  inherited Create;
  FReport := AReport;
  FCount := ACount;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TFakeTestProgram.Destroy;
begin
  FCancelled.Free;
  inherited;
end;

function TFakeTestProgram.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
const
  cXmlOption = '--xmlfile:';
var
  mArgument: string;
  mLine: Integer;
begin
  FArguments := string.Join(' ', ARequest.Arguments);
  if FCount < 0 then
  begin
    Assert.AreEqual<TWaitResult>(wrSignaled, FCancelled.WaitFor(20000), 'Zeitlimit bricht ab');
    raise EProcessCancelled.Create('abgebrochen');
  end;
  for mLine := 1 to FCount do
  begin
    AOnLine(Format('Zeile %d', [mLine]));
  end;
  for mArgument in ARequest.Arguments do
  begin
    if mArgument.StartsWith(cXmlOption) and (FReport <> '') then
    begin
      TFile.WriteAllText(mArgument.Substring(Length(cXmlOption)), FReport, TEncoding.UTF8);
    end;
  end;
  Result := 1;
end;

procedure TFakeTestProgram.Cancel;
begin
  FCancelled.SetEvent;
end;

{ TMcpTestRunProcessTests }

procedure TMcpTestRunProcessTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.WriteFile('Tests/Pruefung.dproj', cTestDproj);
  FProject.WriteFile('Tests/Pruefung.dpr', cTestProgram);
  FProject.WriteFile('Tests/Pruefung.exe', '');
end;

procedure TMcpTestRunProcessTests.TearDown;
begin
  FreeAndNil(FBench);
  FProgram := nil;
  FProgramRef := nil;
  FreeAndNil(FProject);
end;

procedure TMcpTestRunProcessTests.Use(AProgram: TFakeTestProgram);
var
  mContext: TMcpToolContext;
  mProgram: IProcessRunner;
begin
  FProgram := AProgram;
  FProgramRef := AProgram;
  mProgram := AProgram;
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  mContext := FBench.NewContext;
  mContext.Root := FProject.Folder;
  mContext.Adapters.NewProcess :=
    function: IProcessRunner
    begin
      Result := mProgram;
    end;
  AddRunTests(mContext);
end;

procedure TMcpTestRunProcessTests.FailedTestIsReported;
const
  cReport = '<?xml version="1.0" encoding="UTF-8"?><test-results name="Pruefung.exe" total="2" errors="0" ' +
    'failures="1" ignored="0"><test-suite type="Fixture" name="TKasseTests"><results>' +
    '<test-case name="Kasse.Tests.TKasseTests.Bucht" executed="True" result="Success" success="True"/>' +
    '<test-case name="Kasse.Tests.TKasseTests.Storniert" executed="True" result="Failure" success="False">' +
    '<failure><message>Expected 30 but got 31</message></failure></test-case></results></test-suite></test-results>';
var
  mText: string;
begin
  Use(TFakeTestProgram.Create(cReport, 1));
  mText := FBench.Text('run_tests', '{"tests":["Kasse.Tests.TKasseTests"]}');
  Assert.Contains(FProgram.Arguments, 'Kasse.Tests.TKasseTests');
  Assert.Contains(mText, '"passed": 1');
  Assert.Contains(mText, '"failed": 1');
  Assert.Contains(mText, 'Storniert');
  Assert.Contains(mText, 'Expected 30 but got 31');
end;

procedure TMcpTestRunProcessTests.MissingReportShowsLastLines;
var
  mText: string;
begin
  Use(TFakeTestProgram.Create('', 45));
  mText := FBench.Text('run_tests', '{}');
  Assert.Contains(mText, '"Zeile 45"');
  Assert.Contains(mText, '"Zeile 6"');
  Assert.IsFalse(mText.Contains('"Zeile 5"'), 'nur die letzten 40 Zeilen');
end;

procedure TMcpTestRunProcessTests.HangingProgramIsCancelled;
begin
  Use(TFakeTestProgram.Create('', -1));
  Assert.Contains(FBench.Error('run_tests', '{"timeoutSeconds":1}'), 'timeoutSeconds');
end;

procedure TMcpTestRunProcessTests.CancelledRequestEndsProgram;
var
  mToken: IJsonRpcCancellationSource;
  mPrevious: Pointer;
begin
  Use(TFakeTestProgram.Create('', -1));
  mToken := TJsonRpcCancellation.Create;
  mToken.Cancel;
  mPrevious := TJsonRpcCurrentRequest.Enter(mToken);
  try
    Assert.WillRaise(
      procedure
      begin
        FBench.Text('run_tests', '{"timeoutSeconds":10}');
      end, EJsonRpcRequestCancelled);
  finally
    TJsonRpcCurrentRequest.Leave(mPrevious);
  end;
end;

procedure TMcpTestRunProcessTests.BuildNeedsRunningIde;
begin
  Use(TFakeTestProgram.Create('', 1));
  Assert.Contains(FBench.Error('run_tests', '{"build":true}'), 'Keine RAD-Studio-IDE');
  Assert.AreEqual('', FProgram.Arguments, 'ohne Bau kein Lauf');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestRunToolTests);
  TDUnitX.RegisterTestFixture(TMcpTestRunProcessTests);

end.
