/// <summary>Host der Schnellbefehle: legt den Adapter an und beantwortet seine Fragen.</summary>
/// <remarks>
/// Host-Rolle Shell: der Host der Schnellbefehle (#297). Legt TSlashHostAdapter an und beantwortet dessen
/// Fragen: Kopfvorlage (#56), Einstellungen slashCommands.* (#299, #304) und Testunit für /test (#295). Die
/// Regeltreffer einer Zeile rechnet der Adapter mit den Diensten von Rules. Die Komposition reicht Ordner,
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
  Lsp.Contract.Editor,
  Atlas.Common.Documents.Contract;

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
    /// <summary>Ordner zur Datei, nur in der Nachrichtenschleife gerufen.</summary>
    WorkspaceOf: TWorkspaceOfFunc;
    /// <summary>Kopie des Projekts zur Datei, aus jedem Thread.</summary>
    ProjectOf: TSlashProjectFunc;
    ReadText: TReadTextFunc;
    /// <summary>Codepages je Ordner für Dateien ohne BOM; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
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
  public
    /// <summary>Host der Schnellbefehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellSlashServices);
    destructor Destroy; override;
    /// <summary>Host der Schnellbefehle für Editing.</summary>
    property Host: ISlashHost read FHost;
    /// <summary>Schreibt einen resourcestring in eine andere Unit (#473); über den Host.</summary>
    property ResourceStringWrite: TLspResourceStringWrite read FResourceStringWrite;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Shell.Composition.Rules,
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
  mSources: TSlashHostSources;
  mRules: TSlashHostRules;
begin
  inherited Create;
  FServices := AServices;
  FOptions := TEditingComposition.Options;
  mSources := TSlashHostSources.New(FServices.WorkspaceOf, FServices.ProjectOf, FServices.ReadText,
    HeaderTemplateOf);
  mSources.Encodings := FServices.Encodings;
  mHost := TSlashHostAdapter.Create(mSources, FServices.Transport, FServices.Logger, FServices.Dispatcher,
    FServices.ClientAppliesEdits);
  // Die Schnittstelle hält den Host am Leben.
  FHost := mHost;
  mHost.RunInLoop := FServices.RunInLoop;
  // Testunit für /test (#295): dieselbe Suche wie die Code-Aktion aus #274.
  mHost.TestUnitOf := FServices.TestUnitFor;
  // Protokollaufruf (#304) und Palettenseite (#299) aus der atlas.json des Ordners.
  mHost.SettingOf := SettingOf;
  // /ignore und /sortuses (#297): Regeltreffer der Zeile und ungenutzte uses.
  mRules := Default(TSlashHostRules);
  mRules.ContextFor := FServices.RuleContextFor;
  mRules.Checks := TShellRules.Checks;
  mRules.Catalog := TShellRules.Catalog;
  mHost.UseRules(mRules);
  mHost.UsesContextOf := FServices.UsesContextFor;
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

end.
