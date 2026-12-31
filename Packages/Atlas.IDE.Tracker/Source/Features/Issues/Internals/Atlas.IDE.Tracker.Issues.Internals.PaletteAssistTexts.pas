/// <summary>Statuszeile zu einer Fehlerstelle in der Issue-Suche der Befehlspalette (#2438).</summary>
/// <remarks>
/// Fehlerstellen meldet nur YouTrack; GitHub prüft Abfragen nicht. Deshalb nennt
/// die Zeile YouTrack beim Namen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.PaletteAssistTexts;

interface

type
  /// <summary>Liest die Texte in der Sprache der Oberfläche.</summary>
  TAtlasPaletteAssistStrings = class
  public
    /// <summary>„YouTrack versteht „APlace“ nicht.“</summary>
    class function NotUnderstood(const APlace: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Statuszeile je Sprache.</summary>
  cNotUnderstood: array[TAtlasLanguage] of string = (
    'YouTrack versteht „%s“ nicht.', // german-ok: deutsche Fassung, darunter die englische
    'YouTrack does not understand “%s”.');

{ TAtlasPaletteAssistStrings }

class function TAtlasPaletteAssistStrings.NotUnderstood(const APlace: string): string;
begin
  Result := Format(cNotUnderstood[TAtlasStrings.Language], [APlace]);
end;

end.
