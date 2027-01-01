/// <summary>Regeln für DUnitX-Tests.</summary>
/// <remarks>
///   dunitx-test-without-assert  [Test]- bzw. [TestCase]-Methode, die weder selbst noch über Methoden derselben
///                               Klasse oder Routinen der Unit eine Prüfung aufruft (#945): Sie ist immer grün.
///                               Freie Routinen anderer Units (AssertTextPair aus einer gemeinsamen Testunit) löst
///                               der Symbolindex auf; ihr Rumpf wird gelesen und ebenso durchsucht.
///                               Als Prüfung zählen Aufrufe nach "assertPatterns" (Vorgabe Assert.*, WillRaise*,
///                               Check*), System.Assert, TProperty.Check (Atlas.Testing.Properties, #2629) und
///                               Aufrufe an Klassen mit Assert im Namen (TRuleAssert.Reports). Tests mit
///                               [WillRaise] oder [Ignore] bleiben still.
///                               Korrekturen: Assert.Fail('Prüfung fehlt') als Platzhalter (zählt als Prüfung, ist aber
///                               rot, ein leerer Test gilt so nie als fertig; Assert.Pass zählt der Leckmonitor als
///                               Leck, #3321) oder Sprung zur Methode.
///   dunitx-assert-pass          Assert.Pass in einer Testunit (#3321), in Rules.Internals.Builtin.Testing.AssertPass.
///   dunitx-category-required    Testklasse ohne die Kategorie ihres Moduls (#2747), in
///                               Rules.Internals.Builtin.Testing.CategoryRequired.
///   unit-without-test           Unit mit Logik ohne Testunit, Testunit nicht im Testprogramm (#2748), in
///                               Rules.Internals.Builtin.Testing.UnitWithoutTest.
///   dunitx-fixed-sleep          Feste Wartezeit (Sleep) in einer Testmethode (#2408), in
///   Rules.Internals.Builtin.Testing.FixedSleep.
///   dunitx-willraise-any        Assert.WillRaise ohne Ausnahmeklasse bzw. WillRaiseAny (#2407), in
///                               Rules.Internals.Builtin.Testing.WillRaise.
///   dunitx-areequal-length      Assert.AreEqual mit Ganzzahl und Length eines dynamischen Arrays bzw. NativeInt
///                               (#1937, wie E2532), in Rules.Internals.Builtin.Testing.AreEqual.
///   dunitx-testcase-mismatch    [TestCase] passt nicht zu den Parametern der Methode (#1882), in
///                               Rules.Internals.Builtin.Testing.TestCases.
///   dunitx-fixture-not-registered  Testklasse nie registriert bzw. Unit in keinem Testprojekt (#1882), in
///                               Rules.Internals.Builtin.Testing.Registration.
///   dunitx-istrue-equality      Assert.IsTrue(A = B) statt AreEqual bzw. IsNull (#1780), in
///                               Rules.Internals.Builtin.Testing.Asserts.
///   dunitx-swapped-expected     Erwarteter und erhaltener Wert vertauscht (#1780), ebenda.
///   dunitx-setup-not-torn-down  Feld im Setup erzeugt, im TearDown nicht freigegeben (#1781), in
///                               Rules.Internals.Builtin.Testing.TearDown.
///   dunitx-ignore-without-reason  [Ignore] ohne Begründung (#154), in Rules.Internals.Builtin.Testing.Attributes.
///   dunitx-category-empty       [Category] ohne Namen (#154), ebenda.
///   dunitx-fixture-without-test  [TestFixture] ohne einen einzigen Test (#154), ebenda.
///   dunitx-duplicate-attribute  Dasselbe DUnitX-Attribut doppelt an einer Methode (#154), ebenda.
///   dunitx-leak-monitor         Testprogramm ohne Leckmonitor von DUnitX (#1774), in
///                               Rules.Internals.Builtin.Testing.LeakMonitor.</remarks>
unit Rules.Internals.Builtin.Testing;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry;

type
  TDUnitXTestWithoutAssertRule = class(TInterfacedObject, IRule)
  public
    /// <summary>Vorgabe von "assertPatterns": Assert.*, WillRaise*, Check*.</summary>
    class function DefaultPatterns: TArray<string>; static;
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Zählt der Aufruf AChain (z. B. Assert.AreEqual, TRuleAssert.Reports) als Prüfung?</summary>
    class function IsAssertion(const AChain: string; const APatterns: TArray<string>): Boolean; static;
  end;

