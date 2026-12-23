/// <summary>Spalten und Zeilen der Tabellen im Diagnose-Fenster aus den geordneten Werten, ohne
/// Steuerelemente.</summary>
/// <remarks>
/// Spalten und Zeilen der Tabellen im Diagnose-Fenster (Reiter Hauptthread,
/// Hauptthread je Modul, Server, Hintergrund, Hänger), ohne Steuerelemente: macht aus den geordneten
/// Werten von TAtlasPluginRows die Zellen von TAtlasDiagnosticGrid. Werte ab
/// der Schwelle stehen in Warnfarbe, ab dem Zehnfachen in Fehlerfarbe;
/// Zeitüberschreitungen und zu langsame Quellen in Warnfarbe, Fehler und
/// Hänger in Fehlerfarbe.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PluginRows;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleLoadView,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.IDE.Base.Platform.Diagnostics.Grid;

type
  TAtlasPluginGridRows = record
  public const
    /// <summary>Ab dem Zehnfachen der Schwelle Fehlerfarbe.</summary>
    cBadFactor = 10;
  public
    /// <summary>Spalten aus gleich langen Listen von Überschrift, Breite (96 dpi) und Ausrichtung.</summary>
    class function Columns(const AIds: array of TAtlasDiagnosticsTextId; const AWidths: array of Integer;
      const ARight: array of Boolean): TArray<TAtlasGridColumn>; static;
    /// <summary>Markierung für AMs Millisekunden bei der Schwelle AThresholdMs; ohne Schwelle keine.</summary>
    class function Mark(AMs: Double; AThresholdMs: Integer): TAtlasGridMark; static;
    /// <summary>Spalten der Tabelle der Funktionen.</summary>
    class function FeatureColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Spalten der Tabelle der langsamen Aufrufe.</summary>
    class function SlowColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Spalten der Tabelle der Anfragen; die Anfrage links, alle Zahlen rechtsbündig.</summary>
    class function RequestColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Spalten der Tabelle der Datenquellen.</summary>
    class function SourceColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Spalten der Tabelle der Hänger.</summary>
    class function HangColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Zeilen der Funktionen ARows, Werte ab der Schwelle AThresholdMs markiert.</summary>
    class function Features(const ARows: TArray<TAtlasFeatureRow>; AThresholdMs: Integer): TArray<TAtlasGridRow>;
      static;
    /// <summary>Zeilen der langsamen Aufrufe ACalls, Werte ab der Schwelle AThresholdMs markiert.</summary>
    class function Slow(const ACalls: TArray<TAtlasSlowCall>; AThresholdMs: Integer): TArray<TAtlasGridRow>; static;
    /// <summary>Zeilen der Anfragen ARequests, Werte ab der Schwelle AThresholdMs markiert.</summary>
    class function Requests(const ARequests: TArray<TAtlasRequestTiming>;
      AThresholdMs: Integer): TArray<TAtlasGridRow>; static;
    /// <summary>Zeilen der Datenquellen ASources.</summary>
    class function Sources(const ASources: TArray<TAtlasSourceTiming>): TArray<TAtlasGridRow>; static;
    /// <summary>Zeilen der Hänger AHangs.</summary>
    class function Hangs(const AHangs: TArray<TAtlasHangEntry>): TArray<TAtlasGridRow>; static;
    /// <summary>Spalten der Tabelle der Module (#3925), in der Reihenfolge von TAtlasModuleLoadColumn; Fenster und
    /// Schwelle aus ASnapshot, ein Pfeil zeigt die Sortierung nach ASort.</summary>
    class function ModuleColumns(const ASnapshot: TAtlasModuleLoadSnapshot; ASort: TAtlasModuleLoadColumn;
      ADescending: Boolean): TArray<TAtlasGridColumn>; static;
    /// <summary>Zeilen der Module ARows, Spitzen markiert.</summary>
    class function Modules(const ARows: TArray<TAtlasModuleLoadRow>): TArray<TAtlasGridRow>; static;
    /// <summary>Spalten der Tabelle der Einträge eines Moduls.</summary>
    class function EntryColumns: TArray<TAtlasGridColumn>; static;
    /// <summary>Zeilen der Einträge AEntries; ein Maximum ab ASlowUs µs ist markiert.</summary>
    class function Entries(const AEntries: TArray<TAtlasEntryLoad>; ASlowUs: Int64): TArray<TAtlasGridRow>; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.ModuleLoadReport;

