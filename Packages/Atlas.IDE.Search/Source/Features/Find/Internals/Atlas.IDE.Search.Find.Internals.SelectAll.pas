/// <summary>Alle Treffer markieren: Treffer der Suche als Mehrfachmarken mit Markierung.</summary>
/// <remarks>
/// Alle Treffer markieren (#2284): Treffer der Suche im Bereich werden Mehrfachmarken mit Markierung. Hauptmarke ist
/// der Treffer an oder nach der Stelle AFrom (dem Cursor, also meist der eben angesprungene Treffer), ohne einen
/// solchen der erste; die übrigen folgen in Textreihenfolge. Treffer reichen nie über das Zeilenende hinaus.</remarks>
unit Atlas.IDE.Search.Find.Internals.SelectAll;

interface

uses
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasSearchSelectAll = class
  public
    /// <summary>Marken für AHits; NoHits ohne Treffer, TooMany bei mehr als AMax Treffern (dann ASpans leer).
    /// </summary>
    class function Spans(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos; AMax: Integer;
      out ASpans: TArray<TAtlasCaretSpan>): TAtlasSelectAllCheck; static;
    /// <summary>Index des Treffers an oder nach AFrom; ohne einen solchen 0.</summary>
    class function MainIndex(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos): Integer; static;
  end;

implementation

/// <summary>Marke am Ende von AHit, markiert vom Anfang bis dorthin.</summary>
function SpanOf(const AHit: TAtlasSearchHit): TAtlasCaretSpan;
begin
  Result.AnchorLine := AHit.Line;
  Result.AnchorCharacter := AHit.Character;
  Result.Line := AHit.Line;
  Result.Character := AHit.Character + AHit.Length;
end;

{ TAtlasSearchSelectAll }

class function TAtlasSearchSelectAll.MainIndex(const AHits: TArray<TAtlasSearchHit>;
  const AFrom: TAtlasSearchPos): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AHits) do
  begin
    if TAtlasSearchPos.Compare(AHits[mIndex].StartPos, AFrom) >= 0 then
    begin
      Exit(mIndex);
    end;
  end;
  Result := 0;
end;

class function TAtlasSearchSelectAll.Spans(const AHits: TArray<TAtlasSearchHit>; const AFrom: TAtlasSearchPos;
  AMax: Integer; out ASpans: TArray<TAtlasCaretSpan>): TAtlasSelectAllCheck;
var
  mMain, mIndex, mNext: Integer;
begin
  ASpans := nil;
  if Length(AHits) = 0 then
  begin
    Exit(TAtlasSelectAllCheck.NoHits);
  end;
  if Length(AHits) > AMax then
  begin
    Exit(TAtlasSelectAllCheck.TooMany);
  end;
  mMain := MainIndex(AHits, AFrom);
  SetLength(ASpans, Length(AHits));
  ASpans[0] := SpanOf(AHits[mMain]);
  mNext := 1;
  for mIndex := 0 to High(AHits) do
  begin
    if mIndex <> mMain then
    begin
      ASpans[mNext] := SpanOf(AHits[mIndex]);
      Inc(mNext);
    end;
  end;
  Result := TAtlasSelectAllCheck.Ready;
end;

end.
