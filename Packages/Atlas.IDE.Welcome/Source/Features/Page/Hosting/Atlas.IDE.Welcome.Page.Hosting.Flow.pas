/// <summary>Lage der Bereiche auf der Fläche der Willkommensseite: Spalten, Plätze, Ziel und Einfügelinie.</summary>
/// <remarks>
/// Lage der Bereiche auf der Fläche der Willkommensseite (#753, #767), ohne VCL: Spalten, Plätze, Ziel und
/// Einfügelinie beim Ziehen. Ansichtsmodell der Tafel (Atlas.IDE.Welcome.Page.Hosting.Board); die Anordnung selbst
/// (welcher Bereich in welcher Spalte) rechnet Atlas.IDE.Welcome.Page.Internals.Layout.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Flow;

interface

uses
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Lage eines Bereichs auf der Fläche (Pixel, Top ohne Rollen).</summary>
  TAtlasWelcomePlaced = record
    Id: string;
    Column: Integer;
    Span: Integer;
    Left: Integer;
    Top: Integer;
    Width: Integer;
    Height: Integer;
  end;

  /// <summary>Fläche für TAtlasWelcomeFlow: Breite innen, Abstand der Spalten, Mindestbreite einer Spalte.</summary>
  TAtlasWelcomeArea = record
    ClientWidth: Integer;
    Gap: Integer;
    MinWidth: Integer;
    /// <summary>Fläche mit Breite, Abstand und Mindestbreite einer Spalte.</summary>
    class function Create(AClientWidth, AGap, AMinWidth: Integer): TAtlasWelcomeArea; static;
  end;

  /// <summary>Ziel beim Ziehen: Spalte und der Bereich, vor dem eingefügt wird ('' = ans Ende).</summary>
  TAtlasWelcomeDrop = record
    Column: Integer;
    Before: string;
  end;

  /// <summary>Einfügelinie: linke Kante, Mitte der Lücke und Breite.</summary>
  TAtlasWelcomeInsertLine = record
    Left: Integer;
    Top: Integer;
    Width: Integer;
  end;

  /// <summary>Höhe eines Bereichs bei der Breite AWidth.</summary>
  TAtlasWelcomeHeight = reference to function(const AId: string; AWidth: Integer): Integer;

  /// <summary>Lage auf der Fläche, ohne VCL: Spalten gleicher Breite mit Abstand; ein zweispaltiger Bereich
  /// beginnt unter dem tieferen Ende beider Spalten. Reihenfolge: immer die Spalte mit dem höchsten Ende zuerst;
  /// wartet dort ein zweispaltiger Bereich, füllt erst die rechte Nachbarspalte auf.</summary>
  TAtlasWelcomeFlow = class
  public
    /// <summary>Breite einer Spalte, mindestens AMinWidth.</summary>
    class function ColumnWidth(ACount, AClientWidth, AGap, AMinWidth: Integer): Integer; static;
    /// <summary>So viele der AWanted Spalten, wie mit AMinWidth nebeneinander passen (mindestens eine).</summary>
    class function FitColumns(AWanted, AClientWidth, AGap, AMinWidth: Integer): Integer; static;
    /// <summary>Linke Kante von Spalte AColumn.</summary>
    class function ColumnLeft(AColumn, ACount, AClientWidth, AGap, AMinWidth: Integer): Integer; static;
    /// <summary>Spalte unter AX (begrenzt auf 0..ACount-1).</summary>
    class function ColumnAt(AX, ACount, AClientWidth, AGap, AMinWidth: Integer): Integer; static;
    /// <summary>Lage der Zellen ACells in Spalten der Breite aus AClientWidth; AHeight liefert die Höhe eines
    /// Bereichs.</summary>
    class function Place(const ACells: TAtlasWelcomeCells; AClientWidth, AGap, AMinWidth: Integer;
      const AHeight: TAtlasWelcomeHeight): TArray<TAtlasWelcomePlaced>; static;
    /// <summary>Ziel beim Ziehen an (AX, AY): Spalte unter AX, davor der erste Bereich dieser Spalte (außer
    /// ADragged), dessen Mitte unter AY liegt; ABefore = '' heißt ans Ende.</summary>
    class function DropTarget(const ACells: TAtlasWelcomeCells; const APlaced: TArray<TAtlasWelcomePlaced>;
      const AArea: TAtlasWelcomeArea; AX, AY: Integer; const ADragged: string): TAtlasWelcomeDrop; static;
    /// <summary>Einfügelinie für (AColumn, ABefore): oberhalb von ABefore bzw. unter dem letzten Bereich der
    /// Spalte; ATop ist die Mitte der Lücke.</summary>
    class function InsertLine(const ACells: TAtlasWelcomeCells; const APlaced: TArray<TAtlasWelcomePlaced>;
      const AArea: TAtlasWelcomeArea; AColumn: Integer; const ABefore: string): TAtlasWelcomeInsertLine; static;
    /// <summary>Spalte mit dem tiefsten freien Platz oben (kleinstes Ende); Gleichstand: linke.</summary>
    class function ShortestColumn(const ACells: TAtlasWelcomeCells; const APlaced: TArray<TAtlasWelcomePlaced>;
      AGap: Integer): Integer; static;
    /// <summary>Index von AId in APlaced; -1 ohne.</summary>
    class function IndexOf(const APlaced: TArray<TAtlasWelcomePlaced>; const AId: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

{ TAtlasWelcomeArea }

class function TAtlasWelcomeArea.Create(AClientWidth, AGap, AMinWidth: Integer): TAtlasWelcomeArea;
begin
  Result.ClientWidth := AClientWidth;
  Result.Gap := AGap;
  Result.MinWidth := AMinWidth;
end;

{ TAtlasWelcomeFlow }

class function TAtlasWelcomeFlow.ColumnWidth(ACount, AClientWidth, AGap, AMinWidth: Integer): Integer;
begin
  if ACount < 1 then
  begin
    ACount := 1;
  end;
  Result := (AClientWidth - (ACount + 1) * AGap) div ACount;
  if Result < AMinWidth then
  begin
    Result := AMinWidth;
  end;
end;

class function TAtlasWelcomeFlow.FitColumns(AWanted, AClientWidth, AGap, AMinWidth: Integer): Integer;
begin
  Result := Min(Max(AWanted, TAtlasWelcomeLayout.cMinColumns), TAtlasWelcomeLayout.cMaxColumns);
  while (Result > 1) and ((AClientWidth - (Result + 1) * AGap) div Result < AMinWidth) do
  begin
    Dec(Result);
  end;
end;

class function TAtlasWelcomeFlow.ColumnLeft(AColumn, ACount, AClientWidth, AGap, AMinWidth: Integer): Integer;
begin
  Result := AGap + AColumn * (ColumnWidth(ACount, AClientWidth, AGap, AMinWidth) + AGap);
end;

class function TAtlasWelcomeFlow.ColumnAt(AX, ACount, AClientWidth, AGap, AMinWidth: Integer): Integer;
var
  mWidth: Integer;
begin
  if ACount < 1 then
  begin
    Exit(0);
  end;
  mWidth := ColumnWidth(ACount, AClientWidth, AGap, AMinWidth);
  // Die Lücke links einer Spalte gehört zu ihr.
  Result := Min(Max((AX - AGap div 2) div (mWidth + AGap), 0), ACount - 1);
end;

class function TAtlasWelcomeFlow.DropTarget(const ACells: TAtlasWelcomeCells;
  const APlaced: TArray<TAtlasWelcomePlaced>; const AArea: TAtlasWelcomeArea; AX, AY: Integer;
  const ADragged: string): TAtlasWelcomeDrop;
var
  mCell: TAtlasWelcomeCell;
  mIndex: Integer;
begin
  Result.Before := '';
  Result.Column := ColumnAt(AX, Length(ACells), AArea.ClientWidth, AArea.Gap, AArea.MinWidth);
  if Result.Column > High(ACells) then
  begin
    Exit;
  end;
  for mCell in ACells[Result.Column] do
  begin
    mIndex := IndexOf(APlaced, mCell.Id);
    if not SameText(mCell.Id, ADragged) and (mIndex >= 0) and
      (AY < APlaced[mIndex].Top + APlaced[mIndex].Height div 2) then
    begin
      Result.Before := mCell.Id;
      Exit;
    end;
  end;
end;

/// <summary>Nächste Spalte zum Platzieren: die mit dem höchsten Ende, die noch Bereiche hat; wartet dort ein
/// zweispaltiger Bereich, erst die Nachbarspalte bis auf seine Höhe.</summary>
function NextColumn(const ACells: TAtlasWelcomeCells; const ANext, ATops: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ACells) do
  begin
    if (ANext[mIndex] <= High(ACells[mIndex])) and ((Result < 0) or (ATops[mIndex] < ATops[Result])) then
    begin
      Result := mIndex;
    end;
  end;
  while (Result < High(ACells)) and (ACells[Result][ANext[Result]].Span > 1) and
    (ANext[Result + 1] <= High(ACells[Result + 1])) and (ATops[Result + 1] < ATops[Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Höchstes Ende der Spalten AColumn bis AColumn + ASpan - 1.</summary>
function TopOf(const ATops: TArray<Integer>; AColumn, ASpan: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := ATops[AColumn];
  for mIndex := AColumn + 1 to AColumn + ASpan - 1 do
  begin
    if ATops[mIndex] > Result then
    begin
      Result := ATops[mIndex];
    end;
  end;
end;

function HeightOf(const AHeight: TAtlasWelcomeHeight; const AId: string; AWidth: Integer): Integer;
begin
  Result := 0;
  if Assigned(AHeight) then
  begin
    Result := Max(AHeight(AId, AWidth), 0);
  end;
end;

class function TAtlasWelcomeFlow.Place(const ACells: TAtlasWelcomeCells; AClientWidth, AGap, AMinWidth: Integer;
  const AHeight: TAtlasWelcomeHeight): TArray<TAtlasWelcomePlaced>;
var
  mCount, mWidth, mColumn, mIndex, mRemaining: Integer;
  mNext, mTops: TArray<Integer>;
  mCell: TAtlasWelcomeCell;
  mPlaced: TAtlasWelcomePlaced;
begin
  Result := nil;
  mCount := Length(ACells);
  mWidth := ColumnWidth(mCount, AClientWidth, AGap, AMinWidth);
  SetLength(mNext, mCount);
  SetLength(mTops, mCount);
  mRemaining := 0;
  for mColumn := 0 to mCount - 1 do
  begin
    mTops[mColumn] := AGap;
    Inc(mRemaining, Length(ACells[mColumn]));
  end;
  while mRemaining > 0 do
  begin
    mColumn := NextColumn(ACells, mNext, mTops);
    mCell := ACells[mColumn][mNext[mColumn]];
    Inc(mNext[mColumn]);
    Dec(mRemaining);
    mPlaced.Id := mCell.Id;
    mPlaced.Column := mColumn;
    mPlaced.Span := Min(Max(mCell.Span, 1), mCount - mColumn);
    mPlaced.Left := AGap + mColumn * (mWidth + AGap);
    mPlaced.Top := TopOf(mTops, mColumn, mPlaced.Span);
    mPlaced.Width := mPlaced.Span * mWidth + (mPlaced.Span - 1) * AGap;
    mPlaced.Height := HeightOf(AHeight, mCell.Id, mPlaced.Width);
    for mIndex := mColumn to mColumn + mPlaced.Span - 1 do
    begin
      mTops[mIndex] := mPlaced.Top + mPlaced.Height + AGap;
    end;
    Result := Result + [mPlaced];
  end;
end;

class function TAtlasWelcomeFlow.InsertLine(const ACells: TAtlasWelcomeCells;
  const APlaced: TArray<TAtlasWelcomePlaced>; const AArea: TAtlasWelcomeArea; AColumn: Integer;
  const ABefore: string): TAtlasWelcomeInsertLine;
var
  mCount, mColumn, mIndex: Integer;
  mCell: TAtlasWelcomeCell;
begin
  mCount := Max(Length(ACells), 1);
  mColumn := Min(Max(AColumn, 0), mCount - 1);
  Result.Left := ColumnLeft(mColumn, mCount, AArea.ClientWidth, AArea.Gap, AArea.MinWidth);
  Result.Width := ColumnWidth(mCount, AArea.ClientWidth, AArea.Gap, AArea.MinWidth);
  Result.Top := AArea.Gap div 2;
  mIndex := IndexOf(APlaced, ABefore);
  if (ABefore <> '') and (mIndex >= 0) then
  begin
    Result.Top := APlaced[mIndex].Top - AArea.Gap div 2;
    Exit;
  end;
  // Ans Ende: unter den letzten Bereich der Spalte.
  if mColumn > High(ACells) then
  begin
    Exit;
  end;
  for mCell in ACells[mColumn] do
  begin
    mIndex := IndexOf(APlaced, mCell.Id);
    if mIndex >= 0 then
    begin
      Result.Top := APlaced[mIndex].Top + APlaced[mIndex].Height + AArea.Gap div 2;
    end;
  end;
end;

class function TAtlasWelcomeFlow.ShortestColumn(const ACells: TAtlasWelcomeCells;
  const APlaced: TArray<TAtlasWelcomePlaced>; AGap: Integer): Integer;
var
  mBottoms: TArray<Integer>;
  mPlaced: TAtlasWelcomePlaced;
  mColumn: Integer;
begin
  Result := 0;
  if Length(ACells) = 0 then
  begin
    Exit;
  end;
  SetLength(mBottoms, Length(ACells));
  for mPlaced in APlaced do
  begin
    for mColumn := mPlaced.Column to mPlaced.Column + mPlaced.Span - 1 do
    begin
      if (mColumn <= High(mBottoms)) and (mPlaced.Top + mPlaced.Height + AGap > mBottoms[mColumn]) then
      begin
        mBottoms[mColumn] := mPlaced.Top + mPlaced.Height + AGap;
      end;
    end;
  end;
  for mColumn := 1 to High(mBottoms) do
  begin
    if mBottoms[mColumn] < mBottoms[Result] then
    begin
      Result := mColumn;
    end;
  end;
end;

class function TAtlasWelcomeFlow.IndexOf(const APlaced: TArray<TAtlasWelcomePlaced>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(APlaced) do
  begin
    if SameText(APlaced[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

end.
