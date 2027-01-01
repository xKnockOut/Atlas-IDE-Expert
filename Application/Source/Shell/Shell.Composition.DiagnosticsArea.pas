/// <summary>Teilwurzel Diagnosen der Komposition: Syntaxprüfung beim Tippen, Pull-Diagnosen und
/// Projektprüfung.</summary>
/// <remarks>
/// Teilwurzel Diagnosen der Komposition: Syntaxprüfung beim Tippen und Pull-Diagnosen mit Projektprüfung samt ihrem
/// Befund-Cache. Sie entsteht vor dem Kern; alles, was aus dem Kern, dem Index oder den Compilerläufen kommt, fragt sie
/// erst beim Aufruf. Die Projektprüfung wartet, bis der Index ganz steht, auch auf Suchpfade und Bibliothek: Vorher
/// schweigen alle Regeln, die ihn brauchen.</remarks>
unit Shell.Composition.DiagnosticsArea;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Providers.SyntaxDiagnostics,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Contract.Diagnostics,
    Adapters.Checks.ProjectFindings,
  Shell.Composition.Core,
  Core.Workspace.Folders;

type
  /// <summary>Der Kern; nil, solange er noch nicht besteht.</summary>
  TShellDiagnosticsCoreFunc = reference to function: TShellCore;
  /// <summary>Compilermeldungen zur Datei AFileName (#1247).</summary>
  TShellDiagnosticsMessagesFunc = reference to function(const AFileName: string): TArray<TCompilerMessage>;

  /// <summary>Befund-Cache der Projektprüfung; nil ohne Kern.</summary>
  TShellDiagnosticsFindingsFunc = reference to function: IProjectFindingsCache;
  /// <summary>Kurztext zu den Einstellungen aller Arbeitsbereiche; '' = unbekannt.</summary>
  TShellDiagnosticsSettingsKeyFunc = reference to function: string;

  /// <summary>Was die Diagnosen von der Komposition brauchen; die Funktionen fragen erst beim Aufruf.</summary>
  TShellDiagnosticsAreaServices = record
    Logger: ILogger;
    Transport: IJsonRpcTransport;
    Dispatcher: TJsonRpcDispatcher;
    Documents: IDocumentStore;
    /// <summary>Vorgabe-Kodierungen je Ordner (#121); nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    Core: TShellDiagnosticsCoreFunc;
    Index: TCoreFoldersIndexFunc;
    CompilerMessages: TShellDiagnosticsMessagesFunc;
    /// <summary>nil = die Projektprüfung läuft ohne Befund-Cache.</summary>
    Findings: TShellDiagnosticsFindingsFunc;
    /// <summary>Bleibt der Text gleich, prüft ApplySettings nichts neu; nil = immer.</summary>
    SettingsKey: TShellDiagnosticsSettingsKeyFunc;
    /// <summary>Ungenutzte uses (#621): dieselbe Analyse wie die uses-Aktionen.</summary>
    UsesContext: TUsesContextProvider;
    /// <summary>Unit im Diagnoselog nur anonym (#1094).</summary>
    FileLabel: TPullFileLabel;
    /// <summary>Long-Polling endet vor dem Zeitlimit des Watchdogs.</summary>
    RequestTimeout: TPullTimeout;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  /// <summary>Hält Syntaxprüfung und Pull-Diagnosen mit Projektprüfung.</summary>
  TShellDiagnosticsArea = class
  private
    FServices: TShellDiagnosticsAreaServices;
    FSyntax: TLspSyntaxDiagnostics;
    FPull: TLspPullDiagnostics;
    /// <summary>Kurztext der zuletzt übernommenen Einstellungen.</summary>
    FSettingsKey: string;
    /// <summary>True, wenn sich die Einstellungen seit dem letzten Aufruf geändert haben oder das niemand weiß.
    /// </summary>
    function SettingsDiffer: Boolean;
    /// <summary>Anbieter der Syntaxprüfung: Kern, Meldungen, Regelkontext, Prüfungen und Katalog.</summary>
    function Providers: TSyntaxDiagnosticsProviders;
    /// <summary>Schreibt einen Fehler der Syntaxprüfung ins Log.</summary>
    procedure CheckFailed(AError: Exception);
    /// <summary>Dateien der Projektprüfung.</summary>
    function CheckFiles: TArray<string>;
    /// <summary>True, solange der Index eines Projekts noch entsteht, auch während Suchpfade und Bibliothek.</summary>
    function IndexPending: Boolean;
    /// <summary>Index des Projekts für die Projektprüfung; nil, solange es keinen gibt.</summary>
    function CurrentIndex: ISymbolIndex;
    /// <summary>Schreibt AMessage ins Log.</summary>
    procedure LogInfo(const AMessage: string);
    /// <summary>Legt die Pull-Diagnosen an und verdrahtet sie.</summary>
    procedure WirePull;
    /// <summary>Verbindet die Projektprüfung mit ihrem Befund-Cache (#3957).</summary>
    procedure WireFindings;
    /// <summary>Befund-Cache der Projektprüfung; nil ohne Kern.</summary>
    function Findings: IProjectFindingsCache;
    /// <summary>Gemerkte Treffer gelten nicht mehr, auch wenn der Text gleich blieb.</summary>
    procedure ExpireFindings;
  public
    /// <summary>Legt Syntaxprüfung und Pull-Diagnosen an und meldet sie an Dokumenten und Verteiler an.</summary>
    constructor Create(const AServices: TShellDiagnosticsAreaServices);
    /// <summary>Beendet die Prüfungen, falls FreeChecks noch nicht lief.</summary>
    destructor Destroy; override;
    /// <summary>Beenden: hält die Projektprüfung an und wartet auf ihre Threads; was sie noch prüften, bleibt aus dem
    /// Befund-Cache. Muss laufen, bevor der Parser seine Anbieter (Defines, Include-Dateien, Declared) verliert.
    /// </summary>
    procedure StopChecks;
    /// <summary>Beenden: gibt Pull-Diagnosen und Syntaxprüfung frei, vor den Ordnern, denn der Hintergrund-Thread
    /// der Syntaxprüfung fragt ihre Symbole ab.</summary>
    procedure FreeChecks;
    /// <summary>Pull-Diagnosen nur für Clients, die sie können; sonst bleibt es bei publishDiagnostics (#82).
    /// Ergänzt ACapabilities um diagnosticProvider.</summary>
    procedure ApplyClientCapabilities(const AInitializeParams: TJSONObject; ACapabilities: TJSONObject);
    /// <summary>Übernimmt die Einstellungen, die die Diagnosen betreffen: checkThreads (#2952) für die
    /// Projektprüfung. Haben sich die Einstellungen geändert, prüft der Server danach gebündelt alles neu, denn Regeln
    /// und ihre Stufen können andere sein. Nach FreeChecks ohne Wirkung.</summary>
    procedure ApplySettings(const ASettings: TServerSettings);
    /// <summary>„Neu prüfen“: Alle Dateien ohne gemerkte Befunde und ohne Befund-Cache.</summary>
    procedure Recheck;
    /// <summary>AFiles haben sich auf der Platte geändert: Die Projektprüfung prüft sie und die Units, die sie
    /// verwenden, neu.</summary>
    procedure Affected(const AFiles: TArray<string>);
    /// <summary>Syntaxprüfung beim Tippen.</summary>
    property Syntax: TLspSyntaxDiagnostics read FSyntax;
    /// <summary>Pull-Diagnosen mit Projektprüfung.</summary>
    property Pull: TLspPullDiagnostics read FPull;
  end;

