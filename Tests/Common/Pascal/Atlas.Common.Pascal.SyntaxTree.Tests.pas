unit Atlas.Common.Pascal.SyntaxTree.Tests;

// Tests für den Besucher TSyntaxNode.Walk, die Suche
// TSyntaxNode.Search, die Baumtiefe TSyntaxTree.Depth/Deepest (#1094)
// und die Token-Suche FirstTokenFrom/IdentifierAt (#1323), PreOrder und die Suche
// nach Bezeichnern (IdentifierUses, UsedInNestedRoutine); der Handle für Verträge
// (TSyntaxTree.HandleOf/Of).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSyntaxTreeTests = class
  public
    [Test]
    procedure WalkVisitsAllNodesInTreeOrder;
    [Test]
    procedure WalkSkipsChildrenWhenVisitReturnsFalse;
    [Test]
    procedure DepthCountsLongestPath;
    /// <summary>Depth arbeitet ohne Rekursion und reicht mit wenig Stapel auch für sehr tiefe Bäume.</summary>
    [Test]
    procedure DepthOfDeepTreeNeedsLittleStack;
    [Test]
    procedure SearchFindsFirstMatchInTreeOrder;
    [Test]
    procedure SearchSkipLeavesOutChildren;
    /// <summary>Walk und Search arbeiten ohne Rekursion.</summary>
    [Test]
    procedure WalkAndSearchOfDeepTreeNeedLittleStack;
    [Test]
    procedure DeepestIsFirstNodeAtGreatestDepth;
    /// <summary>#1323: Anfang, Mitte und Ende eines Bezeichners, Leerraum dazwischen, hinter dem letzten Token.
    /// </summary>
    [Test]
    procedure IdentifierAtCases;
    /// <summary>#1323: Die binäre Suche liefert an jeder Position dasselbe wie die frühere lineare.</summary>
    [Test]
    procedure IdentifierAtMatchesLinearSearch;
    [Test]
    procedure FirstTokenFromMatchesLinearSearch;
    [Test]
    procedure FirstTokenOfMatchesLinearSearchOnCodeTokens;
    [Test]
    procedure PreOrderMatchesRecursiveOrder;
    [Test]
    procedure IdentifierUsesSkipMembersAfterDot;
    [Test]
    procedure IdentifierUsesOutsideNestedSkipsLocalRoutines;
    [Test]
    procedure UsedInNestedRoutineLooksIntoLocalRoutines;
    [Test]
    procedure WithoutNodeNothingIsFound;
    /// <summary>InnermostAt: der Typname eines Parameters liegt in der TypeReference, sein Name im Parameter
    /// (#1896); außerhalb aller Kinder der Knoten selbst.</summary>
    [Test]
    procedure InnermostAtFindsTypeReference;
    /// <summary>CodeLines (#4158): Zeilen mit Code ohne Leerzeilen, Kommentare, XML-Doku und Direktiven; im Bereich
    /// und ohne die ausgelassenen Knoten.</summary>
    [Test]
    procedure CodeLinesSkipCommentsDirectivesAndBlankLines;
    /// <summary>TypeDeclsNamed: alle Typdeklarationen eines Namens über die Tabelle statt Suche durch den Baum.
    /// </summary>
    [Test]
    procedure TypeDeclsNamedFindsEveryDeclaration;
  end;

  [TestFixture]
  TSyntaxTreeHandleTests = class
  public
    [Test]
    procedure TreeComesBack;
    /// <summary>Jeder Baum hat genau einen Handle: Verträge erkennen den Baum am Handle wieder.</summary>
    [Test]
    procedure SameTreeSameHandle;
    [Test]
    procedure NoTreeNoHandle;
    [Test]
    procedure ForeignHandleHasNoTree;
    /// <summary>Ein Handle, der den Baum überlebt, liefert nil statt eines freigegebenen Baums.</summary>
    [Test]
    procedure FreedTreeLeavesNoTree;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.SmallStack;

