/// <summary>Wirksame Einstellungen je Datei aus globaler Datei, Editor und Arbeitsbereich.</summary>
/// <remarks>
/// Host-Rolle Core: wirksame Einstellungen je Datei. Die Ebenen globale Datei und Editor stehen
/// hier; ohne Arbeitsbereich gelten sie allein (FLooseSettings), sonst die Einstellungen des Arbeitsbereichs.
/// Liest unter der Sperre des Registers der Arbeitsbereiche, weil Anfrage-Threads fragen.</remarks>
unit Core.Workspace.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.TrapCatalog,
  Core.Workspace.Registry,
  Atlas.Common.Completion.Settings,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.Hints.Settings,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Sprachstand zur Datei (für mehrzeilige Zeichenketten).</summary>
  TCoreSettingsLanguageFunc = reference to function(const AUri: string): string;

  /// <summary>Einstellungen der Ebenen global und Editor und die wirksamen Einstellungen je Datei.</summary>
  TCoreWorkspaceSettings = class
  private
    FWorkspaces: TCoreWorkspaceRegistry;
    FLanguageLevelFor: TCoreSettingsLanguageFunc;
    /// <summary>Schreibt nur die Nachrichtenschleife, unter der Sperre; der nebenläufige Fehlerbericht (#874)
    /// liest unter derselben Sperre.</summary>
    FEditorSettings: string;
    /// <summary>Globale Benutzerdatei (#227); nur im Thread der Nachrichtenschleife.</summary>
    FGlobalSettings: string;
    /// <summary>Einstellungen für Dateien ohne Arbeitsbereich: global und Editor. Unter der Sperre.</summary>
    FLooseSettings: TServerSettings;
    /// <summary>Sprache des Clients aus initialize (#1458); '' ohne Angabe.</summary>
    FClientLocale: string;
    procedure SetLoose(const ASettings: TServerSettings);
  public
    /// <summary>Einstellungen über den Arbeitsbereichen AWorkspaces; ALanguageLevelFor liefert den Sprachstand je
    /// Datei.</summary>
    constructor Create(AWorkspaces: TCoreWorkspaceRegistry; const ALanguageLevelFor: TCoreSettingsLanguageFunc);
    /// <summary>Einstellungen des Arbeitsbereichs zur Datei, ohne Arbeitsbereich global und Editor. Sperrt
    /// selbst und liefert eine Kopie.</summary>
    function SettingsFor(const AUri: string): TServerSettings;
    /// <summary>Einstellungen des Arbeitsbereichs zur Datei; False ohne Arbeitsbereich.</summary>
    function WorkspaceSettingsOf(const AUri: string; out ASettings: TServerSettings): Boolean;
    /// <summary>Fallen des Projekts zur Datei AFileName (compiler.trapCatalog, #2618), gelesen über AReadText; leer
    /// ohne Arbeitsbereich oder Einstellung. Pfade gelten relativ zum Ordner der atlas.json.</summary>
    function TrapCatalogOf(const AFileName: string; const AReadText: TDocumentReadText): TProjectTrapCatalog;
    /// <summary>Einstellungen, die für die Datei AFileName (Pfad, keine URI) gelten; AConfigRoot ist der Ordner ihrer
    /// atlas.json, '' ohne Arbeitsbereich. Beides stammt aus demselben Arbeitsbereich.</summary>
    function ProjectSettingsOf(const AFileName: string; out AConfigRoot: string): TServerSettings;
    /// <summary>Einstellungen ohne Arbeitsbereich; Aufrufer hält die Sperre der Arbeitsbereiche.</summary>
    function Loose: TServerSettings;
    /// <summary>Text der Editor-Ebene (unter der Sperre gelesen).</summary>
    function EditorSettings: string;
    /// <summary>Setzt die Editor-Ebene unter der Sperre (#874) und berechnet Loose neu.</summary>
    procedure SetEditorSettings(const AText: string);
    /// <summary>Setzt die globale Ebene und berechnet Loose neu; False, wenn der Text gleich blieb.</summary>
    function SetGlobalSettings(const AText: string): Boolean;
    /// <summary>Sprache des Clients aus initialize (#1458); gilt ab dem nächsten Berechnen von Loose, daher vor
    /// SetEditorSettings setzen.</summary>
    procedure SetClientLocale(const ALocale: string);
    /// <summary>Einstellungen der Hinweise für die Datei AUri.</summary>
    function Hints(const AUri: string): THintSettings;
    /// <summary>Einstellungen der Refactorings für die Datei AUri.</summary>
    function Refactoring(const AUri: string): TRefactoringSettings;
    /// <summary>Einstellungen der Vervollständigung für die Datei AUri.</summary>
    function Completion(const AUri: string): TCompletionSettings;
    /// <summary>Einstellungen der Verweise für die Datei AUri.</summary>
    function References(const AUri: string): TReferenceSettings;
    /// <summary>Zeichenketten-Stil; AMultiline, wenn der Sprachstand mehrzeilige Literale kennt.</summary>
    function StringLiteral(const AUri: string; out AMultiline: Boolean): TStringLiteralSettings;
    /// <summary>Inhalt der globalen Einstellungsdatei.</summary>
    property GlobalSettings: string read FGlobalSettings;
  end;

