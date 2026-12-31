/// <summary>Tests der MCP-Werkzeuge: Liste, Schemas und Aufruf.</summary>
unit Mcp.Internals.Tools.Tests;

// Aufteilung des MCP-Modus (Shell.Mcp.*): Jede Werkzeuggruppe meldet ihre Werkzeuge an, zusammen ohne doppelte
// Namen; ContextTool reicht den Kontext durch; Dienste und Änderungen lassen sich ohne Laden anlegen; der
// Projektordner ist absolut; WriteSourceText behält die Zeilenenden der Datei; get_diagnostics prüft mit dem
// Symbolindex des Projekts (#1112).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpToolsTests = class
  public
    [Test]
    procedure EachGroupRegistersItsTools;
    [Test]
    procedure AllToolsHaveDistinctNames;
    [Test]
    procedure ContextToolPassesContextAndArguments;
    [Test]
    procedure DryRunDefaultsToTrue;
    [Test]
    procedure RootIsAbsoluteWithoutTrailingDelimiter;
    [Test]
    procedure ServicesStartWithoutLoading;
    [Test]
    procedure ChangesOutsideVersionControlGiveReason;
    [Test]
    procedure WriteSourceTextKeepsLineBreaks;
    /// <summary>#1458: Beschreibungen und Eingabeschemas aller Werkzeuge in beiden Sprachen; jedes Schema ist
    /// gültiges JSON mit Eigenschaften, die englischen Texte sind ohne deutsche Wörter.</summary>
    [Test]
    procedure ToolsSpeakBothLanguages;
    /// <summary>query_code nennt in seiner Beschreibung jede Menge der Abfragesprache, group by und die Kurzform
    /// @examples; Assistenten wählen Werkzeuge danach.</summary>
    [Test]
    procedure QueryCodeDescribesItsLanguage;
    /// <summary>docs/MCP.md und docs/en/MCP.md beschreiben jedes Werkzeug in ihrer Tabelle; außerhalb des Repositorys
    /// (Testprogramm allein) ohne Prüfung.</summary>
    [Test]
    procedure DocumentationListsEveryTool;
    /// <summary>SchemaWith setzt die Beschreibungen als JSON-Texte ein, auch mit Anführungszeichen.</summary>
    [Test]
    procedure SchemaWithQuotesDescriptions;
    /// <summary>#1112: get_diagnostics gibt den Prüfregeln den geladenen Index mit. Ein case über eine Aufzählung
    /// aus einer anderen Unit ist nur mit Index als unvollständig erkennbar; vor dem Laden steht ein Hinweis davor.
    /// </summary>
    [Test]
    procedure GetDiagnosticsUsesIndex;
    /// <summary>#2428: get_doc_coverage zählt die Units des Projekts aus dem Index und nennt die Lücke mit Datei.
    /// #4023: Der Unit-Kopf zählt mit, visibility all ist erlaubt.</summary>
    [Test]
    procedure GetDocCoverageCountsProjectUnits;
    /// <summary>#2993: get_index_coverage nennt die fehlende Unit mit Grund, Nutzer und still bleibenden Regeln,
    /// als JSON und als Text; Bereich, Unit-Filter und Fehler der Argumente; get_diagnostics und check_code hängen
    /// den Hinweis nur an, wenn der geprüften Unit etwas fehlt. #3958: section=resolution zählt die Auflösung je
    /// Unit und endet, sobald der Client abbricht.</summary>
    [Test]
    procedure GetIndexCoverageNamesMissingUnits;
    /// <summary>#2624: get_unit_sources nennt zwei Kopien einer Unit auf den Suchpfaden in der Reihenfolge des
    /// Compilers, als JSON und als Text; falsches Format und falsche Zahl sind Fehler.</summary>
    [Test]
    procedure GetUnitSourcesNamesDoubleFinds;
    /// <summary>#572: get_conditional_symbols meldet {$IFDEF DEBGU} als unbekannt, als JSON und als Text, mit dem
    /// Projekt aus dem Argument oder dem einzigen unter dem Arbeitsordner; falsches Format und falsche Zahl sind
    /// Fehler.</summary>
    [Test]
    procedure GetConditionalSymbolsNamesUnknownSymbols;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.CustomCancellation,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.ConditionalSymbols,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Internals.Prompts,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Query.Catalog,
  Core.CommandLine,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.IdeConnection,
  Adapters.Mcp.Process,
  Shell.Mcp.Services,
  Shell.Mcp.Startup,
  Mcp.Internals.Tools,
  Mcp.Internals.Tools.Navigation,
  Mcp.Internals.Tools.Sbom,
  Mcp.Internals.Tools.FileFormat,
  Mcp.Internals.Tools.TestCoverage,
  Mcp.Internals.Tools.CheckCi,
  Mcp.Internals.Tools.BreakingChange,
  Mcp.Internals.Tools.Corpus,
  Mcp.Internals.Tools.BreakingCommit,
  Mcp.Internals.Tools.MergeRisks,
  Mcp.Internals.Tools.BuildTest,
  Mcp.Internals.Tools.Build,
  Mcp.Internals.Tools.TestRun,
  Mcp.Internals.Tools.SelfTest,
  Mcp.Internals.Tools.TestDesign,
  Mcp.Internals.Tools.Debug,
  Mcp.Internals.Tools.IdeContext,
  Mcp.Internals.Tools.Question,
  Mcp.Internals.Tools.Report,
  Mcp.Internals.Tools.Check,
  Mcp.Internals.Tools.Architecture,
  Mcp.Internals.Tools.Editing,
  Mcp.Internals.Tools.Project,
  Mcp.Internals.Tools.IndexCoverage,
  Mcp.Internals.Tools.UnitSources,
  Mcp.Internals.Tools.ConditionalSymbols,
  Mcp.Internals.Tools.Change,
  Mcp.Internals.PromptSources,
  Core.Workspace.Listings,
  Atlas.Tests.McpRuntime,
  Mcp.Internals.Runtime;

