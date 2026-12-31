unit Mcp.Internals.Tools.Change.Tests;

// get_affected_tests (#1353) mit units (#4053): Das Werkzeug reicht Units, Tiefe und Format an den Host weiter;
// units und base zusammen sind ein Fehler. suggest_commit_message (#2587): Titel und Arbeitsordner erreichen den
// Host, sein Fehler wird zum Fehler des Werkzeugs; split (#2589) erreicht den Host, ohne ist es aus. get_hotspots
// (#1354) über den echten Dienst mit einer Versionsverwaltung im Speicher: Formate, Grenzen und Gründe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Hotspots.Service.Tests,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsChangeTests = class
  public
    [Test]
    procedure UnitsReachTheHost;
    [Test]
    procedure UnitsAndBaseExcludeEachOther;
    [Test]
    procedure CommitTitleReachesTheHost;
    [Test]
    procedure CommitMessageErrorIsToolError;
    [Test]
    procedure SplitReachesTheHost;
  end;

  [TestFixture]
  TMcpHotspotsToolTests = class
  private
    FBench: TMcpToolBench;
    FService: THotspotService;
    FHistory: THotspotFakeVcs;
    /// <summary>Hält FHistory am Leben.</summary>
    FHistoryRef: IHotspotVcs;
    /// <summary>Server mit den Einstellungen ASettings; ohne AWithHistory gibt es keine Arbeitskopie.</summary>
    procedure Prepare(const ASettings: TServerSettings; AWithHistory: Boolean);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsInEveryFormat;
    [Test]
    procedure LimitShortensList;
    [Test]
    procedure BadArgumentsNameAllowedValues;
    /// <summary>Ohne Versionsverwaltung ist die Antwort ein Hinweis mit dem Grund, kein Fehler.</summary>
    [Test]
    procedure WithoutHistoryExplainsWhy;
    [Test]
    procedure ScopeProjectSkipsOtherProjects;
    [Test]
    procedure FailuresAreToolErrors;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.History.Contract,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Text.Json,
  Mcp.Internals.Server,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.CommitMessage,
  Mcp.Contract.Vcs,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.Change,
  Atlas.Common.Architecture.Settings,
  Atlas.Common.Hotspots.Settings;

type
  /// <summary>Merkt sich die letzte Anfrage.</summary>
  TFakeAffectedTests = class(TInterfacedObject, IMcpAffectedTests)
  private
    FLast: ^TMcpAffectedQuery;
  public
    constructor Create(ALast: Pointer);
    function Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
  end;

constructor TFakeAffectedTests.Create(ALast: Pointer);
begin
  inherited Create;
  FLast := ALast;
end;

function TFakeAffectedTests.Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
begin
  FLast^ := AQuery;
  AText := 'Bericht';
  AError := '';
  Result := True;
end;

type
  /// <summary>Merkt sich die letzte Anfrage; mit leerem Titel ein Fehler.</summary>
  TFakeCommitMessage = class(TInterfacedObject, IMcpCommitMessage)
  private
    FLast: ^TMcpCommitMessageQuery;
  public
    constructor Create(ALast: Pointer);
    function Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
  end;

constructor TFakeCommitMessage.Create(ALast: Pointer);
begin
  inherited Create;
  FLast := ALast;
end;

function TFakeCommitMessage.Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
begin
  FLast^ := AQuery;
  Result := AQuery.Title <> '';
  AText := '';
  AError := 'kein Repository';
  if Result then
  begin
    AText := 'Vorschlag';
    AError := '';
  end;
end;

/// <summary>Antwort von AName mit den Argumenten AArguments (JSON) als Text; AContext bringt die Adapter.</summary>
function CallTool(var AContext: TMcpToolContext; const AName, AArguments: string): string;
var
  mServer: TMcpServer;
  mParams, mCalled: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    AContext.Server := mServer;
    AContext.Root := 'C:\Projekt';
    RegisterAffectedTestsTool(AContext);
    RegisterCommitMessageTool(AContext);
    mParams := TJSONObject.Create;
    try
      mParams.AddPair('name', AName);
      mParams.AddPair('arguments', TJsonRead.ParseObject(AArguments));
      mCalled := mServer.CallTool(mParams);
      try
        Result := mCalled.ToJSON;
      finally
        mCalled.Free;
      end;
    finally
      mParams.Free;
    end;
  finally
    mServer.Free;
  end;
end;

/// <summary>Antwort von get_affected_tests mit den Argumenten AArguments (JSON) als Text.</summary>
function Call(const AArguments: string; out AQuery: TMcpAffectedQuery): string;
var
  mContext: TMcpToolContext;
begin
  AQuery := Default(TMcpAffectedQuery);
  mContext := Default(TMcpToolContext);
  mContext.Adapters.AffectedTests := TFakeAffectedTests.Create(@AQuery);
  Result := CallTool(mContext, 'get_affected_tests', AArguments);
end;