const
  cSource = 'unit A;'#10'interface'#10'implementation'#10 +
    'procedure P;'#10'var X: Integer;'#10'begin'#10'  X := 1;'#10'  if X > 0 then X := 2;'#10'end;'#10 +
    'procedure Q;'#10'begin'#10'end;'#10'end.';

procedure CollectRecursive(ANode: TSyntaxNode; AList: TList<TSyntaxNode>);
var
  mIndex: Integer;
begin
  AList.Add(ANode);
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    CollectRecursive(ANode.Children[mIndex], AList);
  end;
end;

function CountKind(ANode: TSyntaxNode; AKind: TSyntaxKind): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if ANode.Kind = AKind then
  begin
    Inc(Result);
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    Inc(Result, CountKind(ANode.Children[mIndex], AKind));
  end;
end;

const
  cUsesSource = 'unit A;'#10'interface'#10'implementation'#10 +
    'procedure P;'#10'var X: Integer;'#10 +
    '  procedure Inner;'#10'  begin'#10'    X := 3;'#10'  end;'#10 +
    'begin'#10'  X := 1;'#10'  Y.X := 2;'#10'  X.Z := 4;'#10'end;'#10'end.';

/// <summary>Routine AName im Baum unter ARoot; nil ohne.</summary>
function RoutineNamed(ARoot: TSyntaxNode; const AName: string): TSyntaxNode;
begin
  Result := ARoot.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and SameText(ANode.Name, AName) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
end;

/// <summary>Zeilen (0-basiert) der Knoten, durch Komma getrennt.</summary>
function LinesOf(const ANodes: TArray<TSyntaxNode>): string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  for mNode in ANodes do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(mNode.StartPos.Line);
  end;
end;

{ TSyntaxTreeTests }

procedure TSyntaxTreeTests.CodeLinesSkipCommentsDirectivesAndBlankLines;
const
  cCode =
    'unit C;'#10 +
    '/// <summary>Doku</summary>'#10 +
    '{ Kommentar'#10 +
    '  über zwei Zeilen }'#10 +
    ''#10 +
    'interface'#10 +
    '{$IFDEF X}'#10 +
    'const'#10 +
    '  A = 1; // dahinter'#10 +
    '{$ENDIF}'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    '  procedure Lokal;'#10 +
    '  begin'#10 +
    '  end;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mRoutine, mLocal: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(cCode);
  try
    Assert.AreEqual(12, mTree.CodeLines(0, MaxInt, nil), 'unit, interface, const, A, implementation und P');
    mRoutine := RoutineNamed(mTree.Root, 'P');
    mLocal := RoutineNamed(mTree.Root, 'Lokal');
    Assert.AreEqual(6, mTree.CodeLines(mRoutine.StartOffset, mRoutine.EndOffset, nil));
    Assert.AreEqual(3, mTree.CodeLines(mRoutine.StartOffset, mRoutine.EndOffset, [mLocal]), 'ohne die lokale Routine');
    Assert.AreEqual(0, mTree.CodeLines(0, 0, nil));
    Assert.AreEqual(12, mTree.UnitCodeLines, 'bis zum abschließenden end.');
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.TypeDeclsNamedFindsEveryDeclaration;
const
  cTypes =
    'unit T;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class;'#10 +
    '  TListe<T> = class'#10 +
    '  end;'#10 +
    '  TFoo = class'#10 +
    '  type'#10 +
    '    TInnen = record'#10 +
    '    end;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mFound: TArray<TSyntaxNode>;
