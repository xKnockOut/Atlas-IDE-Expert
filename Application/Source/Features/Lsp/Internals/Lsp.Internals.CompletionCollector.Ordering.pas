/// <summary>Ordnen und Kürzen der gesammelten Einträge (#417, #3233): zum erwarteten Typ passende zuerst, dann nach
/// Gruppe und Treffer; beim Kürzen bleiben passende erhalten.</summary>
/// <remarks>
/// Ordnen und Kürzen der gesammelten Einträge (#417, #3233): passende zum erwarteten Typ zuerst, dann nach
/// Gruppe und Treffer; beim Kürzen auf die Höchstzahl bleiben Einträge aus dem nächsten Bereich erhalten.</remarks>
unit Lsp.Internals.CompletionCollector.Ordering;

interface

uses
  System.Generics.Collections,
  Lsp.Internals.CompletionCollector.Shared;

/// <summary>Passende zuerst (#417): nach FitBand, darin nach RecentKey, sonst in der sortierten Reihenfolge.
/// </summary>
procedure OrderFitting(AList: TList<TScoredItem>);

/// <summary>Passt nichts, entfällt die Gruppierung nach dem erwarteten Typ.</summary>
procedure ClearExpected(AList: TList<TScoredItem>);

/// <summary>Kürzt AList auf ARoom Einträge. Nahe Einträge (lokal, Parameter, eigene Mitglieder ohne geerbte,
/// eigene Unit) nie abschneiden: Bei Formularen mit Hunderten geerbten Mitgliedern verdrängten kurze geerbte
/// Namen sonst die eigenen Methoden mit längerem Namen. Die Reihenfolge bleibt.
/// </summary>
procedure KeepRoom(AList: TList<TScoredItem>; ARoom: Integer);

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Math,
  Atlas.Common.Completion.Contract;

/// <summary>Stufe eines Eintrags beim Ordnen nach dem erwarteten Typ: passende (angelegte lokale Variable bei
/// "Result := " und Self als Owner zuerst, abstrakte Klassentypen hinter den konkreten, Typen für ein schon
/// belegtes Ziel und freigegebene Werte ans Ende der passenden), dann „Enthält …“, dann die übrigen
/// (#3233, #3248).</summary>
function FitBand(const AItem: TCompletionItem): Integer;
begin
  if not AItem.Fits then
  begin
    Exit(IfThen(AItem.ContainsVia <> '', 5, 6));
  end;
  Result := 1 - Ord(AItem.CreatedHere or AItem.PreferredOwner) + Ord(AItem.AbstractType) +
    2 * Ord(AItem.FitsLate or AItem.Released);
end;

/// <summary>Rang der letzten Verwendung zum Vergleichen (#3253): zuletzt verwendet zuerst, nicht verwendete danach.
/// </summary>
function RecentKey(const AItem: TCompletionItem): Integer;
begin
  Result := MaxInt;
  if AItem.Fits and (AItem.RecentUse > 0) then
  begin
    Result := AItem.RecentUse;
  end;
end;

procedure OrderFitting(AList: TList<TScoredItem>);
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    mScored.Order := mIndex;
    AList[mIndex] := mScored;
  end;
  AList.Sort(TComparer<TScoredItem>.Construct(
    function(const ALeft, ARight: TScoredItem): Integer
    begin
      Result := FitBand(ALeft.Item) - FitBand(ARight.Item);
      if Result = 0 then
      begin
        Result := CompareValue(RecentKey(ALeft.Item), RecentKey(ARight.Item));
      end;
      if Result = 0 then
      begin
        Result := ALeft.Order - ARight.Order;
      end;
    end));
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    mScored.Order := mIndex;
    AList[mIndex] := mScored;
  end;
end;

procedure ClearExpected(AList: TList<TScoredItem>);
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    mScored.Item.Expected := '';
    AList[mIndex] := mScored;
  end;
end;

procedure KeepRoom(AList: TList<TScoredItem>; ARoom: Integer);
var
  mNear, mOthersLeft, mKept, mIndex: Integer;
  mScored: TScoredItem;
begin
  mNear := 0;
  for mIndex := 0 to AList.Count - 1 do
  begin
    if IsNearItem(AList[mIndex].Item) then
    begin
      Inc(mNear);
    end;
  end;
  mOthersLeft := Max(0, ARoom - mNear);
  mKept := 0;
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    if IsNearItem(mScored.Item) then
    begin
      if mKept >= ARoom then
      begin
        Continue;
      end;
    end
    else if mOthersLeft > 0 then
    begin
      Dec(mOthersLeft);
    end
    else
    begin
      Continue;
    end;
    AList[mKept] := mScored;
    Inc(mKept);
  end;
  AList.Count := mKept;
end;

end.