type
  TRegisterProc = procedure(const AContext: TMcpToolContext);

/// <summary>Namen der Werkzeuge, die ARegister an einem leeren Server anmeldet.</summary>
function NamesOf(ARegister: TRegisterProc): TArray<string>;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mListed: TJSONObject;
  mTool: TJSONValue;
begin
  Result := nil;
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    ARegister(mContext);
    mListed := mServer.ListTools;
    try
      for mTool in mListed.GetValue<TJSONArray>('tools') do
      begin
        Result := Result + [mTool.GetValue<string>('name')];
      end;
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

const
  cNavigationTools = 14;
  cCheckTools = 9;
  /// <summary>Werkzeuge mit Kontext.</summary>
  cContextTools = 80;

/// <summary>Deutsche Spuren in einem englischen Text: Umlaute oder häufige deutsche Wörter.</summary>
function LooksGerman(const AText: string): Boolean;
const
  cMarks: array[0..8] of string = ('ä', 'ö', 'ü', 'ß', ' und ', ' oder ', ' der ', ' die ', ' nicht ');
var
  mMark: string;
begin
  Result := False;
  for mMark in cMarks do
  begin
    if Pos(mMark, LowerCase(AText)) > 0 then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Beschreibung des Werkzeugs ATool und aller seiner Parameter, mit Leerzeichen verbunden.</summary>
function ToolText(const ATool: TJSONValue): string;
var
  mName, mDescription: string;
  mProperties, mProperty: TJSONObject;
  mPair: TJSONPair;
begin
  mName := ATool.GetValue<string>('name');
  Result := ATool.GetValue<string>('description');
  Assert.AreNotEqual('', Result, mName);
  mProperties := ATool.GetValue<TJSONObject>('inputSchema').GetValue('properties') as TJSONObject;
  Assert.IsNotNull(mProperties, mName + ': Schema ungültig');
  for mPair in mProperties do
  begin
    mProperty := mPair.JsonValue as TJSONObject;
    if mProperty.TryGetValue<string>('description', mDescription) then
    begin
      Result := Result + ' ' + mDescription;
    end;
  end;
end;

/// <summary>Prüft Beschreibung und Schema jedes Werkzeugs in der aktuellen Sprache.</summary>
procedure CheckToolTexts(AEnglish: Boolean);
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mListed: TJSONObject;
  mTool: TJSONValue;
  mText: string;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    RegisterContextTools(mContext);
    mListed := mServer.ListTools;
    try
      for mTool in mListed.GetValue<TJSONArray>('tools') do
      begin
        mText := ToolText(mTool);
        if AEnglish then
        begin
          Assert.IsFalse(LooksGerman(mText), mTool.GetValue<string>('name') + ': ' + mText);
        end;
      end;
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

/// <summary>Beschreibung von query_code samt Parametern in der aktuellen Sprache.</summary>
function QueryToolText: string;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mListed: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    RegisterQueryTools(mContext);
    mListed := mServer.ListTools;
    try
      Result := ToolText(mListed.GetValue<TJSONArray>('tools').Items[0]);
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := ' ' + string.Join(' ', ANames) + ' ';
end;

{ TMcpToolsTests }

