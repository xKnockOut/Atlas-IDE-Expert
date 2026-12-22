/// <summary>Texte und Auswahl für den Reiter „Stabilität“ des Diagnosefensters (#4016), ohne VCL.</summary>
/// <remarks>
/// Übersetzt Ereignisse des Stabilitätsbuchs in die Texte des Reiters: Art, Funktion bzw. Ursache, Dauer bzw. Stand,
/// Einzelheiten für die Zwischenablage, Status- und Meldungszeile. Gezählt und gefiltert wird in
/// Atlas.Text.Stability.Summary; hier steht nur, wie es der Benutzer liest. Zeiten sind Ortszeit: AUtcOffset ist der
/// Abstand der Ortszeit zu UTC.</remarks>
unit Atlas.Plugin.Diagnostics.StabilityView;

interface

uses
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Text.Stability.Contract;

type
  /// <summary>Gelesener Stand des Buchs für den Reiter.</summary>
  TAtlasStabilityContent = record
    /// <summary>Ereignisse und Zahl der beschädigten Zeilen.</summary>
    Read: TStabilityRead;
    /// <summary>Größe der Datei.</summary>
    SizeBytes: Int64;
    /// <summary>Grund, aus dem das Buch nicht zu lesen bzw. (ClearFailed) nicht zu leeren war; '' = gelesen.
    /// </summary>
    Error: string;
    /// <summary>True = Error gilt dem Leeren; gelesen wurde dann nicht.</summary>
    ClearFailed: Boolean;
    /// <summary>Zeitpunkt des Lesens in Ortszeit.</summary>
    ReadAt: TDateTime;
    /// <summary>Abstand der Ortszeit zu UTC in Tagen.</summary>
    UtcOffset: TDateTime;
  end;

  /// <summary>Texte und Auswertung für den Reiter „Stabilität“.</summary>
  TAtlasStabilityView = class
  public const
    /// <summary>Zeiträume der Filterzeile in Tagen.</summary>
    cPeriods: array[0..2] of Integer = (7, 30, 90);
    /// <summary>Index der Vorgabe in cPeriods.</summary>
    cDefaultPeriod = 1;
    /// <summary>Ab so vielen Hängern über einer Sekunde je Tag mit Ereignissen gilt eine Version als auffällig.
    /// </summary>
    cManyHangsPerDay = 5;
  public
    /// <summary>Name der Ereignisart AKind.</summary>
    class function KindText(AKind: TStabilityKind): string; static;
    /// <summary>Betroffene Funktion bzw. Ursache von AEvent in einer Zeile.</summary>
    class function Cause(const AEvent: TStabilityEvent): string; static;
    /// <summary>Dauer eines Hängers, Adressraum eines Compilerfehlers bzw. Zahl der Neustarts; sonst „–“.</summary>
    class function Value(const AEvent: TStabilityEvent): string; static;
    /// <summary>Dauer AMs in Sekunden mit einer Nachkommastelle, unter einer Sekunde in Millisekunden.</summary>
    class function Duration(AMs: Int64): string; static;
    /// <summary>Tag und Uhrzeit von ATimeUtc in Ortszeit.</summary>
    class function TimeText(ATimeUtc, AUtcOffset: TDateTime): string; static;
    /// <summary>Tag ADay (Ortszeit) ohne Jahr.</summary>
    class function DayText(ADay: TDateTime): string; static;
    /// <summary>AEvent mit allen bekannten Angaben, je Angabe eine Zeile (Zwischenablage).</summary>
    class function Details(const AEvent: TStabilityEvent; AUtcOffset: TDateTime): string; static;
    /// <summary>Atlas-Versionen in AEvents, die zuletzt begonnene zuerst, jede einmal.</summary>
    class function VersionNames(const AEvents: TArray<TStabilityEvent>): TArray<string>; static;
    /// <summary>Hat AVersion auffällig viele Hänger über einer Sekunde (cManyHangsPerDay)?</summary>
    class function ManyHangs(const AVersion: TStabilityVersion): Boolean; static;
    /// <summary>Statuszeile zu den gezeigten Ereignissen AShown der letzten ADays Tage.</summary>
    class function Status(const AContent: TAtlasStabilityContent; const AShown: TArray<TStabilityEvent>;
      ADays: Integer): string; static;
    /// <summary>Filter AFilter in einer Zeile für den kopierten Bericht: Zeitraum, Version und Arten.</summary>
    class function Selection(const AFilter: TStabilityFilter): string; static;
    /// <summary>Meldungszeile: nicht zu lesen, nicht zu leeren oder übersprungene Zeilen; '' ohne.</summary>
    class function Problem(const AContent: TAtlasStabilityContent): string; static;
    /// <summary>Index des Hängers AEvent in AHangs (Reiter „Hänger“, nur laufende Messung); -1, wenn er dort nicht
    /// steht oder AEvent kein Hänger ist.</summary>
    class function HangIndex(const AHangs: TArray<TAtlasHangEntry>; const AEvent: TStabilityEvent;
      AUtcOffset: TDateTime): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings;