const
  cNoValue = '–';
  /// <summary>Spalten des Reiters „Server“: Anfrage, Anzahl, Mittel, Maximum, wartend, Hauptthread Ø,
  /// Zeitüberschreitung, abgebrochen, gescheitert.</summary>
  cRequestColumnIds: array[0..8] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColRequest,
    TAtlasDiagnosticsTextId.DiagColCount, TAtlasDiagnosticsTextId.DiagColMean, TAtlasDiagnosticsTextId.DiagColMax,
    TAtlasDiagnosticsTextId.DiagColWaitedCount, TAtlasDiagnosticsTextId.DiagColWaited,
    TAtlasDiagnosticsTextId.DiagColTimedOut, TAtlasDiagnosticsTextId.DiagColCancelled,
    TAtlasDiagnosticsTextId.DiagColFailed);
  /// <summary>Breiten dazu (vor dem Skalieren); 0: Rest der Breite.</summary>
  cRequestColumnWidths: array[0..8] of Integer = (0, 64, 72, 72, 110, 130, 120, 90, 60);
  cWaitedMeanColumn = 5;
  cTimedOutColumn = 6;
  cFailedColumn = 8;
  /// <summary>Reiter „Funktionen“: Funktion, Aufrufe, Summe, Mittel, Maximum, langsam, Anteil.</summary>
  cFeatureColumnIds: array[0..6] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColFeature,
    TAtlasDiagnosticsTextId.DiagColCalls, TAtlasDiagnosticsTextId.DiagColTotal, TAtlasDiagnosticsTextId.DiagColMean,
    TAtlasDiagnosticsTextId.DiagColMax, TAtlasDiagnosticsTextId.DiagColSlow, TAtlasDiagnosticsTextId.DiagColShare);
  cFeatureColumnWidths: array[0..6] of Integer = (0, 64, 80, 72, 72, 80, 96);
  cFeatureColumnRight: array[0..6] of Boolean = (False, True, True, True, True, True, True);
  cFeatureMeanColumn = 3;
  cFeatureMaxColumn = 4;
  cFeatureSlowColumn = 5;
  /// <summary>Langsame Aufrufe: Funktion, Zeit, Aktion, Dauer.</summary>
  cSlowColumnIds: array[0..3] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColFeature,
    TAtlasDiagnosticsTextId.DiagColTime, TAtlasDiagnosticsTextId.DiagColAction,
    TAtlasDiagnosticsTextId.DiagColDuration);
  cSlowColumnWidths: array[0..3] of Integer = (0, 96, 200, 80);
  cSlowColumnRight: array[0..3] of Boolean = (False, False, False, True);
  cSlowDurationColumn = 3;
  /// <summary>Quellen: Quelle, Aufrufe, Mittel, Maximum, zu langsam.</summary>
  cSourceColumnIds: array[0..4] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColSource,
    TAtlasDiagnosticsTextId.DiagColCalls, TAtlasDiagnosticsTextId.DiagColMean, TAtlasDiagnosticsTextId.DiagColMax,
    TAtlasDiagnosticsTextId.DiagColTooSlow);
  cSourceColumnWidths: array[0..4] of Integer = (0, 64, 72, 72, 90);
  cSourceColumnRight: array[0..4] of Boolean = (False, True, True, True, True);
  cSourceTooSlowColumn = 4;
  /// <summary>Hänger: Aktion, Zeit, Dauer, mit Atlas.</summary>
  cHangColumnIds: array[0..3] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColAction,
    TAtlasDiagnosticsTextId.DiagColTime, TAtlasDiagnosticsTextId.DiagColDuration,
    TAtlasDiagnosticsTextId.DiagColWithAtlas);
  cHangColumnWidths: array[0..3] of Integer = (0, 96, 80, 110);
  cHangColumnRight: array[0..3] of Boolean = (False, False, True, True);
  cHangDurationColumn = 2;
  /// <summary>Module: Modul, Zeit im Fenster, Spitzen, häufigster Eintrag.</summary>
  cModuleColumnWidths: array[TAtlasModuleLoadColumn] of Integer = (0, 120, 130, 280);
  cModuleColumnRight: array[TAtlasModuleLoadColumn] of Boolean = (False, True, True, False);
  /// <summary>Pfeil an der Überschrift der sortierten Spalte: aufsteigend, absteigend.</summary>
  cSortMarks: array[Boolean] of string = (' ▲', ' ▼');
  /// <summary>Einträge eines Moduls: Eintrag, Aufrufe, Summe, Mittel, Maximum.</summary>
  cEntryColumnIds: array[0..4] of TAtlasDiagnosticsTextId = (TAtlasDiagnosticsTextId.DiagColEntry,
    TAtlasDiagnosticsTextId.DiagColCalls, TAtlasDiagnosticsTextId.DiagColTotal, TAtlasDiagnosticsTextId.DiagColMean,
    TAtlasDiagnosticsTextId.DiagColMax);
  cEntryColumnWidths: array[0..4] of Integer = (0, 64, 80, 72, 72);
  cEntryColumnRight: array[0..4] of Boolean = (False, True, True, True, True);
  cEntryMaxColumn = 4;
  cUsPerMs = 1000;

