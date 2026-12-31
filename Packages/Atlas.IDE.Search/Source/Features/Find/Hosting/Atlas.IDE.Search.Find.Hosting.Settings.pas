/// <summary>Einstellungen der Suche in Dateien (search.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Search.Find.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Suche in Dateien.</summary>
  TAtlasFindValues = record
    /// <summary>Treffer in den Meldungen nach Routine gruppieren (#2286, search.resultsByRoutine); aus = flache
    /// Liste. Vorgabe an.</summary>
    SearchResultsByRoutine: Boolean;
    /// <summary>Treffer in Formulardateien mit Komponente und Eigenschaft, Doppelklick in den Designer (#2291,
    /// search.formHitsInDesigner). Vorgabe an.</summary>
    SearchFormHitsInDesigner: Boolean;
    /// <summary>Option „.*“ (regulärer Ausdruck) und Vorschau in der Suchleiste (#893, search.regex). Vorgabe an.
    /// </summary>
    SearchRegex: Boolean;
    /// <summary>Länge des Such- und Ersetzen-Verlaufs (#893, search.history; 0 = kein Verlauf, Vorgabe 20).
    /// </summary>
    SearchHistory: Integer;
    /// <summary>Bereiche „Offene Dateien“, „Projekt“, „Projektgruppe“ in der Suchleiste (#893, search.multiFile).
    /// Vorgabe an.</summary>
    SearchMultiFile: Boolean;
    /// <summary>Feld „Dateien“ (Dateimasken) in der Suchleiste bei Suchen über Dateien (#2287, search.fileMasks).
    /// Vorgabe an.</summary>
    SearchFileMasks: Boolean;
    /// <summary>Masken, die eine neue Suche im leeren Feld vorfindet (#2287, search.fileMasks.default). Vorgabe leer.
    /// </summary>
    SearchFileMasksDefault: string;
    /// <summary>Schalter „AB“ (Schreibweise erhalten) in der Ersetzen-Zeile der Suchleiste (#2285,
    /// search.preserveCase). Vorgabe an.</summary>
    SearchPreserveCase: Boolean;
    /// <summary>Schalter „Wert“ in der Suchleiste (#2607, search.value): Zahlen und Farben in allen Schreibweisen.
    /// Vorgabe an.</summary>
    SearchValue: Boolean;
    /// <summary>Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“ in der Suchleiste (#2289, search.history.vcs). Vorgabe
    /// an.</summary>
    SearchHistoryVcs: Boolean;
    /// <summary>Eigene Regex-Bausteine für das Menü am Schalter „.*“ (#2293, search.regexSnippets) als JSON-Text
    /// (Liste aus name und pattern). Vorgabe '[]'.</summary>
    SearchRegexSnippets: string;
    /// <summary>Beim Tippen zum ersten Treffer der Unit bzw. des Bereichs springen statt zum nächsten ab der
    /// Cursorposition (#1242, search.fromFirstHit). Vorgabe aus.</summary>
    SearchFromFirstHit: Boolean;
  end;

  /// <summary>Zugang zu TAtlasFindValues.</summary>
  TAtlasFindSettings = class(TAtlasModuleSettings<TAtlasFindValues>)
  public const
    /// <summary>Höchstwert für search.history.</summary>
    cMaxSearchHistory = 100;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasFindValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasFindValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

{ TAtlasFindSettings }

class procedure TAtlasFindSettings.Exchange(var AValues: TAtlasFindValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('SearchResultsByRoutine', AValues.SearchResultsByRoutine);
  AIo.Flag('SearchFormHitsInDesigner', AValues.SearchFormHitsInDesigner);
  AIo.Flag('SearchRegex', AValues.SearchRegex);
  AIo.Number('SearchHistory', AValues.SearchHistory);
  AIo.Flag('SearchMultiFile', AValues.SearchMultiFile);
  AIo.Flag('SearchFileMasks', AValues.SearchFileMasks);
  AIo.Text('SearchFileMasksDefault', AValues.SearchFileMasksDefault);
  AIo.Flag('SearchPreserveCase', AValues.SearchPreserveCase);
  AIo.Flag('SearchValue', AValues.SearchValue);
  AIo.Flag('SearchHistoryVcs', AValues.SearchHistoryVcs);
  AIo.Text('SearchRegexSnippets', AValues.SearchRegexSnippets);
  AIo.Flag('SearchFromFirstHit', AValues.SearchFromFirstHit);
end;

class procedure TAtlasFindSettings.Normalize(var AValues: TAtlasFindValues);
begin
  AValues.SearchHistory := EnsureRange(AValues.SearchHistory, 0, cMaxSearchHistory);
  AValues.SearchRegexSnippets := Trim(AValues.SearchRegexSnippets);
  if AValues.SearchRegexSnippets = '' then
  begin
    AValues.SearchRegexSnippets := '[]';
  end;
end;

end.
