/// <summary>Liest Pascal-Text mit ungelösten Merge-Konflikten so, dass der Parser die eigene Fassung sieht.</summary>
/// <remarks>
/// Pascal-Text mit ungelösten Merge-Konflikten (#1892): Der Parser liest je Block die eigene Fassung, Marken, Basis und
/// andere Fassung sind für ihn Leerzeichen. Gliederung, Hover und Vervollständigung gehen so weiter, und Positionen
/// stimmen mit dem Text im Editor überein. Je Block entsteht eine Meldung (TSyntaxDiagnostic.Conflict) statt der
/// Folgefehler an den Marken.</remarks>
unit Atlas.Common.Pascal.ConflictSyntax;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Text für den Parser samt den Konflikten darin.</summary>
  TConflictSyntax = record
    /// <summary>Eigene Fassung in der Länge des gelesenen Texts; ohne Konflikt der Text selbst.</summary>
    Text: string;
    /// <summary>Bereiche der Blöcke in Dateireihenfolge: Syntaxfehler dort sind Folgefehler.</summary>
    Ranges: TArray<TTextRange>;
    /// <summary>Je Block eine Meldung über den ganzen Bereich.</summary>
    Diagnostics: TArray<TSyntaxDiagnostic>;
    /// <summary>Liest AText.</summary>
    class function Read(const AText: string): TConflictSyntax; static;
  end;

implementation

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Documents.ConflictRanges;

/// <summary>Meldung über den Block ABlock im Bereich ARange.</summary>
function DiagnosticOf(const ABlock: TConflictBlock; const ARange: TTextRange): TSyntaxDiagnostic;
begin
  Result := Default(TSyntaxDiagnostic);
  Result.Message := TConflictRanges.Describe(ABlock);
  Result.StartPos := ARange.StartPos;
  Result.EndPos := ARange.EndPos;
  Result.TreeIntact := True;
  Result.Conflict := True;
end;

{ TConflictSyntax }

class function TConflictSyntax.Read(const AText: string): TConflictSyntax;
var
  mBlocks: TArray<TConflictBlock>;
  mIndex: Integer;
begin
  Result := Default(TConflictSyntax);
  Result.Text := TConflictMarkers.OwnVersion(AText, mBlocks);
  SetLength(Result.Ranges, Length(mBlocks));
  SetLength(Result.Diagnostics, Length(mBlocks));
  for mIndex := 0 to High(mBlocks) do
  begin
    Result.Ranges[mIndex] := TConflictRanges.RangeOf(mBlocks[mIndex]);
    Result.Diagnostics[mIndex] := DiagnosticOf(mBlocks[mIndex], Result.Ranges[mIndex]);
  end;
end;

end.