function Plain(ACount: Integer): TArray<TAtlasGridMark>;
var
  mIndex: Integer;
begin
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := TAtlasGridMark.None;
  end;
end;

function Column(AId: TAtlasDiagnosticsTextId; AWidth: Integer; ARight: Boolean): TAtlasGridColumn;
begin
  Result := TAtlasGridColumn.Make(TAtlasDiagnosticsStrings.Text(AId), AWidth, ARight);
end;

function TextOrDash(const AText: string): string;
begin
  Result := AText;
  if Result = '' then
  begin
    Result := cNoValue;
  end;
end;

function WarnIf(ACondition: Boolean; AMark: TAtlasGridMark): TAtlasGridMark;
begin
  Result := TAtlasGridMark.None;
  if ACondition then
  begin
    Result := AMark;
  end;
end;

{ TAtlasPluginGridRows }

class function TAtlasPluginGridRows.Columns(const AIds: array of TAtlasDiagnosticsTextId;
  const AWidths: array of Integer; const ARight: array of Boolean): TArray<TAtlasGridColumn>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AIds));
  for mIndex := 0 to High(AIds) do
  begin
    Result[mIndex] := Column(AIds[mIndex], AWidths[mIndex], ARight[mIndex]);
  end;
end;

class function TAtlasPluginGridRows.Mark(AMs: Double; AThresholdMs: Integer): TAtlasGridMark;
begin
  Result := TAtlasGridMark.None;
  if AThresholdMs <= 0 then
  begin
    Exit;
  end;
  if AMs >= AThresholdMs * cBadFactor then
  begin
    Result := TAtlasGridMark.Bad;
  end
  else if AMs >= AThresholdMs then
  begin
    Result := TAtlasGridMark.Warn;
  end;
end;

class function TAtlasPluginGridRows.FeatureColumns: TArray<TAtlasGridColumn>;
begin
  Result := Columns(cFeatureColumnIds, cFeatureColumnWidths, cFeatureColumnRight);
end;

class function TAtlasPluginGridRows.SlowColumns: TArray<TAtlasGridColumn>;
begin
  Result := Columns(cSlowColumnIds, cSlowColumnWidths, cSlowColumnRight);
end;

class function TAtlasPluginGridRows.RequestColumns: TArray<TAtlasGridColumn>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cRequestColumnIds));
  for mIndex := 0 to High(cRequestColumnIds) do
  begin
    // Die Anfrage links, alle Zahlen rechtsbündig.
    Result[mIndex] := Column(cRequestColumnIds[mIndex], cRequestColumnWidths[mIndex], mIndex > 0);
  end;
end;

class function TAtlasPluginGridRows.SourceColumns: TArray<TAtlasGridColumn>;
begin
  Result := Columns(cSourceColumnIds, cSourceColumnWidths, cSourceColumnRight);
end;

class function TAtlasPluginGridRows.HangColumns: TArray<TAtlasGridColumn>;
begin
  Result := Columns(cHangColumnIds, cHangColumnWidths, cHangColumnRight);
end;

class function TAtlasPluginGridRows.Features(const ARows: TArray<TAtlasFeatureRow>;
  AThresholdMs: Integer): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
  mRow: TAtlasFeatureRow;
