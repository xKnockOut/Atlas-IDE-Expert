/// <summary>Testwerte zu einer überlebenden Mutante: welche Eingaben Original und Mutante verschieden entscheiden
/// lassen.</summary>
/// <remarks>
/// Testwerte zu einer überlebenden Mutante (#2406): Welche Eingaben lassen Original und Mutante verschieden
/// entscheiden? Der Mutationslauf (#1460) kennt von einer Mutante Operator, Zeile, Original und Ersatz; hier wird
/// daraus mit dem Syntaxbaum der Unit ein Fall im Format der Grenzfälle (#2173, Editing.Internals.BoundaryCases), den
/// atlas.server.boundaryTests als [TestCase] in die Testunit schreibt. Statisch und ohne Namensauflösung; nie ein
/// geratener Wert: Was sich nicht bestimmen lässt, bleibt ein Gerüst mit Hinweis.
///
/// Je Operator (Kennung wie im Mutationslauf):
///   boundary    &lt; &lt;-&gt; &lt;=, &gt; &lt;-&gt; &gt;=: der Grenzwert, bei Parameter gegen Konstante der Grenzfall
///   „auf der Grenze“,
///               bei Parameter gegen Parameter beide gleich (nur ganze Zahlen, Gleitkomma, Text);
///   equality    = &lt;-&gt; &lt;&gt;: ein Treffer und ein Nicht-Treffer (Fälle der Bedingung, bei zwei Parametern
///   gleich und
///               verschieden);
///   logical     and &lt;-&gt; or: genau eine Seite gilt (beide Richtungen), wenn sich jede Seite ansteuern lässt
///               (Boolean-Parameter, not davor, Parameter gegen ganze Zahl bzw. Text mit =, &lt;&gt;, &lt;, &lt;=,
///               &gt;, &gt;=);
///   not         not entfernen: die Bedingung gilt und gilt nicht;
///   arithmetic  + &lt;-&gt; -: ein Operand ungleich 0 (rechts ein Parameter auf 1 bzw. links ein Parameter auf 2);
///   increment   x + 1 bzw. x - 1 wird x: der Parameter links auf 2;
///   boolean, number, statement, exit: kein Wert bestimmbar, nur ein neutraler Fall mit Hinweis, was zu prüfen
///               wäre (bei Routinen ohne Parameter nur der Hinweis).
/// Werte stehen in der Schreibweise von DUnitX-[TestCase] (Strings ohne Hochkommas).</remarks>
unit Editing.Internals.MutantCases;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.BoundaryCases;

type
{$SCOPEDENUMS ON}
  /// <summary>Was die Suche ergeben hat: NotFound (keine solche Mutante), Exact (Werte, bei denen Original und
  /// Mutante verschieden entscheiden), Scaffold (kein Wert bestimmbar; höchstens ein neutraler Fall mit Hinweis).
  /// </summary>
  TMutantCasesKind = (NotFound, Exact, Scaffold);
{$SCOPEDENUMS OFF}

  /// <summary>Die Mutante, wie der Mutationslauf sie meldet.</summary>
  TMutantQuery = record
    /// <summary>Kennung des Operators ("boundary", "equality", …).</summary>
    OperatorId: string;
    /// <summary>Ersetzter und neuer Text ("&lt;" und "&lt;=").</summary>
    Original: string;
    Replacement: string;
    /// <summary>Zeile (ab 0), in der die Stelle beginnt.</summary>
    Line: Integer;
  end;

  TMutantCasesResult = record
    Kind: TMutantCasesKind;
    /// <summary>Routine, Parameter und die Fälle (Cases), die die Mutante entlarven.</summary>
    Found: TBoundaryResult;
    /// <summary>Stelle vor und nach der Änderung in einer Zeile ("AMs &lt; ASlowMs → AMs &lt;= ASlowMs").</summary>
    Description: string;
    /// <summary>Erklärung bei Gerüst bzw. fehlenden Fällen; '' bei Werten.</summary>
    Hint: string;
    /// <summary>Zeile (ab 0), in der die Stelle beginnt, und der Kopf der Routine.</summary>
    Line: Integer;
    RoutineLine: Integer;
  end;

  TMutantCases = class
  public const
    cMaxCases = 20;
  public
    /// <summary>Werte zur Mutante AQuery in ATree (der Baum von AText); Kind NotFound, wenn der Generator an der
    /// Zeile keine solche Mutante erzeugt oder die Stelle in keiner Routine mit Rumpf liegt.</summary>
    class function Find(ATree: TSyntaxTree; const AText: string; const AQuery: TMutantQuery): TMutantCasesResult;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Mutation.Contract,
  Atlas.Common.Mutation.Generator,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Mutation.Operators,
  Editing.Internals.DisableWarning;

