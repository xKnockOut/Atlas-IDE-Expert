/// <summary>Ergebnisfenster des Moduls Tests ohne VCL: Zeilen, Verlaufsreihe, Springen und Entfernen,
/// Einrückung.</summary>
/// <remarks>
/// Ergebnisfenster des Moduls Tests ohne VCL (#3990): welche Zeilen „Langsamste Tests“ zeigt und wie die
/// Verlaufsreihe aussieht, wann in den Spuren Springen und Entfernen geht und die Einrückung früherer
/// Benchmark-Stände. Die Dialoge (Atlas.IDE.Tests.Testing.Hosting.SlowestDialog, TracesDialog, BenchmarkDialog)
/// füllen nur ihre Listen damit.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ResultLists;

interface

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.Traces;

type
  /// <summary>Liste „Langsamste Tests“.</summary>
  TAtlasTestsSlowestRows = class
  public
    /// <summary>Indizes der gezeigten Zeilen von ARows: alle bzw. mit AOnlySlower nur die langsamer
    /// gewordenen.</summary>
    class function Shown(const ARows: TArray<TAtlasTestSlowRow>; AOnlySlower: Boolean): TArray<Integer>; static;
    /// <summary>Verlaufsreihe der Zeile mit der Marke „3,1× langsamer“ dahinter.</summary>
    class function SeriesText(const ARow: TAtlasTestSlowRow): string; static;
  end;

  /// <summary>Liste der Spuren eines Testlaufs.</summary>
  TAtlasTestsTraceRows = class
  public
    /// <summary>Ob zur Zeile ASelected (-1: keine) gesprungen werden kann: nur mit Datei.</summary>
    class function CanJump(const AView: TAtlasTraceView; ASelected: Integer): Boolean; static;
    /// <summary>Ob eine Zeile entfernt werden kann.</summary>
    class function AnyRemovable(const AView: TAtlasTraceView): Boolean; static;
    /// <summary>Art der Hinweise: Warnung bei Spuren, sonst Auskunft („keine Spuren“).</summary>
    class function NotesKind(const AView: TAtlasTraceView): TAtlasSignalKind; static;
    /// <summary>Hinweise zeilenweise.</summary>
    class function NotesText(const AView: TAtlasTraceView): string; static;
  end;

  /// <summary>Liste der Benchmark-Messung.</summary>
  TAtlasTestsBenchmarkRows = class
  public
    /// <summary>Erste Spalte; ein früherer Stand steht eingerückt unter dem heutigen.</summary>
    class function Caption(const ARow: TAtlasBenchmarkRow): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTestsSlowestRows }

class function TAtlasTestsSlowestRows.Shown(const ARows: TArray<TAtlasTestSlowRow>;
  AOnlySlower: Boolean): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ARows) do
  begin
    if not AOnlySlower or ARows[mIndex].Slower then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasTestsSlowestRows.SeriesText(const ARow: TAtlasTestSlowRow): string;
begin
  Result := ARow.Series;
  if ARow.SlowerText <> '' then
  begin
    Result := Result + ' ' + ARow.SlowerText;
  end;
end;

{ TAtlasTestsTraceRows }

class function TAtlasTestsTraceRows.CanJump(const AView: TAtlasTraceView; ASelected: Integer): Boolean;
begin
  Result := (ASelected >= 0) and (ASelected <= High(AView.Rows)) and (AView.Rows[ASelected].FileName <> '');
end;

class function TAtlasTestsTraceRows.AnyRemovable(const AView: TAtlasTraceView): Boolean;
var
  mRow: TAtlasTraceRow;
begin
  Result := False;
  for mRow in AView.Rows do
  begin
    Result := Result or mRow.Removable;
  end;
end;

class function TAtlasTestsTraceRows.NotesKind(const AView: TAtlasTraceView): TAtlasSignalKind;
begin
  Result := TAtlasSignalKind.Warn;
  if Length(AView.Rows) = 0 then
  begin
    Result := TAtlasSignalKind.Info;
  end;
end;

class function TAtlasTestsTraceRows.NotesText(const AView: TAtlasTraceView): string;
begin
  Result := String.Join(sLineBreak, AView.Notes);
end;

{ TAtlasTestsBenchmarkRows }

class function TAtlasTestsBenchmarkRows.Caption(const ARow: TAtlasBenchmarkRow): string;
const
  cBeforeIndent = '    ';
begin
  Result := ARow.Caption;
  if ARow.Before then
  begin
    Result := cBeforeIndent + ARow.Caption;
  end;
end;

end.
