/// <summary>Host der Schnellbefehle: legt den Adapter an und beantwortet seine Fragen.</summary>
/// <remarks>
/// Internals-Rolle Shell: der Host der Schnellbefehle (#297). Legt TSlashHostAdapter an und beantwortet dessen
/// Fragen: Kopfvorlage (#56), Einstellungen slashCommands.* (#299, #304), Testunit für /test (#295),
/// Regeltreffer einer Zeile für /ignore, /fix und /explain (#297, #300). Die Komposition reicht Ordner,
/// Quelltext, Einstellungen, Prüfkontext und uses-Umfeld als Dienste herein.</remarks>
unit Shell.Composition.Slash;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Configuration.Contract,
  Editing.Contract,
  Rules.Contract.CheckContext,
  Editing.Contract.Options,
  Adapters.Editing.SlashHost,
  Lsp.Contract.Editor;

type
  TShellSlashSettingsFunc = reference to function(const AUri: string): TServerSettings;
  /// <summary>Einstellungen des Ordners von AUri; False ohne Ordner.</summary>
  TShellSlashWorkspaceSettingsFunc = reference to function(const AUri: string;
    out ASettings: TServerSettings): Boolean;

  /// <summary>Was der Host der Schnellbefehle von der Komposition braucht.</summary>
  TShellSlashServices = record
    Transport: IJsonRpcTransport;
    Logger: ILogger;
    Dispatcher: TJsonRpcDispatcher;
    WorkspaceOf: TWorkspaceOfFunc;
    ReadText: TReadTextFunc;
    /// <summary>Kann der Client applyEdit (#397)?</summary>
    ClientAppliesEdits: TFunc<Boolean>;
    /// <summary>Neu laden nur im Thread der Nachrichtenschleife.</summary>
    RunInLoop: TJsonRpcScheduler;
    /// <summary>Wirksame Einstellungen zur Datei, ohne Ordner die losen.</summary>
    SettingsFor: TShellSlashSettingsFunc;
    WorkspaceSettingsOf: TShellSlashWorkspaceSettingsFunc;
    /// <summary>Testunit zu einer Unit für /test (#295).</summary>
    TestUnitFor: TSlashTestUnitFunc;
    RuleContextFor: TRuleContextProvider;
    UsesContextFor: TSlashUsesContextFunc;
  end;

  /// <summary>Host der Schnellbefehle mit seinen Quellen. Lebt länger als jeder Nutzer des Hosts.</summary>
  TShellSlash = class
  private
    FServices: TShellSlashServices;
    FOptions: IEditingOptions;
    FHost: ISlashHost;
    FResourceStringWrite: TLspResourceStringWrite;
    /// <summary>Kopfvorlage für neue Units zur Datei AUri; '' ohne Arbeitsbereich.</summary>
    function HeaderTemplateOf(const AUri: string): string;
    /// <summary>Wert der Einstellung slashCommands.AName für die Datei AUri.</summary>
    function SettingOf(const AUri, AName: string): string;
    /// <summary>Befunde in Zeile ALine der Datei AUri in AFindings; False ohne Regelkontext.</summary>
    function FindingsAt(const AUri, AText: string; ALine: Integer; out AFindings: TArray<TSlashFinding>): Boolean;
  public
    /// <summary>Host der Schnellbefehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellSlashServices);
    destructor Destroy; override;
    /// <summary>Kennungen der Prüfregeln, die in Zeile ALine von AText treffen (/ignore, #297); False ohne
    /// Prüfregeln für die Datei.</summary>
    function RuleIdsAt(const AUri, AText: string; ALine: Integer; out AIds: TArray<string>): Boolean;
    /// <summary>Host der Schnellbefehle für Editing.</summary>
    property Host: ISlashHost read FHost;
    /// <summary>Schreibt einen resourcestring in eine andere Unit (#473); über den Host.</summary>
    property ResourceStringWrite: TLspResourceStringWrite read FResourceStringWrite;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract.Api,
  Rules.Contract.Checks,
  Shell.Composition.Rules,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Editing.Composition;

/// <summary>Schreibt eine resourcestring-Unit (#473) über den Slash-Host AHost. Eigene Routine, damit die Closure
/// nur AHost einfängt.</summary>
function ResourceStringWriteFor(const AHost: ISlashHost): TLspResourceStringWrite;
begin
  Result :=
    procedure(const AFileName, ANewText: string; const AEdit: TTextEdit)
    begin
      (AHost as TSlashHostAdapter).EditFile(TDocumentUris.FromPath(AFileName), AFileName, ANewText, AEdit);
    end;
