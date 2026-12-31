/// <summary>Umbruch der Suchleiste im Editor: Gruppen nebeneinander, bis eine nicht mehr passt.</summary>
/// <remarks>
/// Umbruch der Suchleiste im Editor (#3552), ohne VCL: Die Suchzeile besteht aus Gruppen (Suchfeld mit Pfeilen und
/// Zähler, Optionen, Bereich, Knöpfe), die nebeneinander stehen, solange sie passen. Passt eine Gruppe nicht mehr
/// in die Zeile, beginnt sie eine neue; eine Gruppe bricht nie in sich um (sie behält ihre Reihenfolge). Zwischen
/// zwei Gruppen derselben Zeile steht ein Trennstrich, am Zeilenanfang keiner. Die Leiste
/// (Atlas.IDE.Search.Find.Hosting.Bar, über IAtlasFindLogic.BarPlaces) setzt danach Lage und Höhe.</remarks>
unit Atlas.IDE.Search.Find.Internals.BarLayout;

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Plätze der Gruppen (TAtlasSearchBarPlace im Contract).</summary>
  TAtlasSearchBarLayout = record
  public
    /// <summary>Plätze der Gruppen mit den Breiten AWidths (0 = unsichtbar) bei der Breite AAvailable;
    /// ASeparator ist die Breite eines Trennstrichs samt Abstand. Die erste sichtbare Gruppe einer Zeile steht
    /// immer, auch wenn sie breiter ist als AAvailable.</summary>
    class function Place(const AWidths: TArray<Integer>; AAvailable, ASeparator: Integer):
      TArray<TAtlasSearchBarPlace>; static;
  end;

implementation

{ TAtlasSearchBarLayout }

class function TAtlasSearchBarLayout.Place(const AWidths: TArray<Integer>; AAvailable, ASeparator: Integer):
  TArray<TAtlasSearchBarPlace>;
var
  mIndex: Integer;
  mLine: Integer;
  mX: Integer;
  mNeed: Integer;
  mStarted: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(AWidths));
  mLine := 0;
  mX := 0;
  mStarted := False;
  for mIndex := 0 to High(AWidths) do
  begin
    Result[mIndex].Line := -1;
    Result[mIndex].Left := 0;
    Result[mIndex].Separator := False;
    if AWidths[mIndex] <= 0 then
    begin
      Continue;
    end;
    mNeed := AWidths[mIndex];
    if mStarted then
    begin
      Inc(mNeed, ASeparator);
    end;
    if mStarted and (mX + mNeed > AAvailable) then
    begin
      Inc(mLine);
      mX := 0;
      mStarted := False;
      mNeed := AWidths[mIndex];
    end;
    Result[mIndex].Line := mLine;
    Result[mIndex].Left := mX;
    Result[mIndex].Separator := mStarted;
    Inc(mX, mNeed);
    mStarted := True;
  end;
end;

end.
