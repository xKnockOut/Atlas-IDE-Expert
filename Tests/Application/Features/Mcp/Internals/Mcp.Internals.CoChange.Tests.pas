unit Mcp.Internals.CoChange.Tests;

// #3921: Begleitänderungen im MCP-Modus. get_diagnostics und prepare_commit melden co-change-missing aus den
// Änderungen laut Versionsverwaltung; ohne Regeln fragen sie die Versionsverwaltung nicht, ohne Arbeitskopie steht
// ein Hinweis statt der Befunde da.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCoChangeTests = class
  public
    /// <summary>Fehlt der Partner, steht co-change-missing an der geänderten Datei A mit vollem Pfad.</summary>
    [Test]
    procedure ReportsMissingPartner;
    /// <summary>Ist der Partner mitgeändert, gibt es keinen Befund und keinen Hinweis.</summary>
    [Test]
    procedure ChangedPartnerIsQuiet;
    /// <summary>Ohne Regeln in coChange oder mit co-change-missing = off wird die Versionsverwaltung nicht gefragt.
    /// </summary>
    [Test]
    procedure WithoutRulesAsksNoVcs;
    /// <summary>Ohne Arbeitskopie keine Befunde, aber ein Hinweis mit dem Grund; die Basis geht weiter.</summary>
    [Test]
    procedure WithoutVcsGivesNote;
    /// <summary>OfFiles behält nur die Befunde der genannten Dateien (get_diagnostics mit file).</summary>
    [Test]
    procedure KeepsOnlyNamedFiles;
    /// <summary>Merged hängt die Befunde an die geänderte Datei von prepare_commit an, ohne Zeilenfilter.</summary>
    [Test]
    procedure MergesIntoChangedFiles;
    /// <summary>Der Ordner der Muster ist der von atlas.json, ohne Datei der Arbeitsordner.</summary>
    [Test]
    procedure ConfigRootFollowsSettingsFile;
    /// <summary>Mit echtem Git: prepare_commit (ChangesOf) und get_diagnostics melden co-change-missing an der
    /// geänderten Datei, deren Partner fehlt; ohne git entfällt der Test.</summary>
    [Test]
    procedure McpToolsReportCoChangeWithGit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.History.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Mcp.Contract.Vcs,
  Mcp.Internals.Prompts,
  Mcp.Internals.CoChange,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.VcsTools,
  Atlas.Tests.TempFolder,
  Core.VersionControl.TestSupport,
  Mcp.Internals.Server,
  Mcp.Internals.PromptSources,
  Shell.Composition.Platform,
  Shell.Mcp.Services,
  Core.Workspace.Listings,
  Atlas.Common.Severity.Contract,
  Atlas.Common.History.Internals.CoChange.Settings,
  Atlas.Tests.McpRuntime,
  Mcp.Internals.Runtime;

type
  /// <summary>Versionsverwaltung mit festen geänderten Dateien; mit AError ohne Arbeitskopie.</summary>
  TFakeVcs = class(TInterfacedObject, IMcpVcs, IMcpVcsChanges)
  private
    FFiles: TArray<string>;
    FError: string;
    FCalls: Integer;
    FBase: string;
    FWithLines: Boolean;
  public
    constructor Create(const AFiles: TArray<string>; const AError: string);
    function Changes(const ARoot, ABase: string; const ASettings: TServerSettings; AWithLines: Boolean;
      out AChanges: IMcpVcsChanges; out AError: string): Boolean;
    function Hotspots(const AFolder: string; const ASettings: TServerSettings; out AVcs: IHotspotVcs;
      out AError: string): Boolean;
    function SymbolHistory(const AFolder: string; const ASettings: TServerSettings; out AVcs: ISymbolHistoryVcs;
      out AError: string): Boolean;
    function Name: string;
    function Git: Boolean;
    function RepoRoot: string;
    function Files: TArray<string>;
    function LineChanged(const AFileName: string; ALine: Integer): Boolean;
    property Calls: Integer read FCalls;
    property Base: string read FBase;
    property WithLines: Boolean read FWithLines;
  end;

constructor TFakeVcs.Create(const AFiles: TArray<string>; const AError: string);
begin
  inherited Create;
  FFiles := AFiles;
  FError := AError;
end;

function TFakeVcs.Changes(const ARoot, ABase: string; const ASettings: TServerSettings; AWithLines: Boolean;
  out AChanges: IMcpVcsChanges; out AError: string): Boolean;
begin
  Inc(FCalls);
  FBase := ABase;
  FWithLines := AWithLines;
  AError := FError;
  Result := FError = '';
  if Result then
  begin
    AChanges := Self;
  end
  else
  begin
    AChanges := nil;
  end;
end;

function TFakeVcs.Hotspots(const AFolder: string; const ASettings: TServerSettings; out AVcs: IHotspotVcs;
  out AError: string): Boolean;
begin
  AVcs := nil;
  AError := 'none';
  Result := False;
end;

function TFakeVcs.SymbolHistory(const AFolder: string; const ASettings: TServerSettings;
  out AVcs: ISymbolHistoryVcs; out AError: string): Boolean;
