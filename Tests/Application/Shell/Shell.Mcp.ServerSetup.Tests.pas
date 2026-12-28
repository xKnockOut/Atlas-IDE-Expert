unit Shell.Mcp.ServerSetup.Tests;

// Einrichtung des MCP-Servers: abgeschaltete Werkzeuge aus mcp.disabledTools und abgeschalteten Funktionen (#227);
// ConfigureServer an einem kleinen Projekt (Atlas.Tests.McpProject): abgeschaltete Werkzeuge, --restricted, batch,
// Nachladen geänderter Dateien vor jedem Aufruf und die Prompts (NewPrompts).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpServerSetupTests = class
  public
    [Test]
    procedure DefaultsDisableNoTool;
    [Test]
    procedure DisabledFeaturesDisableTheirTools;
    /// <summary>mcp.disabledTools aus den globalen Einstellungen schaltet das Werkzeug im eingerichteten Server ab.
    /// </summary>
    [Test]
    procedure ConfiguredServerHonoursDisabledTools;
    /// <summary>measure_test_coverage braucht Tools/Linux/Measure-Coverage.sh im Arbeitsordner: In einem Projekt ohne
    /// das Skript bietet der Server es nicht an.</summary>
    [Test]
    procedure MeasureCoverageNeedsItsScript;
    /// <summary>--restricted lässt lesende Werkzeuge zu und lehnt schreibende ab.</summary>
    [Test]
    procedure RestrictedServerRefusesWritingTools;
    /// <summary>batch ruft mehrere Werkzeuge in einem Aufruf.</summary>
    [Test]
    procedure BatchCallsSeveralTools;
    /// <summary>Vor jedem Aufruf lädt der Server geänderte Projektdateien nach: eine neue Klasse ist sofort im
    /// Index.</summary>
    [Test]
    procedure ChangedFileIsReloadedBeforeToolCall;
    /// <summary>server.statusFile und server.statusPort gelten im MCP-Modus, sobald die Einstellungen geladen sind; das
    /// Laden beginnt erst nach dem Start.</summary>
    [Test]
    procedure StatusSettingsApplyAfterLoading;
    /// <summary>NewPrompts meldet die Prompts am Server an.</summary>
    [Test]
    procedure NewPromptsRegistersPrompts;
  end;

implementation

uses
  Mcp.Settings,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Mcp.Prompts,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Http.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.McpProject,
  Shell.Composition.Platform,
  Shell.Composition.StatusPage,
  Shell.Mcp.Services,
  Shell.Mcp.ServerSetup,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings,
  Atlas.Common.Query.Settings;

{ TMcpServerSetupTests }

procedure TMcpServerSetupTests.DefaultsDisableNoTool;
begin
  Assert.AreEqual(0, Integer(Length(DisabledTools(TServerSettings.Default))));
end;

procedure TMcpServerSetupTests.DisabledFeaturesDisableTheirTools;
var
  mMcp: TMcpSettings;
  mSettings: TServerSettings;
  mArchitecture: TArchitectureSettings;
  mHotspot: THotspotSettings;
  mNavigation: TNavigationSettings;
  mTests: TTestsSettings;
  mQuery: TQuerySettings;
begin
  mSettings := TServerSettings.Default;
  mMcp := TMcpSettings.Defaults;
  mMcp.DisabledTools := TArray<string>.Create('format_code');
  mMcp.StoreIn(mSettings);
  mArchitecture := TArchitectureSettings.From(mSettings);
  mArchitecture.Enabled := False;
  mArchitecture.StoreIn(mSettings);
  mHotspot := THotspotSettings.From(mSettings);
  mHotspot.Enabled := False;
  mHotspot.StoreIn(mSettings);
  mNavigation := TNavigationSettings.From(mSettings);
  mNavigation.SymbolPath := False;
  mNavigation.StoreIn(mSettings);
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := False;
  mTests.StoreIn(mSettings);
  mQuery := TQuerySettings.From(mSettings);
  mQuery.Enabled := False;
  mQuery.StoreIn(mSettings);
  Assert.AreEqual('format_code,get_architecture,get_hotspots,find_path,get_affected_tests,query_code',
    string.Join(',', DisabledTools(mSettings)));
end;

procedure TMcpServerSetupTests.ConfiguredServerHonoursDisabledTools;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start(False, '{"mcp": {"disabledTools": ["get_todos"]}}');
    Assert.Contains(mProject.Error('get_todos', '{}'), 'get_todos');
    Assert.Contains(mProject.Text('find_symbol', '{"name":"TWahl"}'), 'Wahl.pas');
  finally
    mProject.Free;
  end;
