unit Editing.MethodOrder.Placement;

// Neue Rümpfe an ihre Stelle setzen (PlaceNew, #660).

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TypeComments,
  Editing.MethodOrder.Types,
  Editing.MethodOrder.Blocks,
  Editing.MethodOrder.Headers;

type
  /// <summary>Ziel eines neuen Rumpfs.</summary>
  TAnchor = record
    /// <summary>Index in den vorhandenen Rümpfen; -1 = bleibt, wo er ist.</summary>
    Block: Integer;
    After: Boolean;
  end;

  /// <summary>Setzt neue Rümpfe an ihre Stelle (PlaceNew).</summary>
  TNewPlacement = record
    Lines: TArray<string>;
    Placement: TMethodOrderOptions;
    /// <summary>Vorhandene und neue verschiebbare Rümpfe; News nach Ordnung.</summary>
    Existing, News: TBlocks;
    /// <summary>Alle verschiebbaren Rümpfe nach Zeilen.</summary>
    Movable: TBlocks;
    /// <summary>Ziel und ob verschoben, je neuem Rumpf.</summary>
    Anchors: TArray<TAnchor>;
    Moved: TArray<Boolean>;
    /// <summary>Teilt die verschiebbaren Rümpfe in vorhandene und gegenüber ABefore neue.</summary>
    procedure Split(const ABlocks: TBlocks; const ABefore: string);
    /// <summary>Neu: Kopfzeile kam in AKnown nicht vor, endet mit end und umschließt keinen bekannten Kopf.</summary>
    function IsFresh(const ABlock: TBlock; AKnown: TDictionary<string, Boolean>): Boolean;
    /// <summary>Spätester vorhandener Rumpf vor ANew desselben (ASameType) bzw. eines früheren Typs; -1 ohne.
    /// </summary>
    function LatestBefore(const ANew: TBlock; ASameType: Boolean): Integer;
    /// <summary>Frühester vorhandener Rumpf hinter ANew desselben (ASameType) bzw. eines späteren Typs; -1 ohne.
    /// </summary>
    function EarliestAfter(const ANew: TBlock; ASameType: Boolean): Integer;
    /// <summary>Ziel für ANew: hinter den nächstliegenden davor desselben Typs, sonst vor den nächsten danach; bei
    /// einem Typ ohne Rümpfe hinter den letzten eines früheren, sonst vor den ersten eines späteren Typs.</summary>
    function AnchorFor(const ANew: TBlock): TAnchor;
    /// <summary>Ordnet die neuen Rümpfe und bestimmt ihre Ziele.</summary>
    procedure Anchor;
    /// <summary>Neue Rümpfe ab AIndex mit demselben Ziel wie der an AIndex.</summary>
    function GroupOf(AIndex: Integer): TBlocks;
    /// <summary>Steht die Gruppe des neuen Rumpfs AIndex schon direkt am Ziel?</summary>
    function InPlace(AIndex: Integer; const AGroup: TBlocks): Boolean;
    /// <summary>Gruppen je Ziel; eine Gruppe, die schon direkt am Ziel steht, bleibt.</summary>
    procedure KeepGroupsInPlace;
    /// <summary>Neuer Text: verschobene Rümpfe samt folgender Leerzeilen heraus, am Ziel mit Leerzeile hinein;
    /// die Kommentare AHeaders der Typen in ABlocks vor ihren ersten Rumpf.</summary>
    function NewText(const AHeaders: THeaders; const ABlocks: TBlocks): TOrderText;
    /// <summary>Verschobene neue Rümpfe mit Ziel ABlock davor bzw. dahinter (AAfter).</summary>
    function AnchoredAt(const ABlock: TBlock; AAfter: Boolean): TBlocks;
    /// <summary>Reihenfolge danach: die übrigen Rümpfe, die verschobenen an ihrem Ziel.</summary>
    function FinalOrder: TBlocks;
    /// <summary>Verschiebungen der neuen Rümpfe im Text ANewLines.</summary>
    function Moves(const ANewLines: TArray<string>): TArray<TMethodMove>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Atlas.Common.Semantics.ClassCompletion,
  Atlas.Common.Pascal.BodySpacing;


function SameAnchor(const A, B: TAnchor): Boolean;
begin
  Result := (A.Block = B.Block) and (A.After = B.After);
end;

{ TNewPlacement }

procedure TNewPlacement.Split(const ABlocks: TBlocks; const ABefore: string);
var
  mKnown: TDictionary<string, Boolean>;
  mLine: string;
  mBlock: TBlock;
