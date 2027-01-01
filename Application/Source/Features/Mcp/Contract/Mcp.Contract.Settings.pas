/// <summary>Einstellungen des Abschnitts mcp, die der Host selbst braucht.</summary>
/// <remarks>Alle übrigen Werte liest Mcp selbst (Mcp.Internals.Settings).</remarks>
unit Mcp.Contract.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Werte des Abschnitts mcp aus den Einstellungen.</summary>
  IMcpSettings = interface
    ['{C5B9C9A5-7D7B-4C0E-9C0B-1B2F6A3E7D41}']
    /// <summary>Werkzeuge aus mcp.disabledTools (#99).</summary>
    function DisabledTools(const ASettings: TServerSettings): TArray<string>;
    /// <summary>Liest der MCP-Modus die globalen Einstellungen (mcp.globalSettings)?</summary>
    function UsesGlobalSettings(const ASettings: TServerSettings): Boolean;
    /// <summary>Sprache der Anleitungen (mcp.promptLanguage) als "de" oder "en".</summary>
    function PromptLanguage(const ASettings: TServerSettings): string;
  end;

implementation

end.
