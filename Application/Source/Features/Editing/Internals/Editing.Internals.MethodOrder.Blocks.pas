/// <summary>Rümpfe einer Unit mit Bereich, Rang und der Entscheidung, ob sie stehen bleiben.</summary>
/// <remarks>
/// Rümpfe einer Unit mit ihrem Bereich, Rang und der Entscheidung, ob sie stehen bleiben (#660).
///
/// Sammelt die Rümpfe deklarierter Methoden (CollectBlocks) und ordnet sie nach der Einstellung (Sorted).</remarks>
unit Editing.Internals.MethodOrder.Blocks;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.MethodOrder.Types;

type
  TBlock = record
    TypeName, Name: string;
    TypeOrder, DeclarationOrder: Integer;
    /// <summary>Rang aus TClassBodies.RankOf (#1836).</summary>
    Group, Sub: Integer;
    /// <summary>Erste Zeile (mit Kommentaren darüber), Kopfzeile, letzte Zeile.</summary>
    First, Header, Last: Integer;
    /// <summary>Letzte Zeile über dem Rumpf, in der etwas steht, das er braucht (Typ, Konstante, Variable oder
    /// freie Routine des implementation-Teils); -1 ohne. Höher als diese Zeile darf er nicht wandern.</summary>
    Needs: Integer;
    Fixed, New: Boolean;
    Reason: TMethodStayReason;
  end;

  TBlocks = TArray<TBlock>;

/// <summary>Die Rümpfe deklarierter Methoden mit ihrem Bereich und Rang; markiert, was stehen bleiben muss.
/// Direktiven in Zeilen mit AIgnore halten nichts fest.</summary>
function CollectBlocks(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  const AIgnore: TArray<Boolean>): TBlocks;

/// <summary>Stabil nach Ordnung (Einfügen; die Zahl der Rümpfe bleibt klein).</summary>
function Sorted(const ABlocks: TBlocks; const APlacement: TMethodOrderOptions): TBlocks;

/// <summary>Verschiebung des Rumpfs ABlock um ADelta Zeilen an die neue Zeile ANewLine, mit Größe und Grund.</summary>
function MoveOf(const ABlock: TBlock; ADelta, ANewLine: Integer): TMethodMove;

/// <summary>Index des Rumpfs mit derselben Kopfzeile wie ABlock in ABlocks; -1 ohne.</summary>
function IndexOfBlock(const ABlocks: TBlocks; const ABlock: TBlock): Integer;

/// <summary>Kopie von ABlocks nach erster Zeile sortiert.</summary>
function ByLine(const ABlocks: TBlocks): TBlocks;

/// <summary>True, wenn A nach ARule vor B steht: nach Typ, Rang, dann Name bzw. Deklaration.</summary>
function Before(const A, B: TBlock; const ARule: TMethodOrderOptions): Boolean;

/// <summary>True, wenn ALine mit einem Routinenschlüsselwort beginnt (Groß-/Kleinschreibung egal).</summary>
function IsRoutineHeader(const ALine: string): Boolean;

/// <summary>Rümpfe, die nicht stehen bleiben müssen.</summary>
function MovableOf(const ABlocks: TBlocks): TBlocks;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Atlas.Common.Semantics.ClassCompletion,
  Atlas.Common.Documents.Contract;


const
  cRoutineWords: array[0..5] of string = ('procedure ', 'function ', 'constructor ', 'destructor ', 'operator ',
    'class ');

/// <summary>Entscheidet der Rang (#1836) zwischen A und B desselben Typs? AResult: A kommt zuerst.</summary>
function RankDecides(const A, B: TBlock; const ARule: TMethodOrderOptions; out AResult: Boolean): Boolean;
var
  mLifeA, mLifeB: Boolean;
begin
  AResult := False;
  mLifeA := A.Group = TClassBodies.cGroupLifecycle;
  mLifeB := B.Group = TClassBodies.cGroupLifecycle;
  if ARule.Placement = TMethodPlacement.Grouped then
  begin
    Result := (A.Group <> B.Group) or (A.Sub <> B.Sub);
    AResult := (A.Group < B.Group) or ((A.Group = B.Group) and (A.Sub < B.Sub));
  end
  else
  begin
    Result := ARule.LifecycleFirst and ((mLifeA <> mLifeB) or (mLifeA and (A.Sub <> B.Sub)));
    AResult := (mLifeA and not mLifeB) or (mLifeA and mLifeB and (A.Sub < B.Sub));
  end;