begin
  AVcs := nil;
  AError := 'none';
  Result := False;
end;

function TFakeVcs.Name: string;
begin
  Result := 'git';
end;

function TFakeVcs.Git: Boolean;
begin
  Result := True;
end;

function TFakeVcs.RepoRoot: string;
begin
  Result := '';
end;

function TFakeVcs.Files: TArray<string>;
begin
  Result := FFiles;
end;

function TFakeVcs.LineChanged(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := False;
end;

function Root: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'cochange3921');
end;

function InRoot(const AName: string): string;
begin
  Result := TPath.Combine(Root, AName);
end;

/// <summary>Einstellungen mit der Regel README.md ⇒ README_DE.md.</summary>
function ReadmeSettings: TServerSettings;
var
  mCoChange: TCoChangeSettings;
  mRule: TCoChangeRule;
begin
  mRule := Default(TCoChangeRule);
  mRule.When := 'README.md';
  mRule.Partners := ['README_DE.md'];
  Result := TServerSettings.Default;
  mCoChange := TCoChangeSettings.From(Result);
  mCoChange.Rules := [mRule];
  mCoChange.StoreIn(Result);
end;

{ TMcpCoChangeTests }

procedure TMcpCoChangeTests.ReportsMissingPartner;
var
  mFake: TFakeVcs;
  mVcs: IMcpVcs;
  mFiles: TArray<TCheckedFile>;
  mNote: string;
begin
  mFake := TFakeVcs.Create([InRoot('README.md'), InRoot('A.pas')], '');
  mVcs := mFake;
  mFiles := TMcpCoChange.Findings(mVcs, ReadmeSettings, Root, Root, 'main', mNote);
  Assert.AreEqual('', mNote);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(InRoot('README.md'), mFiles[0].FullPath);
  Assert.AreEqual(1, Integer(Length(mFiles[0].Findings)));
  Assert.AreEqual('co-change-missing', mFiles[0].Findings[0].RuleId);
  Assert.Contains(mFiles[0].Findings[0].Message, 'README_DE.md');
  Assert.AreEqual('main', mFake.Base);
  Assert.IsFalse(mFake.WithLines, 'Zeilen braucht der Abgleich nicht');
end;

procedure TMcpCoChangeTests.ChangedPartnerIsQuiet;
var
  mVcs: IMcpVcs;
  mNote: string;
begin
  mVcs := TFakeVcs.Create([InRoot('README.md'), InRoot('README_DE.md')], '');
  Assert.AreEqual(0, Integer(Length(TMcpCoChange.Findings(mVcs, ReadmeSettings, Root, Root, '', mNote))));
  Assert.AreEqual('', mNote);
end;

procedure TMcpCoChangeTests.WithoutRulesAsksNoVcs;
var
  mFake: TFakeVcs;
  mVcs: IMcpVcs;
  mNote: string;
  mSettings: TServerSettings;
  mRule: TRuleSetting;
begin
  mFake := TFakeVcs.Create([InRoot('README.md')], 'keine Arbeitskopie');
  mVcs := mFake;
  Assert.AreEqual(0, Integer(Length(TMcpCoChange.Findings(mVcs, TServerSettings.Default, Root, Root, '',
    mNote))));
  Assert.AreEqual('', mNote);
  Assert.AreEqual(0, mFake.Calls);
  mSettings := ReadmeSettings;
  mRule := Default(TRuleSetting);
  mRule.Id := 'co-change-missing';
  mRule.Severity := TRuleSeverity.Off;
  mSettings.Rules := [mRule];
  Assert.AreEqual(0, Integer(Length(TMcpCoChange.Findings(mVcs, mSettings, Root, Root, '', mNote))));
  Assert.AreEqual('', mNote, 'Regel aus: kein Hinweis');
  Assert.AreEqual(0, mFake.Calls, 'Regel aus');
end;

procedure TMcpCoChangeTests.WithoutVcsGivesNote;
var
  mFake: TFakeVcs;
  mVcs: IMcpVcs;
  mNote: string;
begin
  mFake := TFakeVcs.Create(nil, 'keine Arbeitskopie');
  mVcs := mFake;
  Assert.AreEqual(0, Integer(Length(TMcpCoChange.Findings(mVcs, ReadmeSettings, Root, Root, 'dev', mNote))));
  Assert.Contains(mNote, 'coChange');
  Assert.Contains(mNote, 'keine Arbeitskopie');
  Assert.AreEqual('dev', mFake.Base);
end;

procedure TMcpCoChangeTests.KeepsOnlyNamedFiles;
var
  mVcs: IMcpVcs;
  mNote: string;
  mFiles: TArray<TCheckedFile>;
begin
  mVcs := TFakeVcs.Create([InRoot('README.md')], '');
  mFiles := TMcpCoChange.Findings(mVcs, ReadmeSettings, Root, Root, '', mNote);
  Assert.AreEqual(1, Integer(Length(TMcpCoChange.OfFiles(mFiles, [InRoot('README.md')]))));
  Assert.AreEqual(0, Integer(Length(TMcpCoChange.OfFiles(mFiles, [InRoot('A.pas')]))));
