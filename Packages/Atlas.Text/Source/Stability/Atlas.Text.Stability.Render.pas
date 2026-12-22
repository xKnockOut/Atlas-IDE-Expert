/// <summary>Schreibt den Abschnitt „Stabilität je Version“ aus dem Stabilitätsbuch (#4016) als Markdown, deutsch
/// oder englisch, für die Auswertung des Diagnosepakets (MCP analyze_report, #3636).</summary>
unit Atlas.Text.Stability.Render;

interface

uses
  Atlas.Text.Stability.Contract;

type
  TStabilityRender = class
  public
    /// <summary>Überschrift, Tabelle je Version (älteste zuerst) und Zeile mit Zahl der Ereignisse und
    /// übersprungenen Zeilen; ohne Ereignisse ein Satz statt der Tabelle. Tage in UTC.</summary>
    class function Section(const ARead: TStabilityRead; AEnglish: Boolean): string; overload; static;
    /// <summary>Wie oben, Tage in Ortszeit mit dem Abstand AUtcOffset zu UTC in Tagen.</summary>
    class function Section(const ARead: TStabilityRead; AEnglish: Boolean; AUtcOffset: TDateTime): string; overload;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  Atlas.Text.Stability.Summary;

type
  /// <summary>Ein Text in beiden Sprachen (Atlas.Text kennt Atlas.Common und damit TAtlasText nicht).</summary>
  TStabilityText = record
    De: string;
    En: string;
  end;

{$SCOPEDENUMS ON}
  TStabilityTextId = (Title, Header, Rule, Row, Empty, EventsOne, EventsMany, SkippedOne, SkippedMany);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TStabilityTextId] of TStabilityText = (
    (De: '### Stabilität je Version'; En: '### Stability per version'),
    (De: '| Version | Tage | Abstürze | Hänger > 1 s | Abschaltungen | Server neu | Compilerfehler |';
     En: '| Version | Days | Crashes | Hangs > 1 s | Trips | Server restarts | Compiler errors |'),
    (De: '|---|--:|--:|--:|--:|--:|--:|'; En: '|---|--:|--:|--:|--:|--:|--:|'),
    (De: '| %s · %s | %d | %d | %d | %d | %d | %d |'; En: '| %s · %s | %d | %d | %d | %d | %d | %d |'),
    (De: 'Keine Ereignisse im Stabilitätsbuch.'; En: 'No events in the stability log.'),
    (De: 'Aus dem Stabilitätsbuch: %d Ereignis'; En: 'From the stability log: %d event'),
    (De: 'Aus dem Stabilitätsbuch: %d Ereignisse'; En: 'From the stability log: %d events'),
    (De: ', %d beschädigte Zeile übersprungen'; En: ', %d damaged line skipped'),
    (De: ', %d beschädigte Zeilen übersprungen'; En: ', %d damaged lines skipped'));

/// <summary>Text AId in der gewählten Sprache.</summary>
function Say(AEnglish: Boolean; AId: TStabilityTextId): string;
begin
  Result := IfThen(AEnglish, cTexts[AId].En, cTexts[AId].De);
end;

/// <summary>Text für eine Zahl: AOne bei 1, sonst AMany, mit der Zahl eingesetzt.</summary>
function Counted(AEnglish: Boolean; ACount: Integer; AOne, AMany: TStabilityTextId): string;
begin
  if ACount = 1 then
  begin
    Result := Format(Say(AEnglish, AOne), [ACount]);
  end
  else
  begin
    Result := Format(Say(AEnglish, AMany), [ACount]);
  end;
end;

/// <summary>Zeile der Tabelle zu einer Version.</summary>
function RowOf(const AVersion: TStabilityVersion; AEnglish: Boolean): string;
begin
  Result := Format(Say(AEnglish, TStabilityTextId.Row), [AVersion.Version, AVersion.Delphi, AVersion.Days,
    AVersion.Crashes, AVersion.LongHangs, AVersion.Trips, AVersion.ServerRestarts, AVersion.CompilerErrors]);
end;

/// <summary>Zeile unter der Tabelle: Zahl der Ereignisse und der übersprungenen Zeilen.</summary>
function FootOf(const ARead: TStabilityRead; AEnglish: Boolean): string;
begin
  Result := Counted(AEnglish, Length(ARead.Events), TStabilityTextId.EventsOne, TStabilityTextId.EventsMany);
  if ARead.Skipped > 0 then
  begin
    Result := Result + Counted(AEnglish, ARead.Skipped, TStabilityTextId.SkippedOne, TStabilityTextId.SkippedMany);
  end;
  Result := Result + '.';
end;

{ TStabilityRender }

class function TStabilityRender.Section(const ARead: TStabilityRead; AEnglish: Boolean): string;
begin
  Result := Section(ARead, AEnglish, 0);
end;

class function TStabilityRender.Section(const ARead: TStabilityRead; AEnglish: Boolean; AUtcOffset: TDateTime):
  string;
var
  mLines: TStringList;
  mVersion: TStabilityVersion;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(Say(AEnglish, TStabilityTextId.Title));
    mLines.Add('');
    if Length(ARead.Events) = 0 then
    begin
      mLines.Add(Say(AEnglish, TStabilityTextId.Empty));
    end
    else
    begin
      mLines.Add(Say(AEnglish, TStabilityTextId.Header));
      mLines.Add(Say(AEnglish, TStabilityTextId.Rule));
      for mVersion in TStabilitySummary.Versions(ARead.Events, AUtcOffset) do
      begin
        mLines.Add(RowOf(mVersion, AEnglish));
      end;
    end;
    if (Length(ARead.Events) > 0) or (ARead.Skipped > 0) then
    begin
      mLines.Add('');
      mLines.Add(FootOf(ARead, AEnglish));
    end;
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

end.
