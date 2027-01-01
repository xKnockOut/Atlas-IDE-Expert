unit Shell.Mcp.Tests;

// MCP-Modus von der Eingabe bis zum Ende: Ein Client meldet sich über einen Transport im Speicher an und schließt die
// Eingabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpShellTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>initialize bekommt eine Antwort mit serverInfo; das Ende der Eingabe beendet den Lauf mit 0.</summary>
    [Test]
    procedure AnswersInitializeAndEndsWithTheInput;
    /// <summary>--restricted: Ein schreibendes Werkzeug steht nicht in tools/list.</summary>
    [Test]
    procedure RestrictedRunHidesWritingTools;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Providers.LineTransport,
  Atlas.Common.JsonRpc.TestSupport,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Core.CommandLine,
  Shell.Composition.StatusPage,
  Shell.Mcp;

const
  cInitialize = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18",' +
    '"capabilities":{},"clientInfo":{"name":"Probe","version":"1"}}}'#10;
  cListTools = '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'#10;

/// <summary>Ein Lauf im Ordner AFolder mit der Eingabe AInput; AOutput ist alles, was der Server schreibt.</summary>
function RunIn(const AFolder, AInput: string; ARestricted: Boolean; out AOutput: string): Integer;
var
  mInput: TStream;
  mOutput: TBytesStream;
  mTransport: IJsonRpcTransport;
  mLogger: ILogger;
  mOptions: TCommandLineOptions;
begin
  mInput := TJsonRpcTestSupport.RawInput(AInput);
  mOutput := TBytesStream.Create;
  try
    mTransport := TJsonRpcLineTransport.Create(mInput, mOutput, False);
    mLogger := TLogger.Create;
    mOptions := Default(TCommandLineOptions);
    mOptions.McpRoot := AFolder;
    mOptions.Restricted := ARestricted;
    Result := TMcpShell.RunOver(mOptions, mTransport, mLogger);
    mTransport := nil;
    AOutput := TEncoding.UTF8.GetString(mOutput.Bytes, 0, Integer(mOutput.Size));
  finally
    mOutput.Free;
    mInput.Free;
  end;
end;

{ TMcpShellTests }

procedure TMcpShellTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMcpShell' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  // Ohne die Dateien des Benutzers: keine globalen Einstellungen, keine Statusdatei, kein Verlauf der Statistik.
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'),
    '{"mcp": {"globalSettings": false, "statistics": false}, "server": {"statusFile": false}}');
end;

procedure TMcpShellTests.TearDown;
begin
  // Der Lauf legt die gemeinsame Statusseite an und nennt der Statusdatei seinen Ordner; im Programm endet beides
  // mit dem Prozess.
  TShellStatusPage.ReleaseShared;
  TServerActivity.Shared.Describe('', '', '');
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TMcpShellTests.AnswersInitializeAndEndsWithTheInput;
var
  mOutput: string;
begin
  Assert.AreEqual(0, RunIn(FFolder, cInitialize, False, mOutput));
  Assert.Contains(mOutput, '"serverInfo"');
end;

procedure TMcpShellTests.RestrictedRunHidesWritingTools;
var
  mOutput: string;
begin
  Assert.AreEqual(0, RunIn(FFolder, cInitialize + cListTools, False, mOutput));
  Assert.Contains(mOutput, '"rename_symbol"');
  Assert.AreEqual(0, RunIn(FFolder, cInitialize + cListTools, True, mOutput));
  Assert.Contains(mOutput, '"find_symbol"');
  Assert.DoesNotContain(mOutput, '"rename_symbol"');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpShellTests);

end.
