/// <summary>Einstellungen der Vervollständigung (completion.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Completion.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Vervollständigung.</summary>
  TAtlasCompletionListValues = record
    /// <summary>Von Hand gezogene Breite der Liste, 0 = automatisch (#416).</summary>
    ListWidth: Integer;
    /// <summary>Breite des Detailpanels (#416).</summary>
    PanelWidth: Integer;
    /// <summary>Detailpanel eingeklappt (#428).</summary>
    PanelCollapsed: Boolean;
    /// <summary>Gewählter Eintrag mit Rahmen und Marke statt nur farbig (#447).</summary>
    SelectionMarker: Boolean;
    /// <summary>Klammern beim Übernehmen von Methoden (#430).</summary>
    AutoParentheses: Boolean;
    /// <summary>Schreibweise des getippten Worts beim Übernehmen korrigieren (#433).</summary>
    FixCase: Boolean;
    /// <summary>Übernehmen über "(", ";" und "." (#429).</summary>
    CommitCharacters: Boolean;
    /// <summary>Unit beim Übernehmen automatisch in uses eintragen (#180).</summary>
    AutoUses: Boolean;
    /// <summary>Millisekunden zwischen automatischem Auslösen (".") und dem Öffnen der Liste (#227).</summary>
    OpenDelayMs: Integer;
    /// <summary>Filter-Chips über der Liste (#422).</summary>
    FilterChips: Boolean;
    /// <summary>Lernende Gewichtung (#418).</summary>
    Learning: Boolean;
    /// <summary>Marke „Zweig 0“ an Feldern varianter Records (#846, completion.variantBranch).</summary>
    CompletionVariantBranch: Boolean;
    /// <summary>Gruppe „Enthält“, Abblenden unpassender Typen und Reihenfolge nach dem Verlauf der Routine
    /// (completion.expectedTypeGroups, #3233, #3248).</summary>
    CompletionExpectedTypeGroups: Boolean;
    /// <summary>Beim Tippen nur Treffer (filter), alle Einträge mit Treffern oben (all) oder Treffer und darunter
    /// gedämpft der Rest (rest) (completion.listMode, #497).</summary>
    CompletionListMode: string;
    /// <summary>Wo der Listenmodus gilt: Mitgliederlisten nach "." (members) oder überall (everywhere)
    /// (completion.listMode.scope, #497).</summary>
    CompletionListScope: string;
  end;

  /// <summary>Zugang zu TAtlasCompletionListValues.</summary>
  TAtlasCompletionListSettings = class(TAtlasModuleSettings<TAtlasCompletionListValues>)
  public const
    /// <summary>Mindestwert für completion.listWidth.</summary>
    cMinListWidth = 240;
    /// <summary>Höchstwert für completion.panelWidth.</summary>
    cMaxPanelWidth = 600;
    /// <summary>Verzögerung bis zum automatischen Öffnen der Liste (#227); 0 = sofort.</summary>
    cMaxOpenDelay = 2000;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasCompletionListValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasCompletionListValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Höchstwert für completion.listWidth.</summary>
  cMaxListWidth = 720;
  /// <summary>Mindestwert für completion.panelWidth.</summary>
  cMinPanelWidth = 220;
  /// <summary>Wie TAtlasListModes.cModeNames bzw. ScopeNames (#497); Hosting darf den Root nicht einbinden, der
  /// Test prüft Gleichheit.</summary>
  cCompletionListModeNames: array[0..2] of string = ('filter', 'all', 'rest');
  cCompletionListScopeNames: array[0..1] of string = ('members', 'everywhere');

{ TAtlasCompletionListSettings }

class procedure TAtlasCompletionListSettings.Exchange(
  var AValues: TAtlasCompletionListValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Number('ListWidth', AValues.ListWidth);
  AIo.Number('PanelWidth', AValues.PanelWidth);
  AIo.Flag('PanelCollapsed', AValues.PanelCollapsed);
  AIo.Flag('SelectionMarker', AValues.SelectionMarker);
  AIo.Flag('AutoParentheses', AValues.AutoParentheses);
  AIo.Flag('FixCase', AValues.FixCase);
  AIo.Flag('CommitCharacters', AValues.CommitCharacters);
  AIo.Flag('AutoUses', AValues.AutoUses);
  AIo.Number('OpenDelayMs', AValues.OpenDelayMs);
  AIo.Flag('FilterChips', AValues.FilterChips);
  AIo.Flag('Learning', AValues.Learning);
  AIo.Flag('CompletionVariantBranch', AValues.CompletionVariantBranch);
  AIo.Flag('CompletionExpectedTypeGroups', AValues.CompletionExpectedTypeGroups);
  AIo.Text('CompletionListMode', AValues.CompletionListMode);
  AIo.Text('CompletionListScope', AValues.CompletionListScope);
end;

class procedure TAtlasCompletionListSettings.Normalize(var AValues: TAtlasCompletionListValues);
begin
  if AValues.ListWidth <> 0 then
  begin
    AValues.ListWidth := EnsureRange(AValues.ListWidth, cMinListWidth, cMaxListWidth);
  end;
  AValues.PanelWidth := EnsureRange(AValues.PanelWidth, cMinPanelWidth, cMaxPanelWidth);
  AValues.CompletionListMode := Choice(AValues.CompletionListMode, cCompletionListModeNames);
  AValues.CompletionListScope := Choice(AValues.CompletionListScope, cCompletionListScopeNames);
  AValues.OpenDelayMs := EnsureRange(AValues.OpenDelayMs, 0, cMaxOpenDelay);
end;

end.