const
  cKindIds: array[TStabilityKind] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.StabilityKindCrash,
    TAtlasDiagnosticsTextId.StabilityKindHang, TAtlasDiagnosticsTextId.StabilityKindTrip,
    TAtlasDiagnosticsTextId.StabilityKindServer, TAtlasDiagnosticsTextId.StabilityKindCompiler,
    TAtlasDiagnosticsTextId.StabilityKindBrake);
  cNoValue = '–';
  cKilobyte = 1024;
  cMsPerSecond = 1000;
  // So viel später als das Ende des Hängers steht sein Ereignis höchstens im Buch.
  cSameHangSeconds = 5;

/// <summary>AValue mit einer Nachkommastelle und dem Dezimalzeichen der Sprache.</summary>
function OneDecimal(AValue: Double): string;
var
  mSettings: TFormatSettings;
begin
  mSettings := TFormatSettings.Invariant;
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    mSettings.DecimalSeparator := ',';
  end;
  Result := FormatFloat('0.0', AValue, mSettings);
end;

/// <summary>Text für eine Zahl: AOne bei 1, sonst AMany, mit der Zahl eingesetzt.</summary>
function Counted(ACount: Integer; AOne, AMany: TAtlasDiagnosticsTextId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(AOne, [ACount]);
  end
  else
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(AMany, [ACount]);
  end;
end;

/// <summary>AFirst, sonst ASecond, sonst der Text AOtherwise.</summary>
function FirstOf(const AFirst, ASecond: string; AOtherwise: TAtlasDiagnosticsTextId): string;
begin
  Result := AFirst;
  if Result = '' then
  begin
    Result := ASecond;
  end;
  if Result = '' then
  begin
    Result := TAtlasDiagnosticsStrings.Text(AOtherwise);
  end;
end;

/// <summary>Funktion und Grund einer Abschaltung.</summary>
function TripCause(const AEvent: TStabilityEvent): string;
begin
  Result := AEvent.Feature;
  if (Result <> '') and (AEvent.Detail <> '') then
  begin
    Result := Result + ': ';
  end;
  Result := Result + AEvent.Detail;
end;

/// <summary>Zeile der Einzelheiten aus einer Beschriftung und einem Wert.</summary>
function DetailLine(AId: TAtlasDiagnosticsTextId; const AValue: string): string;
begin
  Result := TAtlasDiagnosticsStrings.Text(AId) + ': ' + AValue;
end;

/// <summary>Tag mit Jahr und Uhrzeit mit Sekunden von ATimeUtc in Ortszeit.</summary>
function FullTime(ATimeUtc, AUtcOffset: TDateTime): string;
begin
  Result := FormatDateTime('dd.mm.yyyy hh":"nn":"ss', ATimeUtc + AUtcOffset);
end;

/// <summary>Zeile zu AEvent.Detail: bei einem Absturz der Beginn der Sitzung in Ortszeit, sonst der Text selbst.
/// </summary>
function EventDetail(const AEvent: TStabilityEvent; AUtcOffset: TDateTime): string;
var
  mStarted: TDateTime;
begin
  if (AEvent.Kind = TStabilityKind.Crash) and TryISO8601ToDate(AEvent.Detail, mStarted, True) then
  begin
    Result := DetailLine(TAtlasDiagnosticsTextId.StabilitySessionStart, FullTime(mStarted, AUtcOffset));
  end
  else
  begin
    Result := DetailLine(TAtlasDiagnosticsTextId.StabilityDetail, AEvent.Detail);
  end;
end;

{ TAtlasStabilityView }

class function TAtlasStabilityView.Duration(AMs: Int64): string;
begin
  if AMs < cMsPerSecond then
  begin
    Result := IntToStr(AMs) + ' ms';
  end
  else
  begin
    Result := OneDecimal(AMs / cMsPerSecond) + ' s';
  end;
end;

class function TAtlasStabilityView.KindText(AKind: TStabilityKind): string;
begin
  Result := TAtlasDiagnosticsStrings.Text(cKindIds[AKind]);
end;

class function TAtlasStabilityView.Cause(const AEvent: TStabilityEvent): string;
begin
  case AEvent.Kind of
    TStabilityKind.Crash:
      if AEvent.Feature = '' then
      begin
        Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityCrashCause);
      end
      else
      begin
        Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityCrashFeature, [AEvent.Feature]);
      end;
    TStabilityKind.Hang:
      Result := FirstOf(AEvent.Feature, AEvent.Detail, TAtlasDiagnosticsTextId.StabilityNoAtlas);
    TStabilityKind.Trip, TStabilityKind.Brake:
      Result := FirstOf(TripCause(AEvent), '', TAtlasDiagnosticsTextId.StabilityNoCause);
  else
    Result := FirstOf(AEvent.Detail, AEvent.Feature, TAtlasDiagnosticsTextId.StabilityNoCause);
  end;