/// <summary>Antwort von suggest_commit_message mit den Argumenten AArguments (JSON) als Text.</summary>
function CallCommit(const AArguments: string; out AQuery: TMcpCommitMessageQuery): string;
var
  mContext: TMcpToolContext;
begin
  AQuery := Default(TMcpCommitMessageQuery);
  mContext := Default(TMcpToolContext);
  mContext.Adapters.CommitMessage := TFakeCommitMessage.Create(@AQuery);
  Result := CallTool(mContext, 'suggest_commit_message', AArguments);
end;

type
  /// <summary>Versionsverwaltung mit dem Verlauf AHistory; nil: keine Arbeitskopie.</summary>
  TFakeVcs = class(TInterfacedObject, IMcpVcs)
  private
    FHistory: IHotspotVcs;
  public
    constructor Create(const AHistory: IHotspotVcs);
    function Changes(const ARoot, ABase: string; const ASettings: TServerSettings; AWithLines: Boolean;
      out AChanges: IMcpVcsChanges; out AError: string): Boolean;
    function Hotspots(const AFolder: string; const ASettings: TServerSettings; out AVcs: IHotspotVcs;
      out AError: string): Boolean;
    function SymbolHistory(const AFolder: string; const ASettings: TServerSettings; out AVcs: ISymbolHistoryVcs;
      out AError: string): Boolean;
  end;

constructor TFakeVcs.Create(const AHistory: IHotspotVcs);
begin
  inherited Create;
  FHistory := AHistory;
end;

function TFakeVcs.Changes(const ARoot, ABase: string; const ASettings: TServerSettings; AWithLines: Boolean;
  out AChanges: IMcpVcsChanges; out AError: string): Boolean;
begin
  AChanges := nil;
  AError := 'nicht gebraucht';
  Result := False;
end;

function TFakeVcs.Hotspots(const AFolder: string; const ASettings: TServerSettings; out AVcs: IHotspotVcs;
  out AError: string): Boolean;
begin
  AVcs := FHistory;
  AError := '';
  Result := FHistory <> nil;
  if not Result then
  begin
    AError := 'keine Arbeitskopie';
  end;
end;

function TFakeVcs.SymbolHistory(const AFolder: string; const ASettings: TServerSettings;
  out AVcs: ISymbolHistoryVcs; out AError: string): Boolean;
begin
  AVcs := nil;
  AError := 'nicht gebraucht';
  Result := False;
end;

{ TMcpHotspotsToolTests }

procedure TMcpHotspotsToolTests.Prepare(const ASettings: TServerSettings; AWithHistory: Boolean);
var
  mContext: TMcpToolContext;
  mIndex: ISymbolIndex;
begin
  TearDown;
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UsesUnit('Kern', nil, nil));
  mIndex.AddUnit(UsesUnit('Klein', nil, nil));
  FService := THotspotService.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := HotspotUnitText('Kern', 8);
      Result := True;
    end);
  FHistory := THotspotFakeVcs.Create(THotspotVcsKind.Git, 'C:\Projekt');
  FHistoryRef := FHistory;
  FHistory.AddCommit('c2', 'anna', Now - 1, ['Kern.pas']);
  FHistory.AddCommit('c1', 'anna', Now - 2, ['Kern.pas', 'Klein.pas']);
  FBench := TMcpToolBench.Create(ASettings);
  FBench.Workspace.Files := [UsesUnit('Kern', nil, nil).FileName, UsesUnit('Klein', nil, nil).FileName];
  mContext := FBench.NewContext;
  mContext.Root := 'C:\Projekt';
  mContext.Hotspots := FService;
  if AWithHistory then
  begin
    mContext.Adapters.Vcs := TFakeVcs.Create(FHistoryRef);
  end
  else
  begin
    mContext.Adapters.Vcs := TFakeVcs.Create(nil);
  end;
  RegisterHotspotTools(mContext);
end;

procedure TMcpHotspotsToolTests.TearDown;
begin
  FreeAndNil(FBench);
  FreeAndNil(FService);
  FHistoryRef := nil;
  FHistory := nil;
end;

procedure TMcpHotspotsToolTests.ReportsInEveryFormat;
var
  mJson: TJSONObject;
begin
  Prepare(TServerSettings.Default, True);
  Assert.Contains(FBench.Text('get_hotspots', '{}'), 'Kern');
  Assert.Contains(FBench.Text('get_hotspots', '{"format":"markdown"}'), '|');
  mJson := TJsonRead.ParseObject(FBench.Text('get_hotspots', '{"format":"json","limit":1}'));
  try
    Assert.AreEqual(1, mJson.GetValue<TJSONArray>('units').Count);
  finally
    mJson.Free;
  end;
end;

