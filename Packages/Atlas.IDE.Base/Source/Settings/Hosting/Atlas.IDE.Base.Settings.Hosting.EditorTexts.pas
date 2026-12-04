unit Atlas.IDE.Base.Settings.Hosting.EditorTexts;

// Texte der Optionsseiten zu Editor-Funktionen, die mit #2929 ins Modul Atlas.IDE.Editor ziehen (#2935): Regionen und
// große Blöcke beim Öffnen (#1814, #2795) und gelernte Vorschläge (#1890). Die Einstellungen gehören Base; ihre
// Texte stehen deshalb hier und nicht bei den Funktionen. Deutsch und englisch.

interface

uses
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TAtlasSettingsEditorText = (RegionFolds, RegionFoldsKeep, RegionFoldsCollapse, RegionFoldsExpand, RegionFoldsOff,
    BlockFolds, BlockFoldsMinLines, SuggestionsLearned, SuggestionsDelay, SuggestionsMinShare, SuggestionsMinCount,
    SuggestionsLearnFromUsage);
{$SCOPEDENUMS OFF}

  TAtlasSettingsEditorTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasSettingsEditorText): string; static;
    /// <summary>Einträge der Auswahl „Regionen beim Öffnen“ in der Reihenfolge von cAtlasRegionFoldModes.
    /// </summary>
    class function RegionFoldChoices: TArray<string>; static;
  end;

implementation

const
  cTexts: array[TAtlasLanguage, TAtlasSettingsEditorText] of string = (
    ('Regionen beim Öffnen:', 'unverändert lassen', 'alle zuklappen', 'alle aufklappen', 'aus (auch keine Befehle)',
      'Große Blöcke einklappbar', 'Ab Zeilen:', 'Gelernte Vorschläge nach Enter (Tab übernimmt, Esc verwirft)',
      'Pause bis zum Vorschlag (ms):', 'Mindestanteil der Folge (%):', 'Mindestzahl der Stellen:',
      'Aus der Nutzung lernen (Tab und Esc zählen)'),
    ('Regions when a file opens:', 'leave unchanged', 'collapse all', 'expand all', 'off (no commands either)',
      'Large blocks can be collapsed', 'From lines:', 'Learned suggestions after Enter (Tab accepts, Esc discards)',
      'Pause before the suggestion (ms):', 'Minimum share of the follow-up (%):', 'Minimum number of places:',
      'Learn from usage (Tab and Esc count)'));

{ TAtlasSettingsEditorTexts }

class function TAtlasSettingsEditorTexts.Text(AId: TAtlasSettingsEditorText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

class function TAtlasSettingsEditorTexts.RegionFoldChoices: TArray<string>;
begin
  Result := TArray<string>.Create(Text(TAtlasSettingsEditorText.RegionFoldsKeep),
    Text(TAtlasSettingsEditorText.RegionFoldsCollapse), Text(TAtlasSettingsEditorText.RegionFoldsExpand),
    Text(TAtlasSettingsEditorText.RegionFoldsOff));
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Settings.Hosting.EditorTexts', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