begin
  mTree := TPascalParser.Parse(cTypes);
  try
    mFound := mTree.TypeDeclsNamed('tfoo');
    Assert.AreEqual(2, Integer(Length(mFound)), 'Vorwärtsdeklaration und Klasse');
    Assert.IsTrue(mFound[0].StartPos.Line < mFound[1].StartPos.Line, 'in Baumreihenfolge');
    Assert.AreEqual(1, Integer(Length(mTree.TypeDeclsNamed('TListe'))), 'generisch ohne Typparameter');
    Assert.AreEqual(1, Integer(Length(mTree.TypeDeclsNamed('TListe<T>'))), 'generisch mit Typparameter');
    Assert.AreEqual(1, Integer(Length(mTree.TypeDeclsNamed('TInnen'))), 'verschachtelt');
    Assert.AreEqual(0, Integer(Length(mTree.TypeDeclsNamed('TFehlt'))));
    Assert.AreEqual(Ord(TSyntaxKind.TypeDecl), Ord(mTree.TypeDeclsNamed('TInnen')[0].Kind));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.WalkVisitsAllNodesInTreeOrder;
var
  mTree: TSyntaxTree;
  mExpected, mVisited: TList<TSyntaxNode>;
  mIndex: Integer;
begin
  mTree := TPascalParser.Parse(cSource);
  mExpected := TList<TSyntaxNode>.Create;
  mVisited := TList<TSyntaxNode>.Create;
  try
    CollectRecursive(mTree.Root, mExpected);
    mTree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        mVisited.Add(ANode);
        Result := True;
      end);
    Assert.IsTrue(mExpected.Count > 10, 'Baum zu klein');
    Assert.AreEqual(mExpected.Count, mVisited.Count, 'Anzahl Knoten');
    Assert.AreSame(mTree.Root, mVisited[0], 'erster Knoten ist die Wurzel');
    for mIndex := 0 to mExpected.Count - 1 do
    begin
      Assert.AreSame(mExpected[mIndex], mVisited[mIndex], 'Reihenfolge an Stelle ' + IntToStr(mIndex));
    end;
  finally
    mVisited.Free;
    mExpected.Free;
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.WalkSkipsChildrenWhenVisitReturnsFalse;
var
  mTree: TSyntaxTree;
  mRoutines, mBlocks: Integer;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.IsTrue(CountKind(mTree.Root, TSyntaxKind.Block) > 0, 'Blöcke vorhanden');
    mRoutines := 0;
    mBlocks := 0;
    mTree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        if ANode.Kind = TSyntaxKind.RoutineDecl then
        begin
          Inc(mRoutines);
        end;
        if ANode.Kind = TSyntaxKind.Block then
        begin
          Inc(mBlocks);
        end;
        Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      end);
    Assert.AreEqual(2, mRoutines, 'Routinen besucht');
    Assert.AreEqual(0, mBlocks, 'keine Blöcke unter übersprungenen Routinen');
  finally
    mTree.Free;
  end;
end;

function RecursiveDepth(ANode: TSyntaxNode): Integer;
var
  mIndex, mChild: Integer;
begin
  Result := 1;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := RecursiveDepth(ANode.Children[mIndex]) + 1;
    if mChild > Result then
    begin
      Result := mChild;
    end;
  end;
end;

procedure TSyntaxTreeTests.DepthCountsLongestPath;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.AreEqual(RecursiveDepth(mTree.Root), mTree.Depth);
    // Gemerkt: der zweite Aufruf liefert dasselbe.
    Assert.AreEqual(RecursiveDepth(mTree.Root), mTree.Depth);
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.DepthOfDeepTreeNeedsLittleStack;
var
  mBuilder: TStringBuilder;
  mIndex, mDepth: Integer;
  mTree: TSyntaxTree;
  mFailure: string;
