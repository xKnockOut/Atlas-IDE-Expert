/// <summary>Alter eines Zeitpunkts als Text: „gerade eben“, „vor 5 Min.“, „gestern 18:40“.</summary>
/// <remarks>
/// Alter eines Zeitpunkts für die Ansichten der Willkommensseite (#755, #3807), ohne Steuerelement: Bereich
/// „Weiterarbeiten“ und Titelzeile eigener Kacheln. Die Stufen kommen aus den Regeln der Seite
/// (IAtlasWelcomeContinueRules.Age), gerechnet wird in Ortszeit.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Age;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  /// <summary>Alter als Text in der Sprache der Oberfläche.</summary>
  TAtlasWelcomeAge = class
  public
    /// <summary>„gerade eben“, „vor 5 Min.“, „vor 2 Std.“, „gestern 18:40“ bzw. Datum mit Uhrzeit für AAtUtc
    /// gegenüber ANowUtc, Stufen nach ARules; '' ohne Zeitpunkt.</summary>
    class function Text(AAtUtc, ANowUtc: TDateTime; const ARules: IAtlasWelcomeContinueRules): string;
      static;
  end;

implementation

uses
  System.DateUtils,
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Hosting.Texts;

{ TAtlasWelcomeAge }

class function TAtlasWelcomeAge.Text(AAtUtc, ANowUtc: TDateTime;
  const ARules: IAtlasWelcomeContinueRules): string;
var
  mAtLocal: TDateTime;
  mValue: Integer;
begin
  Result := '';
  if AAtUtc <= 0 then
  begin
    Exit;
  end;
  mAtLocal := TTimeZone.Local.ToLocalTime(AAtUtc);
  case ARules.Age(mAtLocal, TTimeZone.Local.ToLocalTime(ANowUtc), mValue) of
    TAtlasContinueAge.JustNow:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeContinueJustNow);
    TAtlasContinueAge.Minutes:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueMinutes, [mValue]);
    TAtlasContinueAge.Hours:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueHours, [mValue]);
    TAtlasContinueAge.Yesterday:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueYesterday, [FormatDateTime('t', mAtLocal)]);
  else
    Result := FormatDateTime('ddddd t', mAtLocal);
  end;
end;

end.