begin
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    mRow := ARows[mIndex];
    Result[mIndex].Cells := TArray<string>.Create(mRow.Name, IntToStr(mRow.Stat.Calls),
      TAtlasPluginRows.Ms(mRow.Stat.TotalMs), TAtlasPluginRows.Ms(mRow.Stat.MeanMs),
      TAtlasPluginRows.Ms(mRow.Stat.MaxMs), IntToStr(mRow.Stat.SlowCalls), TAtlasPluginRows.Percent(mRow.Share * 100));
    Result[mIndex].Marks := Plain(Length(cFeatureColumnIds));
    Result[mIndex].Marks[cFeatureMeanColumn] := Mark(mRow.Stat.MeanMs, AThresholdMs);
    Result[mIndex].Marks[cFeatureMaxColumn] := Mark(mRow.Stat.MaxMs, AThresholdMs);
    Result[mIndex].Marks[cFeatureSlowColumn] := WarnIf(mRow.Stat.SlowCalls > 0, TAtlasGridMark.Warn);
    Result[mIndex].Bar := mRow.Share;
  end;
end;

class function TAtlasPluginGridRows.Slow(const ACalls: TArray<TAtlasSlowCall>;
  AThresholdMs: Integer): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ACalls));
  for mIndex := 0 to High(ACalls) do
  begin
    Result[mIndex].Cells := TArray<string>.Create(TAtlasGuard.FeatureName(ACalls[mIndex].Feature),
      TAtlasPluginRows.Clock(ACalls[mIndex].At), TextOrDash(ACalls[mIndex].Activity),
      TAtlasPluginRows.Ms(ACalls[mIndex].Ms));
    Result[mIndex].Marks := Plain(Length(cSlowColumnIds));
    Result[mIndex].Marks[cSlowDurationColumn] := Mark(ACalls[mIndex].Ms, AThresholdMs);
    Result[mIndex].Bar := -1;
  end;
end;

class function TAtlasPluginGridRows.Requests(const ARequests: TArray<TAtlasRequestTiming>;
  AThresholdMs: Integer): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
  mRequest: TAtlasRequestTiming;
begin
  SetLength(Result, Length(ARequests));
  for mIndex := 0 to High(ARequests) do
  begin
    mRequest := ARequests[mIndex];
    Result[mIndex].Cells := TArray<string>.Create(mRequest.Method, IntToStr(mRequest.Stat.Calls),
      TAtlasPluginRows.Ms(mRequest.Stat.MeanMs), TAtlasPluginRows.Ms(mRequest.Stat.MaxMs),
      IntToStr(mRequest.WaitedCalls), TAtlasPluginRows.Ms(mRequest.WaitedMeanMs), IntToStr(mRequest.TimedOut),
      IntToStr(mRequest.Cancelled), IntToStr(mRequest.Failed));
    Result[mIndex].Marks := Plain(Length(cRequestColumnIds));
    // Mittel je wartender Anfrage gegen die Schwelle; die Summe stand früher hier und war fast immer rot.
    Result[mIndex].Marks[cWaitedMeanColumn] := Mark(mRequest.WaitedMeanMs, AThresholdMs);
    Result[mIndex].Marks[cTimedOutColumn] := WarnIf(mRequest.TimedOut > 0, TAtlasGridMark.Warn);
    Result[mIndex].Marks[cFailedColumn] := WarnIf(mRequest.Failed > 0, TAtlasGridMark.Bad);
    Result[mIndex].Bar := -1;
  end;
end;

class function TAtlasPluginGridRows.Sources(const ASources: TArray<TAtlasSourceTiming>): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ASources));
  for mIndex := 0 to High(ASources) do
  begin
    Result[mIndex].Cells := TArray<string>.Create(ASources[mIndex].Name, IntToStr(ASources[mIndex].Stat.Calls),
      TAtlasPluginRows.Ms(ASources[mIndex].Stat.MeanMs), TAtlasPluginRows.Ms(ASources[mIndex].Stat.MaxMs),
      IntToStr(ASources[mIndex].Slow));
    Result[mIndex].Marks := Plain(Length(cSourceColumnIds));
    Result[mIndex].Marks[cSourceTooSlowColumn] := WarnIf(ASources[mIndex].Slow > 0, TAtlasGridMark.Warn);
    Result[mIndex].Bar := -1;
  end;
end;

class function TAtlasPluginGridRows.Hangs(const AHangs: TArray<TAtlasHangEntry>): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
  mWithAtlas: string;
