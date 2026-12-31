/// <summary>Vertrag der Texte auf der Seite Issue-Tracker: Kommentarvorlagen, Pfadlisten und Abfragevorlagen.</summary>
/// <remarks>
/// Umrechnungen zwischen gespeicherten Werten und Eingabefeldern (#1263, #1266, #1926),
/// ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SettingsTexts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Templates;

type
  /// <summary>Texte der Seite; ohne eigenen Zustand.</summary>
  IAtlasTrackerSettingsTexts = interface
    ['{981A5E21-321A-4548-B1B2-7A91F327431D}']
    /// <summary>Kommentarvorlage beim Beenden: Die unveränderte Vorgabe folgt der Sprache der Oberfläche.</summary>
    function EndComment(const AStored: string; AEnglish: Boolean): string;
    /// <summary>Kommentarvorlage beim Prüfen (#2126): Die unveränderte Vorgabe folgt der Sprache der Oberfläche.
    /// </summary>
    function ReviewComment(const AStored: string; AEnglish: Boolean): string;
    /// <summary>Pfade aus AText, eine je Zeile bzw. getrennt durch „;“, ohne leere und doppelte.</summary>
    function SplitPaths(const AText: string): TArray<string>;
    /// <summary>Vorlagen des Anbieters AProvider in der Sprache ALanguage; '' = beide Sprachen.</summary>
    function Templates(const AProvider, ALanguage: string): TArray<TAtlasTrackerTemplate>;
  end;

implementation

end.
