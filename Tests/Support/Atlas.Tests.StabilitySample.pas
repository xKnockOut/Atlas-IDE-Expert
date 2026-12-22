/// <summary>Beispiel eines gelesenen Stabilitätsbuchs (#4016) für die Tests des Reiters „Stabilität“.</summary>
unit Atlas.Tests.StabilitySample;

interface

uses
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Text.Stability.Contract;

type
  TStabilitySample = record
  public const
    /// <summary>Ortszeit der Tests: UTC + 1 Stunde.</summary>
    cOffset = 1 / 24;
  public
    /// <summary>Heute um 10:40 Ortszeit: 16.12.2026.</summary>
    class function Today: TDateTime; static;
    /// <summary>Ereignis der Art AKind vor ADaysAgo Tagen (Ortszeit) mit Version AVersion.</summary>
    class function Event(ADaysAgo: Double; AKind: TStabilityKind; const AVersion: string): TStabilityEvent; static;
    /// <summary>Stand mit AEvents, gelesen heute.</summary>
    class function Content(const AEvents: TArray<TStabilityEvent>): TAtlasStabilityContent; static;
    /// <summary>Drei Versionen über 80 Tage; gestern (15.12.) ein Hänger und eine Abschaltung mit 2.6.0.</summary>
    class function Filled: TAtlasStabilityContent; static;
  end;

implementation

uses
  System.DateUtils;

{ TStabilitySample }

class function TStabilitySample.Today: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 16, 10, 40, 0, 0);
end;

class function TStabilitySample.Event(ADaysAgo: Double; AKind: TStabilityKind; const AVersion: string):
  TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.TimeUtc := Today - cOffset - ADaysAgo;
  Result.Kind := AKind;
  Result.AtlasVersion := AVersion;
  Result.DelphiVersion := 'Delphi 13';
end;

class function TStabilitySample.Content(const AEvents: TArray<TStabilityEvent>): TAtlasStabilityContent;
begin
  Result := Default(TAtlasStabilityContent);
  Result.Read.Events := AEvents;
  Result.SizeBytes := 200 * Length(AEvents);
  Result.ReadAt := Today;
  Result.UtcOffset := cOffset;
end;

class function TStabilitySample.Filled: TAtlasStabilityContent;
begin
  Result := Content(TArray<TStabilityEvent>.Create(Event(80, TStabilityKind.Hang, '2.4.0'),
    Event(20, TStabilityKind.Crash, '2.5.0'), Event(3, TStabilityKind.Hang, '2.5.0'),
    Event(1.01, TStabilityKind.Hang, '2.6.0'), Event(1, TStabilityKind.Trip, '2.6.0')));
end;

end.
