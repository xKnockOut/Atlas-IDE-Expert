/// <summary>Gemeinsame Hilfen für Korrekturen, die ganze Zeilen verschieben oder umschließen.</summary>
/// <remarks>
/// Gemeinsame Hilfen für Korrekturen, die ganze Zeilen verschieben oder umschließen, aus mehreren Regelfamilien
/// (Besitz, Datenmengen, Ausnahmen; #3986).
/// </remarks>
unit Rules.Internals.Builtin.Fixes.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

/// <summary>Steht ANode allein auf seinen Zeilen aus ALines: davor nur Einrückung, danach höchstens ";", und
/// danach folgt noch eine Zeile?</summary>
function StatementOnOwnLines(const ALines: TArray<string>; ANode: TSyntaxNode): Boolean;

implementation

uses
  System.SysUtils;

function StatementOnOwnLines(const ALines: TArray<string>; ANode: TSyntaxNode): Boolean;
var
  mRest: string;
begin
  mRest := Trim(Copy(ALines[ANode.EndPos.Line], ANode.EndPos.Character + 1, MaxInt));
  Result := (Trim(Copy(ALines[ANode.StartPos.Line], 1, ANode.StartPos.Character)) = '') and
    ((mRest = '') or (mRest = ';')) and (ANode.EndPos.Line < High(ALines));
end;

end.
