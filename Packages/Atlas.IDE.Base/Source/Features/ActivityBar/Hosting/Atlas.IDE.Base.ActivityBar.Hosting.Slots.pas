/// <summary>Lage der Felder einer Aktivitätsleiste: Einträge oben, feste Felder unten, Überlauf in „Weitere
/// …“.</summary>
/// <remarks>
/// Aktivitätsleisten (#3055), Lage der Felder ohne VCL: Oben stehen die Einträge der Leiste von oben nach unten,
/// unten die festen Felder (Atlas-Server, Einstellungen) von unten nach oben, alle gleich hoch. Reicht die Höhe
/// nicht für alle Einträge, nimmt das letzte Feld oben „Weitere …“ auf (Menü mit den übrigen Einträgen); es
/// verschwindet nichts, nur die festen Felder unten gehen bei sehr kleiner Höhe vor. Beim Ziehen eines Eintrags
/// nennt DropIndex die Stelle, vor die er fällt.
/// </remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Slots;

interface

uses
  System.Types;

type
  TAtlasActivitySlotPlan = record
    /// <summary>Oberkanten der gezeigten Einträge oben (die ersten Length(Tops) Einträge).</summary>
    Tops: TArray<Integer>;
    /// <summary>Oberkante des Felds „Weitere …“; -1 ohne (alle Einträge passen).</summary>
    OverflowTop: Integer;
    /// <summary>Oberkanten der festen Felder unten in ihrer Reihenfolge von oben.</summary>
    BottomTops: TArray<Integer>;
    /// <summary>Erster Eintrag, der nicht oben steht (= Length(Tops)); seine Nachfolger zeigt „Weitere …“.</summary>
    function FirstHidden: Integer;
  end;

  TAtlasActivitySlots = class
  public
    /// <summary>Felder für ATopCount Einträge und ABottomCount feste Felder in einer Leiste der Höhe AHeight,
    /// jedes Feld ASlot hoch, mit ARim Abstand zum oberen und unteren Rand.</summary>
    class function Plan(ATopCount, ABottomCount, AHeight, ASlot, ARim: Integer): TAtlasActivitySlotPlan; static;
    /// <summary>Feld an der Oberkante ATop in einer Leiste der Breite AWidth.</summary>
    class function SlotRect(ATop, AWidth, ASlot: Integer): TRect; static;
    /// <summary>Einfügestelle beim Ziehen auf der Höhe AY: Zahl der Felder ATops (Höhe ASlot), deren Mitte darüber
    /// liegt (0 = vor den ersten, Length(ATops) = ans Ende).</summary>
    class function DropIndex(const ATops: TArray<Integer>; ASlot, AY: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

{ TAtlasActivitySlotPlan }

function TAtlasActivitySlotPlan.FirstHidden: Integer;
begin
  Result := Length(Tops);
end;

{ TAtlasActivitySlots }

class function TAtlasActivitySlots.Plan(ATopCount, ABottomCount, AHeight, ASlot,
  ARim: Integer): TAtlasActivitySlotPlan;
var
  mFit, mBottoms, mIndex, mShown: Integer;
begin
  Result := Default(TAtlasActivitySlotPlan);
  Result.OverflowTop := -1;
  if ASlot <= 0 then
  begin
    Exit;
  end;
  mFit := Max(0, (AHeight - 2 * ARim) div ASlot);
  mBottoms := Min(Max(0, ABottomCount), mFit);
  SetLength(Result.BottomTops, mBottoms);
  for mIndex := 0 to mBottoms - 1 do
  begin
    Result.BottomTops[mIndex] := AHeight - ARim - (mBottoms - mIndex) * ASlot;
  end;
  mFit := mFit - mBottoms;
  mShown := Max(0, ATopCount);
  if mShown > mFit then
  begin
    // Das letzte Feld wird „Weitere …“, sofern überhaupt eins frei ist.
    mShown := Max(0, mFit - 1);
    if mFit > 0 then
    begin
      Result.OverflowTop := ARim + mShown * ASlot;
    end;
  end;
  SetLength(Result.Tops, mShown);
  for mIndex := 0 to mShown - 1 do
  begin
    Result.Tops[mIndex] := ARim + mIndex * ASlot;
  end;
end;

class function TAtlasActivitySlots.SlotRect(ATop, AWidth, ASlot: Integer): TRect;
begin
  Result := TRect.Create(0, ATop, AWidth, ATop + ASlot);
end;

class function TAtlasActivitySlots.DropIndex(const ATops: TArray<Integer>; ASlot, AY: Integer): Integer;
var
  mTop: Integer;
begin
  Result := 0;
  for mTop in ATops do
  begin
    if mTop + ASlot div 2 <= AY then
    begin
      Inc(Result);
    end;
  end;
end;

end.