end;

{ TShellSlash }

constructor TShellSlash.Create(const AServices: TShellSlashServices);
var
  mHost: TSlashHostAdapter;
begin
  inherited Create;
  FServices := AServices;
  FOptions := TEditingComposition.Options;
  mHost := TSlashHostAdapter.Create(TSlashHostSources.New(FServices.WorkspaceOf, FServices.ReadText,
    HeaderTemplateOf), FServices.Transport, FServices.Logger, FServices.Dispatcher, FServices.ClientAppliesEdits);
  // Die Schnittstelle hält den Host am Leben.
  FHost := mHost;
  mHost.RunInLoop := FServices.RunInLoop;
  // Testunit für /test (#295): dieselbe Suche wie die Code-Aktion aus #274.
  mHost.TestUnitOf := FServices.TestUnitFor;
  // Protokollaufruf (#304) und Palettenseite (#299) aus der atlas.json des Ordners.
  mHost.SettingOf := SettingOf;
  // /ignore und /sortuses (#297): Regeltreffer der Zeile und ungenutzte uses.
  mHost.RuleIdsOf := RuleIdsAt;
  mHost.UsesContextOf := FServices.UsesContextFor;
  mHost.FindingsOf := FindingsAt;
  FResourceStringWrite := ResourceStringWriteFor(FHost);
end;

destructor TShellSlash.Destroy;
begin
  FResourceStringWrite := nil;
  FHost := nil;
  inherited Destroy;
end;

function TShellSlash.HeaderTemplateOf(const AUri: string): string;
var
  mSettings: TServerSettings;
begin
  if not FServices.WorkspaceSettingsOf(AUri, mSettings) then
  begin
    Result := '';
    Exit;
  end;
  // Eigene Vorlage der Schnellbefehle, sonst die der Regel file-header (#56).
  Result := FOptions.HeaderTemplate(mSettings);
  if Result = '' then
  begin
    Result := TShellRules.Settings.HeaderTemplate(mSettings);
  end;
end;

function TShellSlash.SettingOf(const AUri, AName: string): string;
begin
  Result := FOptions.SlashSetting(FServices.SettingsFor(AUri), AName);
end;

function TShellSlash.FindingsAt(const AUri, AText: string; ALine: Integer;
  out AFindings: TArray<TSlashFinding>): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mChecks: IRuleChecks;
  mCatalog: IRuleCatalogInfo;
  mFinding: TRuleFinding;
  mItem: TSlashFinding;
  mAction: TCodeAction;
begin
  AFindings := nil;
  Result := FServices.RuleContextFor(AUri, mContext);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText);
  // Erklärung in der Sprache der Texte (#1458); der geteilte Katalog gehört dem Prozess.
  mCatalog := TShellRules.Catalog;
  mChecks := TShellRules.Checks;
  try
    for mFinding in mChecks.Findings(mContext, AText, TSyntaxTree.HandleOf(mTree)) do
    begin
      if (mFinding.Range.StartPos.Line <> ALine) or SameText(mFinding.RuleId, 'slash-command') then
      begin
        Continue;
      end;
      mItem := Default(TSlashFinding);
      mItem.RuleId := mFinding.RuleId;
      mItem.Message := mFinding.Message;
      mItem.Explanation := mCatalog.Explanation(mFinding.RuleId);
      // Nur als sicher markierte Korrekturen, wie beim Speichern (#182).
      if mChecks.SafeFix(mFinding, mAction) then
      begin
        mItem.SafeFix := mAction.Edits;
      end;
      AFindings := AFindings + [mItem];
    end;
  finally
    mTree.Free;
  end;
end;

function TShellSlash.RuleIdsAt(const AUri, AText: string; ALine: Integer; out AIds: TArray<string>): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mFinding: TRuleFinding;
begin
  AIds := nil;
  Result := FServices.RuleContextFor(AUri, mContext);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText);
  try
    for mFinding in TShellRules.Checks.Findings(mContext, AText, TSyntaxTree.HandleOf(mTree)) do
    begin
      if (mFinding.Range.StartPos.Line = ALine) and not SameText(mFinding.RuleId, 'slash-command') and
        not MatchText(mFinding.RuleId, AIds) then
      begin
        AIds := AIds + [mFinding.RuleId];
      end;
    end;
  finally
    mTree.Free;
  end;
end;

end.
