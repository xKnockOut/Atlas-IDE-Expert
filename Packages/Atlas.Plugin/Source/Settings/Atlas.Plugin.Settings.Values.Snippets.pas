/// <summary>Einstellungen des Plugins, Bereich Vorlagen und Snippets (snippets.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Vorlagen und Snippets (snippets.*) (#227):
/// Felder, Vorgaben, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.Values)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Snippets;

interface

uses
  Atlas.Plugin.Settings.Exchange;

type
  /// <summary>Plugin-Einstellungen: Vorlagen und Snippets.</summary>
  TAtlasPluginSnippetsSettings = record
    /// <summary>Code-Vorlagen in der Vervollständigung (#51, snippets.enabled).</summary>
    Snippets: Boolean;
    /// <summary>Live Templates der IDE als Code-Vorlagen einlesen (#51, snippets.importIdeTemplates).</summary>
    ImportIdeTemplates: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginSnippetsSettings; static;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

{ TAtlasPluginSnippetsSettings }

class function TAtlasPluginSnippetsSettings.Defaults: TAtlasPluginSnippetsSettings;
begin
  Result.Snippets := True;
  Result.ImportIdeTemplates := True;
end;

procedure TAtlasPluginSnippetsSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('Snippets', Snippets);
  AIo.Flag('ImportIdeTemplates', ImportIdeTemplates);
end;

end.
