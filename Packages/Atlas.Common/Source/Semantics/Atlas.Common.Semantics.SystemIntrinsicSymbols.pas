/// <summary>Verbindet die Bezeichner der Unit System ohne Quelltext mit Syntaxbaum und Index.</summary>
/// <remarks>
/// Die Liste selbst steht in Atlas.Common.Pascal.SystemIntrinsics (#880). Hier steht, was Hover, Parameter-Hinweis
/// und Namensauflösung daraus machen: der Bezeichner an einer Stelle und die Symbolart im Index.</remarks>
unit Atlas.Common.Semantics.SystemIntrinsicSymbols;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SystemIntrinsics,
  Atlas.Common.Index.Contract;

type
  TSystemIntrinsicSymbols = class
  public
    /// <summary>Symbolart von AIntrinsic im Index; ein eingebauter Typ zählt als RecordType.</summary>
    class function KindOf(const AIntrinsic: TSystemIntrinsic): TIndexSymbolKind; static;
    /// <summary>Bezeichner an APosition (im Namen oder direkt dahinter), der ein Eintrag der Liste sein
    /// kann: nicht hinter einem Punkt (Liste.Length ist ein Mitglied) und nicht mit &amp;-Escape.</summary>
    class function NameAt(ATree: TSyntaxTree; const APosition: TTextPosition; out AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor;

/// <summary>AToken liegt in einer Zeile und deckt APosition ab.</summary>
function TokenCovers(const AToken: TPascalToken; const APosition: TTextPosition): Boolean;
begin
  Result := (AToken.StartPos.Line = APosition.Line) and (AToken.StartPos.Character <= APosition.Character) and
    (AToken.EndPos.Line = APosition.Line) and (AToken.EndPos.Character >= APosition.Character);
end;

{ TSystemIntrinsicSymbols }

class function TSystemIntrinsicSymbols.KindOf(const AIntrinsic: TSystemIntrinsic): TIndexSymbolKind;
const
  cKinds: array[TSystemIntrinsicKind] of TIndexSymbolKind = (TIndexSymbolKind.Routine, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.Constant);
begin
  Result := cKinds[AIntrinsic.Kind];
end;

class function TSystemIntrinsicSymbols.NameAt(ATree: TSyntaxTree; const APosition: TTextPosition;
  out AName: string): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  AName := '';
  Result := False;
  if ATree = nil then
  begin
    Exit;
  end;
  mTokens := ATree.Tokens;
  for mIndex := 0 to High(mTokens) do
  begin
    if not TokenCovers(mTokens[mIndex], APosition) or (mTokens[mIndex].Kind <> TPascalTokenKind.Identifier) or
      mTokens[mIndex].Text.StartsWith('&') then
    begin
      Continue;
    end;
    if AfterDot(mTokens, mIndex) then
    begin
      Exit;
    end;
    if TSystemIntrinsics.IsKnown(mTokens[mIndex].Text) then
    begin
      AName := mTokens[mIndex].Text;
      Exit(True);
    end;
  end;
end;

end.