begin
  SetLength(Result, Length(AHangs));
  for mIndex := 0 to High(AHangs) do
  begin
    mWithAtlas := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagNo);
    if AHangs[mIndex].WithAtlas then
    begin
      mWithAtlas := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagYes);
    end;
    Result[mIndex].Cells := TArray<string>.Create(TextOrDash(AHangs[mIndex].Activity),
      TAtlasPluginRows.Clock(AHangs[mIndex].At), IntToStr(AHangs[mIndex].DurationMs), mWithAtlas);
    Result[mIndex].Marks := Plain(Length(cHangColumnIds));
    Result[mIndex].Marks[cHangDurationColumn] := TAtlasGridMark.Bad;
    Result[mIndex].Bar := -1;
  end;
end;

/// <summary>Überschrift der Spalte AColumn der Module, ohne Sortierpfeil.</summary>
function ModuleCaption(const ASnapshot: TAtlasModuleLoadSnapshot; AColumn: TAtlasModuleLoadColumn): string;
begin
  case AColumn of
    TAtlasModuleLoadColumn.Window:
      Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagColWindowMs, [ASnapshot.WindowSeconds]);
    TAtlasModuleLoadColumn.Slow:
      Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagColPeaks, [ASnapshot.SlowUs div cUsPerMs]);
    TAtlasModuleLoadColumn.Frequent:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagColFrequent);
  else
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagColModule);
  end;
end;

class function TAtlasPluginGridRows.ModuleColumns(const ASnapshot: TAtlasModuleLoadSnapshot;
  ASort: TAtlasModuleLoadColumn; ADescending: Boolean): TArray<TAtlasGridColumn>;
var
  mColumn: TAtlasModuleLoadColumn;
  mCaption: string;
begin
  Result := nil;
  SetLength(Result, Ord(High(TAtlasModuleLoadColumn)) + 1);
  for mColumn := Low(TAtlasModuleLoadColumn) to High(TAtlasModuleLoadColumn) do
  begin
    mCaption := ModuleCaption(ASnapshot, mColumn);
    if mColumn = ASort then
    begin
      mCaption := mCaption + cSortMarks[ADescending];
    end;
    Result[Ord(mColumn)] := TAtlasGridColumn.Make(mCaption, cModuleColumnWidths[mColumn],
      cModuleColumnRight[mColumn]);
  end;
end;

class function TAtlasPluginGridRows.Modules(const ARows: TArray<TAtlasModuleLoadRow>): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    Result[mIndex].Cells := TArray<string>.Create(TAtlasModuleLoadReport.RowCaption(ARows[mIndex]),
      TAtlasPluginRows.Ms(ARows[mIndex].Window.TotalUs / cUsPerMs), IntToStr(ARows[mIndex].Window.Slow),
      TextOrDash(TAtlasModuleLoadReport.FrequentText(ARows[mIndex])));
    Result[mIndex].Marks := Plain(Length(Result[mIndex].Cells));
    Result[mIndex].Marks[Ord(TAtlasModuleLoadColumn.Slow)] := WarnIf(ARows[mIndex].Window.Slow > 0,
      TAtlasGridMark.Warn);
    Result[mIndex].Bar := -1;
  end;
end;

class function TAtlasPluginGridRows.EntryColumns: TArray<TAtlasGridColumn>;
begin
  Result := Columns(cEntryColumnIds, cEntryColumnWidths, cEntryColumnRight);
end;

class function TAtlasPluginGridRows.Entries(const AEntries: TArray<TAtlasEntryLoad>;
  ASlowUs: Int64): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
  mEntry: TAtlasEntryLoad;
begin
  Result := nil;
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    mEntry := AEntries[mIndex];
    // Nacheinander teilen: cUsPerMs * Calls liefe bei sehr vielen Aufrufen in 32 Bit über.
    Result[mIndex].Cells := TArray<string>.Create(mEntry.Name, IntToStr(mEntry.Calls),
      TAtlasPluginRows.Ms(mEntry.TotalUs / cUsPerMs), TAtlasPluginRows.Ms(mEntry.TotalUs / cUsPerMs / mEntry.Calls),
      TAtlasPluginRows.Ms(mEntry.MaxUs / cUsPerMs));
    Result[mIndex].Marks := Plain(Length(cEntryColumnIds));
    Result[mIndex].Marks[cEntryMaxColumn] := Mark(mEntry.MaxUs / cUsPerMs, Integer(ASlowUs div cUsPerMs));
    Result[mIndex].Bar := -1;
  end;
end;

end.