implementation

uses
  System.IOUtils,
  Rules.Contract.Api,
  Rules.Contract.CheckContext,
  Rules.Providers.DocumentChecks,
  Rules.Providers.CatalogInfo,
  Adapters.Lsp.RuleDiagnostics,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Text.LogMarks;

/// <summary>Zeitstempel einer Datei in Millisekunden (UTC); False, wenn sie fehlt.</summary>
function FileStampOf(const AFileName: string; out AStamp: Int64): Boolean;
begin
  Result := TFile.Exists(AFileName);
  AStamp := 0;
  if Result then
  begin
    AStamp := Round(TFile.GetLastWriteTimeUtc(AFileName) * MSecsPerDay);
  end;
end;

/// <summary>Liest eine vorhandene Datei mit erkannter Kodierung; False, wenn sie fehlt.</summary>
function ExistingFilesWith(const AEncodings: IFileEncodings): TPullReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
      AText := '';
      if Result then
      begin
        AText := TFileEncoding.LoadText(AFileName, AEncodings);
      end;
    end;
end;

{ TShellDiagnosticsArea }

constructor TShellDiagnosticsArea.Create(const AServices: TShellDiagnosticsAreaServices);
begin
  inherited Create;
  FServices := AServices;
  FSyntax := TLspSyntaxDiagnostics.Create(FServices.Documents, AServices.SourceOf, FServices.Transport, Providers);
  FSyntax.OnError := CheckFailed;
  FSyntax.Attach;
  WirePull;
