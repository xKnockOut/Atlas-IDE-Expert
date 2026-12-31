/// <summary>Wo die Blöcke der Änderungsmarken im Staging-Bereich stehen, ohne VCL, OTA und Prozess.</summary>
/// <remarks>
/// Drei Stände (#898): Repository, Puffer und Staging-Bereich. Ein Block ist der Unterschied zwischen Repository und
/// Puffer; gesucht ist seine Stelle im Staging-Bereich und ob er dort schon steht. Ein Vergleich zwischen Puffer und
/// Staging-Bereich genügt dafür nicht: Stehen gleiche Zeilen beieinander (Leerzeilen, "end;"), legt er dieselbe
/// Änderung an eine andere Stelle, und der Block gälte als gestaged.
/// - Meistens besteht der Staging-Bereich nur aus dem Repository und ganzen Blöcken. Dann sagt die Zusammensetzung
///   genau, welche es sind (TComposition).
/// - Sonst, etwa wenn ein Block nach dem Stagen weiter bearbeitet wurde, ordnet der Vergleich mit dem Repository die
///   Blöcke zu (TPlacement).
/// - Enthält der Staging-Bereich an der Stelle mehr als den Block, ist die Stelle vermischt (Mixed). Dann bleibt er,
///   wie er ist, statt etwas anderes mitzunehmen.
/// Zeilen sind 0-basiert.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.StagedBlocks;

interface

uses
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Stelle eines Blocks im Staging-Bereich.</summary>
  TAtlasStagedSpan = record
    /// <summary>Erste Zeile im Staging-Bereich.</summary>
    Start: Integer;
    /// <summary>Zeilen, die der Block dort ersetzt.</summary>
    Count: Integer;
    /// <summary>Steht der Block schon ganz dort?</summary>
    Staged: Boolean;
    /// <summary>Hängt die Stelle mit anderem im Staging-Bereich zusammen, sodass sich der Block nicht allein aufnehmen
    /// lässt?</summary>
    Mixed: Boolean;
  end;

  /// <summary>Sucht Blöcke im Staging-Bereich.</summary>
  TAtlasStagedBlocks = class
  public
    /// <summary>Je Block aus ADiff seine Stelle in den Zeilen AStaged des Staging-Bereichs.</summary>
    class function Spans(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>): TArray<TAtlasStagedSpan>;
      static;
    /// <summary>Stelle des Blocks AChange aus ADiff, um ihn in AStaged aufzunehmen. Mixed auch dann, wenn danach ein
    /// anderer Block einen anderen Stand hätte.</summary>
    class function SpanToTake(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>;
      AChange: Integer): TAtlasStagedSpan; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Diff,
  Atlas.Text.Lines;

