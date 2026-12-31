/// <summary>Texte des Eingabefelds für Abfragen (#2438).</summary>
/// <remarks>
/// Fehlerstellen meldet nur YouTrack; GitHub prüft Abfragen nicht. Deshalb nennt
/// der Tooltip YouTrack beim Namen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Texte des Eingabefelds.</summary>
  TAtlasQueryEditTextId = (NotUnderstood, DidYouMean);

  /// <summary>Liest die Texte des Eingabefelds in der Sprache der Oberfläche.</summary>
  TAtlasQueryEditStrings = class
  public
    /// <summary>Tooltip der Fehlerstelle APlace; ABest = Ersatz, '' ohne.</summary>
    class function ErrorHint(const APlace, ABest: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasQueryEditTextId] of string = (
    ('YouTrack versteht „%s“ nicht.',
     'Meintest du „%s“?'),
    ('YouTrack does not understand “%s”.',
     'Did you mean “%s”?'));

{ TAtlasQueryEditStrings }

class function TAtlasQueryEditStrings.ErrorHint(const APlace, ABest: string): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, TAtlasQueryEditTextId.NotUnderstood], [APlace]);
  if ABest <> '' then
  begin
    Result := Result + ' ' + Format(cTexts[TAtlasStrings.Language, TAtlasQueryEditTextId.DidYouMean], [ABest]);
  end;
end;

end.