/// <summary>Trägt die 17 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterTestingRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Glob,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.Attributes,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Testing.AreEqual,
  Rules.Internals.Builtin.Testing.AssertPass,
  Rules.Internals.Builtin.Testing.CategoryRequired,
  Rules.Internals.Builtin.Testing.UnitWithoutTest,
  Rules.Internals.Builtin.Testing.FixedSleep,
  Rules.Internals.Builtin.Testing.WillRaise,
  Rules.Internals.Builtin.Testing.Asserts,
  Rules.Internals.Builtin.Testing.TestCases,
  Rules.Internals.Builtin.Testing.Registration,
  Rules.Internals.Builtin.Testing.TearDown,
  Rules.Internals.Builtin.Testing.Attributes,
  Rules.Internals.Builtin.Testing.LeakMonitor,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTestingText = (Title, InsertFail, JumpToMethod, ChecksNothing, MissingCheck);

const
  cTexts: array[TTestingText] of TAtlasText = (
    (De: 'DUnitX-Test ohne Assert'; En: 'DUnitX test without Assert'),
    (De: 'Assert.Fail(...) als Platzhalter einfügen'; En: 'Insert Assert.Fail(...) as placeholder'),
    (De: 'Zur Methode springen'; En: 'Go to method'),
    (De: 'Der Test prüft nichts; er ist immer grün.'; En: 'The test checks nothing; it is always green.'),
    (De: 'Prüfung fehlt'; En: 'Check missing'));

{$SCOPEDENUMS OFF}

const
  cDUnitXTestWithoutAssertRuleId = 'dunitx-test-without-assert';

type
  /// <summary>Prüft die freie Routine AName einer anderen Unit etwas? False, wenn sie unbekannt ist.</summary>
  TAssertsElsewhere = function(const AName: string): Boolean of object;

  /// <summary>Sucht in den Routinen einer Unit nach Prüfungen: Code-Tokens ohne Kommentare und alle Routinen,
  /// auch lokale (ein Test prüft oft in einer eigenen Hilfsroutine).</summary>
  TAssertSearch = class
  private
    FTokens: TArray<TPascalToken>;
    FCode: TArray<Integer>;
    FRoutines: TArray<TSyntaxNode>;
    FPatterns: TArray<string>;
    FElsewhere: TAssertsElsewhere;
    function Token(APosition: Integer): TPascalToken;
    function IsWord(APosition: Integer): Boolean;
    /// <summary>Beginnt an APosition innerhalb von ABlock eine Punktkette (Bezeichner, nicht hinter einem Punkt)?
    /// </summary>
    function ChainStart(APosition: Integer; ABlock: TSyntaxNode): Boolean;
    /// <summary>Punktkette ab APosition: Assert.AreEqual, Self.Pruefen, TRuleAssert.Reports.</summary>
    function ChainAt(APosition: Integer): string;
    /// <summary>Zählt der Aufruf AChain als Prüfung, selbst oder über die aufgerufene Routine?</summary>
    function ChainAsserts(const AChain, AClassName: string; var AVisited: TArray<TSyntaxNode>): Boolean;
    class function Visited(ARoutine: TSyntaxNode; const AVisited: TArray<TSyntaxNode>): Boolean; static;
  public
    /// <summary>AElsewhere = nil: Aufrufe in andere Units zählen nicht.</summary>
    constructor Create(ATree: TSyntaxTree; const APatterns: TArray<string>; const AElsewhere: TAssertsElsewhere);
    function FindRoutine(const AName: string): TSyntaxNode;
    /// <summary>Prüft ARoutine etwas, selbst oder über eine aufgerufene Methode von AClassName, eine Routine
    /// der Unit oder (über AElsewhere) eine freie Routine einer anderen Unit?</summary>
    function Asserts(ARoutine: TSyntaxNode; const AClassName: string; var AVisited: TArray<TSyntaxNode>): Boolean;
  end;

  /// <summary>Freie Routinen anderer Units über den Symbolindex: Datei lesen, Rumpf durchsuchen. Je Name nur
  /// einmal; von dort aus zählen nur Routinen derselben Unit (keine Kette über weitere Units).</summary>
  TAssertsInOtherUnits = class
  private
    FIndex: ISymbolIndex;
    FSourceOf: TPascalSourceFunc;
    FReadFile: TRuleFileReader;
    FFileName: string;
    FUnitName: string;
    FPatterns: TArray<string>;
    FKnown: TDictionary<string, Boolean>;
    function Search(const AName: string): Boolean;
    function SearchIn(const ALocation: TSymbolLocation): Boolean;
    /// <summary>Freie Routine aus dem interface-Teil einer anderen Unit?</summary>
    function IsCandidate(const ALocation: TSymbolLocation): Boolean;
  public
    constructor Create(const AContext: TRuleContext; const APatterns: TArray<string>);
    destructor Destroy; override;
    function Asserts(const AName: string): Boolean;
  end;