end;

function Before(const A, B: TBlock; const ARule: TMethodOrderOptions): Boolean;
var
  mCompared: Integer;
begin
  if A.TypeOrder <> B.TypeOrder then
  begin
    Exit(A.TypeOrder < B.TypeOrder);
  end;
  if RankDecides(A, B, ARule, Result) then
  begin
    Exit;
  end;
  if ARule.Placement = TMethodPlacement.Alphabetical then
  begin
    mCompared := CompareText(A.Name, B.Name);
    if mCompared <> 0 then
    begin
      Exit(mCompared < 0);
    end;
  end;
  if A.DeclarationOrder <> B.DeclarationOrder then
  begin
    Exit(A.DeclarationOrder < B.DeclarationOrder);
  end;
  // Eindeutig weiter nach der Stelle im Text.
  Result := A.First < B.First;
end;

/// <summary>Stabil nach Ordnung (Einfügen; die Zahl der Rümpfe bleibt klein).</summary>
function Sorted(const ABlocks: TBlocks; const APlacement: TMethodOrderOptions): TBlocks;
var
  mIndex, mTarget: Integer;
  mItem: TBlock;
begin
  Result := Copy(ABlocks);
  for mIndex := 1 to High(Result) do
  begin
    mItem := Result[mIndex];
    mTarget := mIndex - 1;
    while (mTarget >= 0) and Before(mItem, Result[mTarget], APlacement) do
    begin
      Result[mTarget + 1] := Result[mTarget];
      Dec(mTarget);
    end;
    Result[mTarget + 1] := mItem;
  end;
end;

function ByLine(const ABlocks: TBlocks): TBlocks;
var
  mIndex, mTarget: Integer;
  mItem: TBlock;
begin
  Result := Copy(ABlocks);
  for mIndex := 1 to High(Result) do
  begin
    mItem := Result[mIndex];
    mTarget := mIndex - 1;
    while (mTarget >= 0) and (mItem.First < Result[mTarget].First) do
    begin
      Result[mTarget + 1] := Result[mTarget];
      Dec(mTarget);
    end;
    Result[mTarget + 1] := mItem;
  end;
end;

function IndexOfBlock(const ABlocks: TBlocks; const ABlock: TBlock): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ABlocks) do
  begin
    if ABlocks[mIndex].Header = ABlock.Header then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function IsRoutineHeader(const ALine: string): Boolean;
var
  mWord: string;
  mLower: string;
begin
  mLower := LowerCase(Trim(ALine));
  for mWord in cRoutineWords do
  begin
    if StartsStr(mWord, mLower) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

type
  /// <summary>Merkmale je Zeile: Code, Kommentar und Tiefe der {$IF…}- und {$REGION}-Klammern am Zeilenanfang (der
  /// letzte Eintrag gilt hinter der letzten Zeile).</summary>
  TLineMarks = record
    Code, Comment: TArray<Boolean>;
    CondAt, RegionAt: TArray<Integer>;
    /// <summary>Liest die Merkmale der ALineCount Zeilen aus den Tokens von ATree; Direktiven in Zeilen mit
    /// AIgnore (Regionen als Typkommentar, #1835) zählen nicht.</summary>
    procedure Build(ATree: TSyntaxTree; ALineCount: Integer; const AIgnore: TArray<Boolean>);
    /// <summary>Markiert die Zeilen von AToken als Code bzw. Kommentar.</summary>
    procedure MarkLines(const AToken: TPascalToken);
    /// <summary>Region bzw. Conditional, wenn AFirst..ALast in einer Klammer liegt, eine nur zur Hälfte enthält
    /// oder ACondition gesetzt ist; sonst None.</summary>
    function ReasonFor(AFirst, ALast: Integer; const ACondition: string): TMethodStayReason;
  end;