end;

destructor TShellDiagnosticsArea.Destroy;
begin
  FreeChecks;
  inherited;
end;

function TShellDiagnosticsArea.Providers: TSyntaxDiagnosticsProviders;
var
  mCore: TShellDiagnosticsCoreFunc;
  mMessages: TShellDiagnosticsMessagesFunc;
  mContexts: TRuleContextProvider;
  mChecks: IRuleDocumentChecks;
  mCatalog: IRuleCatalogInfo;
begin
  mCore := FServices.Core;
  mMessages := FServices.CompilerMessages;
  Result := Default(TSyntaxDiagnosticsProviders);
  Result.Defines :=
    function(const AUri: string; out ADefines: TArray<string>): Boolean
    begin
      Result := mCore().Directives.Defines()(AUri, ADefines);
    end;
  // Sprachstand (#1126): minDelphiVersion begrenzt, was die Regeln als verfügbar ansehen.
  Result.Version :=
    function(const AUri: string): string
    begin
      Result := mCore().FileOptions.LanguageLevelFor(AUri);
    end;
  Result.BuildTarget :=
    function(const AUri: string; out APlatform, AConfig: string): Boolean
    begin
      Result := mCore().Directives.BuildTarget()(AUri, APlatform, AConfig);
    end;
  mContexts :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      Result := mCore().RuleContext.LiveRuleContextFor(AUri, AContext);
    end;
  mCatalog := TRuleCatalogInfo.Create;
  mChecks := TRuleDocumentChecks.Create(mContexts, mCatalog);
  Result.Rules := TLspRuleDiagnosticsAdapter.Wrap(mChecks);
  Result.CompilerMessages :=
    function(const AFileName: string): TArray<TCompilerMessage>
    begin
      Result := mMessages(AFileName);
    end;
  Result.UsesContext := FServices.UsesContext;
end;

procedure TShellDiagnosticsArea.CheckFailed(AError: Exception);
begin
  FServices.Logger.Error(Format('Fehler beim Prüfen der Syntax: %s: %s', [AError.ClassName,
    TLogMarks.Text(AError.Message)]));
end;

function TShellDiagnosticsArea.CheckFiles: TArray<string>;
begin
  Result := FServices.Core().CheckFiles;
end;

function TShellDiagnosticsArea.IndexPending: Boolean;
begin
  Result := FServices.Core().Workspaces.IndexPending;
end;

function TShellDiagnosticsArea.CurrentIndex: ISymbolIndex;
begin
  Result := FServices.Index();
end;

procedure TShellDiagnosticsArea.LogInfo(const AMessage: string);
begin
  FServices.Logger.Info(AMessage);
end;

procedure TShellDiagnosticsArea.WirePull;
var
  mPull: TLspPullDiagnostics;
begin
  FPull := TLspPullDiagnostics.Create(FServices.Documents, FSyntax, FServices.Transport, CheckFiles, FileStampOf,
    ExistingFilesWith(FServices.Encodings));
  mPull := FPull;
  FPull.Busy := IndexPending;
  FPull.FileLabel := FServices.FileLabel;
  FPull.RequestTimeout := FServices.RequestTimeout;
  FPull.Attach(FServices.Dispatcher);
  // Als anonyme Methode statt der Methode selbst: Free Pascal (Linux-Bau) bricht an der Zuweisung einer
  // Methode an eine Methodenreferenz intern ab.
  FSyntax.OnPullChanged :=
    procedure
    begin
      mPull.Changed;
    end;
  // Neue Compilermeldungen (#1247): nur ihre Dateien neu prüfen, nicht alle Units.
  FSyntax.OnPullFilesChanged :=
    procedure(AFiles: TArray<string>)
    begin
      mPull.FilesChanged(AFiles);
    end;
  // Nach dem Speichern prüft die Projektprüfung auch die Units, die die Datei in uses haben (#1247).
  FPull.UseIndex(CurrentIndex);
  FPull.Check.OnLog := LogInfo;
  WireFindings;
