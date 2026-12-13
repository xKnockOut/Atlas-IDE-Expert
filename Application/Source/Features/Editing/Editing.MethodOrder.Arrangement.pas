unit Editing.MethodOrder.Arrangement;

// Neuordnung der Rümpfe: jeder Platz bekommt den Rumpf, der dort stehen soll (Arrange, #660).

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TypeComments,
  Editing.MethodOrder.Types,
  Editing.MethodOrder.Blocks,
  Editing.MethodOrder.Headers;

/// <summary>Ordnet die verschiebbaren Rümpfe aus ABlocks nach AOptions; die Kommentare AHeaders gehen mit. Ein
/// Rumpf wandert nicht über eine Deklaration, die er braucht.</summary>
function ArrangeBlocks(const ALines: TArray<string>; const ABlocks: TBlocks; const AHeaders: THeaders;
  const AOptions: TMethodOrderOptions; const ALineBreak: string): TMethodOrderResult;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Atlas.Common.Semantics.ClassCompletion,
  Atlas.Common.Pascal.BodySpacing;

/// <summary>Neuer Text: jeder Platz ASlots[I] bekommt den Rumpf ATarget[I], die Kommentare der Typen stehen vor
/// ihrem ersten Rumpf.</summary>
function Rearranged(const ALines: TArray<string>; const ABlocks, ASlots, ATarget: TBlocks;
  const AHeaders: THeaders): TOrderText;
var
  mSkip: TArray<Boolean>;
  mLine, mSlot: Integer;
begin
  Result := Default(TOrderText);
  mSkip := SkipOf(AHeaders, Length(ALines));
  mLine := 0;
  mSlot := 0;
  while mLine < Length(ALines) do
  begin
    if (mSlot < Length(ASlots)) and (mLine = ASlots[mSlot].First) then
    begin
      Result.AddBlock(ALines, ATarget[mSlot]);
      mLine := ASlots[mSlot].Last + 1;
      Inc(mSlot);
    end
    else
    begin
      if not mSkip[mLine] then
      begin
        Result.Add(ALines[mLine], mLine);
      end;
      Inc(mLine);
    end;
  end;
  Result.Close;
  ApplyHeaders(Result, AHeaders, ABlocks);
end;

/// <summary>Verschobene Rümpfe in der neuen Reihenfolge, danach die stehen bleibenden aus ABlocks.</summary>
function ArrangeMoves(const ABlocks, ASlots, ATarget: TBlocks; const AText: TOrderText): TArray<TMethodMove>;
var
  mIndex, mFrom: Integer;
  mBlock: TBlock;
begin
  Result := nil;
  for mIndex := 0 to High(ATarget) do
  begin
    mFrom := IndexOfBlock(ASlots, ATarget[mIndex]);
    if mFrom <> mIndex then
    begin
      Result := Result + [MoveOf(ATarget[mIndex], mIndex - mFrom, AText.IndexOf(ATarget[mIndex].Header))];
    end;
  end;
  for mBlock in ABlocks do
  begin
    if mBlock.Fixed then
    begin
      Result := Result + [MoveOf(mBlock, 0, -1)];
    end;
  end;
end;

/// <summary>Verteilt die geordneten Rümpfe ASorted auf die Plätze ASlots: Jeder Platz bekommt den ersten noch
/// freien Rumpf, der dort schon alles sieht, was er braucht (Needs). Der Rumpf, der den Platz vorher hatte,
/// erfüllt das immer; ohne Needs entsteht genau ASorted.</summary>
function Placeable(const ASlots, ASorted: TBlocks): TBlocks;
var
  mTaken: TArray<Boolean>;
  mSlot, mIndex: Integer;
begin
  SetLength(Result, Length(ASlots));
  SetLength(mTaken, Length(ASorted));
  for mSlot := 0 to High(ASlots) do
  begin
    mIndex := 0;
    while mTaken[mIndex] or (ASorted[mIndex].Needs >= ASlots[mSlot].First) do
    begin
      Inc(mIndex);
    end;
    mTaken[mIndex] := True;
    Result[mSlot] := ASorted[mIndex];
  end;
end;

/// <summary>Bekommt jeder Platz aus ASlots den Rumpf, der schon dort steht?</summary>
function SameBlocks(const ASlots, ATarget: TBlocks): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ASlots) = Length(ATarget);
  mIndex := 0;
  while Result and (mIndex < Length(ASlots)) do
  begin
    Result := (ASlots[mIndex].First = ATarget[mIndex].First) and (ASlots[mIndex].Last = ATarget[mIndex].Last);
    Inc(mIndex);
  end;
end;

/// <summary>Ordnet die verschiebbaren Rümpfe aus ABlocks nach AOptions; die Kommentare AHeaders gehen mit. Ein
/// Rumpf wandert nicht über eine Deklaration, die er braucht.</summary>
function ArrangeBlocks(const ALines: TArray<string>; const ABlocks: TBlocks; const AHeaders: THeaders;
  const AOptions: TMethodOrderOptions; const ALineBreak: string): TMethodOrderResult;
var
  mSlots, mTarget: TBlocks;
  mText: TOrderText;
  mEdit: TTextEdit;
begin
  Result := Default(TMethodOrderResult);
  mSlots := MovableOf(ABlocks);
  mTarget := Placeable(mSlots, Sorted(mSlots, AOptions));
  // Bleibt jeder Rumpf an seinem Platz und kommt kein Kommentar dazu, entstünde derselbe Text: ohne Änderung
  // fertig. Review prüft je Typ; den Text der ganzen Datei je Typ neu aufzubauen wuchs quadratisch mit der Unit.
  if (AHeaders = nil) and SameBlocks(mSlots, mTarget) then
  begin
    Exit;
  end;
  // Jeder Platz bekommt den Rumpf, der in der Ordnung an seiner Stelle steht.
  mText := FinalText(ALines, Rearranged(ALines, ABlocks, mSlots, mTarget, AHeaders), ABlocks, AOptions);
  if TBodySpacing.LinesEdit(ALines, mText.Lines, ALineBreak, mEdit) then
  begin
    Result.Edits := [mEdit];
    Result.Moves := ArrangeMoves(ABlocks, mSlots, mTarget, mText);
  end;
end;

end.