end;

procedure TMcpServerSetupTests.MeasureCoverageNeedsItsScript;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    Assert.IsFalse(mProject.Server.ToolAvailable('measure_test_coverage'));
    Assert.IsTrue(mProject.Server.ToolAvailable('get_test_coverage'), 'liest auch einen kopierten Bericht');
  finally
    mProject.Free;
  end;
end;

procedure TMcpServerSetupTests.RestrictedServerRefusesWritingTools;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start(True);
    Assert.Contains(mProject.Error('split_units', '{"apply":true}'), 'split_units');
    Assert.Contains(mProject.Text('find_symbol', '{"name":"TWahl"}'), 'Wahl.pas', 'lesen bleibt erlaubt');
  finally
    mProject.Free;
  end;
end;

procedure TMcpServerSetupTests.BatchCallsSeveralTools;
var
  mProject: TTestMcpProject;
  mText: string;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    mText := mProject.Text('batch', '{"calls":[{"tool":"find_symbol","args":{"name":"TWahl"}},' +
      '{"tool":"find_symbol","args":{"name":"TKiste"}}]}');
    Assert.Contains(mText, 'Wahl.pas');
    Assert.Contains(mText, 'Lager.pas');
  finally
    mProject.Free;
  end;
end;

procedure TMcpServerSetupTests.ChangedFileIsReloadedBeforeToolCall;
var
  mProject: TTestMcpProject;
  mIsError: Boolean;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    Assert.DoesNotContain(mProject.Call('find_symbol', '{"name":"TNeu"}', mIsError), 'Farben.pas', 'vorher fehlt TNeu');
    mProject.WriteFile('Farben.pas', 'unit Farben;'#13#10'interface'#13#10'type'#13#10 +
      '  TFarbe = (fbRot, fbGruen);'#13#10'  TFarbTafel = class'#13#10'  end;'#13#10'  TNeu = class'#13#10 +
      '  end;'#13#10'implementation'#13#10'end.'#13#10);
    // Der Index vergleicht Zeitstempel; im selben Takt wie das Laden geschrieben fiele die Änderung nicht auf.
    TFile.SetLastWriteTime(mProject.PathOf('Farben.pas'), Now + 1 / 24);
    Assert.Contains(mProject.Text('find_symbol', '{"name":"TNeu"}'), 'Farben.pas');
  finally
    mProject.Free;
  end;
end;

/// <summary>Ein freier Port an 127.0.0.1.</summary>
function FreePort: Integer;
var
  mListener: IHttpListener;
begin
  mListener := TShellPlatformAdapters.HttpListeners()(0);
  Result := mListener.Port;
end;

procedure TMcpServerSetupTests.StatusSettingsApplyAfterLoading;
var
  mProject: TTestMcpProject;
  mServices: TMcpServices;
  mPort: Integer;
begin
  mPort := FreePort;
  mProject := TTestMcpProject.Create;
  mServices := TMcpServices.Create(mProject.Folder, TLogger.Create);
  try
    mServices.Group.CacheRoot := mProject.PathOf('Cache');
    FollowStatusSettings(mServices, nil);
    Assert.IsTrue(TServerActivity.Shared.Enabled, 'vor dem Laden gilt die Vorgabe');
    Assert.AreEqual(0, TShellStatusPage.Shared.Port, 'vor dem Laden');
    mServices.Group.Load(Format('{"server": {"statusFile": false, "statusPort": %d}}', [mPort]));
    Assert.IsFalse(TServerActivity.Shared.Enabled, 'statusFile');
    Assert.AreEqual(mPort, TShellStatusPage.Shared.Port, 'statusPort');
    mServices.Group.WaitForIndex(60000);
    mServices.Group.Stop;
  finally
    mServices.Free;
    mProject.Free;
    TShellStatusPage.ReleaseShared;
    TServerActivity.Shared.Enabled := True;
  end;
end;

procedure TMcpServerSetupTests.NewPromptsRegistersPrompts;
var
  mProject: TTestMcpProject;
  mPrompts: TMcpPrompts;
  mListed: TJSONObject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    mPrompts := NewPrompts(mProject.Server, mProject.Services);
    try
      mListed := mProject.Server.ListPrompts;
      try
        Assert.IsTrue(mListed.GetValue<TJSONArray>('prompts').Count > 0, mListed.ToJSON);
      finally
        mListed.Free;
      end;
    finally
      mPrompts.Free;
    end;
  finally
    mProject.Free;
  end;
end;

end.