procedure TMcpToolsTests.EachGroupRegistersItsTools;
begin
  Assert.AreEqual(cNavigationTools, Integer(Length(NamesOf(RegisterNavigationTools))));
  Assert.IsTrue(Pos(' qualified_name ', Joined(NamesOf(RegisterNavigationTools))) > 0);
  Assert.IsTrue(Pos(' search_meaning ', Joined(NamesOf(RegisterNavigationTools))) > 0);
  Assert.AreEqual(' get_last_build get_last_tests build_project run_tests get_profile get_mutants ' +
    'suggest_test_cases explain_compiler_message find_rule_gaps get_last_selftest ',
    Joined(NamesOf(RegisterBuildTestTools)));
  Assert.AreEqual(' get_last_build ', Joined(NamesOf(AddGetLastBuild)));
  Assert.AreEqual(' get_last_selftest ', Joined(NamesOf(AddGetLastSelfTest)));
  Assert.AreEqual(' explain_compiler_message ', Joined(NamesOf(AddExplainCompilerMessage)));
  Assert.AreEqual(' find_rule_gaps ', Joined(NamesOf(AddFindRuleGaps)));
  Assert.AreEqual(' get_mutants ', Joined(NamesOf(AddGetMutants)));
  Assert.AreEqual(' suggest_test_cases ', Joined(NamesOf(AddSuggestTestCases)));
  Assert.AreEqual(' run_tests ', Joined(NamesOf(AddRunTests)));
  Assert.AreEqual(' debug_start debug_stop set_breakpoint remove_breakpoint debug_continue debug_step debug_state ' +
    'debug_evaluate ', Joined(NamesOf(RegisterDebugTools)));
  Assert.AreEqual(' get_ide_context ', Joined(NamesOf(RegisterIdeContextTools)));
  Assert.AreEqual(' ask_user ', Joined(NamesOf(RegisterQuestionTools)));
  Assert.AreEqual(cCheckTools, Integer(Length(NamesOf(RegisterCheckTools))));
  Assert.IsTrue(Pos(' search_atlas_docs ', Joined(NamesOf(RegisterCheckTools))) > 0);
  Assert.AreEqual(' get_architecture find_path split_unit split_units ', Joined(NamesOf(RegisterArchitectureTools)));
  Assert.AreEqual(' rename_symbol apply_code_action fix_findings format_code extract_method refactor ',
    Joined(NamesOf(RegisterEditingTools)));
  Assert.AreEqual(' query_code ', Joined(NamesOf(RegisterQueryTools)));
  Assert.AreEqual(' find_unused_code get_unit_dependencies ', Joined(NamesOf(RegisterDeadCodeTools)));
  Assert.AreEqual(' get_doc_coverage ', Joined(NamesOf(RegisterDocCoverageTools)));
  Assert.AreEqual(' get_index_coverage ', Joined(NamesOf(RegisterIndexCoverageTools)));
  Assert.AreEqual(' get_test_coverage ', Joined(NamesOf(RegisterTestCoverageTool)));
  Assert.AreEqual(' get_unit_sources ', Joined(NamesOf(RegisterUnitSourcesTools)));
  Assert.AreEqual(' get_conditional_symbols ', Joined(NamesOf(RegisterConditionalSymbolsTools)));
  Assert.AreEqual(' get_server_status ', Joined(NamesOf(RegisterStatusTools)));
  Assert.AreEqual(' get_affected_tests ', Joined(NamesOf(RegisterAffectedTestsTool)));
  Assert.AreEqual(' suggest_commit_message ', Joined(NamesOf(RegisterCommitMessageTool)));
  Assert.AreEqual(' get_hotspots ', Joined(NamesOf(RegisterHotspotTools)));
  Assert.AreEqual(' get_sbom ', Joined(NamesOf(RegisterSbomTool)));
  Assert.AreEqual(' check_file_format ', Joined(NamesOf(RegisterFileFormatTool)));
  Assert.AreEqual(' check_ci get_generated_files ', Joined(NamesOf(RegisterCheckCiTool)));
  Assert.AreEqual(' run_corpus ', Joined(NamesOf(RegisterCorpusTool)));
  Assert.AreEqual(' find_breaking_commit ', Joined(NamesOf(RegisterBreakingCommitTool)));
  Assert.AreEqual(' find_breaking_change ', Joined(NamesOf(RegisterBreakingChangeTool)));
  Assert.AreEqual(' get_merge_risks ', Joined(NamesOf(RegisterMergeRisksTool)));
  Assert.AreEqual(' resolve_address analyze_report ', Joined(NamesOf(RegisterReportTools)));
end;

function EchoTool(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
begin
  Result := AContext.Root + ':' + TMcpArgs.OptionalString(AArguments, 'name');
end;

procedure TMcpToolsTests.AllToolsHaveDistinctNames;
var
  mNames: TArray<string>;
  mIndex, mOther: Integer;
begin
  mNames := NamesOf(RegisterContextTools);
  Assert.AreEqual(cContextTools, Integer(Length(mNames)));
  for mIndex := 0 to High(mNames) do
  begin
    for mOther := mIndex + 1 to High(mNames) do
    begin
      Assert.AreNotEqual(mNames[mIndex], mNames[mOther], 'doppelt angemeldet');
    end;
  end;
end;

/// <summary>Ordner docs des Repositorys über dem Testprogramm bzw. dem Arbeitsordner; '' ohne.</summary>
function DocsFolder: string;
var
  mStart, mDirectory: string;
begin
  for mStart in TArray<string>.Create(ExtractFileDir(ParamStr(0)), GetCurrentDir) do
  begin
    mDirectory := mStart;
    while mDirectory <> '' do
    begin
      Result := TPath.Combine(mDirectory, 'docs');
      if FileExists(TPath.Combine(Result, 'MCP.md')) then
      begin
        Exit;
      end;
      if ExtractFileDir(mDirectory) = mDirectory then
      begin
        Break;
      end;
      mDirectory := ExtractFileDir(mDirectory);
    end;
  end;
  Result := '';
end;

procedure TMcpToolsTests.DocumentationListsEveryTool;
var
  mFolder, mFile, mText, mName: string;
  mMissing: TArray<string>;
begin
  mMissing := nil;
  mFolder := DocsFolder;
  if mFolder <> '' then
  begin
    for mFile in TArray<string>.Create('MCP.md', 'en/MCP.md') do
    begin
      mText := TFile.ReadAllText(TPath.Combine(mFolder, mFile), TEncoding.UTF8);
      for mName in NamesOf(RegisterContextTools) do
      begin
        if Pos('| `' + mName + '` |', mText) = 0 then
        begin
          mMissing := mMissing + [mFile + ': ' + mName];
        end;
      end;
    end;
  end;
  Assert.AreEqual('', string.Join(', ', mMissing));
end;

procedure TMcpToolsTests.ContextToolPassesContextAndArguments;
var
  mContext: TMcpToolContext;
  mHandler: TMcpToolHandler;
  mArguments: TJSONObject;
begin
  mContext := Default(TMcpToolContext);
  mContext.Root := 'C:\Projekt';
  mHandler := ContextTool(mContext, EchoTool);
  // Spätere Änderungen am Kontext erreichen den Handler nicht: Er arbeitet mit einer Kopie.
  mContext.Root := 'anders';
  mArguments := TJSONObject.Create;
  try
    mArguments.AddPair('name', 'TFoo');
    Assert.AreEqual('C:\Projekt:TFoo', mHandler(mArguments));
  finally
    mArguments.Free;
  end;
end;

procedure TMcpToolsTests.DryRunDefaultsToTrue;
var
  mArguments: TJSONObject;
begin
  Assert.IsTrue(DryRunOf(nil));
  mArguments := TJSONObject.Create;
  try
    Assert.IsTrue(DryRunOf(mArguments));
    mArguments.AddPair('dryRun', TJSONBool.Create(False));
    Assert.IsFalse(DryRunOf(mArguments));
  finally
    mArguments.Free;
  end;
end;

function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'atlas-mcp-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', ''));
  TDirectory.CreateDirectory(Result);
