/// <summary>Reihenfolge und Sammelzeile der Tabelle „Hauptthread je Modul“.</summary>
/// <remarks>
/// Tabelle „Hauptthread je Modul“ (#3925) für Reiter, Diagnosepaket und Bericht,
/// ohne VCL: nach einer Spalte sortieren und die Module ab einem Platz in einer
/// Sammelzeile zusammenfassen. Bei Gleichstand entscheidet der Name des Moduls,
/// damit die Reihenfolge fest ist.
/// </remarks>
unit Atlas.Plugin.Diagnostics.ModuleLoadView;

interface

uses
  Atlas.Plugin.Diagnostics.ModuleLoad;

type
{$SCOPEDENUMS ON}
  /// <summary>Spalten in der Reihenfolge der Tabelle.</summary>
  TAtlasModuleLoadColumn = (Module, Window, Slow, Frequent);
{$SCOPEDENUMS OFF}

  /// <summary>Ordnet die Zeilen der Tabelle „Hauptthread je Modul“.</summary>
  TAtlasModuleLoadView = record
  public
    /// <summary>ARows nach AColumn sortiert, bei ADescending absteigend; eine Sammelzeile bleibt unten.</summary>
    class function Sorted(const ARows: TArray<TAtlasModuleLoadRow>; AColumn: TAtlasModuleLoadColumn;
      ADescending: Boolean): TArray<TAtlasModuleLoadRow>; static;
    /// <summary>Die ersten ATop Zeilen und, wenn es mehr gibt, eine Zeile mit den Summen der übrigen (Others = ihre
    /// Anzahl, ohne Namen und Einträge).</summary>
    class function Top(const ARows: TArray<TAtlasModuleLoadRow>; ATop: Integer): TArray<TAtlasModuleLoadRow>; static;
    /// <summary>Zeit aller Zeilen in den letzten Sekunden zusammen, in µs.</summary>
    class function WindowUs(const ARows: TArray<TAtlasModuleLoadRow>): Int64; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

/// <summary>Vergleich nach AColumn, aufsteigend; 0 bei Gleichstand in dieser Spalte.</summary>
function CompareColumn(const ALeft, ARight: TAtlasModuleLoadRow; AColumn: TAtlasModuleLoadColumn): Integer;
begin
  case AColumn of
    TAtlasModuleLoadColumn.Window:
      Result := CompareValue(ALeft.Window.TotalUs, ARight.Window.TotalUs);
    TAtlasModuleLoadColumn.Slow:
      Result := CompareValue(ALeft.Window.Slow, ARight.Window.Slow);
    TAtlasModuleLoadColumn.Frequent:
      Result := CompareText(ALeft.Frequent.Name, ARight.Frequent.Name);
  else
    Result := CompareText(ALeft.Module, ARight.Module);
  end;
end;

/// <summary>Vergleich mit Richtung; die Sammelzeile immer zuletzt, bei Gleichstand nach dem Namen des Moduls
/// aufsteigend.</summary>
function RowOrder(AColumn: TAtlasModuleLoadColumn; ADescending: Boolean): TComparison<TAtlasModuleLoadRow>;
begin
  Result :=
    function(const ALeft, ARight: TAtlasModuleLoadRow): Integer
    begin
      Result := CompareValue(ALeft.Others, ARight.Others);
      if Result <> 0 then
      begin
        Exit;
      end;
      Result := CompareColumn(ALeft, ARight, AColumn);
      if ADescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Module, ARight.Module);
      end;
    end;
end;

{ TAtlasModuleLoadView }

class function TAtlasModuleLoadView.Sorted(const ARows: TArray<TAtlasModuleLoadRow>; AColumn: TAtlasModuleLoadColumn;
  ADescending: Boolean): TArray<TAtlasModuleLoadRow>;
begin
  Result := Copy(ARows);
  TArray.Sort<TAtlasModuleLoadRow>(Result, TComparer<TAtlasModuleLoadRow>.Construct(RowOrder(AColumn, ADescending)));
end;

class function TAtlasModuleLoadView.Top(const ARows: TArray<TAtlasModuleLoadRow>;
  ATop: Integer): TArray<TAtlasModuleLoadRow>;
var
  mRest: TAtlasModuleLoadRow;
  mIndex: Integer;
begin
  // ARows kommt nach der Zeit im Fenster sortiert (Snapshot): Die teuersten Module bleiben einzeln sichtbar.
  Result := Copy(ARows, 0, ATop);
  if Length(ARows) <= ATop then
  begin
    Exit;
  end;
  mRest := Default(TAtlasModuleLoadRow);
  mRest.Others := Length(ARows) - ATop;
  for mIndex := ATop to High(ARows) do
  begin
    Inc(mRest.Window.TotalUs, ARows[mIndex].Window.TotalUs);
    Inc(mRest.Window.Calls, ARows[mIndex].Window.Calls);
    Inc(mRest.Window.Slow, ARows[mIndex].Window.Slow);
    Inc(mRest.Total.TotalUs, ARows[mIndex].Total.TotalUs);
  end;
  Result := Result + [mRest];
end;

class function TAtlasModuleLoadView.WindowUs(const ARows: TArray<TAtlasModuleLoadRow>): Int64;
var
  mRow: TAtlasModuleLoadRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    Inc(Result, mRow.Window.TotalUs);
  end;
end;

end.