end;

class function TAtlasStabilityView.Value(const AEvent: TStabilityEvent): string;
begin
  Result := cNoValue;
  if AEvent.Kind = TStabilityKind.Hang then
  begin
    Result := Duration(AEvent.DurationMs);
  end
  else if AEvent.AddressSpaceMb > 0 then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityAddressSpace,
      [OneDecimal(AEvent.AddressSpaceMb / cKilobyte)]);
  end
  else if AEvent.Count > 1 then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityRestarts, [AEvent.Count]);
  end;
end;

class function TAtlasStabilityView.TimeText(ATimeUtc, AUtcOffset: TDateTime): string;
begin
  Result := FormatDateTime('dd.mm. hh":"nn', ATimeUtc + AUtcOffset);
end;

class function TAtlasStabilityView.DayText(ADay: TDateTime): string;
begin
  Result := FormatDateTime('dd.mm.', ADay);
end;

class function TAtlasStabilityView.Details(const AEvent: TStabilityEvent; AUtcOffset: TDateTime): string;
var
  mLines: TArray<string>;
  mValue: string;
begin
  mLines := TArray<string>.Create(KindText(AEvent.Kind) + ': ' + Cause(AEvent),
    DetailLine(TAtlasDiagnosticsTextId.DiagColTime, FullTime(AEvent.TimeUtc, AUtcOffset)),
    DetailLine(TAtlasDiagnosticsTextId.StabilityColVersion, AEvent.AtlasVersion + ' · ' + AEvent.DelphiVersion));
  // Steht die Einzelheit schon als Ursache in der ersten Zeile, käme sie doppelt.
  if (AEvent.Detail <> '') and (Pos(AEvent.Detail, Cause(AEvent)) = 0) then
  begin
    mLines := mLines + TArray<string>.Create(EventDetail(AEvent, AUtcOffset));
  end;
  mValue := Value(AEvent);
  if AEvent.ThresholdMs > 0 then
  begin
    mValue := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityThreshold, [mValue, AEvent.ThresholdMs]);
  end;
  if mValue <> cNoValue then
  begin
    mLines := mLines + TArray<string>.Create(DetailLine(TAtlasDiagnosticsTextId.StabilityColValue, mValue));
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasStabilityView.VersionNames(const AEvents: TArray<TStabilityEvent>): TArray<string>;
var
  mEvent: TStabilityEvent;
  mNames: TList<string>;
  mSeen: THashSet<string>;