end;

procedure TShellDiagnosticsArea.WireFindings;
begin
  // Vor jeder neuen Prüfung aller Dateien (Einstellungen, Index, Typen der IDE), auch ohne Pull-Modus.
  FSyntax.OnRefresh :=
    procedure
    begin
      ExpireFindings;
    end;
  FPull.Check.RunStarted :=
    procedure(ARun: Integer)
    begin
      if Findings <> nil then
      begin
        Findings.BeginRun(ARun);
      end;
    end;
  FPull.Check.BeforeFile :=
    procedure
    begin
      if Findings <> nil then
      begin
        Findings.Prepare;
      end;
    end;
  FPull.Check.RunFinished :=
    procedure(ARun: Integer)
    begin
      if Findings <> nil then
      begin
        Findings.EndRun(ARun);
      end;
    end;
end;

function TShellDiagnosticsArea.Findings: IProjectFindingsCache;
begin
  Result := nil;
  if Assigned(FServices.Findings) then
  begin
    Result := FServices.Findings();
  end;
end;

procedure TShellDiagnosticsArea.ExpireFindings;
begin
  if Assigned(FServices.Core) and (FServices.Core() <> nil) then
  begin
    FServices.Core().RuleContext.Expire;
  end;
end;

procedure TShellDiagnosticsArea.Recheck;
begin
  if FPull = nil then
  begin
    Exit;
  end;
  ExpireFindings;
  if Findings <> nil then
  begin
    Findings.Forget;
  end;
  FPull.Changed;
end;

procedure TShellDiagnosticsArea.Affected(const AFiles: TArray<string>);
begin
  if FPull = nil then
  begin
    Exit;
  end;
  ExpireFindings;
  if Findings <> nil then
  begin
    Findings.Invalidate;
  end;
  FPull.Check.Affected(AFiles, True);
end;

procedure TShellDiagnosticsArea.StopChecks;
var
  mFindings: IProjectFindingsCache;
begin
  // Zuerst: Ein Prüfthread, der gerade den Stand des Projekts bildet, soll das Beenden nicht aufhalten.
  mFindings := Findings;
  if mFindings <> nil then
  begin
    mFindings.Cancel;
  end;
  if FPull <> nil then
  begin
    FPull.Check.Stop;
  end;
end;

procedure TShellDiagnosticsArea.FreeChecks;
var
  mFindings: IProjectFindingsCache;
begin
  StopChecks;
  mFindings := Findings;
  // Eine gebündelte Neuprüfung meldet sich bei den Pull-Diagnosen.
  if FSyntax <> nil then
  begin
    FSyntax.StopRefresh;
  end;
  FreeAndNil(FPull);
  FreeAndNil(FSyntax);
  if mFindings <> nil then
  begin
    mFindings.Close;
  end;
end;

function TShellDiagnosticsArea.SettingsDiffer: Boolean;
var
  mKey: string;
begin
  mKey := '';
  if Assigned(FServices.SettingsKey) then
  begin
    mKey := FServices.SettingsKey();
  end;
  Result := (mKey = '') or (mKey <> FSettingsKey);
  FSettingsKey := mKey;
end;

procedure TShellDiagnosticsArea.ApplySettings(const ASettings: TServerSettings);
begin
  if FPull <> nil then
  begin
    FPull.Check.Threads := ASettings.CheckThreads;
  end;
  // Der Text der Dateien bleibt gleich: Ohne das zeigte eine geöffnete Datei bis zum nächsten Tippen die Befunde der
  // alten Einstellungen, und die Projektprüfung liefe gar nicht neu.
  if SettingsDiffer and (FSyntax <> nil) then
  begin
    FSyntax.RefreshLater;
  end;
end;

procedure TShellDiagnosticsArea.ApplyClientCapabilities(const AInitializeParams: TJSONObject;
  ACapabilities: TJSONObject);
begin
  if TLspPullProtocol.ClientSupportsPull(AInitializeParams) then
  begin
    ACapabilities.AddPair('diagnosticProvider', TLspPullProtocol.Capability);
    FPull.RefreshSupport := TLspPullProtocol.ClientSupportsRefresh(AInitializeParams);
    FSyntax.PullMode := True;
  end;
end;

end.