begin
  Existing := nil;
  News := nil;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mLine in TTextLines.SplitLines(ABefore) do
    begin
      mKnown.AddOrSetValue(Trim(mLine), True);
    end;
    for mBlock in MovableOf(ABlocks) do
    begin
      if IsFresh(mBlock, mKnown) then
      begin
        News := News + [mBlock];
        News[High(News)].New := True;
      end
      else
      begin
        Existing := Existing + [mBlock];
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

function TNewPlacement.IsFresh(const ABlock: TBlock; AKnown: TDictionary<string, Boolean>): Boolean;
var
  mLine: Integer;
begin
  Result := not AKnown.ContainsKey(Trim(Lines[ABlock.Header])) and StartsText('end', Trim(Lines[ABlock.Last]));
  for mLine := ABlock.Header + 1 to ABlock.Last do
  begin
    if Result and IsRoutineHeader(Lines[mLine]) and AKnown.ContainsKey(Trim(Lines[mLine])) then
    begin
      Result := False;
    end;
  end;
end;

function TNewPlacement.LatestBefore(const ANew: TBlock; ASameType: Boolean): Integer;
var
  mCandidate: Integer;
  mFits: Boolean;
begin
  Result := -1;
  for mCandidate := 0 to High(Existing) do
  begin
    if ASameType then
    begin
      mFits := (Existing[mCandidate].TypeOrder = ANew.TypeOrder) and Before(Existing[mCandidate], ANew, Placement);
    end
    else
    begin
      mFits := Existing[mCandidate].TypeOrder < ANew.TypeOrder;
    end;
    if mFits and ((Result < 0) or Before(Existing[Result], Existing[mCandidate], Placement)) then
    begin
      Result := mCandidate;
    end;
  end;
end;

function TNewPlacement.EarliestAfter(const ANew: TBlock; ASameType: Boolean): Integer;
var
  mCandidate: Integer;
  mFits: Boolean;
begin
  Result := -1;
  for mCandidate := 0 to High(Existing) do
  begin
    if ASameType then
    begin
      mFits := (Existing[mCandidate].TypeOrder = ANew.TypeOrder) and Before(ANew, Existing[mCandidate], Placement);
    end
    else
    begin
      mFits := Existing[mCandidate].TypeOrder > ANew.TypeOrder;
    end;
    if mFits and ((Result < 0) or Before(Existing[mCandidate], Existing[Result], Placement)) then
    begin
      Result := mCandidate;
    end;
  end;
end;

function TNewPlacement.AnchorFor(const ANew: TBlock): TAnchor;
begin
  Result.After := True;
  Result.Block := LatestBefore(ANew, True);
  if Result.Block >= 0 then
  begin
    Exit;
  end;
  Result.After := False;
  Result.Block := EarliestAfter(ANew, True);
  if Result.Block >= 0 then
  begin
    Exit;
  end;
  Result.After := True;
  Result.Block := LatestBefore(ANew, False);
  if Result.Block >= 0 then
  begin
    Exit;
  end;
  Result.After := False;
  Result.Block := EarliestAfter(ANew, False);
end;

procedure TNewPlacement.Anchor;
var
  mIndex: Integer;
begin
  News := Sorted(News, Placement);
  SetLength(Anchors, Length(News));
  for mIndex := 0 to High(News) do
  begin
    Anchors[mIndex] := AnchorFor(News[mIndex]);
  end;
  Movable := ByLine(Existing + News);
  SetLength(Moved, Length(News));
end;

function TNewPlacement.GroupOf(AIndex: Integer): TBlocks;
var
  mMember: Integer;
begin
  Result := nil;
  for mMember := AIndex to High(News) do
  begin
    if SameAnchor(Anchors[mMember], Anchors[AIndex]) then
    begin
      Result := Result + [News[mMember]];
    end;
  end;
end;

function TNewPlacement.InPlace(AIndex: Integer; const AGroup: TBlocks): Boolean;
var
  mPosition, mMember, mCandidate: Integer;
begin
  mPosition := IndexOfBlock(Movable, Existing[Anchors[AIndex].Block]);
  for mMember := 0 to High(AGroup) do
  begin
    if Anchors[AIndex].After then
    begin
      mCandidate := mPosition + 1 + mMember;
    end
    else
    begin
      mCandidate := mPosition - Length(AGroup) + mMember;
    end;
    if (mCandidate < 0) or (mCandidate > High(Movable)) or (Movable[mCandidate].Header <> AGroup[mMember].Header) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure TNewPlacement.KeepGroupsInPlace;
var
  mIndex, mMember: Integer;
  mInPlace: Boolean;
  mAnchor: TAnchor;
