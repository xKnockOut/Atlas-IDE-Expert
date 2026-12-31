/// <summary>Einfügemarken als Bereiche des Texts (für das Umschließen, #672) und zurück.</summary>
unit Atlas.IDE.Editor.MultiCursor.Internals.CaretRanges;

interface

uses
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasCaretRanges = record
  public
    /// <summary>Bereiche der Marken (Anfang vor Ende).</summary>
    class function RangesOf(const ACarets: TAtlasCarets): TArray<TLspRange>; static;
    /// <summary>Marken aus Bereichen (Anker am Anfang, Cursor am Ende).</summary>
    class function CaretsOf(const ARanges: TArray<TLspRange>): TAtlasCarets; static;
  end;

implementation

{ TAtlasCaretRanges }

class function TAtlasCaretRanges.RangesOf(const ACarets: TAtlasCarets): TArray<TLspRange>;
var
  mIndex, mStartLine, mStartCharacter, mEndLine, mEndCharacter: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ACarets));
  for mIndex := 0 to High(ACarets) do
  begin
    ACarets[mIndex].Bounds(mStartLine, mStartCharacter, mEndLine, mEndCharacter);
    Result[mIndex] := TLspRange.Create(mStartLine, mStartCharacter, mEndLine, mEndCharacter);
  end;
end;

class function TAtlasCaretRanges.CaretsOf(const ARanges: TArray<TLspRange>): TAtlasCarets;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARanges));
  for mIndex := 0 to High(ARanges) do
  begin
    Result[mIndex] := TAtlasCaret.Range(ARanges[mIndex].StartPos.Line, ARanges[mIndex].StartPos.Character,
      ARanges[mIndex].EndPos.Line, ARanges[mIndex].EndPos.Character);
  end;
end;

end.