{$SCOPEDENUMS ON}

type
  TMutantCasesText = (OnBound, Hit, Miss, EqualPair, UnequalPair, OneSide, Holds, HoldsNot, Sign,
    Increment, HintBoolean, HintNumber, HintStatement, HintExit, HintOther, HintNoParameters, Description);

const
  cTexts: array[TMutantCasesText] of TAtlasText = (
    (De: '%s: auf der Grenze, Original und Mutante entscheiden verschieden';
     En: '%s: on the boundary, original and mutant decide differently'),
    (De: '%s: Treffer, die Mutante kehrt ihn um'; En: '%s: a match, the mutant reverses it'),
    (De: '%s: kein Treffer, die Mutante kehrt ihn um'; En: '%s: no match, the mutant reverses it'),
    (De: '%s: gleiche Werte, die Mutante kehrt das Ergebnis um';
     En: '%s: equal values, the mutant reverses the result'),
    (De: '%s: verschiedene Werte, die Mutante kehrt das Ergebnis um';
     En: '%s: different values, the mutant reverses the result'),
    (De: '%s: nur eine Seite gilt, and und or unterscheiden sich';
     En: '%s: only one side holds, and and or differ'),
    (De: '%s gilt: ohne not entscheidet die Mutante anders'; En: '%s holds: without not the mutant decides differently'),
    (De: '%s gilt nicht: ohne not entscheidet die Mutante anders';
     En: '%s does not hold: without not the mutant decides differently'),
    (De: '%s: Operand ungleich 0, + und - unterscheiden sich'; En: '%s: operand not 0, + and - differ'),
    (De: '%s: ohne die 1 ein anderes Ergebnis'; En: '%s: a different result without the 1'),
    (De: 'Kein Wert bestimmbar: ein Test, bei dem der Wahrheitswert an dieser Stelle den Ausgang bestimmt '
      + '(True und False ergeben verschiedene Ergebnisse).';
     En: 'No value can be determined: a test where the truth value at this place decides the outcome (True and '
      + 'False give different results).'),
    (De: 'Kein Wert bestimmbar: ein Test, bei dem 0 und 1 an dieser Stelle verschieden wirken.';
     En: 'No value can be determined: a test where 0 and 1 act differently at this place.'),
    (De: 'Kein Wert bestimmbar: ein Test, der prüft, was diese Anweisung bewirkt (Ergebnis oder Zustand danach).';
     En: 'No value can be determined: a test that checks what this statement does (result or state afterwards).'),
    (De: 'Kein Wert bestimmbar: ein Test, der den Rückgabewert dieses vorzeitigen Exit prüft.';
     En: 'No value can be determined: a test that checks the return value of this early exit.'),
    (De: 'Kein Wert bestimmbar: die Bedingung vergleicht keinen Parameter mit einer Konstanten oder einem anderen '
      + 'Parameter. Ein Test muss die Stelle erreichen und ihr Ergebnis prüfen.';
     En: 'No value can be determined: the condition compares no parameter with a constant or another parameter. A '
      + 'test has to reach the place and check its result.'),
    (De: 'Die Routine hat keine Parameter: kein Testfall mit Werten möglich. %s';
     En: 'The routine has no parameters: no test case with values is possible. %s'),
    (De: '%s → %s'; En: '%s → %s'));

{$SCOPEDENUMS OFF}

const
  cMaxDescription = 100;