begin
  for mIndex := 0 to High(News) do
  begin
    if (Anchors[mIndex].Block < 0) or Moved[mIndex] then
    begin
      Continue;
    end;
    mInPlace := InPlace(mIndex, GroupOf(mIndex));
    mAnchor := Anchors[mIndex];
    for mMember := mIndex to High(News) do
    begin
      if not SameAnchor(Anchors[mMember], mAnchor) then
      begin
        Continue;
      end;
      Moved[mMember] := not mInPlace;
      if mInPlace then
      begin
        Anchors[mMember].Block := -1;
      end;
    end;
  end;
end;

/// <summary>Markiert die Zeilen von ABlock und die Leerzeilen dahinter als entfernt.</summary>
procedure MarkRemoved(const ALines: TArray<string>; const ABlock: TBlock; var ARemoved: TArray<Boolean>);
var
  mLine: Integer;
begin
  for mLine := ABlock.First to ABlock.Last do
  begin
    ARemoved[mLine] := True;
  end;
  mLine := ABlock.Last + 1;
  while (mLine < High(ALines)) and (Trim(ALines[mLine]) = '') do
  begin
    ARemoved[mLine] := True;
    Inc(mLine);
  end;
end;

function TNewPlacement.NewText(const AHeaders: THeaders; const ABlocks: TBlocks): TOrderText;
var
  mRemoved: TArray<Boolean>;
  mInsertBefore, mInsertAfter: TArray<TBlocks>;
  mIndex, mLine: Integer;
  mBlock: TBlock;
begin
  mRemoved := SkipOf(AHeaders, Length(Lines));
  SetLength(mInsertBefore, Length(Lines));
  SetLength(mInsertAfter, Length(Lines));
  for mIndex := 0 to High(News) do
  begin
    if Moved[mIndex] then
    begin
      MarkRemoved(Lines, News[mIndex], mRemoved);
      mBlock := Existing[Anchors[mIndex].Block];
      if Anchors[mIndex].After then
      begin
        mInsertAfter[mBlock.Last] := mInsertAfter[mBlock.Last] + [News[mIndex]];
      end
      else
      begin
        mInsertBefore[mBlock.First] := mInsertBefore[mBlock.First] + [News[mIndex]];
      end;
    end;
  end;
  Result := Default(TOrderText);
  for mLine := 0 to High(Lines) do
  begin
    for mBlock in mInsertBefore[mLine] do
    begin
      Result.AddBlock(Lines, mBlock);
      Result.Add('', -1);
    end;
    if not mRemoved[mLine] then
    begin
      Result.Add(Lines[mLine], mLine);
    end;
    for mBlock in mInsertAfter[mLine] do
    begin
      Result.Add('', -1);
      Result.AddBlock(Lines, mBlock);
    end;
  end;
  Result.Close;
  ApplyHeaders(Result, AHeaders, ABlocks);
end;

function TNewPlacement.AnchoredAt(const ABlock: TBlock; AAfter: Boolean): TBlocks;
var
  mMember: Integer;
begin
  Result := nil;
  for mMember := 0 to High(News) do
  begin
    if Moved[mMember] and (Anchors[mMember].After = AAfter) and
      (Existing[Anchors[mMember].Block].Header = ABlock.Header) then
    begin
      Result := Result + [News[mMember]];
    end;
  end;
end;

function TNewPlacement.FinalOrder: TBlocks;
var
  mBlock: TBlock;
  mIndex: Integer;
begin
  Result := nil;
  for mBlock in Movable do
  begin
    mIndex := IndexOfBlock(News, mBlock);
    if (mIndex < 0) or not Moved[mIndex] then
    begin
      Result := Result + AnchoredAt(mBlock, False) + [mBlock] + AnchoredAt(mBlock, True);
    end;
  end;
end;

function TNewPlacement.Moves(const ANewLines: TArray<string>): TArray<TMethodMove>;
var
  mFinal: TBlocks;
  mIndex, mLine: Integer;
begin
  Result := nil;
  mFinal := FinalOrder;
  for mIndex := 0 to High(mFinal) do
  begin
    if not mFinal[mIndex].New or not Moved[IndexOfBlock(News, mFinal[mIndex])] then
    begin
      Continue;
    end;
    // Der Kopf eines neuen Rumpfs kam vorher nicht vor: seine erste Fundstelle ist die neue Zeile.
    mLine := 0;
    while (mLine < High(ANewLines)) and (ANewLines[mLine] <> Lines[mFinal[mIndex].Header]) do
    begin
      Inc(mLine);
    end;
    Result := Result + [MoveOf(mFinal[mIndex], mIndex - IndexOfBlock(Movable, mFinal[mIndex]), mLine)];
  end;
end;

end.
