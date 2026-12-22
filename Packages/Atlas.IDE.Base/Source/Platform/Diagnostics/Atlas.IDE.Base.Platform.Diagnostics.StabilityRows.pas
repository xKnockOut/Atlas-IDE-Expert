/// <summary>Spalten und Zeilen der beiden Tabellen im Reiter „Stabilität“ (#4016), ohne Steuerelemente.</summary>
/// <remarks>
/// Macht aus den Kennzahlen je Version und den Ereignissen eines Tages die Zellen von TAtlasDiagnosticGrid. Abstürze
/// stehen in Fehlerfarbe, auffällig viele Hänger in Warnfarbe. Die Texte je Ereignis kommen aus TAtlasStabilityView.
/// </remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityRows;

interface

uses
  Atlas.Text.Stability.Contract,
  Atlas.IDE.Base.Platform.Diagnostics.Grid;

type
  /// <summary>Spalten und Zeilen der beiden Tabellen des Reiters.</summary>
  TAtlasStabilityGridRows = record
  public const
    /// <summary>Spalte der Abstürze in der Tabelle je Version; sie und die der Hänger werden markiert.</summary>
    cCrashColumn = 2;
    /// <summary>Spalte der Hänger, siehe cCrashColumn.</summary>
    cHangColumn = 3;
    /// <summary>Restspalte der Ereignisse: Funktion, Ursache.</summary>
    cCauseColumn = 2;
  public
    /// <summary>Tabelle AGrid mit den Spalten je Version: Version mit Delphi, dann die Zahlen rechtsbündig.</summary>
    class procedure SetVersionColumns(AGrid: TAtlasDiagnosticGrid); static;
    /// <summary>Tabelle AGrid mit den Spalten der Ereignisse: Zeit, Art, Funktion bzw. Ursache, Dauer bzw. Stand.
    /// </summary>
    class procedure SetEventColumns(AGrid: TAtlasDiagnosticGrid); static;
    /// <summary>Je Version aus AVersions eine Zeile.</summary>
    class function Versions(const AVersions: TArray<TStabilityVersion>): TArray<TAtlasGridRow>; static;
    /// <summary>Je Ereignis aus AEvents eine Zeile; Zeiten in Ortszeit mit dem Abstand AUtcOffset zu UTC.</summary>
    class function Events(const AEvents: TArray<TStabilityEvent>; AUtcOffset: TDateTime): TArray<TAtlasGridRow>;
      static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.IDE.Base.Platform.Diagnostics.PluginRows;

const
  /// <summary>Je Version: Version, Tage, Abstürze, Hänger &gt; 1 s, Abschaltungen, Server neu, Compilerfehler.
  /// </summary>
  cVersionIds: array[0..6] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.StabilityColVersion,
    TAtlasDiagnosticsTextId.StabilityColDays, TAtlasDiagnosticsTextId.StabilityColCrashes,
    TAtlasDiagnosticsTextId.StabilityColHangs, TAtlasDiagnosticsTextId.StabilityColTrips,
    TAtlasDiagnosticsTextId.StabilityColServer, TAtlasDiagnosticsTextId.StabilityColCompiler);
  /// <summary>Je Spalte die längere Überschrift (deutsch, englisch) und der Innenabstand der Zelle.</summary>
  cVersionWidths: array[0..6] of Integer = (0, 40, 62, 82, 90, 90, 92);
  cVersionRight: array[0..6] of Boolean = (False, True, True, True, True, True, True);
  /// <summary>Gekürzt wird nur die Version; die Zahlen behalten ihre Breite, darunter rollt die Tabelle.</summary>
  cVersionFillMin = 80;
  cVersionFixedMin = 92;
  /// <summary>Ereignisse: Zeit, Art, Funktion bzw. Ursache, Dauer bzw. Stand.</summary>
  cEventIds: array[0..3] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColTime,
    TAtlasDiagnosticsTextId.StabilityColKind, TAtlasDiagnosticsTextId.StabilityColCause,
    TAtlasDiagnosticsTextId.StabilityColValue);
  cEventWidths: array[0..3] of Integer = (80, 92, 0, 122);
  cEventRight: array[0..3] of Boolean = (False, False, False, True);
  /// <summary>Bei 300 Pixeln (kleinste Breite des Reiters) bleiben Tag und Uhrzeit ganz zu sehen.</summary>
  cEventFillMin = 60;
  cEventFixedMin = 76;

/// <summary>Version mit der Delphi-Version dahinter, falls bekannt.</summary>
function VersionText(const AVersion: TStabilityVersion): string;
begin
  Result := AVersion.Version;
  if AVersion.Delphi <> '' then
  begin
    Result := Result + ' · ' + AVersion.Delphi;
  end;
end;

/// <summary>Zeile mit den Zellen ACells, ohne Markierung und Balken.</summary>
function PlainRow(const ACells: TArray<string>): TAtlasGridRow;
begin
  Result := Default(TAtlasGridRow);
  Result.Cells := ACells;
  SetLength(Result.Marks, Length(ACells));
  Result.Bar := -1;
end;

{ TAtlasStabilityGridRows }

class procedure TAtlasStabilityGridRows.SetVersionColumns(AGrid: TAtlasDiagnosticGrid);
begin
  AGrid.SetColumns(TAtlasPluginGridRows.Columns(cVersionIds, cVersionWidths, cVersionRight), 0, cVersionFillMin,
    cVersionFixedMin);
end;

class procedure TAtlasStabilityGridRows.SetEventColumns(AGrid: TAtlasDiagnosticGrid);
begin
  AGrid.SetColumns(TAtlasPluginGridRows.Columns(cEventIds, cEventWidths, cEventRight), cCauseColumn, cEventFillMin,
    cEventFixedMin);
end;

class function TAtlasStabilityGridRows.Versions(const AVersions: TArray<TStabilityVersion>): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
  mVersion: TStabilityVersion;
begin
  Result := nil;
  SetLength(Result, Length(AVersions));
  for mIndex := 0 to High(AVersions) do
  begin
    mVersion := AVersions[mIndex];
    Result[mIndex] := PlainRow(TArray<string>.Create(VersionText(mVersion), IntToStr(mVersion.Days),
      IntToStr(mVersion.Crashes), IntToStr(mVersion.LongHangs), IntToStr(mVersion.Trips),
      IntToStr(mVersion.ServerRestarts), IntToStr(mVersion.CompilerErrors)));
    if mVersion.Crashes > 0 then
    begin
      Result[mIndex].Marks[cCrashColumn] := TAtlasGridMark.Bad;
    end;
    if TAtlasStabilityView.ManyHangs(mVersion) then
    begin
      Result[mIndex].Marks[cHangColumn] := TAtlasGridMark.Warn;
    end;
  end;
end;

class function TAtlasStabilityGridRows.Events(const AEvents: TArray<TStabilityEvent>;
  AUtcOffset: TDateTime): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AEvents));
  for mIndex := 0 to High(AEvents) do
  begin
    Result[mIndex] := PlainRow(TArray<string>.Create(
      TAtlasStabilityView.TimeText(AEvents[mIndex].TimeUtc, AUtcOffset),
      TAtlasStabilityView.KindText(AEvents[mIndex].Kind), TAtlasStabilityView.Cause(AEvents[mIndex]),
      TAtlasStabilityView.Value(AEvents[mIndex])));
  end;
end;

end.
