/// <summary>Zeilenvergleich ohne Flächengrenze (Server und Plugin).</summary>
/// <remarks>
/// TTextDiff.Hunks rechnet mit einer Tabelle alt × neu, vergleicht über TTextDiff.cMaxCells stückweise zwischen Zeilen,
/// die auf beiden Seiten genau einmal vorkommen, und gibt ein großes Stück ohne solche Zeilen hierher (#4306). Hier
/// läuft der Vergleich wie bei git nach Myers („An O(ND) Difference
/// Algorithm“) von beiden Enden aufeinander zu und braucht nur so viel Speicher, wie es Zeilen gibt: Zeilen ohne
/// Gegenstück gelten vorab als geändert, die übrigen teilt der Vergleich an der Stelle, an der sich beide Wege treffen.
/// Nach cMaxCost Unterschieden teilt er wie git an der weitesten erreichten Stelle, damit auch zwei ganz verschiedene
/// Texte schnell fertig sind; dann können mehr Zeilen als nötig als geändert gelten. Von gleichen Zeilen hintereinander
/// gilt die letzte als eingefügt bzw. gelöscht.</remarks>
unit Atlas.Text.Diff.Linear;

interface

uses
  Atlas.Text.Diff.Contract;

type
  TTextLinearDiff = class
  public
    /// <summary>Geänderte Blöcke von AOld nach ANew, aufsteigend, wie TTextDiff.Hunks für Texte jeder Länge.</summary>
    class function Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections;

const
  /// <summary>So viele Unterschiede sucht jeder der beiden Wege, bevor der Vergleich teilt (wie git).</summary>
  cMaxCost = 256;
  /// <summary>Diagonalen außer je einer pro Zeile: die mittlere und je Seite eine dahinter.</summary>
  cExtraDiagonals = 3;