begin
  // Subtraktion bleibt linkslastig: 100000 Glieder ergeben über 100000 Ebenen.
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('program P; begin X := 1');
    for mIndex := 1 to 100000 do
    begin
      mBuilder.Append('-1');
    end;
    mBuilder.Append('; end.');
    mTree := TPascalParser.Parse(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
  try
    mDepth := 0;
    mFailure := TSmallStack.Run(128,
      procedure
      begin
        mDepth := mTree.Depth;
      end);
    Assert.AreEqual('', mFailure);
    Assert.IsTrue(mDepth > 100000, 'Tiefe ' + IntToStr(mDepth));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.SearchFindsFirstMatchInTreeOrder;
var
  mTree: TSyntaxTree;
  mAll: TList<TSyntaxNode>;
  mExpected, mFound: TSyntaxNode;
  mIndex, mVisits: Integer;
begin
  mTree := TPascalParser.Parse(cSource);
  mAll := TList<TSyntaxNode>.Create;
  try
    CollectRecursive(mTree.Root, mAll);
    mExpected := nil;
    for mIndex := mAll.Count - 1 downto 0 do
    begin
      if mAll[mIndex].Kind = TSyntaxKind.AssignStatement then
      begin
        mExpected := mAll[mIndex];
      end;
    end;
    Assert.IsNotNull(mExpected, 'Zuweisung vorhanden');
    mVisits := 0;
    mFound := mTree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Inc(mVisits);
        if ANode.Kind = TSyntaxKind.AssignStatement then
        begin
          Exit(TSyntaxSearchStep.Found);
        end;
        Result := TSyntaxSearchStep.Descend;
      end);
    Assert.AreSame(mExpected, mFound, 'erste Zuweisung in Baumreihenfolge');
    // Bis zum Treffer jeder Knoten genau einmal, danach keiner mehr.
    Assert.AreEqual(Integer(mAll.IndexOf(mExpected)) + 1, mVisits);
    Assert.IsNull(mTree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
      end), 'ohne Treffer nil');
  finally
    mAll.Free;
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.SearchSkipLeavesOutChildren;
var
  mTree: TSyntaxTree;
  mFound: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mFound := mTree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        if ANode.Kind = TSyntaxKind.RoutineDecl then
        begin
          Exit(TSyntaxSearchStep.Skip);
        end;
        if ANode.Kind = TSyntaxKind.Block then
        begin
          Exit(TSyntaxSearchStep.Found);
        end;
        Result := TSyntaxSearchStep.Descend;
      end);
    Assert.IsNull(mFound, 'alle Blöcke liegen in übersprungenen Routinen');
    // Auch die Wurzel selbst kann übersprungen werden.
    Assert.IsNull(mTree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Skip;
      end));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.WalkAndSearchOfDeepTreeNeedLittleStack;
var
  mBuilder: TStringBuilder;
  mIndex, mCount: Integer;
  mTree: TSyntaxTree;
  mFound: TSyntaxNode;
  mFailure: string;