type
{$SCOPEDENUMS ON}
  TOperandKind = (Other, Param, Whole);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Seite eines Vergleichs: Parameter, ganze Zahl oder anderes.</summary>
  TOperand = record
    Kind: TOperandKind;
    /// <summary>Index des Parameters (Param).</summary>
    Param: Integer;
    /// <summary>Wert (Whole).</summary>
    Number: Int64;
    /// <summary>Text als String-Literal (ohne Hochkommas), wenn die Seite eines ist.</summary>
    TextValue: string;
    IsText: Boolean;
  end;

  /// <summary>Ein Lauf für eine Mutante.</summary>
  TMutantWitness = class
  private
    FText: string;
    FMutant: TMutant;
    FNode: TSyntaxNode;
    FAll: TBoundaryResult;
    FResult: TMutantCasesResult;
    FSnippet: string;
    function TextOf(ANode: TSyntaxNode): string;
    function OperandOf(ANode: TSyntaxNode): TOperand;
    function Mentions(ANode: TSyntaxNode; const AName: string): Boolean;
    function ParameterKindOf(AParam: Integer): TBoundaryKind;
    procedure AddCase(const AAssigns: TArray<TBoundaryAssign>; const AReason: string; ARole: TBoundaryRole);
    procedure AddRoleCases(ARoles: TArray<TBoundaryRole>; AText: TMutantCasesText);
    function RoleCase(ARole: TBoundaryRole; AParam: Integer; out AValue: string): Boolean;
    function TruthOf(ANode: TSyntaxNode; AWanted: Boolean; out AAssign: TBoundaryAssign): Boolean;
    function ComparisonTruth(ANode: TSyntaxNode; AWanted: Boolean; out AAssign: TBoundaryAssign): Boolean;
    function Distinct(AParam: Integer; const AValue: string; out AOther: string): Boolean;
    function PairValues(AKind: TBoundaryKind; out AFirst, ASecond: string): Boolean;
    function Operands(out ALeft, ARight: TOperand): Boolean;
    function EqualParameters(ADifferent: Boolean): Boolean;
    procedure Boundary;
    procedure Equality;
    procedure Logical;
    procedure Negation;
    procedure Arithmetic;
    procedure Increment;
    procedure Scaffold(AText: TMutantCasesText);
    procedure Describe;
    function HintFor: TMutantCasesText;
  public
    constructor Create(const AText: string; const AMutant: TMutant; ANode: TSyntaxNode;
      const AFound: TBoundaryResult);
    function Run: TMutantCasesResult;
  end;

{ Hilfsfunktionen }

