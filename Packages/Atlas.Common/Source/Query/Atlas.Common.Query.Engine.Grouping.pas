/// <summary>Setzt group by der Code-Abfragen um (#3924): je Feldwert eine Zeile mit Anzahl und Beispiel.</summary>
/// <remarks>
/// group by der Code-Abfragen (#3924): fasst die Treffer nach dem Wert eines Felds zusammen. Je Wert bleibt eine
/// Zeile mit dem Wert, der Anzahl (count) und einem Beispiel (example). Das Beispiel stammt aus der ersten Zeile der
/// Gruppe in der übergebenen Reihenfolge (die Auswertung sortiert vorher nach Unit und Zeile): bei usages die
/// Fundstelle aus der Spalte example, sonst der qualifizierte Name des Elements. Stelle, Unit und Pfad der
/// Gruppenzeile sind die des Beispiels, damit das Fenster und find-Werkzeuge dorthin springen.</remarks>
unit Atlas.Common.Query.Engine.Grouping;

interface

uses
  Atlas.Common.Query.Contract;

type
  TQueryGrouping = class
  public const
    cCountColumn = 'count';
    cExampleColumn = 'example';
  public
    /// <summary>Zeilen je Wert der Spalte AField (ohne Groß-/Kleinschreibung) in Reihenfolge des ersten Auftretens;
    /// AGroupColumns wird AField, count, example.</summary>
    class function Group(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>; const AField: string;
      out AGroupColumns: TArray<string>): TArray<TQueryRow>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

/// <summary>Zeile einer neuen Gruppe aus ihrer ersten Zeile AFirst.</summary>
function GroupRow(const AFirst: TQueryRow; AGroupColumn, AExampleColumn: Integer): TQueryRow;
var
  mExample: string;
begin
  Result := AFirst;
  Result.Name := TQueryResult.CellText(AFirst, AGroupColumn);
  Result.Container := '';
  if AExampleColumn >= 0 then
  begin
    mExample := TQueryResult.CellText(AFirst, AExampleColumn);
  end
  else
  begin
    mExample := AFirst.QualifiedName;
  end;
  Result.Values := [AFirst.Values[AGroupColumn], TQueryValue.OfNumber(0), TQueryValue.OfText(mExample)];
end;

class function TQueryGrouping.Group(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>;
  const AField: string; out AGroupColumns: TArray<string>): TArray<TQueryRow>;
var
  mGroupColumn, mExampleColumn, mSlot: Integer;
  mSlots: TDictionary<string, Integer>;
  mRow: TQueryRow;
  mKey: string;
begin
  mGroupColumn := IndexText(AField, AColumns);
  mExampleColumn := IndexText(cExampleColumn, AColumns);
  AGroupColumns := [AColumns[mGroupColumn], cCountColumn, cExampleColumn];
  Result := nil;
  mSlots := TDictionary<string, Integer>.Create;
  try
    for mRow in ARows do
    begin
      mKey := LowerCase(TQueryResult.CellText(mRow, mGroupColumn));
      if not mSlots.TryGetValue(mKey, mSlot) then
      begin
        mSlot := Length(Result);
        mSlots.Add(mKey, mSlot);
        Result := Result + [GroupRow(mRow, mGroupColumn, mExampleColumn)];
      end;
      Inc(Result[mSlot].Values[1].Number);
    end;
  finally
    mSlots.Free;
  end;
end;

end.