procedure TMcpHotspotsToolTests.LimitShortensList;
begin
  Prepare(TServerSettings.Default, True);
  Assert.Contains(FBench.Text('get_hotspots', '{}'), 'Klein');
  Assert.IsFalse(FBench.Text('get_hotspots', '{"limit":1}').Contains('Klein'), 'nur die erste Unit');
  Assert.Contains(FBench.Error('get_hotspots', '{"limit":0}'), '"limit"');
end;

procedure TMcpHotspotsToolTests.BadArgumentsNameAllowedValues;
begin
  Prepare(TServerSettings.Default, True);
  Assert.Contains(FBench.Error('get_hotspots', '{"section":"alles"}'), 'coupling');
  Assert.Contains(FBench.Error('get_hotspots', '{"format":"xml"}'), 'markdown');
  Assert.Contains(FBench.Error('get_hotspots', '{"level":"zeile"}'), 'method');
end;

procedure TMcpHotspotsToolTests.WithoutHistoryExplainsWhy;
begin
  Prepare(TServerSettings.Default, False);
  Assert.Contains(FBench.Text('get_hotspots', '{}'), 'keine Arbeitskopie');
end;

procedure TMcpHotspotsToolTests.ScopeProjectSkipsOtherProjects;
var
  mSettings: TServerSettings;
  mText: string;
  mArchitecture: TArchitectureSettings;
begin
  mSettings := TServerSettings.Default;
  mArchitecture := TArchitectureSettings.From(mSettings);
  mArchitecture.Scope := 'project';
  mArchitecture.StoreIn(mSettings);
  Prepare(mSettings, True);
  FBench.Workspace.OwnFiles := [UsesUnit('Klein', nil, nil).FileName];
  mText := FBench.Text('get_hotspots', '{}');
  Assert.Contains(mText, 'Klein');
  Assert.IsFalse(mText.Contains('Kern'), 'Unit eines anderen Projekts');
  FBench.Workspace.OwnFiles := nil;
  Assert.Contains(FBench.Error('get_hotspots', '{}'), TRequestTexts.NoProject);
end;

procedure TMcpHotspotsToolTests.FailuresAreToolErrors;
var
  mSettings: TServerSettings;
  mHotspot: THotspotSettings;
begin
  Prepare(TServerSettings.Default, True);
  FHistory.LogError := 'fatal: kaputtes Repository';
  Assert.Contains(FBench.Error('get_hotspots', '{}'), 'kaputtes Repository');
  mSettings := TServerSettings.Default;
  mHotspot := THotspotSettings.From(mSettings);
  mHotspot.Enabled := False;
  mHotspot.StoreIn(mSettings);
  Prepare(mSettings, True);
  Assert.Contains(FBench.Error('get_hotspots', '{}'), 'hotspots.enabled');
end;

{ TMcpToolsChangeTests }

procedure TMcpToolsChangeTests.UnitsReachTheHost;
var
  mQuery: TMcpAffectedQuery;
begin
  Assert.Contains(Call('{"units":["Kasse","Lager/Lager.pas"],"depth":2,"format":"fpclist"}', mQuery), 'Bericht');
  Assert.AreEqual('Kasse,Lager/Lager.pas', string.Join(',', mQuery.Units));
  Assert.AreEqual(2, mQuery.Depth);
  Assert.AreEqual('fpclist', mQuery.Format);
  Assert.AreEqual('C:\Projekt', mQuery.Root);
end;

procedure TMcpToolsChangeTests.UnitsAndBaseExcludeEachOther;
var
  mQuery: TMcpAffectedQuery;
  mText: string;
begin
  mText := Call('{"units":["Kasse"],"base":"main"}', mQuery);
  Assert.Contains(mText, '"isError":true');
  Assert.Contains(mText, 'units');
  Assert.AreEqual(0, Integer(Length(mQuery.Units)), 'nicht beim Host angekommen');
end;

procedure TMcpToolsChangeTests.CommitTitleReachesTheHost;
var
  mQuery: TMcpCommitMessageQuery;
begin
  Assert.Contains(CallCommit('{"title":"Kasse: Belege (#412)"}', mQuery), 'Vorschlag');
  Assert.AreEqual('Kasse: Belege (#412)', mQuery.Title);
  Assert.AreEqual('C:\Projekt', mQuery.Root);
end;

procedure TMcpToolsChangeTests.CommitMessageErrorIsToolError;
var
  mQuery: TMcpCommitMessageQuery;
  mText: string;
begin
  mText := CallCommit('{}', mQuery);
  Assert.Contains(mText, '"isError":true');
  Assert.Contains(mText, 'kein Repository');
end;

procedure TMcpToolsChangeTests.SplitReachesTheHost;
var
  mQuery: TMcpCommitMessageQuery;
begin
  CallCommit('{"title":"T"}', mQuery);
  Assert.IsFalse(mQuery.Split, 'ohne split');
  CallCommit('{"split":true}', mQuery);
  Assert.IsTrue(mQuery.Split, 'mit split');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsChangeTests);
  TDUnitX.RegisterTestFixture(TMcpHotspotsToolTests);

end.