/// <summary>Text eines String-Literals ('a''b' → a'b); False bei anderem.</summary>
function UnquotedLiteral(const ALiteral: string; out AText: string): Boolean;
begin
  AText := '';
  Result := (Length(ALiteral) >= 2) and (ALiteral[1] = '''') and (ALiteral[Length(ALiteral)] = '''');
  if Result then
  begin
    AText := StringReplace(Copy(ALiteral, 2, Length(ALiteral) - 2), '''''', '''', [rfReplaceAll]);
  end;
end;

/// <summary>Vergleichsoperator mit vertauschten Seiten.</summary>
function Mirrored(const AOp: string): string;
begin
  Result := AOp;
  if AOp = '<' then
  begin
    Result := '>';
  end
  else if AOp = '>' then
  begin
    Result := '<';
  end
  else if AOp = '<=' then
  begin
    Result := '>=';
  end
  else if AOp = '>=' then
  begin
    Result := '<=';
  end;
end;

/// <summary>Zahl, bei der „P AOp AConst“ AWanted ergibt (Parameter links): die Konstante selbst oder ein Nachbar auf
/// der richtigen Seite der Grenze.</summary>
function WholeValue(const AOp: string; AConst: Int64; AWanted: Boolean): Int64;
const
  cOperators: array[0..5] of string = ('<', '<=', '>', '>=', '=', '<>');
  cWhenTrue: array[0..5] of Integer = (-1, 0, 1, 0, 0, 1);
  cWhenFalse: array[0..5] of Integer = (0, 1, 0, -1, 1, 0);
var
  mIndex: Integer;
begin
  mIndex := IndexStr(AOp, cOperators);
  Result := AConst;
  if mIndex < 0 then
  begin
    Exit;
  end;
  if AWanted then
  begin
    Result := AConst + cWhenTrue[mIndex];
  end
  else
  begin
    Result := AConst + cWhenFalse[mIndex];
  end;
end;

/// <summary>Text auf eine Zeile mit einfachen Leerzeichen, gekürzt.</summary>
function OneLine(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(AText);
  for mIndex := 1 to Length(Result) do
  begin
    if Result[mIndex] < ' ' then
    begin
      Result[mIndex] := ' ';
    end;
  end;
  while Pos('  ', Result) > 0 do
  begin
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  end;
  if Length(Result) > cMaxDescription then
  begin
    Result := Copy(Result, 1, cMaxDescription - 1) + '…';
  end;
end;

/// <summary>Liegt die Stelle von AMutant in ANode (je nach Operator zwischen den Operanden oder genau auf dem
/// Knoten)?</summary>
function IsNodeOf(ANode: TSyntaxNode; const AMutant: TMutant): Boolean;
begin
  case AMutant.Operator of
    TMutationOperator.Boundary, TMutationOperator.Equality, TMutationOperator.Logical,
    TMutationOperator.Arithmetic:
      Result := (ANode.Kind = TSyntaxKind.BinaryExpr) and (ANode.ChildCount = 2) and
        (ANode[0].EndOffset <= AMutant.StartOffset) and (AMutant.StartOffset < ANode[1].StartOffset);
    TMutationOperator.RemoveNot, TMutationOperator.RemoveIncrement, TMutationOperator.BooleanLiteral,
    TMutationOperator.NumberLiteral, TMutationOperator.RemoveStatement, TMutationOperator.ExitDefault:
      Result := (ANode.StartOffset = AMutant.StartOffset) and (ANode.EndOffset = AMutant.EndOffset);
  else
    Result := False;
  end;
end;

/// <summary>Knoten der Stelle von AMutant unter ARoot; nil ohne.</summary>
function NodeOf(ARoot: TSyntaxNode; const AMutant: TMutant): TSyntaxNode;
var
  mFound: TSyntaxNode;
  mMutant: TMutant;
begin
  mFound := nil;
  mMutant := AMutant;
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := mFound = nil;
      if Result and IsNodeOf(ANode, mMutant) then
      begin
        mFound := ANode;
      end;
    end);
  Result := mFound;
end;

/// <summary>Die Mutante des Generators zur Anfrage; False ohne.</summary>
function MutantOf(ATree: TSyntaxTree; const AText: string; const AQuery: TMutantQuery; out AMutant: TMutant): Boolean;
var
  mMutants: TArray<TMutant>;
  mMutant: TMutant;
begin
  mMutants := TMutationGenerator.ForTree(ATree, AText, TMutationOptions.Default);
  for mMutant in mMutants do
  begin
    if SameText(TMutation.OperatorId(mMutant.Operator), AQuery.OperatorId) and
      (mMutant.Range.StartPos.Line = AQuery.Line) and (mMutant.Original = AQuery.Original) and
      (mMutant.Replacement = AQuery.Replacement) then
    begin
      AMutant := mMutant;
      Exit(True);
    end;
  end;
  AMutant := Default(TMutant);
  Result := False;
end;

{ TMutantWitness }

constructor TMutantWitness.Create(const AText: string; const AMutant: TMutant; ANode: TSyntaxNode;
  const AFound: TBoundaryResult);
begin
  inherited Create;
  FText := AText;
  FMutant := AMutant;
  FNode := ANode;
  FAll := AFound;
  FResult := Default(TMutantCasesResult);
  FResult.Found := AFound;
  FResult.Found.Cases := nil;
  FResult.Line := AMutant.Range.StartPos.Line;
  if FNode <> nil then
  begin
    FSnippet := TextOf(FNode);
  end
  else
  begin
    FSnippet := OneLine(AMutant.Original);
  end;
end;

/// <summary>Quelltext von ANode in einer Zeile.</summary>
function TMutantWitness.TextOf(ANode: TSyntaxNode): string;
begin
  Result := OneLine(Copy(FText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

function TMutantWitness.OperandOf(ANode: TSyntaxNode): TOperand;
var
  mNode: TSyntaxNode;
  mIndex: Integer;
  mText: string;
begin
  Result := Default(TOperand);
  mNode := TSyntaxNodes.Unparen(ANode);
  if mNode = nil then
  begin
    Exit;
  end;
  if mNode.Kind = TSyntaxKind.Identifier then
  begin
    for mIndex := 0 to High(FResult.Found.Parameters) do
    begin
      if SameText(FResult.Found.Parameters[mIndex].Name, mNode.Name) then
      begin
        Result.Kind := TOperandKind.Param;
        Result.Param := mIndex;
      end;
    end;
  end
  else if (mNode.Kind = TSyntaxKind.Literal) and TryStrToInt64(mNode.Name, Result.Number) then
  begin
    Result.Kind := TOperandKind.Whole;
  end
  else if (mNode.Kind = TSyntaxKind.Literal) and UnquotedLiteral(mNode.Name, mText) then
  begin
    Result.IsText := True;
    Result.TextValue := mText;
  end;
end;

function TMutantWitness.Mentions(ANode: TSyntaxNode; const AName: string): Boolean;
var
  mFound: Boolean;
begin
  mFound := False;
  if ANode <> nil then
  begin
    ANode.Walk(
      function(AChild: TSyntaxNode): Boolean
      begin
        Result := not mFound;
        if (AChild.Kind = TSyntaxKind.Identifier) and SameText(AChild.Name, AName) then
        begin
          mFound := True;
        end;
      end);
  end;
  Result := mFound;
end;

function TMutantWitness.ParameterKindOf(AParam: Integer): TBoundaryKind;
begin
  Result := FResult.Found.Parameters[AParam].Kind;
end;

procedure TMutantWitness.AddCase(const AAssigns: TArray<TBoundaryAssign>; const AReason: string;
  ARole: TBoundaryRole);
var
  mCase: TBoundaryCase;
  mIndex: Integer;
begin
  if (AAssigns = nil) or (Length(FResult.Found.Cases) >= TMutantCases.cMaxCases) then
  begin
    Exit;
  end;
  mCase := Default(TBoundaryCase);
  mCase.Parameter := AAssigns[0].Parameter;
  mCase.Value := AAssigns[0].Value;
  mCase.Reason := AReason;
  mCase.Line := FResult.Line;
  mCase.Role := ARole;
  for mIndex := 1 to High(AAssigns) do
  begin
    mCase.Extra := mCase.Extra + [AAssigns[mIndex]];
  end;
  FResult.Found.Cases := FResult.Found.Cases + [mCase];
end;

/// <summary>Fälle der Grenzfälle (#2173) in der Zeile des Vergleichs, mit einer der Rollen ARoles, zu einem
/// Parameter, der im Vergleich vorkommt.</summary>
procedure TMutantWitness.AddRoleCases(ARoles: TArray<TBoundaryRole>; AText: TMutantCasesText);
var
  mCase: TBoundaryCase;
  mRole: TBoundaryRole;
begin
  for mCase in FAll.Cases do
  begin
    for mRole in ARoles do
    begin
      if (mCase.Role = mRole) and (mCase.Line = FNode.StartPos.Line) and
        Mentions(FNode, FAll.Parameters[mCase.Parameter].Name) then
      begin
        AddCase([TBoundaryAssign.Create(mCase.Parameter, mCase.Value)], cTexts[AText].Fmt([FSnippet]), mRole);
      end;
    end;
  end;
end;

function TMutantWitness.RoleCase(ARole: TBoundaryRole; AParam: Integer; out AValue: string): Boolean;
var
  mCase: TBoundaryCase;
begin
  for mCase in FAll.Cases do
  begin
    if (mCase.Role = ARole) and (mCase.Parameter = AParam) and (mCase.Line = FNode.StartPos.Line) then
    begin
      AValue := mCase.Value;
      Exit(True);
    end;
  end;
  AValue := '';
  Result := False;
end;

function TMutantWitness.ComparisonTruth(ANode: TSyntaxNode; AWanted: Boolean; out AAssign: TBoundaryAssign): Boolean;
var
  mLeft, mRight: TOperand;
  mOp: string;
begin
  AAssign := Default(TBoundaryAssign);
  mOp := ANode.Name;
  mLeft := OperandOf(ANode[0]);
  mRight := OperandOf(ANode[1]);
  if (mLeft.Kind <> TOperandKind.Param) and (mRight.Kind = TOperandKind.Param) then
  begin
    mOp := Mirrored(mOp);
    mLeft := OperandOf(ANode[1]);
    mRight := OperandOf(ANode[0]);
  end;
  Result := (mLeft.Kind = TOperandKind.Param) and MatchStr(mOp, ['=', '<>', '<', '<=', '>', '>=']);
  if not Result then
  begin
    Exit;
  end;
  AAssign.Parameter := mLeft.Param;
  if (mRight.Kind = TOperandKind.Whole) and (ParameterKindOf(mLeft.Param) = TBoundaryKind.Ordinal) then
  begin
    AAssign.Value := IntToStr(WholeValue(mOp, mRight.Number, AWanted));
  end
  else if mRight.IsText and (ParameterKindOf(mLeft.Param) = TBoundaryKind.Text) and ((mOp = '=') or (mOp = '<>')) then
  begin
    AAssign.Value := mRight.TextValue;
    if (mOp = '=') <> AWanted then
    begin
      AAssign.Value := mRight.TextValue + 'x';
    end;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Zuweisung eines Parameters, bei der ANode AWanted ergibt: Boolean-Parameter (auch mit not) und
/// Vergleiche eines Parameters mit einer Konstanten.</summary>
function TMutantWitness.TruthOf(ANode: TSyntaxNode; AWanted: Boolean; out AAssign: TBoundaryAssign): Boolean;
var
  mNode: TSyntaxNode;
  mOperand: TOperand;
begin
  AAssign := Default(TBoundaryAssign);
  Result := False;
  mNode := TSyntaxNodes.Unparen(ANode);
  if mNode = nil then
  begin
    Exit;
  end;
  if (mNode.Kind = TSyntaxKind.UnaryExpr) and SameText(mNode.Name, 'not') and (mNode.ChildCount = 1) then
  begin
    Exit(TruthOf(mNode[0], not AWanted, AAssign));
  end;
  if (mNode.Kind = TSyntaxKind.BinaryExpr) and (mNode.ChildCount = 2) then
  begin
    Exit(ComparisonTruth(mNode, AWanted, AAssign));
  end;
  mOperand := OperandOf(mNode);
  if (mOperand.Kind = TOperandKind.Param) and (ParameterKindOf(mOperand.Param) = TBoundaryKind.Logical) then
  begin
    AAssign.Parameter := mOperand.Param;
    AAssign.Value := IfThen(AWanted, 'True', 'False');
    Result := True;
  end;
end;

/// <summary>Ein anderer Wert als AValue für den Parameter AParam; False, wenn keiner bestimmbar ist.</summary>
function TMutantWitness.Distinct(AParam: Integer; const AValue: string; out AOther: string): Boolean;
var
  mNumber: Int64;
begin
  AOther := '';
  Result := True;
  case ParameterKindOf(AParam) of
    TBoundaryKind.Ordinal:
      if TryStrToInt64(AValue, mNumber) then
      begin
        AOther := IntToStr(mNumber + 1);
      end
      else
      begin
        Result := False;
      end;
    TBoundaryKind.Text:
      AOther := AValue + 'x';
    TBoundaryKind.Logical:
      AOther := IfThen(SameText(AValue, 'True'), 'False', 'True');
    TBoundaryKind.Float, TBoundaryKind.Enum, TBoundaryKind.Reference, TBoundaryKind.Unknown:
      Result := RoleCase(TBoundaryRole.Above, AParam, AOther);
  end;
end;

/// <summary>Zwei verschiedene Werte für Parameter der Art AKind.</summary>
function TMutantWitness.PairValues(AKind: TBoundaryKind; out AFirst, ASecond: string): Boolean;
begin
  Result := True;
  case AKind of
    TBoundaryKind.Ordinal, TBoundaryKind.Float:
      begin
        AFirst := '1';
        ASecond := '2';
      end;
    TBoundaryKind.Text:
      begin
        AFirst := 'a';
        ASecond := 'b';
      end;
  else
    AFirst := '';
    ASecond := '';
    Result := False;
  end;
end;

/// <summary>Beide Seiten des Vergleichs; True, wenn beide Parameter gleicher Art sind (Zahl, Gleitkomma, Text).
/// </summary>
function TMutantWitness.Operands(out ALeft, ARight: TOperand): Boolean;
begin
  ALeft := OperandOf(FNode[0]);
  ARight := OperandOf(FNode[1]);
  Result := (ALeft.Kind = TOperandKind.Param) and (ARight.Kind = TOperandKind.Param) and
    (ALeft.Param <> ARight.Param) and (ParameterKindOf(ALeft.Param) = ParameterKindOf(ARight.Param)) and
    (ParameterKindOf(ALeft.Param) in [TBoundaryKind.Ordinal, TBoundaryKind.Float, TBoundaryKind.Text]);
end;

/// <summary>Fall mit beiden Parametern gleich (ADifferent False) bzw. verschieden; False, wenn die Seiten keine
/// zwei Parameter gleicher Art sind.</summary>
function TMutantWitness.EqualParameters(ADifferent: Boolean): Boolean;
var
  mLeft, mRight: TOperand;
  mFirst, mSecond: string;
begin
  Result := Operands(mLeft, mRight) and PairValues(ParameterKindOf(mLeft.Param), mFirst, mSecond);
  if not Result then
  begin
    Exit;
  end;
  if ADifferent then
  begin
    AddCase([TBoundaryAssign.Create(mLeft.Param, mFirst), TBoundaryAssign.Create(mRight.Param, mSecond)],
      cTexts[TMutantCasesText.UnequalPair].Fmt([FSnippet]), TBoundaryRole.Other);
  end
  else
  begin
    AddCase([TBoundaryAssign.Create(mLeft.Param, mFirst), TBoundaryAssign.Create(mRight.Param, mFirst)],
      cTexts[TMutantCasesText.EqualPair].Fmt([FSnippet]), TBoundaryRole.OnBound);
  end;
end;

procedure TMutantWitness.Boundary;
begin
  AddRoleCases([TBoundaryRole.OnBound], TMutantCasesText.OnBound);
  if FResult.Found.Cases = nil then
  begin
    EqualParameters(False);
  end;
end;

procedure TMutantWitness.Equality;
var
  mCase: TBoundaryCase;
  mOther: string;
  mHits: TArray<TBoundaryCase>;
begin
  AddRoleCases([TBoundaryRole.Hit, TBoundaryRole.OnBound], TMutantCasesText.Hit);
  mHits := FResult.Found.Cases;
  for mCase in mHits do
  begin
    if Distinct(mCase.Parameter, mCase.Value, mOther) then
    begin
      AddCase([TBoundaryAssign.Create(mCase.Parameter, mOther)], cTexts[TMutantCasesText.Miss].Fmt([FSnippet]),
        TBoundaryRole.Other);
    end;
  end;
  if FResult.Found.Cases = nil then
  begin
    EqualParameters(False);
    EqualParameters(True);
  end;
end;

procedure TMutantWitness.Logical;
var
  mLeft, mRight: TSyntaxNode;
  mLeftTrue, mLeftFalse, mRightTrue, mRightFalse: TBoundaryAssign;
begin
  mLeft := FNode[0];
  mRight := FNode[1];
  // Genau eine Seite gilt: and liefert False, or True.
  if TruthOf(mLeft, True, mLeftTrue) and TruthOf(mRight, False, mRightFalse) and
    ((mLeftTrue.Parameter <> mRightFalse.Parameter) or (mLeftTrue.Value = mRightFalse.Value)) then
  begin
    AddCase([mLeftTrue, mRightFalse], cTexts[TMutantCasesText.OneSide].Fmt([FSnippet]), TBoundaryRole.Other);
  end;
  if TruthOf(mLeft, False, mLeftFalse) and TruthOf(mRight, True, mRightTrue) and
    ((mLeftFalse.Parameter <> mRightTrue.Parameter) or (mLeftFalse.Value = mRightTrue.Value)) then
  begin
    AddCase([mLeftFalse, mRightTrue], cTexts[TMutantCasesText.OneSide].Fmt([FSnippet]), TBoundaryRole.Other);
  end;
end;

procedure TMutantWitness.Negation;
var
  mAssign: TBoundaryAssign;
begin
  if (FNode.ChildCount = 1) and TruthOf(FNode[0], True, mAssign) then
  begin
    AddCase([mAssign], cTexts[TMutantCasesText.Holds].Fmt([TextOf(FNode[0])]), TBoundaryRole.Other);
  end;
  if (FNode.ChildCount = 1) and TruthOf(FNode[0], False, mAssign) then
  begin
    AddCase([mAssign], cTexts[TMutantCasesText.HoldsNot].Fmt([TextOf(FNode[0])]), TBoundaryRole.Other);
  end;
end;

procedure TMutantWitness.Arithmetic;
var
  mLeft, mRight: TOperand;
  mAssigns: TArray<TBoundaryAssign>;
begin
  mLeft := OperandOf(FNode[0]);
  mRight := OperandOf(FNode[1]);
  mAssigns := nil;
  // Das Ergebnis ändert sich, wenn der rechte Operand nicht 0 ist.
  if (mRight.Kind = TOperandKind.Param) and (ParameterKindOf(mRight.Param) in [TBoundaryKind.Ordinal,
    TBoundaryKind.Float]) then
  begin
    mAssigns := [TBoundaryAssign.Create(mRight.Param, '1')];
    if (mLeft.Kind = TOperandKind.Param) and (mLeft.Param <> mRight.Param) then
    begin
      mAssigns := mAssigns + [TBoundaryAssign.Create(mLeft.Param, '2')];
    end;
  end
  else if (mRight.Kind = TOperandKind.Whole) and (mRight.Number <> 0) and (mLeft.Kind = TOperandKind.Param) and
    (ParameterKindOf(mLeft.Param) in [TBoundaryKind.Ordinal, TBoundaryKind.Float]) then
  begin
    mAssigns := [TBoundaryAssign.Create(mLeft.Param, '2')];
  end;
  AddCase(mAssigns, cTexts[TMutantCasesText.Sign].Fmt([FSnippet]), TBoundaryRole.Other);
end;

procedure TMutantWitness.Increment;
var
  mLeft: TOperand;
begin
  // x + 1 bzw. x - 1 wird x.
  mLeft := OperandOf(FNode[0]);
  if (mLeft.Kind = TOperandKind.Param) and (ParameterKindOf(mLeft.Param) in [TBoundaryKind.Ordinal,
    TBoundaryKind.Float]) then
  begin
    AddCase([TBoundaryAssign.Create(mLeft.Param, '2')], cTexts[TMutantCasesText.Increment].Fmt([FSnippet]),
      TBoundaryRole.Other);
  end;
end;

/// <summary>Hinweis zum Operator, wenn kein Wert bestimmbar ist.</summary>
function TMutantWitness.HintFor: TMutantCasesText;
begin
  case FMutant.Operator of
    TMutationOperator.BooleanLiteral:
      Result := TMutantCasesText.HintBoolean;
    TMutationOperator.NumberLiteral:
      Result := TMutantCasesText.HintNumber;
    TMutationOperator.RemoveStatement:
      Result := TMutantCasesText.HintStatement;
    TMutationOperator.ExitDefault:
      Result := TMutantCasesText.HintExit;
  else
    Result := TMutantCasesText.HintOther;
  end;
end;

/// <summary>Kein Wert bestimmbar: ein neutraler Fall mit dem Hinweis, bei Routinen ohne Parameter nur der Hinweis.
/// </summary>
procedure TMutantWitness.Scaffold(AText: TMutantCasesText);
var
  mHint: string;
begin
  mHint := cTexts[AText].Text;
  FResult.Kind := TMutantCasesKind.Scaffold;
  FResult.Hint := mHint;
  if FResult.Found.Parameters = nil then
  begin
    FResult.Hint := cTexts[TMutantCasesText.HintNoParameters].Fmt([mHint]);
    Exit;
  end;
  AddCase([TBoundaryAssign.Create(0, FResult.Found.Parameters[0].Neutral)], mHint, TBoundaryRole.Other);
end;

/// <summary>Stelle vor und nach der Änderung.</summary>
procedure TMutantWitness.Describe;
var
  mOriginal, mMutated: string;
  mOffset: Integer;
begin
  mOriginal := Copy(FText, FNode.StartOffset + 1, FNode.EndOffset - FNode.StartOffset);
  mOffset := FMutant.StartOffset - FNode.StartOffset;
  mMutated := Copy(mOriginal, 1, mOffset) + FMutant.Replacement +
    Copy(mOriginal, FMutant.EndOffset - FNode.StartOffset + 1, MaxInt);
  FResult.Description := cTexts[TMutantCasesText.Description].Fmt([OneLine(mOriginal), OneLine(mMutated)]);
end;

function TMutantWitness.Run: TMutantCasesResult;
begin
  Describe;
  case FMutant.Operator of
    TMutationOperator.Boundary:
      Boundary;
    TMutationOperator.Equality:
      Equality;
    TMutationOperator.Logical:
      Logical;
    TMutationOperator.RemoveNot:
      Negation;
    TMutationOperator.Arithmetic:
      Arithmetic;
    TMutationOperator.RemoveIncrement:
      Increment;
  else
    // Boolean, number, statement, exit: kein Wert bestimmbar, es bleibt das Gerüst.
  end;
  if FResult.Found.Cases <> nil then
  begin
    FResult.Kind := TMutantCasesKind.Exact;
  end
  else
  begin
    Scaffold(HintFor);
  end;
  Result := FResult;
end;

{ TMutantCases }

class function TMutantCases.Find(ATree: TSyntaxTree; const AText: string; const AQuery: TMutantQuery):
  TMutantCasesResult;
var
  mMutant: TMutant;
  mRoutine, mNode: TSyntaxNode;
  mWitness: TMutantWitness;
begin
  Result := Default(TMutantCasesResult);
  Result.Kind := TMutantCasesKind.NotFound;
  if (ATree = nil) or (ATree.Root = nil) or not MutantOf(ATree, AText, AQuery, mMutant) then
  begin
    Exit;
  end;
  mRoutine := TDisableWarning.RoutineAt(ATree, mMutant.Range.StartPos.Line);
  mNode := NodeOf(ATree.Root, mMutant);
  if (mRoutine = nil) or (mNode = nil) then
  begin
    Exit;
  end;
  mWitness := TMutantWitness.Create(AText, mMutant, mNode, TBoundaryCases.Find(ATree, mRoutine, 0));
  try
    Result := mWitness.Run;
    Result.RoutineLine := mRoutine.StartPos.Line;
  finally
    mWitness.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.MutantCases', cTexts);

end.