implementation

uses
  Atlas.Common.Configuration.Scopes,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Limits,
  Core.Workspace,
  Atlas.Common.Pascal.StringLiterals.Settings,
  Atlas.Common.Semantics.Refactoring.Settings,
  Atlas.Common.Compiler.Settings;

{ TCoreWorkspaceSettings }

constructor TCoreWorkspaceSettings.Create(AWorkspaces: TCoreWorkspaceRegistry;
  const ALanguageLevelFor: TCoreSettingsLanguageFunc);
begin
  inherited Create;
  FWorkspaces := AWorkspaces;
  FLanguageLevelFor := ALanguageLevelFor;
  FLooseSettings := TServerSettings.Default;
end;

/// <summary>Neue Einstellungen ohne Arbeitsbereich; wählt die Sprache der Texte (#1458): language ist global
/// (settings.json bzw. Editor), sonst die Sprache des Clients.</summary>
procedure TCoreWorkspaceSettings.SetLoose(const ASettings: TServerSettings);
begin
  TAtlasLocale.Use(TAtlasLocale.Resolve(ASettings.Language, FClientLocale));
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    FLooseSettings := ASettings;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TCoreWorkspaceSettings.SettingsFor(const AUri: string): TServerSettings;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(TDocumentUris.ToPath(AUri));
    Result := FLooseSettings;
    if mWorkspace <> nil then
    begin
      Result := mWorkspace.Configuration.Settings;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TCoreWorkspaceSettings.WorkspaceSettingsOf(const AUri: string; out ASettings: TServerSettings): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(TDocumentUris.ToPath(AUri));
    Result := mWorkspace <> nil;
    ASettings := Default(TServerSettings);
    if Result then
    begin
      ASettings := mWorkspace.Configuration.Settings;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TCoreWorkspaceSettings.TrapCatalogOf(const AFileName: string; const AReadText: TDocumentReadText):
  TProjectTrapCatalog;
var
  mWorkspace: TCoreWorkspace;
  mSetting: string;
  mFolder: string;
begin
  mSetting := '';
  mFolder := '';
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(AFileName);
    if mWorkspace <> nil then
    begin
      mSetting := TCompilerSettings.From(mWorkspace.Configuration.Settings).TrapCatalog;
      mFolder := mWorkspace.Configuration.ConfigRoot;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
  Result := TProjectTrapCatalogs.LoadSetting(mSetting, mFolder, AReadText);
end;

function TCoreWorkspaceSettings.ProjectSettingsOf(const AFileName: string; out AConfigRoot: string): TServerSettings;
var
  mWorkspace: TCoreWorkspace;
begin
  AConfigRoot := '';
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(AFileName);
    Result := FLooseSettings;
    if mWorkspace <> nil then
    begin
      Result := mWorkspace.Configuration.Settings;
      AConfigRoot := mWorkspace.Configuration.ConfigRoot;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TCoreWorkspaceSettings.Loose: TServerSettings;
begin
  Result := FLooseSettings;
end;

function TCoreWorkspaceSettings.EditorSettings: string;
begin
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    Result := FEditorSettings;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

procedure TCoreWorkspaceSettings.SetEditorSettings(const AText: string);
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TConfigurationScopes.Settings(FGlobalSettings, AText, '', mIssues);
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    FEditorSettings := AText;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
  SetLoose(mSettings);
end;

function TCoreWorkspaceSettings.SetGlobalSettings(const AText: string): Boolean;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := AText <> FGlobalSettings;
  if not Result then
  begin
    Exit;
  end;
  FGlobalSettings := AText;
  mSettings := TConfigurationScopes.Settings(AText, EditorSettings, '', mIssues);
  SetLoose(mSettings);
end;

procedure TCoreWorkspaceSettings.SetClientLocale(const ALocale: string);
begin
  FClientLocale := ALocale;
end;

function TCoreWorkspaceSettings.Hints(const AUri: string): THintSettings;
begin
  Result := THintSettings.From(SettingsFor(AUri));
end;

function TCoreWorkspaceSettings.Refactoring(const AUri: string): TRefactoringSettings;
var
  mSettings: TServerSettings;
begin
  mSettings := SettingsFor(AUri);
  Result := TRefactoringSection.From(mSettings);
  // Zielgröße von „Unit aufteilen“ (#2154): die Grenze der Längenmetrik.
  Result.SplitUnitMaxLines := TMetricSettings.Limits(mSettings).Structure[TStructureKind.UnitLength];
end;

function TCoreWorkspaceSettings.Completion(const AUri: string): TCompletionSettings;
begin
  Result := TCompletionSettings.From(SettingsFor(AUri));
end;

function TCoreWorkspaceSettings.References(const AUri: string): TReferenceSettings;
begin
  Result := TReferenceSettings.From(SettingsFor(AUri));
end;

function TCoreWorkspaceSettings.StringLiteral(const AUri: string; out AMultiline: Boolean): TStringLiteralSettings;
begin
  Result := TStringLiteralSection.From(SettingsFor(AUri));
  AMultiline := TStringLiterals.UseMultiline(Result.Style, FLanguageLevelFor(AUri));
end;

end.