begin
  // Wie DepthOfDeepTreeNeedsLittleStack: über 100000 Ebenen.
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('program P; begin X := 1');
    for mIndex := 1 to 100000 do
    begin
      mBuilder.Append('-2');
    end;
    mBuilder.Append('; end.');
    mTree := TPascalParser.Parse(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
  try
    mCount := 0;
    mFound := nil;
    mFailure := TSmallStack.Run(128,
      procedure
      begin
        mTree.Root.Walk(
          function(ANode: TSyntaxNode): Boolean
          begin
            if ANode.Kind = TSyntaxKind.Literal then
            begin
              Inc(mCount);
            end;
            Result := True;
          end);
        // Das erste Glied liegt ganz unten in der linkslastigen Kette.
        mFound := mTree.Root.Search(
          function(ANode: TSyntaxNode): TSyntaxSearchStep
          begin
            if (ANode.Kind = TSyntaxKind.Literal) and (ANode.Name = '1') then
            begin
              Exit(TSyntaxSearchStep.Found);
            end;
            Result := TSyntaxSearchStep.Descend;
          end);
      end);
    Assert.AreEqual('', mFailure);
    Assert.AreEqual(100001, mCount);
    Assert.IsNotNull(mFound, 'erstes Glied gefunden');
  finally
    mTree.Free;
  end;
end;

/// <summary>Zahl der Knoten von der Wurzel bis ANode (Wurzel = 1).</summary>
function LevelOf(ANode: TSyntaxNode): Integer;
var
  mNode: TSyntaxNode;
begin
  Result := 1;
  mNode := ANode;
  while mNode.Parent <> nil do
  begin
    Inc(Result);
    mNode := mNode.Parent;
  end;
end;

procedure TSyntaxTreeTests.DeepestIsFirstNodeAtGreatestDepth;
var
  mTree: TSyntaxTree;
  mAll: TList<TSyntaxNode>;
  mNode, mExpected: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(cSource);
  mAll := TList<TSyntaxNode>.Create;
  try
    CollectRecursive(mTree.Root, mAll);
    mExpected := nil;
    for mNode in mAll do
    begin
      if (mExpected = nil) and (LevelOf(mNode) = mTree.Depth) then
      begin
        mExpected := mNode;
      end;
    end;
    Assert.IsNotNull(mExpected, 'Knoten in größter Tiefe');
    Assert.AreSame(mExpected, mTree.Deepest, 'erster in Baumreihenfolge');
  finally
    mAll.Free;
    mTree.Free;
  end;
  // In einer linkslastigen Kette liegen die ersten beiden Glieder am tiefsten; gemeldet wird das erste.
  mTree := TPascalParser.Parse('program P; begin X := 1 - 2 - 3 - 4; end.');
  try
    Assert.AreEqual('1', mTree.Deepest.Name);
    Assert.AreEqual(LevelOf(mTree.Deepest), mTree.Depth);
  finally
    mTree.Free;
  end;
end;

const
  cTokenSource =
    'unit Probe;'#10 +
    'interface'#10 +
    'implementation'#10 +
    '{ Kommentar'#10 +
    '  über zwei Zeilen }'#10 +
    'procedure Lauf(AWert: Integer);'#10 +
    'const'#10 +
    '  cTab = ^C;'#10 +
    'var'#10 +
    '  mZeiger: ^Integer;'#10 +
    'begin'#10 +
    '  {$IFDEF DEBUG} Writeln(''Text mit Lauf''); {$ENDIF}'#10 +
    '  mZeiger^:=AWert+Ord(cTab);   // Ende'#10 +
    '  &begin.Foo(1).Bar[2] := Self.X;'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>Die frühere Suche von TNameResolver.TokenIndexAt: linear ab Dateianfang.</summary>
function LinearIdentifierAt(ATree: TSyntaxTree; const APosition: TTextPosition): Integer;
var
  mIndex: Integer;
  mToken: TPascalToken;
  function Compare(const A, B: TTextPosition): Integer;
  begin
    if A.Line <> B.Line then
    begin
      Result := A.Line - B.Line;
    end
    else
    begin
      Result := A.Character - B.Character;
    end;
  end;

begin
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    mToken := ATree.Tokens[mIndex];
    if Compare(mToken.StartPos, APosition) > 0 then
    begin
      Break;
    end;
    if (mToken.Kind = TPascalTokenKind.Identifier) and (Compare(APosition, mToken.EndPos) <= 0) then
    begin
      if ATree.IsControlCharPart(mIndex) then
      begin
        Exit(-1);
      end;
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Index des Tokens mit dem Text AText, das als AOccurrence-tes vorkommt (ab 1).</summary>
function TokenNamed(ATree: TSyntaxTree; const AText: string; AOccurrence: Integer): Integer;
var
  mCount, mIndex: Integer;
begin
  mCount := 0;
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    if ATree.Tokens[mIndex].Text = AText then
    begin
      Inc(mCount);
      if mCount = AOccurrence then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  Result := -1;
end;

procedure TSyntaxTreeTests.IdentifierAtCases;
var
  mTree: TSyntaxTree;
  mLauf, mWert: Integer;
  mStart, mEnd: TTextPosition;
begin
  mTree := TPascalParser.Parse(cTokenSource);
  try
    mLauf := TokenNamed(mTree, 'Lauf', 1);
    mStart := mTree.Tokens[mLauf].StartPos;
    mEnd := mTree.Tokens[mLauf].EndPos;
    Assert.AreEqual(mLauf, mTree.IdentifierAt(mStart), 'Anfang');
    Assert.AreEqual(mLauf, mTree.IdentifierAt(TTextPosition.Create(mStart.Line, mStart.Character + 2)), 'Mitte');
    Assert.AreEqual(mLauf, mTree.IdentifierAt(mEnd), 'direkt hinter dem Bezeichner');
    // "Lauf(AWert": Hinter Lauf steht die Klammer, AWert folgt danach.
    mWert := TokenNamed(mTree, 'AWert', 1);
    Assert.AreEqual(mWert, mTree.IdentifierAt(mTree.Tokens[mWert].StartPos));
    // "procedure Lauf": im Leerraum vor dem Bezeichner, direkt hinter einem Schlüsselwort.
    Assert.AreEqual(-1, mTree.IdentifierAt(TTextPosition.Create(mStart.Line, mStart.Character - 1)), 'Leerraum');
    // "AWert+Ord": Am Operator zwischen zwei Bezeichnern gewinnt der vordere.
    mWert := TokenNamed(mTree, 'AWert', 2);
    Assert.AreEqual(mWert, mTree.IdentifierAt(mTree.Tokens[mWert].EndPos));
    // C in ^C ist ein Zeichen, kein Name (#862).
    Assert.AreEqual(-1, mTree.IdentifierAt(mTree.Tokens[TokenNamed(mTree, 'C', 1)].StartPos), '^C');
    Assert.AreEqual(-1, mTree.IdentifierAt(TTextPosition.Create(40, 0)), 'hinter dem letzten Token');
  finally
    mTree.Free;
  end;
  mTree := TPascalParser.Parse('');
  try
    Assert.AreEqual(-1, mTree.IdentifierAt(TTextPosition.Create(0, 0)), 'leere Datei');
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.IdentifierAtMatchesLinearSearch;
var
  mTree: TSyntaxTree;
  mLines: TArray<string>;
  mLine, mCharacter, mChecked: Integer;
  mPosition: TTextPosition;
begin
  mTree := TPascalParser.Parse(cTokenSource);
  try
    mLines := cTokenSource.Split([#10]);
    mChecked := 0;
    // Jede Position jeder Zeile, zwei Zeichen über das Zeilenende hinaus, und zwei Zeilen hinter dem Ende.
    for mLine := 0 to Length(mLines) + 1 do
    begin
      for mCharacter := 0 to 42 do
      begin
        mPosition := TTextPosition.Create(mLine, mCharacter);
        Assert.AreEqual(LinearIdentifierAt(mTree, mPosition), mTree.IdentifierAt(mPosition),
          Format('Zeile %d, Zeichen %d', [mLine, mCharacter]));
        Inc(mChecked);
      end;
    end;
    Assert.IsTrue(mChecked > 500);
  finally
    mTree.Free;
  end;
  mLines := nil;
end;

procedure TSyntaxTreeTests.FirstTokenFromMatchesLinearSearch;
var
  mTree: TSyntaxTree;
  mOffset, mExpected: Integer;
begin
  mTree := TPascalParser.Parse(cTokenSource);
  try
    for mOffset := -1 to Length(cTokenSource) + 1 do
    begin
      mExpected := 0;
      while (mExpected <= High(mTree.Tokens)) and (mTree.Tokens[mExpected].Offset < mOffset) do
      begin
        Inc(mExpected);
      end;
      Assert.AreEqual(mExpected, mTree.FirstTokenFrom(mOffset), Format('Offset %d', [mOffset]));
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.FirstTokenOfMatchesLinearSearchOnCodeTokens;
var
  mTree: TSyntaxTree;
  mCode: TArray<TPascalToken>;
  mOffset, mExpected, mIndex: Integer;
begin
  // Auch auf einer Auswahl der Token (nur Code, ohne Kommentare und Direktiven) wie die lineare Suche (#1342).
  mTree := TPascalParser.Parse(cTokenSource);
  try
    mCode := nil;
    for mIndex := 0 to High(mTree.Tokens) do
    begin
      if not (mTree.Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
      begin
        mCode := mCode + [mTree.Tokens[mIndex]];
      end;
    end;
    Assert.IsTrue(Length(mCode) < Length(mTree.Tokens), 'Quelltext mit Kommentaren');
    Assert.AreEqual(0, TSyntaxTree.FirstTokenOf(nil, 5), 'leere Liste');
    for mOffset := -1 to Length(cTokenSource) + 1 do
    begin
      mExpected := 0;
      while (mExpected <= High(mCode)) and (mCode[mExpected].Offset < mOffset) do
      begin
        Inc(mExpected);
      end;
      Assert.AreEqual(mExpected, TSyntaxTree.FirstTokenOf(mCode, mOffset), Format('Offset %d', [mOffset]));
    end;
  finally
    mTree.Free;
  end;
  mCode := nil;
end;


procedure TSyntaxTreeTests.PreOrderMatchesRecursiveOrder;
var
  mTree: TSyntaxTree;
  mExpected: TList<TSyntaxNode>;
  mNodes: TArray<TSyntaxNode>;
  mIndex: Integer;
begin
  mTree := TPascalParser.Parse(cSource);
  mExpected := TList<TSyntaxNode>.Create;
  try
    CollectRecursive(mTree.Root, mExpected);
    mNodes := TSyntaxNode.PreOrder(mTree.Root);
    Assert.AreEqual(Integer(mExpected.Count), Integer(Length(mNodes)), 'Anzahl Knoten');
    for mIndex := 0 to mExpected.Count - 1 do
    begin
      Assert.AreSame(mExpected[mIndex], mNodes[mIndex], 'Reihenfolge an Stelle ' + IntToStr(mIndex));
    end;
  finally
    mNodes := nil;
    mExpected.Free;
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.IdentifierUsesSkipMembersAfterDot;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUsesSource);
  try
    // X := 3 in Inner, X := 1, X.Z; nicht Y.X.
    Assert.AreEqual('7,10,12', LinesOf(TSyntaxNode.IdentifierUses(RoutineNamed(mTree.Root, 'P'), 'x')));
    Assert.AreEqual('', LinesOf(TSyntaxNode.IdentifierUses(mTree.Root, 'Z')));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.IdentifierUsesOutsideNestedSkipsLocalRoutines;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUsesSource);
  try
    Assert.AreEqual('10,12', LinesOf(TSyntaxNode.IdentifierUsesOutsideNested(RoutineNamed(mTree.Root, 'P'), 'X')));
    // Die Wurzel selbst ist keine verschachtelte Routine.
    Assert.AreEqual('7', LinesOf(TSyntaxNode.IdentifierUsesOutsideNested(RoutineNamed(mTree.Root, 'Inner'), 'X')));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.UsedInNestedRoutineLooksIntoLocalRoutines;
var
  mTree: TSyntaxTree;
  mRoutine: TSyntaxNode;
begin
  mTree := TPascalParser.Parse(cUsesSource);
  try
    mRoutine := RoutineNamed(mTree.Root, 'P');
    Assert.IsTrue(TSyntaxNode.UsedInNestedRoutine(mRoutine, 'X'));
    Assert.IsFalse(TSyntaxNode.UsedInNestedRoutine(mRoutine, 'Y'));
    Assert.IsFalse(TSyntaxNode.UsedInNestedRoutine(RoutineNamed(mTree.Root, 'Inner'), 'X'));
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeTests.WithoutNodeNothingIsFound;
begin
  Assert.AreEqual(0, Integer(Length(TSyntaxNode.PreOrder(nil))));
  Assert.AreEqual(0, Integer(Length(TSyntaxNode.IdentifierUses(nil, 'X'))));
  Assert.AreEqual(0, Integer(Length(TSyntaxNode.IdentifierUsesOutsideNested(nil, 'X'))));
  Assert.IsFalse(TSyntaxNode.UsedInNestedRoutine(nil, 'X'));
end;

procedure TSyntaxTreeTests.InnermostAtFindsTypeReference;
const
  cHeader = 'unit A;'#10'interface'#10'procedure P(WParam: WPARAM);'#10'implementation'#10'end.';
var
  mTree: TSyntaxTree;
  mName, mType: Integer;
begin
  mTree := TPascalParser.Parse(cHeader);
  try
    mName := mTree.IdentifierAt(TTextPosition.Create(2, 13));
    mType := mTree.IdentifierAt(TTextPosition.Create(2, 21));
    Assert.AreEqual('WParam', mTree.Tokens[mName].Text);
    Assert.AreEqual('WPARAM', mTree.Tokens[mType].Text);
    Assert.AreEqual(Ord(TSyntaxKind.Parameter), Ord(mTree.InnermostAt(mTree.Tokens[mName].Offset).Kind));
    Assert.AreEqual(Ord(TSyntaxKind.TypeReference), Ord(mTree.InnermostAt(mTree.Tokens[mType].Offset).Kind));
    Assert.AreSame(mTree.Root, mTree.InnermostAt(-1));
  finally
    mTree.Free;
  end;
end;

type
  /// <summary>Handle, den nicht Pascal angelegt hat.</summary>
  TForeignHandle = class(TInterfacedObject, IPascalSyntaxTree);

const
  cHandleSource = 'unit U;'#10'interface'#10'implementation'#10'end.';

{ TSyntaxTreeHandleTests }

procedure TSyntaxTreeHandleTests.TreeComesBack;
var
  mTree: TSyntaxTree;
  mHandle: IPascalSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cHandleSource);
  try
    mHandle := TSyntaxTree.HandleOf(mTree);
    Assert.AreSame(mTree, TSyntaxTree.FromHandle(mHandle));
    mHandle := nil;
  finally
    mTree.Free;
  end;
end;

procedure TSyntaxTreeHandleTests.SameTreeSameHandle;
var
  mTree, mOther: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cHandleSource);
  mOther := TSyntaxTreeCache.Parse(cHandleSource);
  try
    Assert.AreSame(TSyntaxTree.HandleOf(mTree), TSyntaxTree.HandleOf(mTree), 'derselbe Baum');
    Assert.AreNotSame(TSyntaxTree.HandleOf(mTree), TSyntaxTree.HandleOf(mOther), 'anderer Baum');
  finally
    mOther.Free;
    mTree.Free;
  end;
end;

procedure TSyntaxTreeHandleTests.NoTreeNoHandle;
begin
  Assert.IsNull(TSyntaxTree.HandleOf(nil));
  Assert.IsNull(TSyntaxTree.FromHandle(nil));
end;

procedure TSyntaxTreeHandleTests.ForeignHandleHasNoTree;
var
  mHandle: IPascalSyntaxTree;
begin
  mHandle := TForeignHandle.Create;
  Assert.IsNull(TSyntaxTree.FromHandle(mHandle));
end;

procedure TSyntaxTreeHandleTests.FreedTreeLeavesNoTree;
var
  mTree: TSyntaxTree;
  mHandle: IPascalSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cHandleSource);
  mHandle := TSyntaxTree.HandleOf(mTree);
  mTree.Free;
  Assert.IsNull(TSyntaxTree.FromHandle(mHandle));
  mHandle := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TSyntaxTreeTests);
  TDUnitX.RegisterTestFixture(TSyntaxTreeHandleTests);

end.