end;

procedure TMcpToolsTests.RootIsAbsoluteWithoutTrailingDelimiter;
var
  mOptions: TCommandLineOptions;
  mRoot: string;
begin
  mOptions := Default(TCommandLineOptions);
  mOptions.McpRoot := IncludeTrailingPathDelimiter(TPath.GetTempPath);
  mRoot := RootOf(mOptions);
  Assert.IsTrue(TPath.IsPathRooted(mRoot));
  Assert.AreEqual(ExcludeTrailingPathDelimiter(TPath.GetFullPath(TPath.GetTempPath)), mRoot);
  mOptions.McpRoot := '';
  Assert.AreEqual(ExcludeTrailingPathDelimiter(TPath.GetFullPath(GetCurrentDir)), RootOf(mOptions));
end;

procedure TMcpToolsTests.ServicesStartWithoutLoading;
var
  mFolder: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      Assert.AreEqual(mFolder, mServices.Root);
      Assert.IsNotNull(mServices.Workspace);
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        Assert.AreSame(mRuntime.Server, mRuntime.Context.Server);
        Assert.AreSame(IInterface(mServices.Index), IInterface(mRuntime.Context.Index));
        Assert.IsTrue(Assigned(mRuntime.Context.Architecture) and Assigned(mRuntime.Context.FindPath));
      finally
        mRuntime.Free;
      end;
      Assert.AreEqual(0, Integer(Length(mServices.AllFiles()())));
    finally
      mServices.Free;
    end;
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TMcpToolsTests.ChangesOutsideVersionControlGiveReason;
var
  mFolder: string;
  mServices: TMcpServices;
  mChanges: TMcpChangeSet;
  mLogger: ILogger;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mChanges := ChangesOf(TMcpServices.GroupAdapters(mServices.Group), mServices.McpWorkspace, mFolder)('');
      Assert.AreEqual('HEAD', mChanges.Base);
      Assert.AreNotEqual('', mChanges.Error, 'ohne Git oder SVN ein Grund');
      Assert.AreEqual(0, Integer(Length(mChanges.Files)));
    finally
      mServices.Free;
    end;
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TMcpToolsTests.WriteSourceTextKeepsLineBreaks;
var
  mFolder, mFile: string;