end;

procedure TMcpCoChangeTests.MergesIntoChangedFiles;
var
  mVcs: IMcpVcs;
  mNote: string;
  mChanged: TArray<TMcpChangedFile>;
begin
  mVcs := TFakeVcs.Create([InRoot('README.md'), InRoot('A.pas')], '');
  SetLength(mChanged, 2);
  mChanged[0].Path := 'A.pas';
  mChanged[1].Path := 'README.md';
  mChanged := TMcpCoChange.Merged(mChanged, Root, TMcpCoChange.Findings(mVcs, ReadmeSettings, Root, Root, '',
    mNote));
  Assert.AreEqual(2, Integer(Length(mChanged)));
  Assert.AreEqual(0, Integer(Length(mChanged[0].Findings)));
  Assert.AreEqual(1, Integer(Length(mChanged[1].Findings)));
  Assert.AreEqual('co-change-missing', mChanged[1].Findings[0].RuleId);
end;

procedure TMcpCoChangeTests.ConfigRootFollowsSettingsFile;
begin
  Assert.AreEqual(InRoot('Sub'), TMcpCoChange.ConfigRootOf(TPath.Combine(InRoot('Sub'), 'atlas.json'), Root));
  Assert.AreEqual(Root, TMcpCoChange.ConfigRootOf('', Root));
end;

/// <summary>Git-Repository in AFolder mit atlas.json (A.pas ⇒ docs/*.md), A.pas und docs/Hilfe.md; danach ist
/// A.pas geändert. False ohne git.</summary>
function PrepareRepository(const AFolder: string): Boolean;
var
  mGit: string;
  mRunner: IAtlasVcsRunner;
begin
  mGit := TNeededVcsTools.Git('Mcp.Internals.CoChange.Tests');
  Result := mGit <> '';
  if not Result then
  begin
    Exit;
  end;
  ForceDirectories(TPath.Combine(AFolder, 'docs'));
  TFile.WriteAllText(TPath.Combine(AFolder, 'atlas.json'),
    '{"coChange": [{"when": "A.pas", "then": "docs/*.md", "why": "Doku nachziehen"}]}');
  TFile.WriteAllText(TPath.Combine(AFolder, 'A.pas'), 'unit A;'#10'interface'#10'implementation'#10'end.'#10);
  TFile.WriteAllText(TPath.Combine(AFolder, 'docs', 'Hilfe.md'), '# Hilfe'#10);
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(mRunner, mGit, AFolder, 'Atlas Test');
  Exec(mRunner, mGit, ['add', '-A'], AFolder);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Start'], AFolder);
  TFile.WriteAllText(TPath.Combine(AFolder, 'A.pas'), 'unit A;'#10#10'interface'#10'implementation'#10'end.'#10);
end;

/// <summary>Antwort von get_diagnostics für A.pas als JSON-Text.</summary>
function DiagnosticsOfA(AServer: TMcpServer): string;
var
  mParams: TJSONObject;
  mCalled: TJSONObject;
begin
  mParams := TJSONObject.ParseJSONValue('{"name":"get_diagnostics","arguments":{"file":"A.pas"}}') as TJSONObject;
  try
    mCalled := AServer.CallTool(mParams);
    try
      Result := mCalled.ToJSON;
    finally
      mCalled.Free;
    end;
  finally
    mParams.Free;
  end;
end;

/// <summary>Regelkennungen der Befunde an APath in AChanges, durch Komma getrennt.</summary>
function RulesAt(const AChanges: TMcpChangeSet; const APath: string): string;
var
  mFile: TMcpChangedFile;
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFile in AChanges.Files do
  begin
    if mFile.Path = APath then
    begin
      for mFinding in mFile.Findings do
      begin
        Result := Result + mFinding.RuleId + ',';
      end;
    end;
  end;
end;

procedure TMcpCoChangeTests.McpToolsReportCoChangeWithGit;
var
  mFolder: string;
  mLogger: ILogger;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mChanges: TMcpChangeSet;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-cochange-' + TGUID.NewGuid.ToString.Substring(1, 8));
  try
    if not PrepareRepository(mFolder) then
    begin
      Exit;
    end;
    mLogger := TLogger.Create;
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      // Einstellungen (atlas.json) liest erst Load; der Cache liegt außerhalb der Arbeitskopie.
      mServices.Group.CacheRoot := mFolder + '-cache';
      mServices.Group.Load('');
      mChanges := ChangesOf(TMcpServices.GroupAdapters(mServices.Group), mServices.McpWorkspace, mFolder)('');
      Assert.AreEqual('', mChanges.Error);
      Assert.AreEqual('co-change-missing,', RulesAt(mChanges, 'A.pas'));
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        Assert.Contains(DiagnosticsOfA(mRuntime.Server), '[co-change-missing]');
      finally
        mRuntime.Free;
      end;
      mServices.Group.Stop;
    finally
      mServices.Free;
    end;
  finally
    TSharedUnitListings.Clear;
    TTestTempFolder.Remove(mFolder);
    mFolder := mFolder + '-cache';
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCoChangeTests);

end.