{ TAssertSearch }

constructor TAssertSearch.Create(ATree: TSyntaxTree; const APatterns: TArray<string>;
  const AElsewhere: TAssertsElsewhere);
var
  mIndex: Integer;
begin
  inherited Create;
  FTokens := ATree.Tokens;
  FCode := nil;
  for mIndex := 0 to High(FTokens) do
  begin
    if not (FTokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      FCode := FCode + [mIndex];
    end;
  end;
  FPatterns := APatterns;
  FElsewhere := AElsewhere;
  FRoutines := TSyntaxNodes.OfKind(ATree.Root, TSyntaxKind.RoutineDecl);
end;

function TAssertSearch.Token(APosition: Integer): TPascalToken;
begin
  Result := FTokens[FCode[APosition]];
end;

function TAssertSearch.IsWord(APosition: Integer): Boolean;
begin
  Result := (APosition >= 0) and (APosition <= High(FCode)) and
    (Token(APosition).Kind = TPascalTokenKind.Identifier);
end;

function TAssertSearch.ChainStart(APosition: Integer; ABlock: TSyntaxNode): Boolean;
begin
  Result := (Token(APosition).Offset >= ABlock.StartOffset) and (Token(APosition).Offset < ABlock.EndOffset) and
    IsWord(APosition) and not ((APosition > 0) and Token(APosition - 1).IsSymbol('.'));
end;

function TAssertSearch.ChainAt(APosition: Integer): string;
var
  mLast: Integer;
begin
  Result := Token(APosition).Text;
  mLast := APosition;
  while (mLast + 2 <= High(FCode)) and Token(mLast + 1).IsSymbol('.') and IsWord(mLast + 2) do
  begin
    Inc(mLast, 2);
    Result := Result + '.' + Token(mLast).Text;
  end;
end;

function TAssertSearch.ChainAsserts(const AChain, AClassName: string; var AVisited: TArray<TSyntaxNode>): Boolean;
var
  mName: string;
  mCallee: TSyntaxNode;
begin
  if TDUnitXTestWithoutAssertRule.IsAssertion(AChain, FPatterns) then
  begin
    Exit(True);
  end;
  mName := AChain;
  if StartsText('Self.', mName) then
  begin
    mName := Copy(mName, 6, MaxInt);
  end;
  // Aufrufe an andere Objekte (FImport.Laden) verfolgt die Regel nicht.
  if Pos('.', mName) > 0 then
  begin
    Exit(False);
  end;
  mCallee := FindRoutine(AClassName + '.' + mName);
  if mCallee = nil then
  begin
    mCallee := FindRoutine(mName);
  end;
  if mCallee <> nil then
  begin
    Result := Asserts(mCallee, AClassName, AVisited);
  end
  else
  begin
    Result := Assigned(FElsewhere) and FElsewhere(mName);
  end;
end;

class function TAssertSearch.Visited(ARoutine: TSyntaxNode; const AVisited: TArray<TSyntaxNode>): Boolean;
var
  mVisited: TSyntaxNode;
begin
  Result := False;
  for mVisited in AVisited do
  begin
    if mVisited = ARoutine then
    begin
      Exit(True);
    end;
  end;
end;

function TAssertSearch.FindRoutine(const AName: string): TSyntaxNode;
var
  mRoutine: TSyntaxNode;
begin
  // Nur Routinen mit Rumpf: Die Deklaration im interface-Teil (procedure PruefePaar;) hat keinen.
  for mRoutine in FRoutines do
  begin
    if SameText(mRoutine.Name, AName) and (mRoutine.FindChild(TSyntaxKind.Block) <> nil) then
    begin
      Exit(mRoutine);
    end;
  end;
  Result := nil;
end;

function TAssertSearch.Asserts(ARoutine: TSyntaxNode; const AClassName: string;
  var AVisited: TArray<TSyntaxNode>): Boolean;
var
  mBlock: TSyntaxNode;
  mPosition: Integer;
begin
  Result := False;
  if Visited(ARoutine, AVisited) then
  begin
    Exit;
  end;
  AVisited := AVisited + [ARoutine];
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  if mBlock = nil then
  begin
    Exit;
  end;
  for mPosition := 0 to High(FCode) do
  begin
    if ChainStart(mPosition, mBlock) and ChainAsserts(ChainAt(mPosition), AClassName, AVisited) then
    begin
      Exit(True);
    end;
  end;
end;

{ TAssertsInOtherUnits }

constructor TAssertsInOtherUnits.Create(const AContext: TRuleContext; const APatterns: TArray<string>);
begin
  inherited Create;
  FIndex := AContext.Index;
  FReadFile := AContext.ReadFile;
  FSourceOf := AContext.SourceOf;
  FFileName := AContext.FileName;
  FUnitName := AContext.UnitName;
  FPatterns := APatterns;
  FKnown := TDictionary<string, Boolean>.Create;
end;

destructor TAssertsInOtherUnits.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TAssertsInOtherUnits.Search(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  Result := False;
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if IsCandidate(mLocation) and SearchIn(mLocation) then
    begin
      Exit(True);
    end;
  end;
end;

function TAssertsInOtherUnits.SearchIn(const ALocation: TSymbolLocation): Boolean;
var
  mData: TBytes;
  mFormat: TFileFormat;
  mTree: TSyntaxTree;
  mSearch: TAssertSearch;
  mRoutine: TSyntaxNode;
  mVisited: TArray<TSyntaxNode>;
begin
  Result := False;
  if not FReadFile(ALocation.FileName, mData) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(ALocation.FileName, TFileEncoding.Decode(mData, mFormat), FSourceOf);
  try
    mSearch := TAssertSearch.Create(mTree, FPatterns, nil);
    try
      mRoutine := mSearch.FindRoutine(ALocation.Symbol.Name);
      mVisited := nil;
      Result := (mRoutine <> nil) and mSearch.Asserts(mRoutine, '', mVisited);
    finally
      mSearch.Free;
    end;
  finally
    mTree.Free;
  end;
end;

function TAssertsInOtherUnits.IsCandidate(const ALocation: TSymbolLocation): Boolean;
begin
  Result := (ALocation.Symbol.Kind = TIndexSymbolKind.Routine) and (ALocation.Symbol.Container = '') and
    ALocation.Symbol.InInterface and not SameText(ALocation.UnitName, FUnitName) and
    not TPathKeys.Same(ALocation.FileName, FFileName);
end;

function TAssertsInOtherUnits.Asserts(const AName: string): Boolean;
var
  mKey: string;
begin
  if (FIndex = nil) or not Assigned(FReadFile) then
  begin
    Exit(False);
  end;
  mKey := UpperCase(AName);
  if FKnown.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := Search(AName);
  FKnown.Add(mKey, Result);
end;

/// <summary>[Test] oder [TestCase], aber nicht [Ignore], [WillRaise] oder [WillRaiseAny].</summary>
function IsCheckedTest(const ANames: TArray<string>): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if MatchText(mName, ['Ignore', 'WillRaise', 'WillRaiseAny']) then
    begin
      Exit(False);
    end;
    if MatchText(mName, ['Test', 'TestCase']) then
    begin
      Result := True;
    end;
  end;
end;

type
  /// <summary>Eine Prüfung einer Datei auf Tests, die nichts prüfen.</summary>
  TTestWithoutAssertScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Zeilen der Datei.</summary>
    FLines: TArray<string>;
    /// <summary>Zeilenumbruch der Datei.</summary>
    FLineBreak: string;
    /// <summary>Sucht Prüfungen in einer Routine und in dem, was sie aufruft.</summary>
    FSearch: TAssertSearch;
    /// <summary>Bereich des Methodennamens im Kopf AHeader; ohne Fund der ganze Kopf.</summary>
    function NameRange(AHeader: TSyntaxNode): TTextRange;
    /// <summary>"Assert.Fail('Prüfung fehlt');" vor das "end" des Rumpfs, wenn es allein in seiner Zeile
    /// steht.</summary>
    function FailEdit(ABlock: TSyntaxNode; out AEdit: TTextEdit): Boolean;
    /// <summary>Meldet die Testmethode AHeader der Klasse AClassName, wenn ihr Rumpf nichts prüft.</summary>
    procedure CheckMethod(const AClassName: string; AHeader: TSyntaxNode);
    /// <summary>Prüft die Testmethoden der Klasse AClass mit dem Namen AClassName.</summary>
    procedure CheckClass(const AClassName: string; AClass: TSyntaxNode);
    /// <summary>Prüft jede Klasse unter ARoot. Iterativ, denn tiefe Bäume sprengen sonst den Stapel.</summary>
    procedure Visit(ARoot: TSyntaxNode);
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die Datei, wenn darin das Wort Test vorkommt.</summary>
    procedure Run;
  end;

{ TTestWithoutAssertScan }

constructor TTestWithoutAssertScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TTestWithoutAssertScan.NameRange(AHeader: TSyntaxNode): TTextRange;
var
  mToken: TPascalToken;
begin
  Result := TTextRange.Create(AHeader.StartPos, AHeader.EndPos);
  for mToken in FContext.Tree.Tokens do
  begin
    if (mToken.Offset >= AHeader.StartOffset) and (mToken.Offset < AHeader.EndOffset) and
      (mToken.Kind = TPascalTokenKind.Identifier) and SameText(mToken.Text, AHeader.Name) then
    begin
      Exit(TTextRange.Create(mToken.StartPos, mToken.EndPos));
    end;
  end;
end;

function TTestWithoutAssertScan.FailEdit(ABlock: TSyntaxNode; out AEdit: TTextEdit): Boolean;
var
  mLine: Integer;
  mIndent: string;
begin
  Result := False;
  mLine := ABlock.EndPos.Line;
  if (mLine > High(FLines)) or (ABlock.EndPos.Line = ABlock.StartPos.Line) or
    (Trim(Copy(FLines[mLine], 1, ABlock.EndPos.Character - 3)) <> '') then
  begin
    Exit;
  end;
  mIndent := TTextLines.IndentOf(FLines[mLine]);
  AEdit := TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0), mIndent + '  Assert.Fail(' +
    QuotedStr(cTexts[TTestingText.MissingCheck].Text) + ');' + FLineBreak);
  Result := True;
