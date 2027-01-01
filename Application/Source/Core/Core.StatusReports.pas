/// <summary>Status des Servers, Fehlerbericht, Diagnosepaket und Bericht aller Index-Lücken.</summary>
/// <remarks>
/// Host-Rolle Core: Status des Servers (#28, #1356), Fehlerbericht (#108), Diagnosepaket (#1356) und die Berichte
/// hinter dem Statusfeld der Einrichtung (atlas.server.indexCoverage): alle Index-Lücken (#2993) oder mit
/// section=resolution die Auflösungsgüte je Unit (#3958, im Hintergrund gezählt). Die
/// Komposition reicht Index, Dokumente, Arbeitsbereiche (unter ihrer Sperre), Protokoll, Mitschnitt und die
/// Zustände von Compiler, Prüflauf und Index-Warteschlange als Dienste herein.</remarks>
unit Core.StatusReports;

interface

uses
  System.JSON,
  System.Diagnostics,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.JsonRpc.ServerStatus,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Text.LogMarks,
  Core.Workspace,
  Core.IndexGapStatus,
  Core.IndexResolutionStatus,
  Core.StatusReports.Services;

type
  /// <summary>Status, Prozesse, Fehlerbericht und Diagnosepaket.</summary>
  TCoreStatusReports = class
  private
    FServices: TCoreStatusServices;
    FStartedAt: TDateTime;
    FUptime: TStopwatch;
    /// <summary>Lücken im Index für den Status (#2993), nach der Generation des Index gemerkt.</summary>
    FIndexGaps: TCoreIndexGapStatus;
    /// <summary>Auflösungsgüte für den Status (#3958), im Hintergrund gezählt.</summary>
    FIndexResolution: TCoreIndexResolutionStatus;
    /// <summary>Ordner aller Arbeitsbereiche.</summary>
    function WorkspaceRoots: TArray<string>;
    /// <summary>Protokoll der Sitzung, mit AAnonymize über den Anonymisierer, sonst im Klartext.</summary>
    function SessionLines(AAnonymize: Boolean): TArray<string>;
    /// <summary>Ersatz eines Namens oder Pfads im anonymen Status (Anonymisierer des Servers).</summary>
    function AnonymousMap: TLogMarkMap;
    /// <summary>Stand des Servers für den Statusbericht.</summary>
    function CollectStatus: TServerStatus;
    /// <summary>Ergänzt AStatus um Speicher, Caches und Warteschlangen.</summary>
    procedure CollectDiagnosticsStatus(var AStatus: TServerStatus);
    /// <summary>Bericht über die Konfiguration der Arbeitsbereiche als JSON-Text.</summary>
    function ConfigurationReport: string;
    /// <summary>Füllt den Eintrag AItem darin für AWorkspace; nur unter der Sperre der Arbeitsbereiche.</summary>
    procedure FillConfiguration(AItem: TJSONObject; AWorkspace: TCoreWorkspace);
    /// <summary>Befehl Fehlerbericht.</summary>
    function BugReport(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Diagnosepaket.</summary>
    function DiagnosticPackage(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Namensräume aller Arbeitsbereiche für kurze Unit-Namen (#2993) und der Index-Cache, neben dem die
    /// gezählte Auflösung liegt (#3958): zuerst einer, den dieser Prozess schreiben darf.</summary>
    function CoverageScope: TIndexResolutionScope;
    /// <summary>Zählung der Auflösung mit dem Text geöffneter Dokumente, sonst der Datei.</summary>
    function NewIndexResolution: TCoreIndexResolutionStatus;
    /// <summary>atlas.server.indexCoverage: {"markdown": Bericht aller Lücken}, mit dem Argument
    /// {"section": "resolution"} {"markdown": Auflösung je Unit, "state": "fresh", "stale" oder "pending"}. Gilt auch
    /// ohne index.coverage, wie get_index_coverage.</summary>
    function IndexCoverage(const AArguments: TJSONArray): TJSONValue;
  public const
    cIndexCoverageCommand = 'atlas.server.indexCoverage';
  public
    /// <summary>Status mit den Diensten AServices; die Laufzeit zählt ab hier.</summary>
    constructor Create(const AServices: TCoreStatusServices);
    destructor Destroy; override;
    /// <summary>Beenden: bricht die Zählung der Auflösungsgüte ab und wartet auf sie. Muss laufen, bevor der Parser
    /// seine Anbieter verliert und die Arbeitsbereiche ihre Sperre des Index-Caches.</summary>
    procedure StopCounting;
    /// <summary>Fehlerbericht und Diagnosepaket, nebenläufig (#874).</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Status als JSON und ins Log.</summary>
    function StatusJson(AAnonymize: Boolean): TJSONObject;
    /// <summary>Ausführlicher Status für die Statusdatei (#1356, #1901): Wurzeln, Status im Klartext (gehört dem
    /// Aufrufer) und Zustand; ohne Protokollzeile, weil TServerStatusHeartbeat ihn alle paar Sekunden holt.</summary>
    function FileDetails: TServerDetails;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Product.Version,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Scheduler,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Diagnostics.ShutdownLeaks,
  Atlas.Common.Diagnostics.BugReport,
  Atlas.Common.Diagnostics.ServerPackage,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Projects.PackageLocator,
  Atlas.Text.Anonymize,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Framework.Server,
  Core.Bootstrap,
  Core.DocBrowser.TreeJob;

const
  /// <summary>So viele Zeilen des Protokolls im Fehlerbericht (#108); das Diagnosepaket nimmt alle (#1356).</summary>
  cBugReportLogLines = 200;
  /// <summary>Argument von atlas.server.indexCoverage für die Auflösungsgüte (#3958), wie bei get_index_coverage.
  /// </summary>
  cResolutionSection = 'resolution';
  /// <summary>Wie aktuell die gezählte Auflösung ist, für "state".</summary>
  cResolutionStates: array[TDocTreeState] of string = ('pending', 'stale', 'fresh');

/// <summary>Die letzten ACount Einträge von ALines.</summary>
function LastLines(const ALines: TArray<string>; ACount: Integer): TArray<string>;
begin
  if Length(ALines) <= ACount then
  begin
    Result := ALines;
    Exit;
  end;
  Result := Copy(ALines, Length(ALines) - ACount, ACount);
end;

/// <summary>Optionen des Fehlerberichts aus dem ersten Argument: anonymize, client, target.</summary>
procedure ReadBugReportOptions(const AArguments: TJSONArray; var AInput: TBugReportInput; out ATarget: string);
var
  mOptions: TJSONObject;
begin
  ATarget := '';
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    Exit;
  end;
  mOptions := TJSONObject(AArguments.Items[0]);
  if mOptions.GetValue('anonymize') is TJSONBool then
  begin
    AInput.Anonymize := TJSONBool(mOptions.GetValue('anonymize')).AsBoolean;
  end;
  if mOptions.GetValue('client') is TJSONString then
  begin
    AInput.Client := mOptions.GetValue('client').Value;
  end;
  if mOptions.GetValue('target') is TJSONString then
  begin
    ATarget := mOptions.GetValue('target').Value;
  end;
end;

/// <summary>Optionen des Diagnosepakets aus dem ersten Argument: anonymize, traceMinutes.</summary>
procedure ReadPackageOptions(const AArguments: TJSONArray; var AInput: TServerPackageInput);
var
  mOptions: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    Exit;
  end;
  mOptions := TJSONObject(AArguments.Items[0]);
  if mOptions.GetValue('anonymize') is TJSONBool then
  begin
    AInput.Anonymize := TJSONBool(mOptions.GetValue('anonymize')).AsBoolean;
  end;
  if mOptions.GetValue('traceMinutes') is TJSONNumber then
  begin
    AInput.TraceMinutes := TJSONNumber(mOptions.GetValue('traceMinutes')).AsInt;
  end;
end;

/// <summary>JSON aus AText, sonst der Text als Zeichenkette; leer als null.</summary>
function JsonOrText(const AText: string): TJSONValue;
begin
  Result := nil;
  if AText.Trim <> '' then
  begin
    Result := TJSONObject.ParseJSONValue(AText);
  end;
  if (Result = nil) and (AText.Trim <> '') then
  begin
    Result := TJSONString.Create(AText);
  end;
  if Result = nil then
  begin
    Result := TJSONNull.Create;
  end;
end;

/// <summary>Wirksame Einstellungen eines Arbeitsbereichs für den Fehlerbericht.</summary>
function EffectiveSettings(const ASettings: TServerSettings): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('delphiVersion', ASettings.DelphiVersion);
  Result.AddPair('language', ASettings.Language);
  Result.AddPair('defaultEncoding', TJSONNumber.Create(ASettings.DefaultEncoding));
  Result.AddPair('project', ASettings.Project);
  Result.AddPair('config', ASettings.Config);
  Result.AddPair('platform', ASettings.Platform);
  Result.AddPair('profile', ASettings.Profile);
  Result.AddPair('rules', TJSONNumber.Create(Length(ASettings.Rules)));
  Result.AddPair('excludeTests', TJSONBool.Create(ASettings.ExcludeTests));
  Result.AddPair('exclude', TJSONNumber.Create(Length(ASettings.Exclude)));
end;

{ TCoreStatusReports }

constructor TCoreStatusReports.Create(const AServices: TCoreStatusServices);
begin
  inherited Create;
  FServices := AServices;
  FStartedAt := Now;
  FUptime := TStopwatch.StartNew;
  FIndexGaps := TCoreIndexGapStatus.Create;
  FIndexResolution := NewIndexResolution;
end;

destructor TCoreStatusReports.Destroy;
begin
  FreeAndNil(FIndexResolution);
  FreeAndNil(FIndexGaps);
  inherited Destroy;
end;

procedure TCoreStatusReports.StopCounting;
begin
  FIndexResolution.Stop;
end;

function TCoreStatusReports.WorkspaceRoots: TArray<string>;
var
  mRoots: TArray<string>;
begin
  mRoots := nil;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        mRoots := mRoots + [mWorkspace.Root];
      end;
    end);
  Result := mRoots;
end;

function TCoreStatusReports.SessionLines(AAnonymize: Boolean): TArray<string>;
var
  mAnonymizer: ILogAnonymizer;
  mIndex: Integer;
  mRoots: TArray<string>;
begin
  // Die Zeilen tragen Kennzeichen für Namen, Pfade und fremden Text (#1478): anonym über den Anonymisierer des
  // Servers (dieselben name#N wie im Status und in --log), sonst im Klartext.
  Result := FServices.RecentLog();
  mAnonymizer := nil;
  mRoots := nil;
  if AAnonymize then
  begin
    mAnonymizer := FServices.Anonymizer();
    mRoots := WorkspaceRoots;
  end;
  for mIndex := 0 to High(Result) do
  begin
    if mAnonymizer <> nil then
    begin
      Result[mIndex] := mAnonymizer.Anonymize(Result[mIndex]);
    end
    else if AAnonymize then
    begin
      Result[mIndex] := TTextAnonymizer.RedactMarks(Result[mIndex], mRoots);
    end
    else
    begin
      Result[mIndex] := TLogMarks.Plain(Result[mIndex]);
    end;
  end;
end;

function TCoreStatusReports.AnonymousMap: TLogMarkMap;
var
  mAnonymizer: ILogAnonymizer;
  mRoots: TArray<string>;
begin
  mAnonymizer := FServices.Anonymizer();
  mRoots := WorkspaceRoots;
  Result :=
    function(AKind: TLogMarkKind; const AValue: string): string
    begin
      if mAnonymizer <> nil then
      begin
        Result := mAnonymizer.Anonymize(TLogMarks.Mark(AKind, AValue));
      end
      else
      begin
        Result := TTextAnonymizer.RedactMarks(TLogMarks.Mark(AKind, AValue), mRoots);
      end;
    end;
end;

/// <summary>Kennzeichnet AValue nach seiner Art, für die Protokollzeile des Status.</summary>
function MarkValue(AKind: TLogMarkKind; const AValue: string): string;
begin
  Result := TLogMarks.Mark(AKind, AValue);
end;

function TCoreStatusReports.CollectStatus: TServerStatus;
var
  mDocument: ITextDocument;
  mStatus: TServerStatus;
  mCoverage: Boolean;
  mScope: TIndexResolutionScope;
begin
  mStatus := Default(TServerStatus);
  mCoverage := False;
  mStatus.Units := FServices.Index.UnitCount;
  mStatus.Symbols := FServices.Index.SymbolCount;
  mStatus.MemoryBytes := TShutdownLeaks.AllocatedBytes;
  mStatus.IndexBytes := FServices.Index.MemoryBytes;
  mStatus.CompactUnits := FServices.Index.CompactCount;
  mStatus.OffloadedUnits := FServices.Index.OffloadedCount;
  mStatus.DiskBytes := TIndexCacheDirectory.TotalSize(TIndexCacheDirectory.DefaultRoot);
  mStatus.BudgetBytes := FServices.Index.Budget;
  for mDocument in FServices.Documents.Documents do
  begin
    mStatus.DocumentBytes := mStatus.DocumentBytes + Length(mDocument.Text) * SizeOf(Char);
  end;
  // Unter der Sperre der Arbeitsbereiche: Projektwahl (#46), aktiv in der IDE und per selectProject ausgewählt.
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        mStatus.Workspaces := mStatus.Workspaces + [mWorkspace.IndexStatus];
        mStatus.Workspaces[High(mStatus.Workspaces)].Active := (mWorkspace.State.ProjectFileName <> '') and
          TPathKeys.Same(mWorkspace.State.ProjectFileName, FServices.ActiveProject());
        mStatus.Workspaces[High(mStatus.Workspaces)].Selected := FServices.IsSelectedProject(mWorkspace);
        // index.coverage (#2993): gilt, sobald ein Arbeitsbereich es will.
        mCoverage := mCoverage or mWorkspace.Configuration.Settings.IndexCoverage;
      end;
    end);
  if mCoverage then
  begin
    mScope := CoverageScope;
    FIndexGaps.Fill(FServices.Index, mScope.Namespaces, mStatus);
    FIndexResolution.Fill(FServices.Index, mScope, mStatus);
  end;
  mStatus.Requests := FServices.Statistics.Snapshot;
  FServices.CompilerStatus(mStatus);
  CollectDiagnosticsStatus(mStatus);
  Result := mStatus;
end;

procedure TCoreStatusReports.CollectDiagnosticsStatus(var AStatus: TServerStatus);
var
  mParts: TIndexMemoryParts;
  mTrees: TSyntaxTreeCacheStats;
  mIndexQueue: TIndexSchedulerQueue;
  mWorkspace: TWorkspaceStatus;
begin
  // Fenster „Atlas-Server“ (#1356): Prozess, Speicher je Bereich, Prüflauf, Warteschlangen, Cache-Treffer.
  AStatus.ProcessId := TServerPlatform.CurrentProcessId;
  AStatus.Version := TProductVersion.cVersion;
  AStatus.Started := FStartedAt;
  AStatus.UptimeMs := FUptime.ElapsedMilliseconds;
  mParts := FServices.Index.MemoryParts;
  mTrees := TSyntaxTreeCache.Stats;
  AStatus.Memory.Symbols := mParts.ProjectBytes;
  AStatus.Memory.Usages := mParts.UsageBytes;
  AStatus.Memory.LibraryUnits := mParts.LibraryBytes;
  AStatus.Memory.TreeCache := mTrees.Bytes;
  AStatus.Memory.Documents := AStatus.DocumentBytes;
  AStatus.Memory.Packages := TPackageCompiledFiles.Bytes;
  AStatus.Memory.Total := AStatus.MemoryBytes;
  AStatus.Memory.Budget := AStatus.BudgetBytes;
  AStatus.IndexCacheHitPercent := TServerStatus.CacheHitPercent(AStatus.Workspaces);
  AStatus.TreeCacheHitPercent := mTrees.HitPercent;
  AStatus.TreeCacheTrees := mTrees.Trees;
  FServices.CheckStatus(AStatus);
  mIndexQueue := FServices.IndexQueue();
  AStatus.Queue.IndexWaiting := mIndexQueue.Waiting;
  AStatus.Queue.IndexRunning := mIndexQueue.Running;
  AStatus.Queue.OldestWaitMs := Max(mIndexQueue.OldestWaitMs, AStatus.Queue.OldestWaitMs);
  // Zustand: lädt, solange ein Arbeitsbereich seinen Index aufbaut; prüft, solange ein Prüflauf aktiv ist.
  AStatus.State := TServerStatus.cStateReady;
  if AStatus.CheckRun.Active then
  begin
    AStatus.State := TServerStatus.cStateChecking;
  end;
  for mWorkspace in AStatus.Workspaces do
  begin
    if mWorkspace.LastIndexMs < 0 then
    begin
      AStatus.State := TServerStatus.cStateLoading;
    end;
  end;
end;

procedure TCoreStatusReports.FillConfiguration(AItem: TJSONObject; AWorkspace: TCoreWorkspace);
var
  mChoice: TJSONObject;
  mStatus: TWorkspaceStatus;
begin
  AItem.AddPair('root', AWorkspace.Root);
  AItem.AddPair('file', ExtractFileName(AWorkspace.Configuration.Files.Read));
  AItem.AddPair('fileContent', JsonOrText(AWorkspace.Configuration.Texts.Workspace));
  AItem.AddPair('effective', EffectiveSettings(AWorkspace.Configuration.Settings));
  // Projektwahl (#46): geladen, gewählt, aktiv, ausgewählt; Vorrang atlas.json < selectBuild < IDE.
  mStatus := AWorkspace.IndexStatus;
  mChoice := TJSONObject.Create;
  AItem.AddPair('projectChoice', mChoice);
  mChoice.AddPair('project', mStatus.Project);
  mChoice.AddPair('config', mStatus.Config);
  mChoice.AddPair('platform', mStatus.Platform);
  mChoice.AddPair('buildChosen', TJSONBool.Create(mStatus.BuildChosen));
  mChoice.AddPair('active', TJSONBool.Create((mStatus.Project <> '') and
    TPathKeys.Same(mStatus.Project, FServices.ActiveProject())));
  mChoice.AddPair('selected', TJSONBool.Create(FServices.IsSelectedProject(AWorkspace)));
end;

function TCoreStatusReports.ConfigurationReport: string;
var
  mRoot: TJSONObject;
  mItems: TJSONArray;
begin
  mRoot := TJSONObject.Create;
  try
    // Eingaben der Schichtung (Editor, dann atlas.json mit Vorrang) und die wichtigsten Ergebnisse.
    mRoot.AddPair('editor', JsonOrText(FServices.EditorSettings()));
    mItems := TJSONArray.Create;
    mRoot.AddPair('workspaces', mItems);
    FServices.VisitWorkspaces(
      procedure(const AWorkspaces: TArray<TCoreWorkspace>)
      var
        mWorkspace: TCoreWorkspace;
        mItem: TJSONObject;
      begin
        for mWorkspace in AWorkspaces do
        begin
          mItem := TJSONObject.Create;
          mItems.AddElement(mItem);
          FillConfiguration(mItem, mWorkspace);
        end;
      end);
    Result := mRoot.Format(2);
  finally
    mRoot.Free;
  end;
end;

function TCoreStatusReports.BugReport(const AArguments: TJSONArray): TJSONValue;
var
  mInput: TBugReportInput;
  mTarget, mText: string;
  mAnswer: TJSONObject;
begin
  mInput := Default(TBugReportInput);
  mInput.Anonymize := True;
  ReadBugReportOptions(AArguments, mInput, mTarget);
  mInput.ServerVersion := TProductVersion.cVersion;
  mInput.Created := Now;
  mInput.Configuration := ConfigurationReport;
  mInput.LogLines := LastLines(SessionLines(mInput.Anonymize), cBugReportLogLines);
  mInput.Requests := FServices.Statistics.Recent;
  mInput.Workspaces := WorkspaceRoots;
  mInput.Identity := TProcessInfo.IdentityNames;
  mText := TBugReport.Build(mInput);
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('text', mText);
  if mTarget <> '' then
  begin
    ForceDirectories(ExtractFileDir(mTarget));
    TAtomicFile.WriteText(mTarget, mText, TEncoding.UTF8);
    mAnswer.AddPair('file', mTarget);
  end;
  FServices.Logger.Info('Fehlerbericht erstellt');
  Result := mAnswer;
end;

function TCoreStatusReports.DiagnosticPackage(const AArguments: TJSONArray): TJSONValue;
var
  mInput: TServerPackageInput;
  mStatus: TJSONObject;
begin
  mInput := Default(TServerPackageInput);
  mInput.Anonymize := True;
  mInput.TraceMinutes := TServerPackage.cDefaultTraceMinutes;
  ReadPackageOptions(AArguments, mInput);
  mStatus := StatusJson(mInput.Anonymize);
  try
    mInput.StatusJson := mStatus.ToJSON([]);
  finally
    mStatus.Free;
  end;
  mInput.LogLines := SessionLines(mInput.Anonymize);
  mInput.Tracing := FServices.TraceLines(mInput.TraceMinutes, mInput.TraceLines);
  mInput.Workspaces := WorkspaceRoots;
  mInput.Identity := TProcessInfo.IdentityNames;
  // Aufrufstatistik der KI-Assistenten am selben Ordner (#2611).
  mInput.McpStatistics := TServerPackage.McpSectionsIn(TIndexCacheDirectory.DefaultRoot, mInput.Workspaces, Now);
  Result := TServerPackage.ToJson(TServerPackage.Build(mInput));
  FServices.Logger.Info('Diagnosepaket des Servers erstellt');
end;

procedure TCoreStatusReports.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(TServerPackage.cCommand, DiagnosticPackage);
  ARegistrar.RegisterConcurrent(TBugReport.cCommand, BugReport);
  ARegistrar.RegisterConcurrent(cIndexCoverageCommand, IndexCoverage);
end;

function TCoreStatusReports.NewIndexResolution: TCoreIndexResolutionStatus;
var
  mDocuments: IDocumentStore;
  mEncodings: IFileEncodings;
begin
  mDocuments := FServices.Documents;
  mEncodings := FServices.Encodings;
  Result := TCoreIndexResolutionStatus.Create(
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(mDocuments, AFileName, mEncodings, AText);
    end);
end;

function TCoreStatusReports.CoverageScope: TIndexResolutionScope;
var
  mScope: TIndexResolutionScope;
begin
  mScope := TIndexResolutionScope.Create(nil);
  mScope.SourceOf := FServices.SourceOf;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
      mFile: string;
    begin
      for mWorkspace in AWorkspaces do
      begin
        mScope.Namespaces := mScope.Namespaces + mWorkspace.State.Namespaces;
        mFile := mWorkspace.Cache.Files.ProjectFile;
        if (mFile <> '') and ((mScope.CacheFile = '') or (not mScope.Writes and mWorkspace.Cache.Writes)) then
        begin
          mScope.CacheFile := mFile;
          mScope.Writes := mWorkspace.Cache.Writes;
        end;
      end;
    end);
  Result := mScope;