/// <summary>Zählt die Direktive ADirective in Zeile ALine als Öffnen oder Schließen einer Klammer.</summary>
procedure CountDirective(const ADirective: string; ALine: Integer; var ACondDelta, ARegionDelta: TArray<Integer>);
begin
  if MatchStr(ADirective, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
  begin
    Inc(ACondDelta[ALine]);
  end
  else if MatchStr(ADirective, ['ENDIF', 'IFEND']) then
  begin
    Dec(ACondDelta[ALine]);
  end
  else if ADirective = 'REGION' then
  begin
    Inc(ARegionDelta[ALine]);
  end
  else if ADirective = 'ENDREGION' then
  begin
    Dec(ARegionDelta[ALine]);
  end;
end;

{ TLineMarks }

procedure TLineMarks.Build(ATree: TSyntaxTree; ALineCount: Integer; const AIgnore: TArray<Boolean>);
var
  mCondDelta, mRegionDelta: TArray<Integer>;
  mToken: TPascalToken;
  mLine: Integer;
begin
  SetLength(Code, ALineCount);
  SetLength(Comment, ALineCount);
  SetLength(mCondDelta, ALineCount + 1);
  SetLength(mRegionDelta, ALineCount + 1);
  for mToken in ATree.Tokens do
  begin
    if (mToken.StartPos.Line < 0) or (mToken.EndPos.Line >= ALineCount) then
    begin
      Continue;
    end;
    MarkLines(mToken);
    if (mToken.Kind = TPascalTokenKind.Directive) and
      ((mToken.StartPos.Line > High(AIgnore)) or not AIgnore[mToken.StartPos.Line]) then
    begin
      CountDirective(TPascalLexer.DirectiveName(mToken.Text), mToken.StartPos.Line, mCondDelta, mRegionDelta);
    end;
  end;
  SetLength(CondAt, ALineCount + 1);
  SetLength(RegionAt, ALineCount + 1);
  for mLine := 1 to ALineCount do
  begin
    CondAt[mLine] := CondAt[mLine - 1] + mCondDelta[mLine - 1];
    RegionAt[mLine] := RegionAt[mLine - 1] + mRegionDelta[mLine - 1];
  end;
end;

procedure TLineMarks.MarkLines(const AToken: TPascalToken);
var
  mLine: Integer;
begin
  for mLine := AToken.StartPos.Line to AToken.EndPos.Line do
  begin
    if AToken.Kind = TPascalTokenKind.Comment then
    begin
      Comment[mLine] := True;
    end
    else
    begin
      Code[mLine] := True;
    end;
  end;
end;

function TLineMarks.ReasonFor(AFirst, ALast: Integer; const ACondition: string): TMethodStayReason;
begin
  if (RegionAt[AFirst] > 0) or (RegionAt[ALast + 1] <> RegionAt[AFirst]) then
  begin
    Result := TMethodStayReason.Region;
  end
  else if (CondAt[AFirst] > 0) or (CondAt[ALast + 1] <> CondAt[AFirst]) or (ACondition <> '') then
  begin
    Result := TMethodStayReason.Conditional;
  end
  else
  begin
    Result := TMethodStayReason.None;
  end;
end;

/// <summary>Teilt der Rumpf ARange eine Zeile mit anderem Code? Vor dem Kopf darf höchstens "class" stehen,
/// hinter "end;" höchstens ein Kommentar.</summary>
function SharesLine(const ALines: TArray<string>; const ARange: TTextRange): Boolean;
var
  mRest: string;
begin
  mRest := LowerCase(Trim(Copy(ALines[ARange.StartPos.Line], 1, ARange.StartPos.Character)));
  if (mRest <> '') and (mRest <> 'class') then
  begin
    Exit(True);
  end;
  mRest := Trim(Copy(ALines[ARange.EndPos.Line], ARange.EndPos.Character + 1, MaxInt));
  if StartsStr(';', mRest) then
  begin
    mRest := Trim(Copy(mRest, 2, MaxInt));
  end;
  Result := (mRest <> '') and not StartsStr('//', mRest);
end;

/// <summary>Rumpf der Methode AMethod mit Kommentaren direkt darüber; markiert, ob er stehen bleiben muss.</summary>
function BlockOf(const AMethod: TDeclaredMethod; const ALines: TArray<string>; const AMarks: TLineMarks;
  const ARank: TMethodRank): TBlock;
begin
  Result := Default(TBlock);
  Result.Group := ARank.Group;
  Result.Sub := ARank.Sub;
  Result.TypeName := AMethod.TypeName;
  Result.Name := AMethod.Declaration.Name;
  Result.TypeOrder := AMethod.TypeOrder;
  Result.DeclarationOrder := AMethod.DeclarationOrder;
  Result.Header := AMethod.Body.Range.StartPos.Line;
  Result.Last := AMethod.Body.Range.EndPos.Line;
  Result.First := Result.Header;
  while (Result.First > 0) and AMarks.Comment[Result.First - 1] and not AMarks.Code[Result.First - 1] do
  begin
    Dec(Result.First);
  end;
  Result.Reason := AMarks.ReasonFor(Result.First, Result.Last, AMethod.Body.Condition);
  if (Result.Reason = TMethodStayReason.None) and SharesLine(ALines, AMethod.Body.Range) then
  begin
    Result.Reason := TMethodStayReason.SharedLine;
  end;
  Result.Fixed := Result.Reason <> TMethodStayReason.None;
end;

/// <summary>Hält ABlock fest; ohne anderen Grund, weil er eine Zeile teilt.</summary>
procedure FixShared(var ABlock: TBlock);
begin
  ABlock.Fixed := True;
  if ABlock.Reason = TMethodStayReason.None then
  begin
    ABlock.Reason := TMethodStayReason.SharedLine;
  end;
end;

/// <summary>Rümpfe (nach Zeilen geordnet), die sich Zeilen teilen, bleiben beide stehen.</summary>
procedure FixSharedLines(var ABlocks: TBlocks);
var
  mIndex: Integer;
begin
  for mIndex := 1 to High(ABlocks) do
  begin
    if ABlocks[mIndex].First <= ABlocks[mIndex - 1].Last then
    begin
      ABlocks[mIndex].First := ABlocks[mIndex].Header;
    end;
    if ABlocks[mIndex].First <= ABlocks[mIndex - 1].Last then
    begin
      FixShared(ABlocks[mIndex]);
      FixShared(ABlocks[mIndex - 1]);
    end;
  end;
end;

/// <summary>Rang der Methode AMethod (#1836) nach der Form ihres Typs aus AShapes.</summary>
function RankOfMethod(const AMethod: TDeclaredMethod; const ALines: TArray<string>;
  AShapes: TTypeShapes): TMethodRank;
begin
  Result := TClassBodies.RankOf(AShapes.ShapeOf(AMethod.TypeName),
    TClassBodies.DeclarationText(ALines, AMethod.Declaration.Range), AMethod.Declaration.Name);
end;

/// <summary>Ist ASymbol eine Deklaration des implementation-Teils, die ein Rumpf ohne Qualifizierung nennt
/// (Typ, Konstante, Variable, freie Routine, Aufzählungswert)?</summary>
function IsLocalDeclaration(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := not ASymbol.InInterface and ((ASymbol.Container = '') or (ASymbol.Kind = TIndexSymbolKind.EnumMember))
    and not (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Field,
    TIndexSymbolKind.Property_]);
end;

/// <summary>Zeilen je Name (klein geschrieben), in denen der implementation-Teil von AUnit ihn deklariert. Alle
/// zählen: Welche ein Rumpf meint, entscheidet erst der Compiler (gleichnamige Aufzählungswerte, forward).
/// </summary>
function LocalDeclarationLines(const AUnit: TUnitIndex): TObjectDictionary<string, TList<Integer>>;
var
  mSymbol: TIndexSymbol;
  mLines: TList<Integer>;
begin
  Result := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  for mSymbol in AUnit.Symbols do
  begin
    if IsLocalDeclaration(mSymbol) then
    begin
      if not Result.TryGetValue(LowerCase(mSymbol.Name), mLines) then
      begin
        mLines := TList<Integer>.Create;
        Result.Add(LowerCase(mSymbol.Name), mLines);
      end;
      mLines.Add(mSymbol.SelectionRange.StartPos.Line);
    end;
  end;
end;

/// <summary>Letzte Zeile aus ALines vor ABefore; sonst ACurrent.</summary>
function LatestBefore(ALines: TList<Integer>; ABefore, ACurrent: Integer): Integer;
var
  mLine: Integer;
begin
  Result := ACurrent;
  for mLine in ALines do
  begin
    if (mLine < ABefore) and (mLine > Result) then
    begin
      Result := mLine;
    end;
  end;
end;

/// <summary>Rumpf je Zeile (Index in ABlocks, -1 außerhalb).</summary>
function BlockAtLines(const ABlocks: TBlocks; ALineCount: Integer): TArray<Integer>;
var
  mIndex, mLine: Integer;
begin
  SetLength(Result, ALineCount);
  for mLine := 0 to ALineCount - 1 do
  begin
    Result[mLine] := -1;
  end;
  for mIndex := 0 to High(ABlocks) do
  begin
    for mLine := Max(ABlocks[mIndex].First, 0) to Min(ABlocks[mIndex].Last, ALineCount - 1) do
    begin
      Result[mLine] := mIndex;
    end;
  end;
end;

/// <summary>Setzt Needs der Rümpfe ABlocks: Ein Rumpf, der einen Typ, eine Konstante oder eine freie Routine des
/// implementation-Teils nennt, darf nicht über deren Deklaration wandern (sonst übersetzt die Unit nicht mehr).
/// </summary>
procedure MarkNeeds(ATree: TSyntaxTree; const AUnit: TUnitIndex; var ABlocks: TBlocks; ALineCount: Integer);
var
  mDeclared: TObjectDictionary<string, TList<Integer>>;
  mLines: TList<Integer>;
  mBlockAt: TArray<Integer>;
  mToken: TPascalToken;
  mIndex: Integer;
begin
  for mIndex := 0 to High(ABlocks) do
  begin
    ABlocks[mIndex].Needs := -1;
  end;
  mBlockAt := BlockAtLines(ABlocks, ALineCount);
  mDeclared := LocalDeclarationLines(AUnit);
  try
    for mToken in ATree.Tokens do
    begin
      if (mToken.Kind <> TPascalTokenKind.Identifier) or (mToken.StartPos.Line < 0) or
        (mToken.StartPos.Line >= ALineCount) then
      begin
        Continue;
      end;
      mIndex := mBlockAt[mToken.StartPos.Line];
      if (mIndex >= 0) and mDeclared.TryGetValue(LowerCase(mToken.Text), mLines) then
      begin
        ABlocks[mIndex].Needs := LatestBefore(mLines, ABlocks[mIndex].First, ABlocks[mIndex].Needs);
      end;
    end;
  finally
    mDeclared.Free;
  end;
end;

/// <summary>Die Rümpfe deklarierter Methoden mit ihrem Bereich und Rang; markiert, was stehen bleiben muss.
/// Direktiven in Zeilen mit AIgnore halten nichts fest.</summary>
function CollectBlocks(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  const AIgnore: TArray<Boolean>): TBlocks;
var
  mMarks: TLineMarks;
  mMethod: TDeclaredMethod;
  mUnit: TUnitIndex;
  mShapes: TTypeShapes;
begin
  Result := nil;
  mMarks := Default(TLineMarks);
  mMarks.Build(ATree, Length(ALines), AIgnore);
  mUnit := TIndexExtractor.Extract(ATree, '');
  mShapes := TTypeShapes.Create(mUnit, ALines);
  try
    for mMethod in TClassCompletion.DeclaredMethods(ATree, AText) do
    begin
      if mMethod.HasBody and (mMethod.Body.Range.EndPos.Line <= High(ALines)) then
      begin
        Result := Result + [BlockOf(mMethod, ALines, mMarks, RankOfMethod(mMethod, ALines, mShapes))];
      end;
    end;
  finally
    mShapes.Free;
  end;
  Result := ByLine(Result);
  FixSharedLines(Result);
  MarkNeeds(ATree, mUnit, Result, Length(ALines));
end;

function MoveOf(const ABlock: TBlock; ADelta, ANewLine: Integer): TMethodMove;
begin
  Result := Default(TMethodMove);
  Result.TypeName := ABlock.TypeName;
  Result.Name := ABlock.Name;
  Result.Line := ABlock.Header;
  Result.NewLine := ANewLine;
  Result.Size := ABlock.Last - ABlock.Header + 1;
  Result.Delta := ADelta;
  Result.Fixed := ABlock.Fixed;
  Result.Reason := ABlock.Reason;
end;

/// <summary>Rümpfe, die nicht stehen bleiben müssen.</summary>
function MovableOf(const ABlocks: TBlocks): TBlocks;
var
  mBlock: TBlock;
begin
  Result := nil;
  for mBlock in ABlocks do
  begin
    if not mBlock.Fixed then
    begin
      Result := Result + [mBlock];
    end;
  end;
end;

end.