type
  /// <summary>Ende eines Weges durch den Staging-Bereich nach einem Block.</summary>
  TStep = record
    /// <summary>Zeile des Staging-Bereichs hinter dem Block.</summary>
    Position: Integer;
    /// <summary>Weg vor dem Block.</summary>
    From: Integer;
    /// <summary>Steht der Block auf diesem Weg im Staging-Bereich?</summary>
    Staged: Boolean;
  end;

  /// <summary>Setzt den Staging-Bereich aus dem Repository und ganzen Blöcken zusammen.</summary>
  TComposition = record
    Diff: TAtlasLineDiff;
    Staged: TArray<string>;
    /// <summary>Wege nach je einem Block; der Eintrag 0 steht vor dem ersten.</summary>
    Paths: TArray<TArray<TStep>>;
    /// <summary>Merkt sich die Zeile APosition hinter dem Block AChange, wenn sie noch niemand erreicht hat.</summary>
    procedure Put(AChange, APosition, AFrom: Integer; AStaged: Boolean);
    /// <summary>Führt den Weg AFrom über die Zeilen vor dem Block AChange und den Block selbst, neu wie alt.</summary>
    procedure Extend(AChange, AFrom: Integer);
    /// <summary>Weg, der mit dem Ende des Staging-Bereichs aufgeht; -1 ohne.</summary>
    function Arrived: Integer;
    /// <summary>Stellen der Blöcke; False, wenn der Staging-Bereich anderes enthält.</summary>
    function TrySpans(out ASpans: TArray<TAtlasStagedSpan>): Boolean;
  end;

  /// <summary>Ordnet Blöcke über den Vergleich zwischen Repository und Staging-Bereich zu.</summary>
  TPlacement = record
    Diff: TAtlasLineDiff;
    Staged: TArray<string>;
    /// <summary>Unterschiede vom Repository zum Staging-Bereich.</summary>
    Hunks: TArray<TTextLineHunk>;
    /// <summary>Je Unterschied: Berührt er schon ohne Verschieben einen Block?</summary>
    Taken: TArray<Boolean>;
    /// <summary>Vergleicht das Repository mit dem Staging-Bereich.</summary>
    procedure Prepare;
    /// <summary>Berührt AHunk einen Block? AFirst: erster Block, der noch in Frage kommt; steigt mit den
    /// Unterschieden.</summary>
    function TouchesBlock(const AHunk: TTextLineHunk; var AFirst: Integer): Boolean;
    /// <summary>Erster Unterschied, der die Stelle eines Blocks ab der Zeile ALow des Repositorys bestimmt: der letzte,
    /// der auch verschoben davor bleibt.</summary>
    function FirstBefore(ALow: Integer): Integer;
    /// <summary>Lässt sich AHunk eine Zeile nach oben schieben, ohne dass sich der Text ändert?</summary>
    function CanRise(AIndex: Integer; const AHunk: TTextLineHunk): Boolean;
    /// <summary>Lässt sich AHunk eine Zeile nach unten schieben, ohne dass sich der Text ändert?</summary>
    function CanSink(AIndex: Integer; const AHunk: TTextLineHunk): Boolean;
    /// <summary>Unterschied AIndex, zwischen gleichen Zeilen in den Bereich ALow bis AHigh des Repositorys geschoben;
    /// geht das nicht, wo er steht.</summary>
    function Slid(AIndex, ALow, AHigh: Integer): TTextLineHunk;
    /// <summary>Stelle des Blocks AChange.</summary>
    function SpanOf(const AChange: TAtlasLineChange): TAtlasStagedSpan;
  end;

/// <summary>Zeile im Repository hinter dem Block AIndex von AChanges; 0 vor dem ersten.</summary>
function OldEnd(const AChanges: TAtlasLineChangeList; AIndex: Integer): Integer;
begin
  Result := 0;
  if AIndex >= 0 then
  begin
    Result := AChanges[AIndex].OldLine + Length(AChanges[AIndex].OldLines);
  end;
end;

