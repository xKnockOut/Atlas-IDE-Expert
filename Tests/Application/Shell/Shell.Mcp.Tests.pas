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
    {$IFDEF MSWINDOWS}
    /// <summary>APPDATA vor dem Test; Setup lenkt es auf FFolder um, damit die settings.json des Tests gilt.</summary>
    FAppData: string;
    {$ENDIF}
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
    /// <summary>mcp.statistics: false aus der settings.json gilt, obwohl die Einstellungen erst im Hintergrund geladen
    /// werden: keine Statistik im Log (#4339). Unter Linux lässt sich APPDATA im Lauf nicht umlenken; dort gilt die
    /// Vorgabe, und die Statistik steht im Log.</summary>
    [Test]
    procedure StatisticsSettingCounts;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Providers.LineTransport,
  Atlas.Common.JsonRpc.TestSupport,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  {$IFDEF MSWINDOWS}
  Atlas.Text.AppData,
  {$ENDIF}
  Core.CommandLine,
  Shell.Composition.StatusPage,
  Shell.Mcp;

const
  cInitialize = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18",' +
    '"capabilities":{},"clientInfo":{"name":"Probe","version":"1"}}}'#10;
  cListTools = '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'#10;

type
  /// <summary>Sammelt die Logzeilen.</summary>
  TLogLines = class(TInterfacedObject, ILogSink)
  public
    /// <summary>Alle Einträge, je Zeile einer.</summary>
    Text: string;
    /// <inheritdoc/>
    procedure Write(const AEntry: TLogEntry);
  end;

procedure TLogLines.Write(const AEntry: TLogEntry);
begin
  Text := Text + AEntry.ToText + sLineBreak;
end;

/// <summary>Ein Lauf im Ordner AFolder mit der Eingabe AInput und dem Log ALogger; AOutput ist alles, was der Server
/// schreibt.</summary>
function RunLogged(const AFolder, AInput: string; ARestricted: Boolean; const ALogger: ILogger; out AOutput: string):
  Integer;
var
  mInput: TStream;
  mOutput: TBytesStream;
  mTransport: IJsonRpcTransport;
  mOptions: TCommandLineOptions;
begin
  mInput := TJsonRpcTestSupport.RawInput(AInput);
  mOutput := TBytesStream.Create;
  try
    mTransport := TJsonRpcLineTransport.Create(mInput, mOutput, False);
    mOptions := Default(TCommandLineOptions);
    mOptions.McpRoot := AFolder;
    mOptions.Restricted := ARestricted;
    Result := TMcpShell.RunOver(mOptions, mTransport, ALogger);
    mTransport := nil;
    AOutput := TEncoding.UTF8.GetString(mOutput.Bytes, 0, Integer(mOutput.Size));
  finally
    mOutput.Free;
    mInput.Free;
  end;
end;

/// <summary>Wie RunLogged mit einem Log, das niemand liest.</summary>
function RunIn(const AFolder, AInput: string; ARestricted: Boolean; out AOutput: string): Integer;
var
  mLogger: ILogger;
begin
  mLogger := TLogger.Create;
  Result := RunLogged(AFolder, AInput, ARestricted, mLogger, AOutput);
end;

{ TMcpShellTests }

procedure TMcpShellTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMcpShell' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  {$IFDEF MSWINDOWS}
  // Eigene settings.json statt der des Benutzers: keine Statusdatei, kein Verlauf der Statistik. Beide Schlüssel sind
  // global und gälten in atlas.json nicht.
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Atlas'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Atlas\settings.json'),
    '{"mcp": {"statistics": false}, "server": {"statusFile": false}}');
  FAppData := TAppData.Roaming;
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
  {$ELSE}
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"mcp": {"globalSettings": false}}');
  {$ENDIF}
end;

procedure TMcpShellTests.TearDown;
begin
  {$IFDEF MSWINDOWS}
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  FAppData := '';
  {$ENDIF}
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

procedure TMcpShellTests.StatisticsSettingCounts;
const
  cCounted = {$IFDEF MSWINDOWS}False{$ELSE}True{$ENDIF};
var
  mLogger: TLogger;
  mKeepLogger: ILogger;
  mLines: TLogLines;
  mKeepLines: ILogSink;
  mOutput: string;
begin
  mLogger := TLogger.Create;
  mKeepLogger := mLogger;
  mLines := TLogLines.Create;
  mKeepLines := mLines;
  mLogger.AddSink(mKeepLines, TLogLevel.Debug);
  Assert.AreEqual(0, RunLogged(FFolder, cInitialize, False, mKeepLogger, mOutput));
  Assert.Contains(mLines.Text, 'MCP-Modus');
  Assert.IsTrue((mLines.Text.Contains(': 0 Aufrufe') or mLines.Text.Contains(': 0 calls')) = cCounted, mLines.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpShellTests);

end.
