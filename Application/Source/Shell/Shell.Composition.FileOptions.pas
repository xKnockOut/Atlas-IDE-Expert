/// <summary>Vorgaben je Datei für Editor, Vervollständigung, Code-Aktionen und Refactorings.</summary>
/// <remarks>
/// Host-Rolle Shell: Vorgaben je Datei für Editor, Vervollständigung, Code-Aktionen und Refactorings. Delphi-
/// Version (#47) und Sprachstand (#1126), Schnellbefehle (#293), Doku-Kommentare (#88), Formatstil mit
/// .editorconfig (#43), Dateien des Projekts und Präfixe neuer Namen der Namensregel. Die Optionen der Befehle am
/// Editor setzt Editing daraus zusammen (TEditingEditorOptionSources).</remarks>
unit Shell.Composition.FileOptions;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Contract,
  Editing.Contract.Options,
  Rules.Contract,
  Core.Workspace.Registry,
  Core.Workspace.Settings;

type
  /// <summary>Vorgaben je Datei aus dem Arbeitsbereich bzw. den Einstellungen ohne Ordner.</summary>
  TShellFileOptions = class
  private
    FWorkspaces: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FEditing: IEditingOptions;
    /// <summary>Umfeld der Prüfregeln für AUri (Pfad, Unit, Vorgaben der Projektdatei) und die Einstellungen.
    /// </summary>
    function NamingContext(const AUri: string; out ASettings: TServerSettings): TRuleContext;
  public
    /// <summary>Vorgaben aus den Arbeitsbereichen AWorkspaces und den Einstellungen ASettings.</summary>
    constructor Create(AWorkspaces: TCoreWorkspaceRegistry; ASettings: TCoreWorkspaceSettings);
    /// <summary>Tatsächlich gewählte Installation (#47), sonst die konfigurierte Version; '' ohne Arbeitsbereich.
    /// </summary>
    function DelphiVersionFor(const AUri: string): string;
    /// <summary>Sprachstand (#1126): die ältere aus DelphiVersionFor und minDelphiVersion des Projekts. Gilt für
    /// Diagnosen, Code-Aktionen, Schnellbefehle und Formatieren; Hover und Hilfe-Links nehmen DelphiVersionFor.
    /// </summary>
    function LanguageLevelFor(const AUri: string): string;
    /// <summary>Schnellbefehle (#293): False = aus; ADisabled samt "uses" bei usesCommand = false (#254).
    /// </summary>
    function SlashCommandsFor(const AUri: string; out ADisabled: TArray<string>): Boolean;
    /// <summary>Schnellbefehle als Dienst für Editor und Vervollständigung.</summary>
    function SlashCommands: TSlashCommandsProvider;
    /// <summary>"completeBlocks.docComment" (#88).</summary>
    function DocCommentsFor(const AUri: string): Boolean;
    /// <summary>Formatierstil für die Datei AUri.</summary>
    function FormatStyleFor(const AUri: string): TFormatStyle;
    /// <summary>Formatstil mit .editorconfig, ohne Editor-Optionen (#43); für Schnellbefehle und try/finally.
    /// </summary>
    function ResolvedFormatStyleFor(const AUri: string): TFormatStyle;
    /// <summary>Formatstil mit den Editor-Optionen AEditorOptions (nil = keine) und .editorconfig.</summary>
    function ResolvedFormatStyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
    /// <summary>Text der .editorconfig AFileName (immer UTF-8) von der Platte; False ohne Datei.</summary>
    class function ReadFileText(const AFileName: string; out AText: string): Boolean; static;
    /// <summary>Dateien des Projekts von AUri; AKey ist die Projektdatei, sonst die Wurzel. nil ohne Projekt.</summary>
    function ProjectFilesOf(const AUri: string; out AKey: string): TArray<string>;
    /// <summary>Präfixe neuer Namen für Refactorings: die der Namensregel, wenn sie für die Datei läuft (dieselbe
    /// Entscheidung wie in der Prüfung, IRuleSettings.NewNames).</summary>
    function NewNamesFor(const AUri: string): TPascalNamePrefixes;
    /// <summary>Präfixe nach der Konfiguration der Namensregel, auch wenn sie nicht läuft (Code-Vorlagen, #2656):
    /// Option in atlas.json, sonst Projektdatei .atlas, sonst die Vorgabe der Regel; leer = Art ohne Präfix.
    /// </summary>
    function NamingFor(const AUri: string): TPascalNamePrefixes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.LanguageFeatures,
  Shell.Composition.Rules,
  Atlas.Common.Formatting.EditorConfig,
  Core.Workspace,
  Editing.Composition;

