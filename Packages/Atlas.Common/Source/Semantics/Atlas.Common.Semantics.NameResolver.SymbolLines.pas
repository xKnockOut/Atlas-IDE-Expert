/// <summary>Symbole einer Unit nach der Zeile ihres Namens.</summary>
/// <remarks>
/// Zur Frage „Welche Deklaration steht hier?“, die Export und Referenzsuche je Bezeichner einer Datei stellen (#4336).
/// Ohne das Verzeichnis ging sie jedes Mal durch alle Symbole, und die Dauer wuchs mit dem Quadrat der Unit-Größe.
/// TResolverPlace hält es neben dem gepinnten Baum.</remarks>
unit Atlas.Common.Semantics.NameResolver.SymbolLines;

interface

uses
  Atlas.Common.Index.Contract;

type
  /// <summary>Verzeichnis Zeile → Positionen in TUnitIndex.Symbols; nach Build unverändert.</summary>
  TSymbolLines = record
  private
    /// <summary>Je Zeile der erste Eintrag in FSymbols; -1 ohne.</summary>
    FFirst: TArray<Integer>;
    /// <summary>Je Eintrag die Position in den Symbolen.</summary>
    FSymbols: TArray<Integer>;
    /// <summary>Je Eintrag der nächste derselben Zeile; -1 am Ende.</summary>
    FNext: TArray<Integer>;
    FBuilt: Boolean;
  public
    /// <summary>Verzeichnis der Symbole von AUnit.</summary>
    class function Build(const AUnit: TUnitIndex): TSymbolLines; static;
    /// <summary>Wie Build(AUnit).OnLine(ALine), ohne ein Verzeichnis anzulegen: für einzelne Fragen.</summary>
    class function Scan(const AUnit: TUnitIndex; ALine: Integer): TArray<Integer>; static;
    /// <summary>Positionen der Symbole, deren Name die Zeile ALine berührt, aufsteigend.</summary>
    function OnLine(ALine: Integer): TArray<Integer>;
    /// <summary>Stammt das Verzeichnis aus Build?</summary>
    property Built: Boolean read FBuilt;
  end;

implementation

class function TSymbolLines.Build(const AUnit: TUnitIndex): TSymbolLines;
var
  mIndex, mLine, mLines, mCount: Integer;
begin
  mLines := 0;
  mCount := 0;
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    mLine := AUnit.Symbols[mIndex].SelectionRange.EndPos.Line;
    if mLine >= mLines then
    begin
      mLines := mLine + 1;
    end;
    Inc(mCount, mLine - AUnit.Symbols[mIndex].SelectionRange.StartPos.Line + 1);
  end;
  Result := Default(TSymbolLines);
  Result.FBuilt := True;
  SetLength(Result.FFirst, mLines);
  for mLine := 0 to mLines - 1 do
  begin
    Result.FFirst[mLine] := -1;
  end;
  SetLength(Result.FSymbols, mCount);
  SetLength(Result.FNext, mCount);
  // Rückwärts und jeweils vorn einhängen: So steht je Zeile das erste Symbol vorn.
  mCount := 0;
  for mIndex := High(AUnit.Symbols) downto 0 do
  begin
    for mLine := AUnit.Symbols[mIndex].SelectionRange.StartPos.Line to
      AUnit.Symbols[mIndex].SelectionRange.EndPos.Line do
    begin
      Result.FSymbols[mCount] := mIndex;
      Result.FNext[mCount] := Result.FFirst[mLine];
      Result.FFirst[mLine] := mCount;
      Inc(mCount);
    end;
  end;
end;

class function TSymbolLines.Scan(const AUnit: TUnitIndex; ALine: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AUnit.Symbols) do
  begin
    if (AUnit.Symbols[mIndex].SelectionRange.StartPos.Line <= ALine) and
      (ALine <= AUnit.Symbols[mIndex].SelectionRange.EndPos.Line) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TSymbolLines.OnLine(ALine: Integer): TArray<Integer>;
var
  mEntry: Integer;
begin
  Result := nil;
  if (ALine < 0) or (ALine > High(FFirst)) then
  begin
    Exit;
  end;
  mEntry := FFirst[ALine];
  while mEntry >= 0 do
  begin
    Result := Result + [FSymbols[mEntry]];
    mEntry := FNext[mEntry];
  end;
end;

end.
