/// <summary>Optionen der Textbefehle am Editor je Datei: Einrückung beim Tippen, Methodenordnung, gelernte Vorschläge
/// und Einfügen als Delphi-Typen.</summary>
/// <remarks>Setzt die Einstellungen (atlas.json) und den Formatstil samt Editor-Optionen in die Optionen der Befehle um.
/// Hinter then/else/do ohne Beispiele in der Datei gilt der Stil des Projekts (#3317).</remarks>
unit Editing.Internals.EditorOptions;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Internals.LearnedSuggestions,
  Editing.Internals.MethodOrder,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.SmartIndent,
  Editing.Internals.SmartIndent.ProjectStyle;

type
  /// <summary>Wirksame Einstellungen für die Datei AUri.</summary>
  TEditingSettingsFunc = reference to function(const AUri: string): TServerSettings;
  /// <summary>Formatstil für AUri mit .editorconfig und den Editor-Optionen AEditorOptions (nil = keine).</summary>
  TEditingStyleWithFunc = reference to function(const AUri: string; const AEditorOptions: TJSONValue): TFormatStyle;
  /// <summary>Präfixe neuer Namen nach der Namensregel, wenn sie für AUri läuft.</summary>
  TEditingNewNamesFunc = reference to function(const AUri: string): TPascalNamePrefixes;
  /// <summary>Dateien des Projekts von AUri, AKey nennt das Projekt; leer ohne.</summary>
  TEditingProjectFunc = reference to function(const AUri: string; out AKey: string): TArray<string>;

  /// <summary>Woraus die Optionen entstehen.</summary>
  TEditingEditorOptionSources = record
    SettingsFor: TEditingSettingsFunc;
    StyleWith: TEditingStyleWithFunc;
    NewNamesFor: TEditingNewNamesFunc;
    ProjectOf: TEditingProjectFunc;
    /// <summary>Liest eine Datei des Projekts von der Platte.</summary>
    ReadFile: TDocumentReadText;
  end;

  /// <summary>Optionen je Datei; merkt sich den Stil der Projekte hinter then/else/do.</summary>
  TEditingEditorOptions = class
  private
    FSources: TEditingEditorOptionSources;
    FProjectStyles: TSmartIndentProjectStyles;
    /// <summary>Stil des Projekts von AUri hinter then/else/do (#3317), erst beim Aufruf gezählt; Indent ohne
    /// Projekt.</summary>
    function ProjectThenDoFor(const AUri: string; AIndentSize: Integer): TThenDoStyleFunc;
  public
    /// <summary>Optionen aus den Quellen ASources.</summary>
    constructor Create(const ASources: TEditingEditorOptionSources);
    destructor Destroy; override;
    /// <summary>Einrückung beim Tippen (#1827): "smartIndent" mit dem Formatstil samt Editor-Optionen; False, wenn
    /// sie für die Datei aus ist.</summary>
    function SmartIndentFor(const AUri: string; const AEditorOptions: TJSONValue;
      out AOptions: TSmartIndentOptions): Boolean;
    /// <summary>Methoden ordnen (#1834): Lebenszyklus zuerst und Form des Typkommentars aus "classCompletion",
    /// Zeilenlänge aus "format"; die Ordnung selbst setzt der Befehl.</summary>
    function MethodOrderFor(const AUri: string): TMethodOrderOptions;
    /// <summary>Gelernte Vorschläge (#1890): Einrückung aus dem Formatstil samt Editor-Optionen, Muster aus
    /// "suggestions.patterns"; die Schwellen setzt der Befehl aus den Einstellungen des Plugins.</summary>
    function LearnedFor(const AUri: string; const AEditorOptions: TJSONValue): TLearnedOptions;
    /// <summary>Einfügen als Delphi-Typen (#2558): Präfixe der Namensregel, Einrückung aus dem Formatstil samt
    /// Editor-Optionen; Wurzelname und Art der Objekte setzt der Befehl.</summary>
    function PasteAsFor(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.TypeComments,
  Atlas.Common.Semantics.ClassCompletion.Settings,
  Atlas.Common.Semantics.Contract,
  Editing.Internals.LearnedSuggestions.Settings,
  Editing.Internals.SmartIndent.Protocol,
  Editing.Internals.SmartIndent.Settings;

{ TEditingEditorOptions }

constructor TEditingEditorOptions.Create(const ASources: TEditingEditorOptionSources);
begin
  inherited Create;
  FSources := ASources;
  FProjectStyles := TSmartIndentProjectStyles.Create;
end;

destructor TEditingEditorOptions.Destroy;
begin
  FreeAndNil(FProjectStyles);
  inherited;
end;

function TEditingEditorOptions.SmartIndentFor(const AUri: string; const AEditorOptions: TJSONValue;
  out AOptions: TSmartIndentOptions): Boolean;
begin
  Result := TSmartIndentProtocol.OptionsFrom(TSmartIndentSettings.From(FSources.SettingsFor(AUri)),
    FSources.StyleWith(AUri, AEditorOptions), AOptions);
  if AOptions.AfterThenDo = TThenDoIndent.Auto then
  begin
    AOptions.ProjectAfterThenDo := ProjectThenDoFor(AUri, AOptions.IndentSize);
  end;
end;

function TEditingEditorOptions.ProjectThenDoFor(const AUri: string; AIndentSize: Integer): TThenDoStyleFunc;
begin
  Result :=
    function: TThenDoIndent
    var
      mKey: string;
      mFiles: TArray<string>;
    begin
      mFiles := FSources.ProjectOf(AUri, mKey);
      Result := TThenDoIndent.Indent;
      if Length(mFiles) > 0 then
      begin
        Result := FProjectStyles.StyleFor(mKey, mFiles, AIndentSize, FSources.ReadFile);
      end;
    end;
end;

function TEditingEditorOptions.MethodOrderFor(const AUri: string): TMethodOrderOptions;
var
  mServer: TServerSettings;
  mSettings: TClassCompletionSettings;
begin
  mServer := FSources.SettingsFor(AUri);
  mSettings := TClassCompletionSection.From(mServer);
  Result := TMethodOrderOptions.Create(TMethodPlacement.Grouped);
  Result.LifecycleFirst := mSettings.LifecycleFirst;
  Result.BlankLines := mSettings.BlankLines;
  Result.TypeComment := TTypeComments.StyleOf(mSettings.TypeComment);
  Result.LineLength := mServer.Formatting.MaxLineLength;
end;

function TEditingEditorOptions.LearnedFor(const AUri: string; const AEditorOptions: TJSONValue): TLearnedOptions;
var
  mStyle: TFormatStyle;
begin
  Result := TLearnedOptions.Default;
  mStyle := FSources.StyleWith(AUri, AEditorOptions);
  Result.IndentSize := mStyle.IndentSize;
  Result.UseTabs := mStyle.UseTabs;
  Result.Team := TSuggestionSettings.From(FSources.SettingsFor(AUri)).Patterns;
end;

function TEditingEditorOptions.PasteAsFor(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions;
var
  mStyle: TFormatStyle;
begin
  Result := TPasteAsOptions.Default;
  mStyle := FSources.StyleWith(AUri, AEditorOptions);
  Result.IndentSize := mStyle.IndentSize;
  Result.UseTabs := mStyle.UseTabs;
  Result.Prefixes := FSources.NewNamesFor(AUri);
end;

end.
