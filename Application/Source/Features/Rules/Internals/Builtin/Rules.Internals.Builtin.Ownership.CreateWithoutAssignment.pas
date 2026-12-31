/// <summary>Regel create-without-assignment: Objekt erzeugt und sofort verloren.</summary>
/// <remarks>
/// Regel create-without-assignment aus Rules.Internals.Builtin.Ownership (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.CreateWithoutAssignment;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TCreateWithoutAssignmentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Folgt AName der Namensregel für Typen (TName, EName)?</summary>
    class function LooksLikeType(const AName: string): Boolean; static;
    /// <summary>Name der lokalen Variablen für die Korrektur: TImportProtokoll → ImportProtokoll.</summary>
    class function VariableName(const ATypeName: string): string; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Glob,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Rules.Internals.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.Ownership.TryFinally,
  Rules.Internals.Builtin.Ownership.TokenScan,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Ownership.Shared,
  Atlas.Common.Severity.Contract;

const
  cCreateWithoutAssignmentRuleId = 'create-without-assignment';

{$SCOPEDENUMS ON}

type
  TCreatedKind = (Unknown, Plain, Component, Thread);

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Aufruf T.Create(…) als eigene Anweisung.</summary>
  TCreateCall = record
    /// <summary>Code-Positionen: Beginn, Klassenname, Punkt vor Create, erstes Token nach dem Aufruf.</summary>
    Position, ClassPosition, After, Next: Integer;
    HasArguments: Boolean;
    /// <summary>Erstes Argument, wenn es ein Name oder nil ist; sonst leer.</summary>
    FirstArgument: string;
  end;
  /// <summary>Prüft eine Datei auf create-without-assignment.</summary>
  TCreateWithoutAssignmentScan = class(TOwnershipTokenScan)
  private
    FSelfRegistering: TArray<string>;
    FAncestry: TAncestry;
    function IsSelfRegistering(const AClassName: string): Boolean;
    function KindOf(const AClassName: string): TCreatedKind;
    function AssignFix(ARoutine, AStatement: TSyntaxNode; const ATypeText: string; out AFix: TRuleFix): Boolean;
    function FindCreate(var ACall: TCreateCall): Boolean;
    function ScanArguments(var ACall: TCreateCall): Boolean;
    function CreateCallAt(AStatement: TSyntaxNode; out ACall: TCreateCall): Boolean;
    function IsLost(const ACall: TCreateCall): Boolean;
    function PassesItselfOut(const AClassName: string): Boolean;
    function ExpectedToRaise(AStatement: TSyntaxNode): Boolean;
    procedure ReportCreate(ARoutine, AStatement: TSyntaxNode; const ACall: TCreateCall);
    procedure CheckStatement(ARoutine, AStatement: TSyntaxNode);
    procedure VisitStatements(ARoutine, ANode: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
  public
    procedure Run;
  end;

{ TCreateWithoutAssignmentScan }
function TCreateWithoutAssignmentScan.IsSelfRegistering(const AClassName: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in FSelfRegistering do
  begin
    if TTextGlob.Matches(mPattern, AClassName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Art der Klasse über die Vorfahren in Datei und Index; Unknown, wenn die Kette vor TObject
/// abbricht.</summary>
function TCreateWithoutAssignmentScan.KindOf(const AClassName: string): TCreatedKind;
var
  mName: string;
  mDepth: Integer;
  mBody: TSyntaxNode;
begin
  Result := TCreatedKind.Unknown;
  // Records (TPoint.Create(1, 2)) belegen keinen Heap.
  mBody := TRoutineBody.TypeBody(FContext.Tree, AClassName);
  if (mBody <> nil) and (mBody.Kind = TSyntaxKind.RecordType) then
  begin
    Exit;
  end;
  mName := AClassName;
  mDepth := 0;
  while (mName <> '') and (mDepth < 64) do
  begin
    if SameText(mName, 'TComponent') then
    begin
      Exit(TCreatedKind.Component);
    end;
    if SameText(mName, 'TThread') then
    begin
      Exit(TCreatedKind.Thread);
    end;
    if SameText(mName, 'TObject') then
    begin
      Exit(TCreatedKind.Plain);
    end;
    mName := FAncestry.ParentOf(mName);
    Inc(mDepth);
  end;
end;

/// <summary>"Name := T.Create(…);" mit try/finally um die folgenden Anweisungen des Blocks.</summary>
function TCreateWithoutAssignmentScan.AssignFix(ARoutine, AStatement: TSyntaxNode; const ATypeText: string;
  out AFix: TRuleFix): Boolean;
var
  mName: string;
  mEdit: TTextEdit;
begin
  mName := TRoutineBody.UniqueName(FTokens,
    FContext.NewNames.Local(TCreateWithoutAssignmentRule.VariableName(ATypeText)));
  Result := TTryFinallyWrap.Create(FLines, FLineBreak, FContext.Formatting).Wrap(AStatement, mName + ' := ',
    mName + '.Free;', mEdit);
  if Result then
  begin
    AFix := TRuleFix.Create(cTexts[TOwnershipText.AssignAndFree].Fmt([mName]),
      [TRoutineBody.AddVariable(FContext.Text, ARoutine, mName, ATypeText, FContext.Formatting), mEdit]);
  end;
end;

/// <summary>Unit.TKlasse&lt;T&gt;.Create ab ACall.Position: Klassenname und Punkt vor Create.</summary>
function TCreateWithoutAssignmentScan.FindCreate(var ACall: TCreateCall): Boolean;
begin
  ACall.ClassPosition := ACall.Position;
  ACall.After := SkipGenericArgs(ACall.Position + 1);
  while IsSym(ACall.After, '.') and IsWord(ACall.After + 1) and not SameText(Token(ACall.After + 1).Text, 'Create') do
  begin
    ACall.ClassPosition := ACall.After + 1;
    ACall.After := SkipGenericArgs(ACall.After + 2);
  end;
  Result := IsSym(ACall.After, '.') and IsWord(ACall.After + 1) and SameText(Token(ACall.After + 1).Text, 'Create');
  ACall.Next := ACall.After + 2;
end;

/// <summary>Argumentliste nach Create: erstes Argument merken, ACall.Next dahinter; False bei offener
/// Klammer.</summary>
function TCreateWithoutAssignmentScan.ScanArguments(var ACall: TCreateCall): Boolean;
var
  mOpen, mClose: Integer;
begin
  Result := True;
  mOpen := ACall.Next;
  if not IsSym(mOpen, '(') then
  begin
    Exit;
  end;
  mClose := Closing(mOpen);
  if mClose < 0 then
  begin
    Exit(False);
  end;
  ACall.HasArguments := mClose > mOpen + 1;
  if ACall.HasArguments and (IsWord(mOpen + 1) or Token(mOpen + 1).IsKeyword('nil')) and
    (IsSym(mOpen + 2, ',') or IsSym(mOpen + 2, ')')) then
  begin
    ACall.FirstArgument := Token(mOpen + 1).Text;
  end;
  ACall.Next := mClose + 1;
end;

/// <summary>Ist AStatement ein Aufruf T.Create(…), der mit dem Aufruf endet?</summary>
function TCreateWithoutAssignmentScan.CreateCallAt(AStatement: TSyntaxNode; out ACall: TCreateCall): Boolean;
begin
  ACall := Default(TCreateCall);
  ACall.Position := CodeAt(AStatement.StartOffset);
  Result := IsWord(ACall.Position) and FindCreate(ACall) and ScanArguments(ACall);
  // Die Anweisung endet mit Create(…): nichts wird weitergegeben oder gespeichert.
  Result := Result and ((ACall.Next > High(FCode)) or (Token(ACall.Next).Offset >= AStatement.EndOffset));
end;

/// <summary>Bleibt das erzeugte Objekt ohne Besitzer? Komponenten mit Owner gibt der Owner frei; unbekannte
/// Klassen mit Argumenten tragen sich oft selbst ein. Mit Argumenten zählen nur bekannte Klassen ohne TComponent
/// und Aufrufe mit nil als Owner.</summary>
function TCreateWithoutAssignmentScan.IsLost(const ACall: TCreateCall): Boolean;
var
  mClassName: string;
  mKind: TCreatedKind;
begin
  mClassName := Token(ACall.ClassPosition).Text;
  mKind := KindOf(mClassName);
  if (not TCreateWithoutAssignmentRule.LooksLikeType(mClassName) and (mKind = TCreatedKind.Unknown)) or
    IsSelfRegistering(mClassName) or (mKind = TCreatedKind.Thread) then
  begin
    Exit(False);
  end;
  Result := not ACall.HasArguments or SameText(ACall.FirstArgument, 'nil') or ((mKind = TCreatedKind.Plain) and
    not MatchText(ACall.FirstArgument, ['Self', 'Owner', 'AOwner', 'Application']));
end;

/// <summary>Hat ein Konstruktor Create der Klasse AClassName einen var- oder out-Parameter? Dann gibt er das Objekt
/// selbst weiter.</summary>
function TCreateWithoutAssignmentScan.PassesItselfOut(const AClassName: string): Boolean;
var
  mSymbol: TIndexSymbol;
  mSignature: string;
begin
  for mSymbol in LocalAndIndexSymbols(FAncestry, FContext.Index, 'Create') do
  begin
    mSignature := ' ' + LowerCase(mSymbol.Signature).Replace('(', ' ').Replace(';', ' ').Replace(#9, ' ');
    if (mSymbol.Kind = TIndexSymbolKind.Constructor_) and
      (SameText(mSymbol.Container, AClassName) or EndsText('.' + AClassName, mSymbol.Container)) and
      (mSignature.Contains(' out ') or mSignature.Contains(' var ')) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Steht AStatement in einer anonymen Methode, die an Assert.WillRaise… geht? Dort soll Create
/// scheitern.</summary>
function TCreateWithoutAssignmentScan.ExpectedToRaise(AStatement: TSyntaxNode): Boolean;
var
  mNode, mCall: TSyntaxNode;
begin
  Result := False;
  mNode := AStatement.Parent;
  while (mNode <> nil) and (mNode.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    if mNode.Kind = TSyntaxKind.AnonymousMethod then
    begin
      mCall := mNode.Parent;
      while (mCall <> nil) and (mCall.Kind = TSyntaxKind.ParenExpr) do
      begin
        mCall := mCall.Parent;
      end;
      if (mCall <> nil) and (mCall.Kind = TSyntaxKind.Call) and (mCall.ChildCount > 0) and
        ContainsText(Copy(FContext.Text, mCall[0].StartOffset + 1, mCall[0].EndOffset - mCall[0].StartOffset),
        'WillRaise') then
      begin
        Exit(True);
      end;
    end;
    mNode := mNode.Parent;
  end;
end;

procedure TCreateWithoutAssignmentScan.ReportCreate(ARoutine, AStatement: TSyntaxNode; const ACall: TCreateCall);
var
  mTypeText: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  mTypeText := TextBetween(ACall.Position, ACall.After - 1);
  mFixes := nil;
  if AssignFix(ARoutine, AStatement, mTypeText, mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(TTextRange.Create(Token(ACall.Position).StartPos, Token(ACall.Next - 1).EndPos),
    cTexts[TOwnershipText.Lost].Fmt([mTypeText]), mFixes);
end;

procedure TCreateWithoutAssignmentScan.CheckStatement(ARoutine, AStatement: TSyntaxNode);
var
  mCall: TCreateCall;
begin
  if CreateCallAt(AStatement, mCall) and IsLost(mCall) and
    not (mCall.HasArguments and PassesItselfOut(Token(mCall.ClassPosition).Text)) and
    not ExpectedToRaise(AStatement) then
  begin
    ReportCreate(ARoutine, AStatement, mCall);
  end;
end;

procedure TCreateWithoutAssignmentScan.VisitStatements(ARoutine, ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.CallStatement then
      begin
        CheckStatement(ARoutine, mNode);
      end;
      // Lokale Routinen prüft Visit für sich.
      if (mNode <> ARoutine) and (mNode.Kind = TSyntaxKind.RoutineDecl) then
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

procedure TCreateWithoutAssignmentScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        VisitStatements(mNode, mNode);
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

procedure TCreateWithoutAssignmentScan.Run;
begin
  FSelfRegistering := TRuleOptions.Strings(FContext.Options, 'selfRegistering', nil);
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  try
    Visit(FContext.Tree.Root);
  finally
    FreeAndNil(FAncestry);
  end;
end;

{ TCreateWithoutAssignmentRule }
function TCreateWithoutAssignmentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCreateWithoutAssignmentRuleId, TRuleSeverity.Warning,
    cTexts[TOwnershipText.LostTitle].Text);
end;

procedure TCreateWithoutAssignmentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCreateWithoutAssignmentScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Create') then
  begin
    Exit;
  end;
  mScan := TCreateWithoutAssignmentScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TCreateWithoutAssignmentRule.LooksLikeType(const AName: string): Boolean;
begin
  Result := (Length(AName) >= 2) and CharInSet(AName[1], ['T', 'E']) and CharInSet(AName[2], ['A'..'Z']);
end;

class function TCreateWithoutAssignmentRule.VariableName(const ATypeName: string): string;
begin
  Result := ATypeName;
  if Pos('<', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('<', Result) - 1);
  end;
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  if LooksLikeType(Result) then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
  if Result = '' then
  begin
    Result := 'Objekt';
  end;
end;

end.