/// <summary>Stehen in ALines ab AStart die ACount Zeilen von AOther ab AOtherStart?</summary>
function SameRange(const ALines: TArray<string>; AStart: Integer; const AOther: TArray<string>;
  AOtherStart, ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := (AStart >= 0) and (AStart + ACount <= Length(ALines));
  mIndex := 0;
  while Result and (mIndex < ACount) do
  begin
    Result := ALines[AStart + mIndex] = AOther[AOtherStart + mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Berühren sich die Bereiche ALow bis AHigh und AOtherLow bis AOtherHigh (Ende ausschließlich)? Ein leerer
/// liegt zwischen zwei Zeilen und gehört zu beiden Nachbarn.</summary>
function Touches(ALow, AHigh, AOtherLow, AOtherHigh: Integer): Boolean;
begin
  if (ALow = AHigh) or (AOtherLow = AOtherHigh) then
  begin
    Result := (ALow <= AOtherHigh) and (AHigh >= AOtherLow);
  end
  else
  begin
    Result := (ALow < AOtherHigh) and (AHigh > AOtherLow);
  end;
end;

{ TComposition }

procedure TComposition.Put(AChange, APosition, AFrom: Integer; AStaged: Boolean);
var
  mKnown, mStep: TStep;
begin
  for mKnown in Paths[AChange + 1] do
  begin
    if mKnown.Position = APosition then
    begin
      Exit;
    end;
  end;
  mStep.Position := APosition;
  mStep.From := AFrom;
  mStep.Staged := AStaged;
  Paths[AChange + 1] := Paths[AChange + 1] + [mStep];
end;

procedure TComposition.Extend(AChange, AFrom: Integer);
var
  mBlock: TAtlasLineChange;
  mStart, mGap, mPosition: Integer;
begin
  mBlock := Diff.Changes[AChange];
  mStart := OldEnd(Diff.Changes, AChange - 1);
  mGap := mBlock.OldLine - mStart;
  mPosition := Paths[AChange][AFrom].Position;
  if not SameRange(Staged, mPosition, Diff.Old, mStart, mGap) then
  begin
    Exit;
  end;
  mPosition := mPosition + mGap;
  if SameRange(Staged, mPosition, Diff.New, mBlock.Line, mBlock.Count) then
  begin
    Put(AChange, mPosition + mBlock.Count, AFrom, True);
  end;
  if SameRange(Staged, mPosition, mBlock.OldLines, 0, Length(mBlock.OldLines)) then
  begin
    Put(AChange, mPosition + Length(mBlock.OldLines), AFrom, False);
  end;
end;

function TComposition.Arrived: Integer;
var
  mRest, mPosition, mIndex: Integer;
begin
  Result := -1;
  mRest := Length(Diff.Old) - OldEnd(Diff.Changes, High(Diff.Changes));
  mPosition := Length(Staged) - mRest;
  if not SameRange(Staged, mPosition, Diff.Old, Length(Diff.Old) - mRest, mRest) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Paths[High(Paths)]) do
  begin
    if Paths[High(Paths)][mIndex].Position = mPosition then
    begin
      Result := mIndex;
    end;
  end;
end;

function TComposition.TrySpans(out ASpans: TArray<TAtlasStagedSpan>): Boolean;
var
  mChange, mFrom, mGap: Integer;
  mStep: TStep;
begin
  ASpans := nil;
  SetLength(ASpans, Length(Diff.Changes));
  Paths := nil;
  SetLength(Paths, Length(Diff.Changes) + 1);
  SetLength(Paths[0], 1);
  Paths[0][0] := Default(TStep);
  for mChange := 0 to High(Diff.Changes) do
  begin
    for mFrom := 0 to High(Paths[mChange]) do
    begin
      Extend(mChange, mFrom);
    end;
  end;
  mFrom := Arrived;
  Result := mFrom >= 0;
  if not Result then
  begin
    Exit;
  end;
  // Vom Ende zurück: Jeder Schritt kennt den Weg, von dem er kommt.
  for mChange := High(Diff.Changes) downto 0 do
  begin
    mStep := Paths[mChange + 1][mFrom];
    mGap := Diff.Changes[mChange].OldLine - OldEnd(Diff.Changes, mChange - 1);
    ASpans[mChange].Start := Paths[mChange][mStep.From].Position + mGap;
    ASpans[mChange].Count := mStep.Position - ASpans[mChange].Start;
    ASpans[mChange].Staged := mStep.Staged;
    ASpans[mChange].Mixed := False;
    mFrom := mStep.From;
  end;
end;

{ TPlacement }

function TPlacement.TouchesBlock(const AHunk: TTextLineHunk; var AFirst: Integer): Boolean;
var
  mBlock, mEnd: Integer;
begin
  while (AFirst < Length(Diff.Changes)) and (OldEnd(Diff.Changes, AFirst) < AHunk.OldStart) do
  begin
    Inc(AFirst);
  end;
  Result := False;
  mEnd := AHunk.OldStart + AHunk.OldCount;
  mBlock := AFirst;
  while not Result and (mBlock < Length(Diff.Changes)) and (Diff.Changes[mBlock].OldLine <= mEnd) do
  begin
    Result := Touches(Diff.Changes[mBlock].OldLine, OldEnd(Diff.Changes, mBlock), AHunk.OldStart, mEnd);
    Inc(mBlock);
  end;
end;

function TPlacement.FirstBefore(ALow: Integer): Integer;
var
  mHigh, mMiddle: Integer;
begin
  // Der erste ab ALow. Weiter als bis zu seinem Nachbarn lässt sich keiner verschieben: Berühren kann den Block
  // höchstens noch der davor, der übernächste nicht mehr.
  Result := 0;
  mHigh := Length(Hunks);
  while Result < mHigh do
  begin
    mMiddle := (Result + mHigh) div 2;
    if Hunks[mMiddle].OldStart < ALow then
    begin
      Result := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
  Result := Max(0, Result - 2);
end;

procedure TPlacement.Prepare;
var
  mIndex, mFirst: Integer;
begin
  Hunks := TTextDiff.Hunks(Diff.Old, Staged);
  Taken := nil;
  SetLength(Taken, Length(Hunks));
  mFirst := 0;
  for mIndex := 0 to High(Hunks) do
  begin
    Taken[mIndex] := TouchesBlock(Hunks[mIndex], mFirst);
  end;
end;

function TPlacement.CanRise(AIndex: Integer; const AHunk: TTextLineHunk): Boolean;
var
  mFirst: Integer;
begin
  mFirst := 0;
  if AIndex > 0 then
  begin
    mFirst := Hunks[AIndex - 1].OldStart + Hunks[AIndex - 1].OldCount;
  end;
  if AHunk.OldStart <= mFirst then
  begin
    Result := False;
  end
  else if AHunk.NewCount > 0 then
  begin
    Result := Diff.Old[AHunk.OldStart - 1] = Staged[AHunk.NewStart + AHunk.NewCount - 1];
  end
  else
  begin
    Result := Diff.Old[AHunk.OldStart - 1] = Diff.Old[AHunk.OldStart + AHunk.OldCount - 1];
  end;
end;

function TPlacement.CanSink(AIndex: Integer; const AHunk: TTextLineHunk): Boolean;
var
  mLast, mEnd: Integer;
begin
  mLast := Length(Diff.Old);
  if AIndex < High(Hunks) then
  begin
    mLast := Hunks[AIndex + 1].OldStart;
  end;
  mEnd := AHunk.OldStart + AHunk.OldCount;
  if mEnd >= mLast then
  begin
    Result := False;
  end
  else if AHunk.NewCount > 0 then
  begin
    Result := Diff.Old[mEnd] = Staged[AHunk.NewStart];
  end
  else
  begin
    Result := Diff.Old[mEnd] = Diff.Old[AHunk.OldStart];
  end;
end;

function TPlacement.Slid(AIndex, ALow, AHigh: Integer): TTextLineHunk;
var
  mMoved: TTextLineHunk;
begin
  Result := Hunks[AIndex];
  // Nur, was allein eingefügt oder allein gelöscht ist, hat zwischen gleichen Zeilen keine feste Stelle.
  if Taken[AIndex] or ((Result.OldCount > 0) and (Result.NewCount > 0)) then
  begin
    Exit;
  end;
  mMoved := Result;
  while (mMoved.OldStart > ALow) and (mMoved.OldStart + mMoved.OldCount > AHigh) and CanRise(AIndex, mMoved) do
  begin
    Dec(mMoved.OldStart);
    Dec(mMoved.NewStart);
  end;
  while (mMoved.OldStart < ALow) and CanSink(AIndex, mMoved) do
  begin
    Inc(mMoved.OldStart);
    Inc(mMoved.NewStart);
  end;
  if (mMoved.OldStart >= ALow) and (mMoved.OldStart + mMoved.OldCount <= AHigh) then
  begin
    Result := mMoved;
  end;
end;

function TPlacement.SpanOf(const AChange: TAtlasLineChange): TAtlasStagedSpan;
var
  mHunk: TTextLineHunk;
  mIndex, mLow, mHigh, mEnd, mStop: Integer;
  mFound: Boolean;
begin
  mLow := AChange.OldLine;
  mHigh := mLow + Length(AChange.OldLines);
  Result := Default(TAtlasStagedSpan);
  Result.Start := mLow;
  mStop := mHigh;
  mFound := False;
  mIndex := FirstBefore(mLow);
  // Hinter einem Unterschied, der erst nach dem Block endet, reicht keiner mehr an ihn heran.
  while (mIndex < Length(Hunks)) and
    ((mIndex = 0) or (Hunks[mIndex - 1].OldStart + Hunks[mIndex - 1].OldCount <= mHigh)) do
  begin
    mHunk := Slid(mIndex, mLow, mHigh);
    mEnd := mHunk.OldStart + mHunk.OldCount;
    if Touches(mLow, mHigh, mHunk.OldStart, mEnd) then
    begin
      if not mFound then
      begin
        Result.Start := mHunk.NewStart - Max(0, mHunk.OldStart - mLow);
      end;
      mFound := True;
      Result.Mixed := Result.Mixed or (mHunk.OldStart < mLow) or (mEnd > mHigh);
      mStop := mHunk.NewStart + mHunk.NewCount + Max(0, mHigh - mEnd);
    end
    else if mEnd <= mLow then
    begin
      // Was davor dazukam oder wegfiel, verschiebt den Block.
      Result.Start := mLow + mHunk.NewStart + mHunk.NewCount - mEnd;
      mStop := Result.Start + mHigh - mLow;
    end;
    Inc(mIndex);
  end;
  Result.Count := mStop - Result.Start;
  Result.Staged := not Result.Mixed and (Result.Count = AChange.Count) and
    SameRange(Staged, Result.Start, Diff.New, AChange.Line, AChange.Count);
end;

{ TAtlasStagedBlocks }

class function TAtlasStagedBlocks.Spans(const ADiff: TAtlasLineDiff;
  const AStaged: TArray<string>): TArray<TAtlasStagedSpan>;
var
  mComposition: TComposition;
  mPlacement: TPlacement;
  mIndex: Integer;
begin
  mComposition := Default(TComposition);
  mComposition.Diff := ADiff;
  mComposition.Staged := AStaged;
  if mComposition.TrySpans(Result) then
  begin
    Exit;
  end;
  mPlacement := Default(TPlacement);
  mPlacement.Diff := ADiff;
  mPlacement.Staged := AStaged;
  mPlacement.Prepare;
  for mIndex := 0 to High(ADiff.Changes) do
  begin
    Result[mIndex] := mPlacement.SpanOf(ADiff.Changes[mIndex]);
  end;
end;

class function TAtlasStagedBlocks.SpanToTake(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>;
  AChange: Integer): TAtlasStagedSpan;
var
  mBefore, mAfter: TArray<TAtlasStagedSpan>;
  mIndex: Integer;
begin
  mBefore := Spans(ADiff, AStaged);
  Result := mBefore[AChange];
  if Result.Staged or Result.Mixed then
  begin
    Exit;
  end;
  mAfter := Spans(ADiff, TTextLines.ReplaceRange(AStaged, Result.Start, Result.Count,
    Copy(ADiff.New, ADiff.Changes[AChange].Line, ADiff.Changes[AChange].Count)));
  for mIndex := 0 to High(mAfter) do
  begin
    Result.Mixed := Result.Mixed or
      (mAfter[mIndex].Staged <> (mBefore[mIndex].Staged or (mIndex = AChange)));
  end;
end;

end.
