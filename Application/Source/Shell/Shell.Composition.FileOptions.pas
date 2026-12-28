/// <summary>Vorgaben je Datei für Editor, Vervollständigung, Code-Aktionen und Refactorings.</summary>
/// <remarks>
/// Internals-Rolle Shell: Vorgaben je Datei für Editor, Vervollständigung, Code-Aktionen und Refactorings. Delphi-
/// Version (#47) und Sprachstand (#1126), Schnellbefehle (#293), Doku-Kommentare (#88), Formatstil mit
/// .editorconfig (#43), Einrückung beim Tippen (#1827), gelernte Vorschläge (#1890), Einfügen als Delphi-Typen
/// (#2558) und Präfixe neuer Namen der Namensregel. Hinter then/else/do ohne Beispiele in der Datei gilt der Stil
/// des Projekts (#3317).</remarks>
unit Shell.Composition.FileOptions;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Contract,
  Editing.SmartIndent,
  Editing.SmartIndent.ProjectStyle,
  Editing.MethodOrder,
  Editing.LearnedSuggestions,
  Editing.PasteAsTypes.Code,
  Rules.Contract,
  Shell.Composition.Workspaces,
  Shell.Composition.Settings;

type
  /// <summary>Vorgaben je Datei aus dem Arbeitsbereich bzw. den Einstellungen ohne Ordner.</summary>
  TShellFileOptions = class
  private
    FWorkspaces: TShellWorkspaceRegistry;
    FSettings: TShellSettings;
    FProjectStyles: TSmartIndentProjectStyles;
    /// <summary>Formatstil mit den Editor-Optionen AEditorOptions (nil = keine) und .editorconfig.</summary>
    function ResolvedFormatStyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
    /// <summary>Umfeld der Prüfregeln für AUri (Pfad, Unit, Vorgaben der Projektdatei) und die Einstellungen.
    /// </summary>
    function NamingContext(const AUri: string; out ASettings: TServerSettings): TRuleContext;
    /// <summary>Stil des Projekts von AUri hinter then/else/do (#3317), erst beim Aufruf gezählt; Indent ohne
    /// Projekt.</summary>
    function ProjectThenDoFor(const AUri: string; AIndentSize: Integer): TThenDoStyleFunc;
  public
    /// <summary>Vorgaben aus den Arbeitsbereichen AWorkspaces und den Einstellungen ASettings.</summary>
    constructor Create(AWorkspaces: TShellWorkspaceRegistry; ASettings: TShellSettings);
    destructor Destroy; override;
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
    /// <summary>Einrückung beim Tippen (#1827): "smartIndent" mit dem Formatstil samt Editor-Optionen; False, wenn
    /// sie für die Datei aus ist.</summary>
    function SmartIndentFor(const AUri: string; const AEditorOptions: TJSONValue;
      out AOptions: TSmartIndentOptions): Boolean;
    /// <summary>Methoden ordnen (#1834): Lebenszyklus zuerst und Form des Typkommentars aus "classCompletion",
    /// Zeilenlänge aus dem Formatstil; die Ordnung selbst setzt der Befehl.</summary>
    function MethodOrderFor(const AUri: string): TMethodOrderOptions;
    /// <summary>Gelernte Vorschläge (#1890): Einrückung aus dem Formatstil samt Editor-Optionen, Muster aus
    /// "suggestions.patterns"; die Schwellen setzt der Befehl aus den Einstellungen des Plugins.</summary>
    function LearnedOptionsFor(const AUri: string; const AEditorOptions: TJSONValue): TLearnedOptions;
    /// <summary>Präfixe neuer Namen für Refactorings: die der Namensregel, wenn sie für die Datei läuft (dieselbe
    /// Entscheidung wie in der Prüfung, TRuleEngine.NewNames).</summary>
    function NewNamesFor(const AUri: string): TPascalNamePrefixes;
    /// <summary>Einfügen als Delphi-Typen (#2558): Präfixe aus NewNamesFor, Einrückung aus dem Formatstil samt
    /// Editor-Optionen; Wurzelname und Art der Objekte setzt der Befehl.</summary>
    function PasteAsFor(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions;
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
  Rules.Engine,
  Rules.Builtin,
  Rules.Builtin.Naming,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.EditorConfig,
  Editing.SmartIndent.Protocol,
  Atlas.Common.Pascal.TypeComments,
  Core.Workspace,
  Editing.SmartIndent.Settings,
  Editing.LearnedSuggestions.Settings,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.ClassCompletion.Settings,
  Editing.SlashCommands.Settings;

{ TShellFileOptions }

constructor TShellFileOptions.Create(AWorkspaces: TShellWorkspaceRegistry; ASettings: TShellSettings);
begin
  inherited Create;
  FWorkspaces := AWorkspaces;
  FSettings := ASettings;
  FProjectStyles := TSmartIndentProjectStyles.Create;
end;

destructor TShellFileOptions.Destroy;
begin
  FProjectStyles.Free;
  inherited;
end;

/// <summary>Text der Datei AFileName von der Platte.</summary>
function ReadFileText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := FileExists(AFileName);
  if Result then
  begin
    AText := TFileEncoding.LoadText(AFileName);
  end;
end;

function TShellFileOptions.ResolvedFormatStyleWith(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
begin
  Result := TFormatStyles.Resolve(AEditorOptions, TDocumentUris.ToPath(AUri), FormatStyleFor(AUri), ReadFileText);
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
var
  mSettings: TServerSettings;
begin
  mSettings := FSettings.SettingsFor(AUri);
  Result := TSlashCommandSettings.From(mSettings).Enabled;
  ADisabled := TSlashCommandSettings.From(mSettings).Disabled;
  if not mSettings.UsesCommand then
  begin
    ADisabled := ADisabled + ['uses'];
  end;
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

function TShellFileOptions.SmartIndentFor(const AUri: string; const AEditorOptions: TJSONValue;
  out AOptions: TSmartIndentOptions): Boolean;
begin
  Result := TSmartIndentProtocol.OptionsFrom(TSmartIndentSettings.From(FSettings.SettingsFor(AUri)),
    ResolvedFormatStyleWith(AUri, AEditorOptions), AOptions);
  if AOptions.AfterThenDo = TThenDoIndent.Auto then
  begin
    AOptions.ProjectAfterThenDo := ProjectThenDoFor(AUri, AOptions.IndentSize);
  end;
end;

function TShellFileOptions.ProjectThenDoFor(const AUri: string; AIndentSize: Integer): TThenDoStyleFunc;
begin
  Result :=
    function: TThenDoIndent
    var
      mWorkspace: TCoreWorkspace;
      mKey: string;
      mFiles: TArray<string>;
    begin
      mKey := '';
      mFiles := nil;
      System.TMonitor.Enter(FWorkspaces.Lock);
      try
        mWorkspace := FWorkspaces.Pick(TDocumentUris.ToPath(AUri));
        if mWorkspace <> nil then
        begin
          mKey := mWorkspace.State.ProjectFileName;
          if mKey = '' then
          begin
            mKey := mWorkspace.Root;
          end;
          mFiles := mWorkspace.State.ProjectFiles;
        end;
      finally
        System.TMonitor.Exit(FWorkspaces.Lock);
      end;
      Result := TThenDoIndent.Indent;
      if Length(mFiles) > 0 then
      begin
        Result := FProjectStyles.StyleFor(mKey, mFiles, AIndentSize, ReadFileText);
      end;
    end;
end;

function TShellFileOptions.MethodOrderFor(const AUri: string): TMethodOrderOptions;
var
  mSettings: TClassCompletionSettings;
begin
  mSettings := TClassCompletionSection.From(FSettings.SettingsFor(AUri));
  Result := TMethodOrderOptions.Create(TMethodPlacement.Grouped);
  Result.LifecycleFirst := mSettings.LifecycleFirst;
  Result.BlankLines := mSettings.BlankLines;
  Result.TypeComment := TTypeComments.StyleOf(mSettings.TypeComment);
  Result.LineLength := FormatStyleFor(AUri).MaxLineLength;
end;

function TShellFileOptions.LearnedOptionsFor(const AUri: string; const AEditorOptions: TJSONValue): TLearnedOptions;
var
  mStyle: TFormatStyle;
begin
  Result := TLearnedOptions.Default;
  mStyle := ResolvedFormatStyleWith(AUri, AEditorOptions);
  Result.IndentSize := mStyle.IndentSize;
  Result.UseTabs := mStyle.UseTabs;
  Result.Team := TSuggestionSettings.From(FSettings.SettingsFor(AUri)).Patterns;
end;

function TShellFileOptions.PasteAsFor(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions;
var
  mStyle: TFormatStyle;
begin
  Result := TPasteAsOptions.Default;
  mStyle := ResolvedFormatStyleWith(AUri, AEditorOptions);
  Result.IndentSize := mStyle.IndentSize;
  Result.UseTabs := mStyle.UseTabs;
  Result.Prefixes := NewNamesFor(AUri);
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
  Result := TRuleEngine.NewNames(BuiltinRules, mSettings, mContext);
end;

function TShellFileOptions.NamingFor(const AUri: string): TPascalNamePrefixes;
var
  mSettings: TServerSettings;
  mContext: TRuleContext;
  mConvention: TNamingConvention;
begin
  mContext := NamingContext(AUri, mSettings);
  mContext.Options := TRuleEngine.RuleOptions(cNamingPrefixRuleId, mSettings);
  mConvention := TNamingConvention.Resolve(mContext);
  Result.LocalPrefix := mConvention.Prefixes[TProjectNamingKind.Local];
  Result.FieldPrefix := mConvention.Prefixes[TProjectNamingKind.Field];
  Result.ParameterPrefix := mConvention.Prefixes[TProjectNamingKind.Parameter];
  Result.ConstantPrefix := mConvention.Prefixes[TProjectNamingKind.Constant];
end;

end.