type
  /// <summary>Eine Seite des Vergleichs.</summary>
  TLinearSide = record
    /// <summary>Kennung je Zeile; gleiche Zeilen beider Seiten haben dieselbe.</summary>
    Lines: TArray<Integer>;
    /// <summary>Ist die Zeile geändert?</summary>
    Changed: TArray<Boolean>;
    /// <summary>Zeilen, die es auch auf der anderen Seite gibt; nur sie vergleicht der Weg.</summary>
    Places: TArray<Integer>;
    /// <summary>Kennungen zu Places.</summary>
    Ids: TArray<Integer>;
    /// <summary>Übernimmt die Zeilen ALines mit Kennungen aus AIds und nimmt neue darin auf.</summary>
    procedure Take(const ALines: TArray<string>; AIds: TDictionary<string, Integer>);
    /// <summary>Trennt die Zeilen in Places und geänderte; AKnown: Kennungen der anderen Seite.</summary>
    procedure Reduce(const AKnown: TArray<Boolean>);
    /// <summary>Welche der Kennungen bis ACount - 1 kommen vor?</summary>
    function Known(ACount: Integer): TArray<Boolean>;
    /// <summary>Places[AFrom..ATo - 1] sind geändert.</summary>
    procedure Mark(AFrom, ATo: Integer);
    /// <summary>Schiebt geänderte Zeilen so weit nach unten, wie gleiche Zeilen folgen.</summary>
    procedure Settle;
  end;

  /// <summary>Ausschnitt beider Seiten: Places[OldFrom..OldTo - 1] und Places[NewFrom..NewTo - 1].</summary>
  TLinearBox = record
    OldFrom, OldTo, NewFrom, NewTo: Integer;
    /// <summary>Ausschnitt mit diesen Grenzen.</summary>
    class function Make(AOldFrom, AOldTo, ANewFrom, ANewTo: Integer): TLinearBox; static;
  end;

  /// <summary>Alle Wege von einem Ende aus mit gleich vielen Unterschieden: je Diagonale (alte minus neue Zeile) die
  /// weiteste alte Zeile.</summary>
  TLinearFront = record
    /// <summary>Weiteste Zeile je Diagonale, um FOffset verschoben.</summary>
    FReach: TArray<Integer>;
    FOffset: Integer;
    /// <summary>Kleinste und größte erreichte Diagonale.</summary>
    Lowest, Highest: Integer;
    /// <summary>Wert für nicht erreichte Diagonalen, hinter jeder echten Zeile.</summary>
    Outside: Integer;
    /// <summary>Platz für Texte mit AOldCount und ANewCount Zeilen; AOutside: Wert für Outside.</summary>
    procedure Init(AOldCount, ANewCount, AOutside: Integer);
    /// <summary>Beginnt an der alten Zeile AOld auf ADiagonal.</summary>
    procedure Start(ADiagonal, AOld: Integer);
    /// <summary>Ein Unterschied mehr: je Seite eine Diagonale mehr, soweit ABox reicht.</summary>
    procedure Widen(const ABox: TLinearBox);
    /// <summary>Hat der Weg ADiagonal erreicht?</summary>
    function Covers(ADiagonal: Integer): Boolean;
    /// <summary>Weiteste alte Zeile auf ADiagonal.</summary>
    function Reach(ADiagonal: Integer): Integer;
    /// <summary>Merkt sich die alte Zeile AOld auf ADiagonal.</summary>
    procedure Put(ADiagonal, AOld: Integer);
  end;

  /// <summary>Vergleich zweier Texte.</summary>
  TLinearCompare = class
  private
    FOld, FNew: TLinearSide;
    /// <summary>Wege vom Anfang und vom Ende des Ausschnitts.</summary>
    FAhead, FBack: TLinearFront;
    /// <summary>Geht vom Anfang aus einen Unterschied weiter; True, wenn der Weg vom Ende in AOld, ANew erreicht ist
    /// (AMeets: nur dann möglich).</summary>
    function GoAhead(const ABox: TLinearBox; AMeets: Boolean; out AOld, ANew: Integer): Boolean;
    /// <summary>Wie GoAhead vom Ende aus.</summary>
    function GoBack(const ABox: TLinearBox; AMeets: Boolean; out AOld, ANew: Integer): Boolean;
    /// <summary>Weiteste Stelle, die einer der Wege erreicht hat.</summary>
    procedure Farthest(const ABox: TLinearBox; out AOld, ANew: Integer);
    /// <summary>Stelle in ABox, an der sich der Vergleich teilen lässt.</summary>
    procedure Split(const ABox: TLinearBox; out AOld, ANew: Integer);
    /// <summary>Markiert die geänderten Zeilen in ABox.</summary>
    procedure Compare(ABox: TLinearBox);
    /// <summary>Blöcke aus den geänderten Zeilen beider Seiten.</summary>
    function Collected: TArray<TTextLineHunk>;
  public
    /// <summary>Vergleicht AOld mit ANew.</summary>
    function Run(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
  end;

{ TLinearSide }

procedure TLinearSide.Take(const ALines: TArray<string>; AIds: TDictionary<string, Integer>);
var
  mIndex, mId: Integer;
begin
  SetLength(Lines, Length(ALines));
  SetLength(Changed, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    if not AIds.TryGetValue(ALines[mIndex], mId) then
    begin
      mId := AIds.Count;
      AIds.Add(ALines[mIndex], mId);
    end;
    Lines[mIndex] := mId;
  end;
end;

function TLinearSide.Known(ACount: Integer): TArray<Boolean>;
var
  mId: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mId in Lines do
  begin
    Result[mId] := True;
  end;
end;

procedure TLinearSide.Reduce(const AKnown: TArray<Boolean>);
var
  mIndex, mCount: Integer;
begin
  SetLength(Places, Length(Lines));
  SetLength(Ids, Length(Lines));
  mCount := 0;
  for mIndex := 0 to High(Lines) do
  begin
    Changed[mIndex] := not AKnown[Lines[mIndex]];
    if not Changed[mIndex] then
    begin
      Places[mCount] := mIndex;
      Ids[mCount] := Lines[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(Places, mCount);
  SetLength(Ids, mCount);
end;

procedure TLinearSide.Mark(AFrom, ATo: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFrom to ATo - 1 do
  begin
    Changed[Places[mIndex]] := True;
  end;
end;

procedure TLinearSide.Settle;
var
  mFirst, mNext: Integer;
begin
  mFirst := 0;
  mNext := 0;
  // mFirst..mNext - 1: zusammenhängende geänderte Zeilen.
  while mNext < Length(Lines) do
  begin
    if Changed[mNext] then
    begin
      Inc(mNext);
    end
    else if (mFirst < mNext) and (Lines[mFirst] = Lines[mNext]) then
    begin
      Changed[mFirst] := False;
      Changed[mNext] := True;
      Inc(mFirst);
      Inc(mNext);
    end
    else
    begin
      Inc(mNext);
      mFirst := mNext;
    end;
  end;
end;

{ TLinearBox }

class function TLinearBox.Make(AOldFrom, AOldTo, ANewFrom, ANewTo: Integer): TLinearBox;
begin
  Result.OldFrom := AOldFrom;
  Result.OldTo := AOldTo;
  Result.NewFrom := ANewFrom;
  Result.NewTo := ANewTo;
end;

{ TLinearFront }

procedure TLinearFront.Init(AOldCount, ANewCount, AOutside: Integer);
begin
  // Diagonalen von -ANewCount bis AOldCount, je Seite eine dahinter.
  FOffset := ANewCount + 1;
  FReach := nil;
  SetLength(FReach, AOldCount + ANewCount + cExtraDiagonals);
  Outside := AOutside;
end;

procedure TLinearFront.Start(ADiagonal, AOld: Integer);
begin
  Lowest := ADiagonal;
  Highest := ADiagonal;
  Put(ADiagonal, AOld);
end;

procedure TLinearFront.Widen(const ABox: TLinearBox);
begin
  // Am Rand des Ausschnitts fällt die äußerste Diagonale weg: Jeder Unterschied wechselt zwischen gerade und ungerade.
  if Lowest > ABox.OldFrom - ABox.NewTo then
  begin
    Dec(Lowest);
    Put(Lowest - 1, Outside);
  end
  else
  begin
    Inc(Lowest);
  end;
  if Highest < ABox.OldTo - ABox.NewFrom then
  begin
    Inc(Highest);
    Put(Highest + 1, Outside);
  end
  else
  begin
    Dec(Highest);
  end;
end;

function TLinearFront.Covers(ADiagonal: Integer): Boolean;
begin
  Result := (ADiagonal >= Lowest) and (ADiagonal <= Highest);
end;

function TLinearFront.Reach(ADiagonal: Integer): Integer;
begin
  Result := FReach[FOffset + ADiagonal];
end;

procedure TLinearFront.Put(ADiagonal, AOld: Integer);
begin
  FReach[FOffset + ADiagonal] := AOld;
end;

{ TLinearCompare }

function TLinearCompare.GoAhead(const ABox: TLinearBox; AMeets: Boolean; out AOld, ANew: Integer): Boolean;
var
  mDiagonal: Integer;
begin
  FAhead.Widen(ABox);
  mDiagonal := FAhead.Highest;
  while mDiagonal >= FAhead.Lowest do
  begin
    // Eine alte Zeile weiter (von links) oder eine neue (von rechts), dann alle gleichen.
    AOld := Max(FAhead.Reach(mDiagonal - 1) + 1, FAhead.Reach(mDiagonal + 1));
    ANew := AOld - mDiagonal;
    while (AOld < ABox.OldTo) and (ANew < ABox.NewTo) and (FOld.Ids[AOld] = FNew.Ids[ANew]) do
    begin
      Inc(AOld);
      Inc(ANew);
    end;
    FAhead.Put(mDiagonal, AOld);
    if AMeets and FBack.Covers(mDiagonal) and (FBack.Reach(mDiagonal) <= AOld) then
    begin
      Exit(True);
    end;
    Dec(mDiagonal, 2);
  end;
  Result := False;
end;

function TLinearCompare.GoBack(const ABox: TLinearBox; AMeets: Boolean; out AOld, ANew: Integer): Boolean;
var
  mDiagonal: Integer;
begin
  FBack.Widen(ABox);
  mDiagonal := FBack.Highest;
  while mDiagonal >= FBack.Lowest do
  begin
    AOld := Min(FBack.Reach(mDiagonal - 1), FBack.Reach(mDiagonal + 1) - 1);
    ANew := AOld - mDiagonal;
    while (AOld > ABox.OldFrom) and (ANew > ABox.NewFrom) and (FOld.Ids[AOld - 1] = FNew.Ids[ANew - 1]) do
    begin
      Dec(AOld);
      Dec(ANew);
    end;
    FBack.Put(mDiagonal, AOld);
    if AMeets and FAhead.Covers(mDiagonal) and (AOld <= FAhead.Reach(mDiagonal)) then
    begin
      Exit(True);
    end;
    Dec(mDiagonal, 2);
  end;
  Result := False;
end;

procedure TLinearCompare.Farthest(const ABox: TLinearBox; out AOld, ANew: Integer);
var
  mDiagonal, mOld, mAhead, mBack, mBackOld, mBackNew: Integer;
begin
  AOld := ABox.OldFrom;
  ANew := ABox.NewFrom;
  mAhead := -1;
  mDiagonal := FAhead.Highest;
  while mDiagonal >= FAhead.Lowest do
  begin
    mOld := Min(Min(FAhead.Reach(mDiagonal), ABox.OldTo), ABox.NewTo + mDiagonal);
    if 2 * mOld - mDiagonal > mAhead then
    begin
      mAhead := 2 * mOld - mDiagonal;
      AOld := mOld;
      ANew := mOld - mDiagonal;
    end;
    Dec(mDiagonal, 2);
  end;
  mBack := MaxInt;
  mBackOld := AOld;
  mBackNew := ANew;
  mDiagonal := FBack.Highest;
  while mDiagonal >= FBack.Lowest do
  begin
    mOld := Max(Max(FBack.Reach(mDiagonal), ABox.OldFrom), ABox.NewFrom + mDiagonal);
    if 2 * mOld - mDiagonal < mBack then
    begin
      mBack := 2 * mOld - mDiagonal;
      mBackOld := mOld;
      mBackNew := mOld - mDiagonal;
    end;
    Dec(mDiagonal, 2);
  end;
  if ABox.OldTo + ABox.NewTo - mBack > mAhead - (ABox.OldFrom + ABox.NewFrom) then
  begin
    AOld := mBackOld;
    ANew := mBackNew;
  end;
end;

procedure TLinearCompare.Split(const ABox: TLinearBox; out AOld, ANew: Integer);
var
  mCost: Integer;
  mOdd: Boolean;
begin
  FAhead.Start(ABox.OldFrom - ABox.NewFrom, ABox.OldFrom);
  FBack.Start(ABox.OldTo - ABox.NewTo, ABox.OldTo);
  // Bei ungerader Zahl von Unterschieden treffen sich die Wege beim Schritt vom Anfang aus, sonst beim anderen.
  mOdd := Odd(FAhead.Lowest - FBack.Lowest);
  for mCost := 1 to cMaxCost do
  begin
    if GoAhead(ABox, mOdd, AOld, ANew) or GoBack(ABox, not mOdd, AOld, ANew) then
    begin
      Exit;
    end;
  end;
  Farthest(ABox, AOld, ANew);
end;

procedure TLinearCompare.Compare(ABox: TLinearBox);
var
  mOld, mNew: Integer;
begin
  while (ABox.OldFrom < ABox.OldTo) and (ABox.NewFrom < ABox.NewTo) and
    (FOld.Ids[ABox.OldFrom] = FNew.Ids[ABox.NewFrom]) do
  begin
    Inc(ABox.OldFrom);
    Inc(ABox.NewFrom);
  end;
  while (ABox.OldFrom < ABox.OldTo) and (ABox.NewFrom < ABox.NewTo) and
    (FOld.Ids[ABox.OldTo - 1] = FNew.Ids[ABox.NewTo - 1]) do
  begin
    Dec(ABox.OldTo);
    Dec(ABox.NewTo);
  end;
  if (ABox.OldFrom = ABox.OldTo) or (ABox.NewFrom = ABox.NewTo) then
  begin
    FOld.Mark(ABox.OldFrom, ABox.OldTo);
    FNew.Mark(ABox.NewFrom, ABox.NewTo);
  end
  else
  begin
    Split(ABox, mOld, mNew);
    Compare(TLinearBox.Make(ABox.OldFrom, mOld, ABox.NewFrom, mNew));
    Compare(TLinearBox.Make(mOld, ABox.OldTo, mNew, ABox.NewTo));
  end;
end;

function TLinearCompare.Collected: TArray<TTextLineHunk>;
var
  mHunks: TList<TTextLineHunk>;
  mHunk: TTextLineHunk;
  mOld, mNew: Integer;
begin
  mHunks := TList<TTextLineHunk>.Create;
  try
    mOld := 0;
    mNew := 0;
    while (mOld < Length(FOld.Lines)) or (mNew < Length(FNew.Lines)) do
    begin
      mHunk.OldStart := mOld;
      mHunk.NewStart := mNew;
      while (mOld < Length(FOld.Lines)) and FOld.Changed[mOld] do
      begin
        Inc(mOld);
      end;
      while (mNew < Length(FNew.Lines)) and FNew.Changed[mNew] do
      begin
        Inc(mNew);
      end;
      mHunk.OldCount := mOld - mHunk.OldStart;
      mHunk.NewCount := mNew - mHunk.NewStart;
      if mHunk.OldCount + mHunk.NewCount > 0 then
      begin
        mHunks.Add(mHunk);
      end;
      // Zwischen den Blöcken stehen gleiche Zeilen.
      Inc(mOld);
      Inc(mNew);
    end;
    Result := mHunks.ToArray;
  finally
    mHunks.Free;
  end;
end;

function TLinearCompare.Run(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
var
  mIds: TDictionary<string, Integer>;
  mCount: Integer;
begin
  mIds := TDictionary<string, Integer>.Create(Length(AOld));
  try
    FOld.Take(AOld, mIds);
    FNew.Take(ANew, mIds);
    mCount := mIds.Count;
  finally
    mIds.Free;
  end;
  FOld.Reduce(FNew.Known(mCount));
  FNew.Reduce(FOld.Known(mCount));
  FAhead.Init(Length(FOld.Ids), Length(FNew.Ids), -1);
  FBack.Init(Length(FOld.Ids), Length(FNew.Ids), MaxInt);
  Compare(TLinearBox.Make(0, Length(FOld.Ids), 0, Length(FNew.Ids)));
  FOld.Settle;
  FNew.Settle;
  Result := Collected;
end;

{ TTextLinearDiff }

class function TTextLinearDiff.Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
var
  mCompare: TLinearCompare;
begin
  mCompare := TLinearCompare.Create;
  try
    Result := mCompare.Run(AOld, ANew);
  finally
    mCompare.Free;
  end;
end;

end.