begin
  mFolder := NewFolder;
  try
    mFile := TPath.Combine(mFolder, 'Datei.pas');
    TFile.WriteAllText(mFile, 'unit Datei;'#13#10, TEncoding.UTF8);
    TMcpIde.Create(TMcpProcessAdapter.New).WriteSourceText(mFile, 'unit Datei;'#10'end.'#10);
    Assert.IsTrue(Pos(#13#10'end.', TFile.ReadAllText(mFile, TEncoding.UTF8)) > 0, 'Zeilenende der Datei bleibt CRLF');
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TMcpToolsTests.ToolsSpeakBothLanguages;
var
  mSaved: TTextLanguage;
begin
  mSaved := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    CheckToolTexts(False);
    TAtlasLocale.Use(TTextLanguage.English);
    CheckToolTexts(True);
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TMcpToolsTests.QueryCodeDescribesItsLanguage;
var
  mSaved, mLanguage: TTextLanguage;
  mText, mEntity: string;
begin
  mSaved := TAtlasLocale.Language;
  try
    for mLanguage := Low(TTextLanguage) to High(TTextLanguage) do
    begin
      TAtlasLocale.Use(mLanguage);
      mText := QueryToolText;
      for mEntity in TQueryCatalog.EntityNames do
      begin
        Assert.Contains(mText, mEntity);
      end;
      Assert.Contains(mText, '[group by ');
      Assert.Contains(mText, 'where symbol = ');
      Assert.Contains(mText, '@examples ');
    end;
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TMcpToolsTests.SchemaWithQuotesDescriptions;
begin
  Assert.AreEqual('{"a":"x \"y\"","b":"z"}', SchemaWith('{"a":%s,"b":%s}', ['x "y"', 'z']));
  Assert.AreEqual('{"a":%s}', SchemaWith('{"a":%s}', []));
end;

/// <summary>Text der Antwort von get_diagnostics für AFile.</summary>
function DiagnosticsText(AServer: TMcpServer; const AFile: string): string;
var
  mParams, mArguments: TJSONObject;
  mCalled: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mArguments := TJSONObject.Create;
    mArguments.AddPair('file', AFile);
    mParams.AddPair('name', 'get_diagnostics');
    mParams.AddPair('arguments', mArguments);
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

procedure TMcpToolsTests.GetDiagnosticsUsesIndex;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Farben.pas"/>'#13#10'    <DCCReference Include="Wahl.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben in ''Farben.pas'','#13#10'  Wahl in ''Wahl.pas'';'#13#10 +
    'begin'#13#10'end.'#13#10;
  cFarben = 'unit Farben;'#13#10'interface'#13#10'type'#13#10'  TFarbe = (fbRot, fbGruen);'#13#10 +
    'implementation'#13#10'end.'#13#10;
  cWahl = 'unit Wahl;'#13#10'interface'#13#10'uses'#13#10'  Farben;'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'implementation'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'begin'#13#10'  Result := '''';'#13#10 +
    '  case AFarbe of'#13#10'    fbRot:'#13#10'      Result := ''rot'';'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10;
  cConfig = '{"rules": {"case-missing-enum-value": "warning"}}';
var
  mFolder, mText: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dproj'), cDproj);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dpr'), cProgramm);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Farben.pas'), cFarben);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Wahl.pas'), cWahl);
    TFile.WriteAllText(TPath.Combine(mFolder, 'atlas.json'), cConfig);
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mServices.Group.CacheRoot := TPath.Combine(mFolder, 'Cache');
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        mText := DiagnosticsText(mRuntime.Server, 'Wahl.pas');
        Assert.DoesNotContain(mText, 'case-missing-enum-value', 'ohne Index unbekannt: ' + mText);
        Assert.Contains(mText, 'Symbolindex', 'Hinweis, solange der Index fehlt');
        mServices.Group.Load('');
        Assert.IsTrue(mServices.Group.WaitForIndex(60000), 'Index fertig');
        mText := DiagnosticsText(mRuntime.Server, 'Wahl.pas');
        Assert.Contains(mText, 'case-missing-enum-value', mText);
        Assert.Contains(mText, 'fbGruen', mText);
        Assert.DoesNotContain(mText, 'Symbolindex', 'Index fertig: kein Hinweis');
        mServices.Group.Stop;
      finally
        mRuntime.Free;
      end;
    finally
      mServices.Free;
    end;
  finally
    // Die Ordnerlisten teilen alle Arbeitsbereiche des Prozesses; je Testordner bliebe sonst ein Eintrag stehen.
    TSharedUnitListings.Clear;
    TDirectory.Delete(mFolder, True);
  end;
end;

/// <summary>Text der Antwort von get_doc_coverage mit AArguments (JSON).</summary>
function DocCoverageText(AServer: TMcpServer; const AArguments: string): string;
var
  mParams, mCalled: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('name', 'get_doc_coverage');
    mParams.AddPair('arguments', TJSONObject.ParseJSONValue(AArguments) as TJSONObject);
    mCalled := AServer.CallTool(mParams);
    try
      Result := mCalled.GetValue<TJSONArray>('content').Items[0].GetValue<string>('text');
    finally
      mCalled.Free;
    end;
  finally
    mParams.Free;
  end;
end;

/// <summary>Schreibt das Projekt Lauf mit der Unit Farben (nur Kopf und Rot dokumentiert) nach AFolder.</summary>
procedure WriteColorProject(const AFolder: string);
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Farben.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben in ''Farben.pas'';'#13#10'begin'#13#10'end.'#13#10;
  cFarben = '/// <summary>Farben.</summary>'#13#10'unit Farben;'#13#10'interface'#13#10'/// <summary>Rot.</summary>'#13#10'function Rot: Integer;'#13#10 +
    'function Gruen: Integer;'#13#10'implementation'#13#10'function Rot: Integer;'#13#10'begin'#13#10 +
    '  Result := 1;'#13#10'end;'#13#10'function Gruen: Integer;'#13#10'begin'#13#10'  Result := Rot;'#13#10 +
    'end;'#13#10'end.'#13#10;
begin
  TFile.WriteAllText(TPath.Combine(AFolder, 'Lauf.dproj'), cDproj);
  TFile.WriteAllText(TPath.Combine(AFolder, 'Lauf.dpr'), cProgramm);
  TFile.WriteAllText(TPath.Combine(AFolder, 'Farben.pas'), cFarben);
end;