end;

procedure TTestWithoutAssertScan.CheckMethod(const AClassName: string; AHeader: TSyntaxNode);
var
  mBody, mBlock: TSyntaxNode;
  mVisited: TArray<TSyntaxNode>;
  mFixes: TArray<TRuleFix>;
  mEdit: TTextEdit;
  mFix: TRuleFix;
begin
  mBody := FSearch.FindRoutine(AClassName + '.' + AHeader.Name);
  if mBody = nil then
  begin
    Exit;
  end;
  mVisited := nil;
  if FSearch.Asserts(mBody, AClassName, mVisited) then
  begin
    Exit;
  end;
  mFixes := nil;
  mBlock := mBody.FindChild(TSyntaxKind.Block);
  if (mBlock <> nil) and FailEdit(mBlock, mEdit) then
  begin
    mFix := TRuleFix.Create(cTexts[TTestingText.InsertFail].Text, [mEdit]);
    mFix.Alternative := True;
    mFixes := mFixes + [mFix];
  end;
  mFix := TRuleFix.Jump(cTexts[TTestingText.JumpToMethod].Text, mBody.StartPos);
  mFix.Alternative := True;
  mFixes := mFixes + [mFix];
  FReport.Add(NameRange(AHeader), cTexts[TTestingText.ChecksNothing].Text, mFixes);
