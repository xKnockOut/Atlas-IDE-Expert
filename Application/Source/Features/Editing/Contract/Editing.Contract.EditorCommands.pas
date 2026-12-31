/// <summary>Was die Befehle am Editor vom Host brauchen, um ihre Optionen je Datei zu bilden.</summary>
/// <remarks>Der Host füllt TEditingEditorOptionSources, Editing.Internals.EditorOptions macht daraus die Optionen der
/// Befehle (Einrückung beim Tippen, Methodenordnung, gelernte Vorschläge, Einfügen als Delphi-Typen).</remarks>
unit Editing.Contract.EditorCommands;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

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

implementation

end.