procedure TMcpToolsTests.GetDocCoverageCountsProjectUnits;
var
  mFolder: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
  mJson: TJSONObject;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    WriteColorProject(mFolder);
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mServices.Group.CacheRoot := TPath.Combine(mFolder, 'Cache');
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        mServices.Group.Load('');
        Assert.IsTrue(mServices.Group.WaitForIndex(60000), 'Index fertig');
        mJson := TJSONObject.ParseJSONValue(DocCoverageText(mRuntime.Server, '{"scope": "Lauf.dproj", "format": "json"}')) as
          TJSONObject;
        try
          Assert.IsNotNull(mJson);
          // Unit Farben (Kopf dokumentiert), Rot, Gruen.
          Assert.AreEqual(3, mJson.GetValue<Integer>('total'));
          Assert.AreEqual(2, mJson.GetValue<Integer>('documented'));
          Assert.AreEqual('Gruen', mJson.GetValue<TJSONArray>('gaps').Items[0].GetValue<string>('name'));
          Assert.AreEqual('Farben.pas', mJson.GetValue<TJSONArray>('gaps').Items[0].GetValue<string>('file'));
        finally
          mJson.Free;
        end;
        Assert.Contains(DocCoverageText(mRuntime.Server, '{}'), '66 %');
        Assert.Contains(DocCoverageText(mRuntime.Server, '{"visibility": "all", "format": "json"}'), '"visibility":"all"');
        Assert.Contains(DocCoverageText(mRuntime.Server, '{"visibility": "private"}'), 'visibility');
        mServices.Group.Stop;
      finally
        mRuntime.Free;
      end;
    finally
      mServices.Free;
    end;
  finally
    TSharedUnitListings.Clear;
    TDirectory.Delete(mFolder, True);
  end;
end;

/// <summary>Text der Antwort von AName mit AArguments (JSON); AIsError: Das Werkzeug meldet einen Fehler.</summary>
function ToolAnswer(AServer: TMcpServer; const AName, AArguments: string; out AIsError: Boolean): string;
var
  mParams, mCalled: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('name', AName);
    mParams.AddPair('arguments', TJSONObject.ParseJSONValue(AArguments) as TJSONObject);
    mCalled := AServer.CallTool(mParams);
    try
      AIsError := mCalled.GetValue<Boolean>('isError');
      Result := mCalled.GetValue<TJSONArray>('content').Items[0].GetValue<string>('text');
    finally
      mCalled.Free;
    end;
  finally
    mParams.Free;
  end;
end;

function CallText(AServer: TMcpServer; const AName, AArguments: string): string;
var
  mIsError: Boolean;
begin
  Result := ToolAnswer(AServer, AName, AArguments, mIsError);
  Assert.IsFalse(mIsError, Result);
end;

/// <summary>Antwort von get_index_coverage als JSON: eine Lücke, ihr Grund, ihr Nutzer und die Regeln (#2993).
/// </summary>
procedure AssertCoverageJson(const AText: string);
var
  mJson, mGap: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(AText) as TJSONObject;
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual(1, mJson.GetValue<Integer>('missing'));
    Assert.AreEqual(1, Integer(mJson.GetValue<TJSONArray>('gaps').Count));
    mGap := mJson.GetValue<TJSONArray>('gaps').Items[0] as TJSONObject;
    Assert.AreEqual('Fehlt.Komponente', mGap.GetValue<string>('unit'));
    Assert.AreEqual('notOnPaths', mGap.GetValue<string>('reason'));
    Assert.AreEqual(1, mGap.GetValue<Integer>('users'));
    Assert.AreEqual('Wahl', mGap.GetValue<TJSONArray>('examples').Items[0].GetValue<string>('unit'));
    Assert.AreEqual('interface', mGap.GetValue<TJSONArray>('examples').Items[0].GetValue<string>('section'));
    Assert.IsTrue(mJson.GetValue<TJSONArray>('rules').Count > 0, 'Regeln, die deshalb schweigen');
  finally
    mJson.Free;
  end;
end;

/// <summary>Parameter von get_index_coverage: Regeln, Unit, Bereich und die Fehler bei falschen Werten (#2993).
/// </summary>
procedure AssertCoverageArguments(const AServer: TMcpServer);
var
  mText: string;
  mIsError: Boolean;
begin
  mText := CallText(AServer, 'get_index_coverage', '{"rules": false}');
  Assert.Contains(mText, 'Fehlt.Komponente');
  Assert.DoesNotContain(mText, 'unresolved-identifier', 'ohne rules keine Regelnamen');
  Assert.Contains(CallText(AServer, 'get_index_coverage', '{}'), 'unresolved-identifier');
  // Der Namensindex der Bibliothek (#4020) steht als eigene Stufe darunter.
  Assert.Contains(CallText(AServer, 'get_index_coverage', '{}'), 'Namensindex der Bibliothek: ');
  Assert.Contains(CallText(AServer, 'get_index_coverage', '{"unit": "Wahl"}'), 'Fehlt.Komponente');
  Assert.DoesNotContain(CallText(AServer, 'get_index_coverage', '{"unit": "Farben"}'), 'Fehlt.Komponente');
  Assert.DoesNotContain(CallText(AServer, 'get_index_coverage', '{"scope": "library"}'), 'Fehlt.Komponente',
    'nur Projekt-Units binden sie ein');
  ToolAnswer(AServer, 'get_index_coverage', '{"scope": "fern"}', mIsError);
  Assert.IsTrue(mIsError, 'unbekannter Bereich');
  ToolAnswer(AServer, 'get_index_coverage', '{"unit": "Gibtesnicht"}', mIsError);
  Assert.IsTrue(mIsError, 'unbekannte Unit');
  ToolAnswer(AServer, 'get_index_coverage', '{"format": "xml"}', mIsError);
  Assert.IsTrue(mIsError, 'unbekanntes Format');