end;

function TCoreStatusReports.IndexCoverage(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
  mScope: TIndexResolutionScope;
  mReport: TIndexResolutionReport;
  mLibraryNames: TLibraryNameStage;
begin
  mScope := CoverageScope;
  mAnswer := TJSONObject.Create;
  if (AArguments <> nil) and (AArguments.Count > 0) and
    SameText(TJsonRead.Text(TJsonRead.AsObject(AArguments.Items[0]), 'section'), cResolutionSection) then
  begin
    mReport := FIndexResolution.Report(FServices.Index, mScope);
    TJsonBuild.AddText(mAnswer, 'markdown', mReport.Markdown);
    TJsonBuild.AddText(mAnswer, 'state', cResolutionStates[mReport.State]);
  end
  else
  begin
    mLibraryNames := Default(TLibraryNameStage);
    if Assigned(FServices.LibraryNames) then
    begin
      mLibraryNames := FServices.LibraryNames();
    end;
    TJsonBuild.AddText(mAnswer, 'markdown', FIndexGaps.Report(FServices.Index, mScope.Namespaces, mLibraryNames));
  end;
  Result := mAnswer;
end;

function TCoreStatusReports.StatusJson(AAnonymize: Boolean): TJSONObject;
var
  mStatus: TServerStatus;
begin
  mStatus := CollectStatus;
  // Namen und Pfade gekennzeichnet: Das Log schreibt sie anonym, das Ausgabefenster im Klartext (#1478).
  FServices.Logger.Info('Status:' + sLineBreak + mStatus.Mapped(MarkValue).ToMarkdown);
  if AAnonymize then
  begin
    // Ordner, Projekt, Caches, eigene Konfiguration und langsame Units, nicht nur die Units (#1478).
    mStatus := mStatus.Mapped(AnonymousMap());
  end;
  Result := mStatus.ToJson;
end;

function TCoreStatusReports.FileDetails: TServerDetails;
var
  mStatus: TServerStatus;
begin
  // Für get_server_status und AtlasMonitor: dieselben Zahlen wie das Fenster, nur lokal und nie anonym.
  mStatus := CollectStatus;
  Result := Default(TServerDetails);
  Result.Roots := WorkspaceRoots;
  Result.State := mStatus.State;
  Result.Status := mStatus.ToJson;
end;

end.
