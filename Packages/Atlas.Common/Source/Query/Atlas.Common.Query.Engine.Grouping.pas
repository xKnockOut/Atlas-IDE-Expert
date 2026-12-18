/// <summary>Setzt group by der Code-Abfragen um (#3924): je Feldwert eine Zeile mit Anzahl und Beispiel.</summary>
/// <remarks>
/// group by der Code-Abfragen (#3924): fasst die Treffer nach dem Wert eines Felds zusammen. Je Wert bleibt eine
/// Zeile mit dem Wert, der Anzahl (count) und einem Beispiel (example). Das Beispiel stammt aus der ersten Zeile der
/// Gruppe in der übergebenen Reihenfolge (die Auswertung sortiert vorher nach Unit und Zeile) bzw. mit einem Rang
/// aus der ersten Zeile mit dem höchsten Rang; nach einer Zeile mit cBestRank fragt die Gruppe nicht weiter (bei
/// usages: getestete Routine ohne Befunde). Bei usages die Fundstelle aus der Spalte example, sonst der qualifizierte
/// Name des Elements. Stelle, Unit und Pfad der Gruppenzeile sind die des Beispiels, damit das Fenster und
/// find-Werkzeuge dorthin springen.</remarks>
unit Atlas.Common.Query.Engine.Grouping;

interface

uses
  Atlas.Common.Query.Contract;

type
  /// <summary>Rang einer Zeile als Beispiel ihrer Gruppe, 0 bis TQueryGrouping.cBestRank; höher ist besser.</summary>
  TQueryGroupRank = reference to function(const ARow: TQueryRow): Integer;

  TQueryGrouping = class
  public const
    cCountColumn = 'count';
    cExampleColumn = 'example';
    /// <summary>Bester Rang: eine Zeile damit ist das Beispiel, ohne die übrigen der Gruppe zu fragen.</summary>
    cBestRank = 3;
  public
    /// <summary>Zeilen je Wert der Spalte AField (ohne Groß-/Kleinschreibung) in Reihenfolge des ersten Auftretens;
    /// AGroupColumns wird AField, count, example. Beispiel ist die erste Zeile der Gruppe mit dem höchsten Rang nach
    /// ARank; nil = die erste Zeile.</summary>
    class function Group(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>; const AField: string;
      out AGroupColumns: TArray<string>; const ARank: TQueryGroupRank): TArray<TQueryRow>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

/// <summary>Zeile einer Gruppe aus ihrem Beispiel AFirst; count bleibt 0.</summary>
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

/// <summary>Stelle in ARows des Beispiels der Gruppe mit den Zeilen AMembers: die erste mit dem höchsten Rang.
/// </summary>
function BestMember(const ARows: TArray<TQueryRow>; const AMembers: TList<Integer>;
  const ARank: TQueryGroupRank): Integer;
var
  mMember, mRank, mBestRank: Integer;
begin
  Result := AMembers[0];
  if not Assigned(ARank) then
  begin
    Exit;
  end;
  mBestRank := -1;
  for mMember in AMembers do
  begin
    mRank := ARank(ARows[mMember]);
    if mRank > mBestRank then
    begin
      Result := mMember;
      mBestRank := mRank;
    end;
    if mBestRank >= TQueryGrouping.cBestRank then
    begin
      Break;
    end;
  end;
end;

class function TQueryGrouping.Group(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>;
  const AField: string; out AGroupColumns: TArray<string>; const ARank: TQueryGroupRank): TArray<TQueryRow>;
var
  mGroupColumn, mExampleColumn, mSlot, mIndex: Integer;
  mSlots: TDictionary<string, Integer>;
  mMembers: TObjectList<TList<Integer>>;
  mKey: string;
begin
  mGroupColumn := IndexText(AField, AColumns);
  mExampleColumn := IndexText(cExampleColumn, AColumns);
  AGroupColumns := [AColumns[mGroupColumn], cCountColumn, cExampleColumn];
  mSlots := TDictionary<string, Integer>.Create;
  mMembers := TObjectList<TList<Integer>>.Create(True);
  try
    for mIndex := 0 to High(ARows) do
    begin
      mKey := LowerCase(TQueryResult.CellText(ARows[mIndex], mGroupColumn));
      if not mSlots.TryGetValue(mKey, mSlot) then
      begin
        mSlot := mMembers.Add(TList<Integer>.Create);
        mSlots.Add(mKey, mSlot);
      end;
      mMembers[mSlot].Add(mIndex);
    end;
    SetLength(Result, mMembers.Count);
    for mSlot := 0 to mMembers.Count - 1 do
    begin
      Result[mSlot] := GroupRow(ARows[BestMember(ARows, mMembers[mSlot], ARank)], mGroupColumn, mExampleColumn);
      Result[mSlot].Values[1].Number := mMembers[mSlot].Count;
    end;
  finally
    mMembers.Free;
    mSlots.Free;
  end;
end;

end.
