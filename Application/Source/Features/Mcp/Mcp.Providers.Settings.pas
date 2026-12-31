/// <summary>Werte des Abschnitts mcp für den Host.</summary>
/// <remarks>Setzt IMcpSettings über Mcp.Internals.Settings um; ohne eigenen Zustand.</remarks>
unit Mcp.Providers.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Settings;

type
  /// <summary>IMcpSettings über TMcpSettings.</summary>
  TMcpSettingsProvider = class(TInterfacedObject, IMcpSettings)
  public
    /// <inheritdoc/>
    function DisabledTools(const ASettings: TServerSettings): TArray<string>;
    /// <inheritdoc/>
    function UsesGlobalSettings(const ASettings: TServerSettings): Boolean;
    /// <inheritdoc/>
    function PromptLanguage(const ASettings: TServerSettings): string;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Mcp.Internals.Settings;

{ TMcpSettingsProvider }

function TMcpSettingsProvider.DisabledTools(const ASettings: TServerSettings): TArray<string>;
begin
  Result := TMcpSettings.From(ASettings).DisabledTools;
end;

function TMcpSettingsProvider.UsesGlobalSettings(const ASettings: TServerSettings): Boolean;
begin
  Result := TMcpSettings.From(ASettings).GlobalSettings;
end;

function TMcpSettingsProvider.PromptLanguage(const ASettings: TServerSettings): string;
begin
  Result := TAtlasLocale.Code(TMcpSettings.From(ASettings).TextLanguage);
end;

end.