end;

/// <summary>get_index_coverage section=resolution (#3958): Zählung je Unit als JSON, Unit-Filter als Text, fehlende
/// Unit als Grund und Fehler bei falschem Abschnitt.</summary>
procedure AssertResolutionSection(const AServer: TMcpServer);
var
  mJson, mTotal: TJSONObject;
  mIsError: Boolean;
  mText: string;
begin
  mJson := TJSONObject.ParseJSONValue(CallText(AServer, 'get_index_coverage',
    '{"section": "resolution", "format": "json"}')) as TJSONObject;
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual('resolution', mJson.GetValue<string>('section'));
    mTotal := mJson.GetValue<TJSONObject>('total');
    Assert.IsTrue(mTotal.GetValue<Integer>('usages') > 0, 'Verwendungen gezählt');
    Assert.IsTrue(mTotal.GetValue<TJSONObject>('reasons').GetValue<Integer>('missingUnit') > 0, 'Fehlt.Komponente');
  finally
    mJson.Free;
  end;
  mText := CallText(AServer, 'get_index_coverage', '{"section": "resolution", "unit": "Farben"}');
  Assert.Contains(mText, '`Farben`');
  Assert.DoesNotContain(mText, '`Wahl`');
  Assert.Contains(CallText(AServer, 'get_index_coverage', '{"section": "gaps"}'), 'Fehlt.Komponente');
  ToolAnswer(AServer, 'get_index_coverage', '{"section": "fern"}', mIsError);
  Assert.IsTrue(mIsError, 'unbekannter Abschnitt');
end;

/// <summary>notifications/cancelled beendet die Zählung mit section=resolution; ein Teilergebnis kommt nicht zurück.
/// </summary>
procedure AssertResolutionStopsOnCancel(const AServer: TMcpServer);
var
  mPrevious: Pointer;
begin
  mPrevious := TJsonRpcCurrentRequest.Enter(TJsonRpcCancellations.WithReason(nil,
    function(out AClass: ExceptClass): string
    begin
      AClass := EAbort;
      Result := 'abgebrochen';
    end));
  try
    Assert.WillRaise(
      procedure
      begin
        CallText(AServer, 'get_index_coverage', '{"section": "resolution"}');
      end, EAbort);
  finally
    TJsonRpcCurrentRequest.Leave(mPrevious);
  end;
end;

procedure TMcpToolsTests.GetIndexCoverageNamesMissingUnits;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Farben.pas"/>'#13#10'    <DCCReference Include="Wahl.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben in ''Farben.pas'','#13#10'  Wahl in ''Wahl.pas'';'#13#10 +
    'begin'#13#10'end.'#13#10;
  cFarben = 'unit Farben;'#13#10'interface'#13#10'type'#13#10'  TFarbe = (fbRot, fbGruen);'#13#10 +
    'implementation'#13#10'end.'#13#10;
  cWahl = 'unit Wahl;'#13#10'interface'#13#10'uses'#13#10'  Farben, Fehlt.Komponente;'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'implementation'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'begin'#13#10'  Result := '''';'#13#10'end;'#13#10'end.'#13#10;
var
  mFolder: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dproj'), cDproj);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dpr'), cProgramm);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Farben.pas'), cFarben);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Wahl.pas'), cWahl);
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mServices.Group.CacheRoot := TPath.Combine(mFolder, 'Cache');
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        mServices.Group.Load('');
        Assert.IsTrue(mServices.Group.WaitForIndex(60000), 'Index fertig');
        AssertCoverageJson(CallText(mRuntime.Server, 'get_index_coverage', '{"format": "json"}'));
        AssertCoverageArguments(mRuntime.Server);
        AssertResolutionSection(mRuntime.Server);
        AssertResolutionStopsOnCancel(mRuntime.Server);
        Assert.Contains(DiagnosticsText(mRuntime.Server, 'Wahl.pas'), 'get_index_coverage', 'Hinweis bei fehlender Unit');
        Assert.DoesNotContain(DiagnosticsText(mRuntime.Server, 'Farben.pas'), 'get_index_coverage', 'nichts fehlt: kein Hinweis');
        mServices.Group.Stop;
      finally
        mRuntime.Free;
      end;
    finally
      mServices.Free;
    end;
  finally
    TSharedUnitListings.Clear;
    TDirectory.Delete(mFolder, True);
  end;
end;

/// <summary>Antwort von get_unit_sources als JSON: Farben liegt in Alt und Neu, Alt gewinnt (#2624).</summary>
procedure AssertUnitSourcesJson(const AText: string);
var
  mJson, mEntry: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(AText) as TJSONObject;
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual(1, Integer(mJson.GetValue<TJSONArray>('units').Count));
    mEntry := mJson.GetValue<TJSONArray>('units').Items[0] as TJSONObject;
    Assert.AreEqual('Farben', mEntry.GetValue<string>('unit'));
    Assert.AreEqual(2, Integer(mEntry.GetValue<TJSONArray>('hits').Count));
    Assert.AreEqual('multiple', mEntry.GetValue<TJSONArray>('issues').Items[0].Value);
    Assert.IsTrue(mEntry.GetValue<TJSONArray>('hits').Items[0].GetValue<string>('folder').EndsWith('Alt'),
      'der erste Fund gewinnt');
  finally
    mJson.Free;
  end;