/// <summary>TShellFileOptions.ReadFileText als Funktion.</summary>
function DiskReader: TEditorConfigReadFile;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TShellFileOptions.ReadFileText(AFileName, AText);
    end;
end;

{ TShellFileOptions }

constructor TShellFileOptions.Create(AWorkspaces: TCoreWorkspaceRegistry; ASettings: TCoreWorkspaceSettings);
begin
  inherited Create;
  FWorkspaces := AWorkspaces;
  FSettings := ASettings;
  FEditing := TEditingComposition.Options;
end;

class function TShellFileOptions.ReadFileText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := FileExists(AFileName);
  if Result then
  begin
    AText := TFileEncoding.LoadText(AFileName, nil);
  end;
end;

function TShellFileOptions.ResolvedFormatStyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
begin
  Result := TFormatStyles.Resolve(AEditorOptions, TDocumentUris.ToPath(AUri), FormatStyleFor(AUri), DiskReader());
end;

function TShellFileOptions.DelphiVersionFor(const AUri: string): string;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(TDocumentUris.ToPath(AUri));
    Result := '';
    if mWorkspace <> nil then
    begin
      Result := mWorkspace.State.DelphiVersion;
      if Result = '' then
      begin
        Result := mWorkspace.Configuration.Settings.DelphiVersion;
      end;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TShellFileOptions.LanguageLevelFor(const AUri: string): string;
begin
  Result := TLanguageFeatures.LanguageLevel(DelphiVersionFor(AUri), FSettings.SettingsFor(AUri).MinDelphiVersion);
end;

function TShellFileOptions.SlashCommandsFor(const AUri: string; out ADisabled: TArray<string>): Boolean;
begin
  Result := FEditing.SlashCommands(FSettings.SettingsFor(AUri), ADisabled);
end;

function TShellFileOptions.SlashCommands: TSlashCommandsProvider;
begin
  Result := SlashCommandsFor;
end;

function TShellFileOptions.DocCommentsFor(const AUri: string): Boolean;
begin
  Result := FSettings.SettingsFor(AUri).CompleteBlocksDocComment;
end;

function TShellFileOptions.FormatStyleFor(const AUri: string): TFormatStyle;
begin
  Result := FSettings.SettingsFor(AUri).Formatting;
end;

function TShellFileOptions.ResolvedFormatStyleFor(const AUri: string): TFormatStyle;
begin
  Result := ResolvedFormatStyleWith(AUri, nil);
end;

function TShellFileOptions.ProjectFilesOf(const AUri: string; out AKey: string): TArray<string>;
var
  mWorkspace: TCoreWorkspace;
begin
  AKey := '';
  Result := nil;
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(TDocumentUris.ToPath(AUri));
    if mWorkspace <> nil then
    begin
      AKey := mWorkspace.State.ProjectFileName;
      if AKey = '' then
      begin
        AKey := mWorkspace.Root;
      end;
      Result := mWorkspace.State.ProjectFiles;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
end;

function TShellFileOptions.NamingContext(const AUri: string; out ASettings: TServerSettings): TRuleContext;
var
  mFileName: string;
  mWorkspace: TCoreWorkspace;
begin
  mFileName := TDocumentUris.ToPath(AUri);
  Result := Default(TRuleContext);
  System.TMonitor.Enter(FWorkspaces.Lock);
  try
    mWorkspace := FWorkspaces.Pick(mFileName);
    if mWorkspace = nil then
    begin
      ASettings := FSettings.Loose;
    end
    else
    begin
      ASettings := mWorkspace.Configuration.Settings;
      Result.RelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(mWorkspace.Configuration.ConfigRoot),
        mFileName);
      Result.Naming := mWorkspace.CheckServices.Naming;
    end;
  finally
    System.TMonitor.Exit(FWorkspaces.Lock);
  end;
  Result.UnitName := ChangeFileExt(ExtractFileName(mFileName), '');
end;

function TShellFileOptions.NewNamesFor(const AUri: string): TPascalNamePrefixes;
var
  mSettings: TServerSettings;
  mContext: TRuleContext;
begin
  mContext := NamingContext(AUri, mSettings);
  Result := TShellRules.Settings.NewNames(mSettings, mContext);
end;

function TShellFileOptions.NamingFor(const AUri: string): TPascalNamePrefixes;
var
  mSettings: TServerSettings;
  mContext: TRuleContext;
begin
  mContext := NamingContext(AUri, mSettings);
  Result := TShellRules.Settings.NamingPrefixes(mSettings, mContext);
end;

end.
