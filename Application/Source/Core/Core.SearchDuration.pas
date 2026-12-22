/// <summary>Dauer einer Suche mit Bau und Testlauf als kurzer Text.</summary>
/// <remarks>
/// Host-Rolle Core: Dauer in den Berichten von find_breaking_commit (#3932) und find_breaking_change (#4003): unter
/// einer Minute Sekunden, sonst gerundete Minuten.</remarks>
unit Core.SearchDuration;

interface

type
  /// <summary>Dauer als Text in der aktuellen Sprache.</summary>
  TSearchDuration = class
  public
    /// <summary>ASeconds als „45 s“, ab einer Minute gerundet als „7 min“.</summary>
    class function Text(ASeconds: Integer): string; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit in beiden Sprachen.</summary>
  TSearchDurationText = (Minutes, Seconds);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte der Dauer.</summary>
  cTexts: array[TSearchDurationText] of TAtlasText = (
    (De: '%d min'; En: '%d min'),
    (De: '%d s'; En: '%d s'));
  /// <summary>Ab so vielen Sekunden nennt der Text Minuten.</summary>
  cSecondsPerMinute = 60;

{ TSearchDuration }

class function TSearchDuration.Text(ASeconds: Integer): string;
begin
  if ASeconds < cSecondsPerMinute then
  begin
    Result := cTexts[TSearchDurationText.Seconds].Fmt([ASeconds]);
  end
  else
  begin
    Result := cTexts[TSearchDurationText.Minutes].Fmt([(ASeconds + cSecondsPerMinute div 2) div cSecondsPerMinute]);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.SearchDuration', cTexts);

end.
