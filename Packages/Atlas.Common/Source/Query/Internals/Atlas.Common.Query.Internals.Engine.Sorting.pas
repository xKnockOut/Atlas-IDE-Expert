/// <summary>Sortiert die Ergebniszeilen einer Code-Abfrage nach order by, eindeutig bei Gleichstand.</summary>
/// <remarks>
/// Reihenfolge der Ergebniszeilen einer Code-Abfrage (Query.Engine): nach dem Feld aus order by, Zeilen ohne Wert
/// am Ende, bei Gleichstand eindeutig nach Unit, Zeile, Name und Pfad.</remarks>
unit Atlas.Common.Query.Internals.Engine.Sorting;

interface

uses
  System.Generics.Defaults,
  Atlas.Common.Query.Contract;

type
  TQueryRowSorting = class abstract
  public
    /// <summary>Vergleich nach AColumn (-1 = keine), dann eindeutig nach Unit, Zeile, Name und Pfad.</summary>
    class function RowComparer(AColumn: Integer; ADescending: Boolean): IComparer<TQueryRow>; static;
  end;

implementation

uses
  System.SysUtils;

function CompareValues(const A, B: TQueryValue): Integer;
begin
  // Ohne Wert ans Ende, unabhängig von der Richtung.
  if (A.Kind = TQueryValueKind.None) or (B.Kind = TQueryValueKind.None) then
  begin
    Exit(Ord(A.Kind = TQueryValueKind.None) - Ord(B.Kind = TQueryValueKind.None));
  end;
  if (A.Kind = TQueryValueKind.Text) or (B.Kind = TQueryValueKind.Text) then
  begin
    Exit(CompareText(A.Text, B.Text));
  end;
  if A.Number < B.Number then
  begin
    Result := -1;
  end
  else if A.Number > B.Number then
  begin
    Result := 1;
  end
  else
  begin
    Result := 0;
  end;
end;

function CompareRows(const A, B: TQueryRow): Integer;
begin
  Result := CompareText(A.UnitName, B.UnitName);
  if Result = 0 then
  begin
    Result := A.Range.StartPos.Line - B.Range.StartPos.Line;
  end;
  if Result = 0 then
  begin
    Result := A.Range.StartPos.Character - B.Range.StartPos.Character;
  end;
  if Result = 0 then
  begin
    Result := CompareText(A.QualifiedName, B.QualifiedName);
  end;
  if Result = 0 then
  begin
    Result := CompareText(A.Path, B.Path);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(A.Path, B.Path);
  end;
end;

class function TQueryRowSorting.RowComparer(AColumn: Integer; ADescending: Boolean): IComparer<TQueryRow>;
begin
  Result := TComparer<TQueryRow>.Construct(
    function(const A, B: TQueryRow): Integer
    begin
      Result := 0;
      if AColumn >= 0 then
      begin
        Result := CompareValues(A.Values[AColumn], B.Values[AColumn]);
        if ADescending and (A.Values[AColumn].Kind <> TQueryValueKind.None) and
          (B.Values[AColumn].Kind <> TQueryValueKind.None) then
        begin
          Result := -Result;
        end;
      end;
      if Result = 0 then
      begin
        Result := CompareRows(A, B);
      end;
    end);
end;

end.