end;

procedure TTestWithoutAssertScan.CheckClass(const AClassName: string; AClass: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    mChild := AClass[mIndex];
    if mChild.Kind = TSyntaxKind.Attribute then
    begin
      mNames := mNames + TAttributes.Names(mChild);
      Continue;
    end;
    if (mChild.Kind = TSyntaxKind.RoutineHeader) and IsCheckedTest(mNames) then
    begin
      CheckMethod(AClassName, mChild);
    end;
    mNames := nil;
  end;
end;

procedure TTestWithoutAssertScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mBody: TSyntaxNode;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.TypeDecl then
      begin
        mBody := mNode.FindChild(TSyntaxKind.ClassType);
        if mBody <> nil then
        begin
          CheckClass(mNode.Name, mBody);
        end;
        Continue;
      end;
      if mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.RoutineDecl] then
      begin
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TTestWithoutAssertScan.Run;
var
  mOtherUnits: TAssertsInOtherUnits;
  mPatterns: TArray<string>;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  // Ohne Attribut Test schweigt die Regel sofort.
  if not ContainsText(FContext.Text, 'Test') then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FContext.Text, FLineBreak);
  mPatterns := TRuleOptions.Strings(FContext.Options, 'assertPatterns', TDUnitXTestWithoutAssertRule.DefaultPatterns);
  mOtherUnits := TAssertsInOtherUnits.Create(FContext, mPatterns);
  try
    FSearch := TAssertSearch.Create(FContext.Tree, mPatterns, mOtherUnits.Asserts);
    try
      Visit(FContext.Tree.Root);
    finally
      FSearch.Free;
    end;
  finally
    mOtherUnits.Free;
  end;
