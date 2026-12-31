/// <summary>Einstellungen von Editing, die der Host auswertet.</summary>
/// <remarks>Die Abschnitte slashCommands, memberOrder und classCompletion liest nur Editing; der Host bekommt ihre
/// Werte über IEditingOptions. Erzeugt in Editing.Composition.</remarks>
unit Editing.Contract.Options;

interface

uses
  Atlas.Common.Configuration.Contract,
  Editing.Contract.CodeActions;

type
  /// <summary>Werte der Abschnitte von Editing aus den Einstellungen einer Datei.</summary>
  IEditingOptions = interface
    ['{1D0B5E7C-92A6-4C3F-8E41-6B7F3A90D52E}']
    /// <summary>Schnellbefehle (#293): False = aus; ADisabled samt "uses" bei usesCommand = false (#254).</summary>
    function SlashCommands(const ASettings: TServerSettings; out ADisabled: TArray<string>): Boolean;
    /// <summary>Einstellung AName der Schnellbefehle (TSlashSettings) als Text; '' ohne.</summary>
    function SlashSetting(const ASettings: TServerSettings; const AName: string): string;
    /// <summary>Eigene Kopfvorlage der Schnellbefehle (slashCommands.headerTemplate, #306); '' ohne.</summary>
    function HeaderTemplate(const ASettings: TServerSettings): string;
    /// <summary>Ordnung der Klassenmitglieder (memberOrder).</summary>
    function MemberOrder(const ASettings: TServerSettings): TMemberOrderSettings;
  end;

implementation

end.
