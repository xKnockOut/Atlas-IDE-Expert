/// <summary>Gemeinsame Teile der Stilregeln.</summary>
/// <remarks>
/// Texte der Stilregeln in beiden Sprachen (angemeldet in Rules.Internals.Builtin.Style) und Fragen zu Stellen im Baum:
/// Liegt eine Stelle in Anweisungen, welches Token steht dort (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Style.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TStyleText = (BoolCompareTitle, AssignedFreeTitle, ToFreeAndNil, RemoveCheck, AssignedFree, RaiseFinallyTitle,
    RaiseFinally, ParensTitle, Parens, RemoveParens, BeginEndTitle, BeginEnd, RemoveBeginEnd, WithHides, IfBoolTitle,
    IfBool, CaseCompareTitle, CaseCompare, MagicTitle, IntroduceConstant, Magic, BoolCompare, ReplaceWith,
    WithTitle);

const
  cTexts: array[TStyleText] of TAtlasText = (
    (De: 'Vergleich mit True oder False'; En: 'Comparison with True or False'),
    (De: 'Assigned-Prüfung vor Free ist überflüssig'; En: 'Assigned check before Free is superfluous'),
    (De: 'Durch FreeAndNil ersetzen'; En: 'Replace with FreeAndNil'),
    (De: 'Prüfung entfernen'; En: 'Remove check'),
    (De: 'Free prüft selbst auf nil; Assigned davor ist überflüssig';
     En: 'Free checks for nil itself; Assigned before it is superfluous'),
    (De: 'raise in einem finally-Block'; En: 'raise in a finally block'),
    (De: 'raise im finally-Block überdeckt eine laufende Ausnahme';
     En: 'raise in the finally block hides a running exception'),
    (De: 'Überflüssige Klammern'; En: 'Superfluous parentheses'),
    (De: 'Die Klammern um den ganzen Ausdruck sind überflüssig';
     En: 'The parentheses around the whole expression are superfluous'),
    (De: 'Klammern entfernen'; En: 'Remove parentheses'),
    (De: 'begin/end um eine einzelne Anweisung'; En: 'begin/end around a single statement'),
    (De: 'begin/end um eine einzelne Anweisung ist überflüssig';
     En: 'begin/end around a single statement is superfluous'),
    (De: 'begin/end entfernen'; En: 'Remove begin/end'),
    (De: 'with verdeckt, zu welchem Objekt ein Bezeichner gehört; besser den Ausdruck ausschreiben';
     En: 'with hides which object an identifier belongs to; better write out the expression'),
    (De: 'if, das nur True oder False zuweist'; En: 'if that only assigns True or False'),
    (De: 'Das if weist nur True oder False zu.'; En: 'The if only assigns True or False.'),
    (De: 'Vergleich über UpperCase oder LowerCase'; En: 'Comparison via UpperCase or LowerCase'),
    (De: 'Vergleich über %s; %s vergleicht ohne Zwischenstrings.';
     En: 'Comparison via %s; %s compares without intermediate strings.'),
    (De: 'Zahl ohne Namen im Code'; En: 'Number without name in the code'),
    (De: 'Konstante einführen'; En: 'Introduce constant'),
    (De: 'Zahl %s ohne Namen; als Konstante wird klar, was sie bedeutet.';
     En: 'Number %s without name; as a constant it becomes clear what it means.'),
    (De: 'Vergleich mit %s ist überflüssig'; En: 'Comparison with %s is superfluous'),
    (De: 'Durch %s ersetzen'; En: 'Replace with %s'),
    (De: 'with-Anweisung'; En: 'with statement'));

{$SCOPEDENUMS OFF}

/// <summary>Liegt APosition in einem begin … end?</summary>
function InStatements(ANode: TSyntaxNode; const APosition: TTextPosition): Boolean;

/// <summary>Index des Tokens, das genau an APosition beginnt; -1 ohne.</summary>
function TokenIndexAt(const ATokens: TTokens; const APosition: TTextPosition): Integer;

implementation

function Before(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or ((A.Line = B.Line) and (A.Character <= B.Character));
end;

/// <summary>Liegt APosition in einem begin … end?</summary>
function InStatements(ANode: TSyntaxNode; const APosition: TTextPosition): Boolean;
var
  mRoot: TSyntaxNode;
  mPosition: TTextPosition;
begin
  mRoot := ANode;
  mPosition := APosition;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Der Weg zur Position kann durch lange Ausdrucksketten führen.
  Result := ANode.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      if AVisited = mRoot then
      begin
        Exit(TSyntaxSearchStep.Descend);
      end;
      if not (Before(AVisited.StartPos, mPosition) and Before(mPosition, AVisited.EndPos)) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if AVisited.Kind = TSyntaxKind.Block then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end) <> nil;
end;

function TokenIndexAt(const ATokens: TTokens; const APosition: TTextPosition): Integer;
begin
  for Result := 0 to High(ATokens) do
  begin
    if (ATokens[Result].StartPos.Line = APosition.Line) and
      (ATokens[Result].StartPos.Character = APosition.Character) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Style.Shared', cTexts);

end.