end;

{ TDUnitXTestWithoutAssertRule }

class function TDUnitXTestWithoutAssertRule.DefaultPatterns: TArray<string>;
begin
  Result := ['Assert.*', 'WillRaise*', 'Check*'];
end;

function TDUnitXTestWithoutAssertRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDUnitXTestWithoutAssertRuleId, TRuleSeverity.Hint, cTexts[TTestingText.Title].Text);
end;

procedure TDUnitXTestWithoutAssertRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TTestWithoutAssertScan;
begin
  mScan := TTestWithoutAssertScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TDUnitXTestWithoutAssertRule.IsAssertion(const AChain: string;
  const APatterns: TArray<string>): Boolean;
var
  mPattern: string;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  // System.Assert(Bedingung) löst EAssertionFailed aus und lässt den Test scheitern.
  if SameText(AChain, 'Assert') or SameText(AChain, 'System.Assert') then
  begin
    Exit(True);
  end;
  // Eigenschaftstests der Vorlage Atlas.Testing.Properties (#2629): Check ruft Assert.Fail bei einem Gegenbeispiel.
  if SameText(AChain, 'TProperty.Check') then
  begin
    Exit(True);
  end;
  for mPattern in APatterns do
  begin
    if TTextGlob.Matches(mPattern, AChain) then
    begin
      Exit(True);
    end;
  end;
  // Eigene Prüfklassen: TRuleAssert.Reports, TJsonAssert.Equal.
  mParts := AChain.Split(['.']);
  for mIndex := 0 to High(mParts) - 1 do
  begin
    if ContainsText(mParts[mIndex], 'Assert') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure RegisterTestingRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TDUnitXTestWithoutAssertRule.Create);
  ARegistry.Register(TDUnitXAreEqualLengthRule.Create);
  ARegistry.Register(TDUnitXAssertPassRule.Create);
  ARegistry.Register(TDUnitXCategoryRequiredRule.Create);
  ARegistry.Register(TUnitWithoutTestRule.Create);
  ARegistry.Register(TDUnitXFixedSleepRule.Create);
  ARegistry.Register(TDUnitXWillRaiseAnyRule.Create);
  ARegistry.Register(TDUnitXTestCaseMismatchRule.Create);
  ARegistry.Register(TDUnitXFixtureNotRegisteredRule.Create);
  ARegistry.Register(TDUnitXIsTrueEqualityRule.Create);
  ARegistry.Register(TDUnitXSwappedExpectedRule.Create);
  ARegistry.Register(TDUnitXSetupNotTornDownRule.Create);
  ARegistry.Register(TDUnitXIgnoreWithoutReasonRule.Create);
  ARegistry.Register(TDUnitXCategoryEmptyRule.Create);
  ARegistry.Register(TDUnitXFixtureWithoutTestRule.Create);
  ARegistry.Register(TDUnitXDuplicateAttributeRule.Create);
  ARegistry.Register(TDUnitXLeakMonitorRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Testing', cTexts);

end.