end;

procedure TMcpToolsTests.GetUnitSourcesNamesDoubleFinds;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10'    <Base>true</Base>'#13#10 +
    '    <DCC_UnitSearchPath>Alt;Neu;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben;'#13#10'begin'#13#10'end.'#13#10;
  cFarben = 'unit Farben;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
var
  mFolder: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
  mIsError: Boolean;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    TDirectory.CreateDirectory(TPath.Combine(mFolder, 'Alt'));
    TDirectory.CreateDirectory(TPath.Combine(mFolder, 'Neu'));
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dproj'), cDproj);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dpr'), cProgramm);
    TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, 'Alt'), 'Farben.pas'), cFarben);
    TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, 'Neu'), 'Farben.pas'), cFarben);
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mServices.Group.CacheRoot := TPath.Combine(mFolder, 'Cache');
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        mServices.Group.Load('');
        Assert.IsTrue(mServices.Group.WaitForIndex(60000), 'Index fertig');
        AssertUnitSourcesJson(CallText(mRuntime.Server, 'get_unit_sources', '{"unit": "Farben", "format": "json"}'));
        Assert.Contains(CallText(mRuntime.Server, 'get_unit_sources', '{"unit": "Farben"}'), 'Farben');
        ToolAnswer(mRuntime.Server, 'get_unit_sources', '{"format": "xml"}', mIsError);
        Assert.IsTrue(mIsError, 'unbekanntes Format');
        ToolAnswer(mRuntime.Server, 'get_unit_sources', '{"limit": -1}', mIsError);
        Assert.IsTrue(mIsError, 'Zahl unter 1');
        mServices.Group.Stop;
      finally
        mRuntime.Free;
      end;
    finally
      mServices.Free;
    end;
  finally
    TSharedUnitListings.Clear;
    TDirectory.Delete(mFolder, True);
  end;
end;

/// <summary>Antwort von get_conditional_symbols als JSON: DEBGU wird abgefragt und ist nirgends gesetzt (#572).
/// </summary>
procedure AssertConditionalSymbolsJson(const AText: string);
var
  mJson, mSymbol: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(AText) as TJSONObject;
  try
    Assert.IsNotNull(mJson);
    Assert.AreEqual(1, Integer(mJson.GetValue<TJSONArray>('symbols').Count));
    mSymbol := mJson.GetValue<TJSONArray>('symbols').Items[0] as TJSONObject;
    Assert.AreEqual('DEBGU', mSymbol.GetValue<string>('name'));
    Assert.AreEqual('unknown', mSymbol.GetValue<string>('status'));
    Assert.AreEqual(1, mSymbol.GetValue<Integer>('queries'));
    Assert.AreEqual(1, Integer(mJson.GetValue<Integer>('issueCount')));
  finally
    mJson.Free;
  end;
end;

procedure TMcpToolsTests.GetConditionalSymbolsNamesUnknownSymbols;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10'    <Base>true</Base>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'begin'#13#10'{$IFDEF DEBGU}'#13#10'{$ENDIF}'#13#10'end.'#13#10;
var
  mFolder: string;
  mServices: TMcpServices;
  mRuntime: TMcpRuntime;
  mLogger: ILogger;
  mIsError: Boolean;
begin
  mLogger := TLogger.Create;
  mFolder := NewFolder;
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dproj'), cDproj);
    TFile.WriteAllText(TPath.Combine(mFolder, 'Lauf.dpr'), cProgramm);
    mServices := TMcpServices.Create(mFolder, mLogger);
    try
      mServices.Group.CacheRoot := TPath.Combine(mFolder, 'Cache');
      mRuntime := TTestMcpRuntime.New(mServices);
      try
        mServices.Group.Load('');
        Assert.IsTrue(mServices.Group.WaitForIndex(60000), 'Index fertig');
        AssertConditionalSymbolsJson(CallText(mRuntime.Server, 'get_conditional_symbols', '{"format": "json"}'));
        AssertConditionalSymbolsJson(CallText(mRuntime.Server, 'get_conditional_symbols',
          '{"project": "Lauf.dproj", "symbol": "debgu", "format": "json"}'));
        Assert.Contains(CallText(mRuntime.Server, 'get_conditional_symbols', '{}'), 'DEBGU');
        ToolAnswer(mRuntime.Server, 'get_conditional_symbols', '{"format": "xml"}', mIsError);
        Assert.IsTrue(mIsError, 'unbekanntes Format');
        ToolAnswer(mRuntime.Server, 'get_conditional_symbols', '{"limit": -1}', mIsError);
        Assert.IsTrue(mIsError, 'Zahl unter 1');
        ToolAnswer(mRuntime.Server, 'get_conditional_symbols', '{"project": "Fehlt.dproj"}', mIsError);
        Assert.IsTrue(mIsError, 'Projektdatei fehlt');
        mServices.Group.Stop;
      finally
        mRuntime.Free;
      end;
    finally
      mServices.Free;
    end;
  finally
    TSharedUnitListings.Clear;
    // Die gemerkten .dproj gehören dem Prozess; wie die übrigen Tests der bedingten Symbole leeren.
    TProjectConditionals.Forget;
    TDirectory.Delete(mFolder, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsTests);

end.