begin
  mNames := TList<string>.Create;
  mSeen := THashSet<string>.Create;
  try
    for mEvent in AEvents do
    begin
      if (mEvent.AtlasVersion <> '') and mSeen.Add(mEvent.AtlasVersion) then
      begin
        mNames.Add(mEvent.AtlasVersion);
      end;
    end;
    mNames.Reverse;
    Result := mNames.ToArray;
  finally
    mSeen.Free;
    mNames.Free;
  end;
end;

class function TAtlasStabilityView.ManyHangs(const AVersion: TStabilityVersion): Boolean;
begin
  Result := (AVersion.LongHangs > 0) and (AVersion.LongHangs >= cManyHangsPerDay * AVersion.Days);
end;

class function TAtlasStabilityView.Status(const AContent: TAtlasStabilityContent;
  const AShown: TArray<TStabilityEvent>; ADays: Integer): string;
begin
  Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityStatus,
    [Counted(Length(AShown), TAtlasDiagnosticsTextId.StabilityEventsOne, TAtlasDiagnosticsTextId.StabilityEventsMany),
    ADays, Counted(Length(VersionNames(AShown)), TAtlasDiagnosticsTextId.StabilityVersionsOne,
    TAtlasDiagnosticsTextId.StabilityVersionsMany), Ceil(AContent.SizeBytes / cKilobyte),
    TimeText(AContent.ReadAt, 0)]);
end;

class function TAtlasStabilityView.Selection(const AFilter: TStabilityFilter): string;
var
  mKind: TStabilityKind;
  mKinds: TArray<string>;
begin
  mKinds := nil;
  for mKind in AFilter.Kinds do
  begin
    mKinds := mKinds + TArray<string>.Create(KindText(mKind));
  end;
  Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilitySelection, [string.Join(' · ',
    TArray<string>.Create(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityPeriod, [AFilter.Days]),
    FirstOf(AFilter.Version, '', TAtlasDiagnosticsTextId.StabilityAllVersions),
    FirstOf(string.Join(', ', mKinds), '', TAtlasDiagnosticsTextId.StabilityAllKinds)))]);
end;

class function TAtlasStabilityView.Problem(const AContent: TAtlasStabilityContent): string;
begin
  Result := '';
  if AContent.ClearFailed then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityClearError, [AContent.Error]);
  end
  else if AContent.Error <> '' then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityReadError, [AContent.Error]);
  end
  else if AContent.Read.Skipped > 0 then
  begin
    Result := Counted(AContent.Read.Skipped, TAtlasDiagnosticsTextId.StabilityDamagedOne,
      TAtlasDiagnosticsTextId.StabilityDamagedMany);
  end;
end;

class function TAtlasStabilityView.HangIndex(const AHangs: TArray<TAtlasHangEntry>; const AEvent: TStabilityEvent;
  AUtcOffset: TDateTime): Integer;
var
  mIndex: Integer;
  mAt: TDateTime;
begin
  Result := -1;
  if AEvent.Kind <> TStabilityKind.Hang then
  begin
    Exit;
  end;
  // Das Fenster nennt den Augenblick, in dem der Hänger die Schwelle erreichte.
  mAt := AEvent.TimeUtc + AUtcOffset - Max(0, AEvent.DurationMs - AEvent.ThresholdMs) / MSecsPerDay;
  for mIndex := 0 to High(AHangs) do
  begin
    if (AHangs[mIndex].DurationMs = AEvent.DurationMs) and
      (Abs(AHangs[mIndex].At - mAt) * SecsPerDay <= cSameHangSeconds) then
    begin
      Result := mIndex;
    end;
  end;
end;

end.
