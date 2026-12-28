/// <summary>Einstellungen des Plugins, Bereich Vervollständigung (completion.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Vervollständigung (completion.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Completion;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  cMinVisibleRows = 5;
  cMaxVisibleRows = 20;
  /// <summary>Vorgaben: sichtbare Zeilen der Liste, Breite der Seitenleiste in Pixel, Verzögerung in ms.</summary>
  cDefaultCompletionRows = 9;
  /// <summary>Grenzen der gelernten Vorschläge (#1890): Pause in ms, Anteil in %, Mindestzahl.</summary>
  cMinSuggestionDelay = 100;
  cMaxSuggestionDelay = 2000;
  cDefaultSuggestionDelay = 300;

type
  /// <summary>Plugin-Einstellungen: Liste, Einfügen und Vorschau der Vervollständigung.</summary>
  TAtlasPluginCompletionSettings = record
    /// <summary>Hauptschalter (#407): aus = eingebaute Code Insight der IDE.</summary>
    Enabled: Boolean;
    /// <summary>Sichtbare Zeilen der Liste (#413).</summary>
    VisibleRows: Integer;
    /// <summary>Nach "%" im Formatstring Platzhalter vorschlagen (completion.formatSpecifiers, #2579).</summary>
    FormatSpecifiers: Boolean;
    /// <summary>Favoriten anheften (#458): Strg+D bzw. Stern in der Liste, angeheftete Einträge stehen oben;
    /// gespeichert in %APPDATA%\Atlas\favorites.json.</summary>
    Favorites: Boolean;
    /// <summary>Geerbte Member nachrangig und gruppiert (#419).</summary>
    GroupInherited: Boolean;
    /// <summary>Vorschau des gewählten Eintrags im Editor (#434).</summary>
    Preview: Boolean;
    /// <summary>Tipp-Pause bis zum Vorschlag in ms (suggestions.delayMs).</summary>
    SuggestionsDelayMs: Integer;
    /// <summary>Annehmen und Verwerfen je Muster zählen und die Reihenfolge danach richten
    /// (suggestions.learnFromUsage).</summary>
    SuggestionsLearnFromUsage: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginCompletionSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math;

{ TAtlasPluginCompletionSettings }

class function TAtlasPluginCompletionSettings.Defaults: TAtlasPluginCompletionSettings;
begin
  Result.Enabled := True;
  Result.VisibleRows := cDefaultCompletionRows;
  Result.FormatSpecifiers := True;
  Result.Favorites := True;
  Result.GroupInherited := True;
  Result.Preview := False;
  Result.SuggestionsDelayMs := cDefaultSuggestionDelay;
  Result.SuggestionsLearnFromUsage := True;
end;

procedure TAtlasPluginCompletionSettings.Normalize;
begin
  VisibleRows := EnsureRange(VisibleRows, cMinVisibleRows, cMaxVisibleRows);
  SuggestionsDelayMs := EnsureRange(SuggestionsDelayMs, cMinSuggestionDelay, cMaxSuggestionDelay);
end;

procedure TAtlasPluginCompletionSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('Enabled', Enabled);
  AIo.Number('VisibleRows', VisibleRows);
  AIo.Flag('FormatSpecifiers', FormatSpecifiers);
  AIo.Flag('Favorites', Favorites);
  AIo.Flag('GroupInherited', GroupInherited);
  AIo.Flag('Preview', Preview);
  AIo.Number('SuggestionsDelayMs', SuggestionsDelayMs);
  AIo.Flag('SuggestionsLearnFromUsage', SuggestionsLearnFromUsage);
end;

end.
