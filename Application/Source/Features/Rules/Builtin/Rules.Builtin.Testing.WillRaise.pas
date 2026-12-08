unit Rules.Builtin.Testing.WillRaise;

// Regel aus Rules.Builtin.Testing (#2407); angemeldet wird sie dort:
//   dunitx-willraise-any  Assert.WillRaise ohne Ausnahmeklasse (ein Argument oder Klasse nil) und Assert.WillRaiseAny
//                         in einer Unit mit DUnitX.TestFramework: Der Test ist auch bei einer Zugriffsverletzung oder
//                         einem EListError grün, obwohl der Code an ganz anderer Stelle abstürzt. Still bei
//                         Assert.WillRaise(Proc, EKlasse) und WillRaiseDescendant; bewusst „irgendeine Ausnahme“
//                         (Fuzz-Tests): // lsp-ignore: dunitx-willraise-any mit Begründung. Benannte Konstanten
//                         (cAny = nil) erkennt die Regel nicht. Korrektur: Besteht die anonyme Methode aus genau
//                         einem Aufruf einer Routine, deren Auslösungen die Raise-Analyse vollständig kennt
//                         (TRaiseAnalysis, auch über mehrere Ebenen), wird die Klasse eingesetzt: sicher bei genau
//                         einer, sonst je Klasse eine Alternative. Die Klasse muss in der Unit sichtbar sein.

interface

uses
  Rules.Contract;

const
  cDUnitXWillRaiseAnyRuleId = 'dunitx-willraise-any';

type
  TDUnitXWillRaiseAnyRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RaiseAnalysis,
  Atlas.Common.Semantics.RaisedExceptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Derived,
  Rules.TypedScope,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TWillRaiseText = (Title, NoClass, AnyException, UseClass);

const
  cTexts: array[TWillRaiseText] of TAtlasText = (
    (De: 'Erwartete Ausnahme ohne Klasse'; En: 'Expected exception without a class'),
    (De: 'Assert.WillRaise ohne Ausnahmeklasse ist auch bei jeder anderen Ausnahme grün (Zugriffsverletzung, ' +
      'EListError …). Die erwartete Klasse angeben.';
     En: 'Assert.WillRaise without an exception class is also green for every other exception (access violation, ' +
      'EListError …). Name the expected class.'),
    (De: 'Assert.WillRaiseAny ist bei jeder Ausnahme grün (Zugriffsverletzung, EListError …). Mit ' +
      'Assert.WillRaise und der erwarteten Klasse prüfen.';
     En: 'Assert.WillRaiseAny is green for every exception (access violation, EListError …). Check with ' +
      'Assert.WillRaise and the expected class.'),
    (De: '%s als erwartete Klasse angeben'; En: 'Expect %s'));

{$SCOPEDENUMS OFF}

const
  cFramework = 'DUnitX.TestFramework';
  cMaxClasses = 4;

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TWillRaiseCheck = class(TTypedExpressionRun)
  private
    FDerived: IRuleDerivedCache;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Kennzeichen der Gestalt: 0 = kein Befund, 1 = WillRaise ohne Klasse, 2 = WillRaise mit nil,
    /// 3 = WillRaiseAny.</summary>
    function ShapeOf(ACall: TSyntaxNode; out ATarget: TSyntaxNode): Integer;
    function SingleCallee(AMethod: TSyntaxNode): TSyntaxNode;
    function VisibleClass(const AName: string): Boolean;
    function RaisedClasses(AMethod: TSyntaxNode): TArray<string>;
    function FixesFor(ACall: TSyntaxNode; AShape: Integer; const AClasses: TArray<string>): TArray<TRuleFix>;
  protected
    procedure CheckCall(ACall: TSyntaxNode); override;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Bindet die Unit DUnitX.TestFramework ein?</summary>
function UsesFramework(const AContext: TRuleContext): Boolean;
var
  mReference: TUsesReference;
begin
  Result := False;
  for mReference in TPascalUses.References(AContext.Tree.Tokens) do
  begin
    if SameText(mReference.Name, cFramework) then
    begin
      Exit(True);
    end;
  end;
end;

{ TWillRaiseCheck }

constructor TWillRaiseCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FDerived := TRuleDerived.Open(AContext);
end;

function TWillRaiseCheck.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mData: TBytes;
  mFormat: TFileFormat;
begin
  Result := True;
  if SameText(AFileName, FContext.FileName) or SameText(AFileName, FContext.ResolverFileName) then
  begin
    AText := FContext.Text;
  end
  else if Assigned(FContext.ReadFile) and FContext.ReadFile(AFileName, mData) then
  begin
    AText := TFileEncoding.Decode(mData, mFormat);
  end
  else
  begin
    AText := '';
    Result := False;
  end;
end;

function TWillRaiseCheck.ShapeOf(ACall: TSyntaxNode; out ATarget: TSyntaxNode): Integer;
var
  mName: string;
begin
  Result := 0;
  ATarget := nil;
  if (ACall.ChildCount < 2) or not (ACall[0].Kind = TSyntaxKind.MemberAccess) or
    (ACall[0].FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  mName := StringReplace(FScope.Text(ACall[0]), ' ', '', [rfReplaceAll]);
  if SameText(mName, 'Assert.WillRaiseAny') then
  begin
    Result := 3;
  end
  else if SameText(mName, 'Assert.WillRaise') then
  begin
    if ACall.ChildCount = 2 then
    begin
      Result := 1;
    end
    else if (ACall.ChildCount >= 3) and SameText(FScope.Text(ACall[2]), 'nil') then
    begin
      Result := 2;
      ATarget := ACall[2];
    end;
  end;
end;

/// <summary>Der Aufruf, aus dem die anonyme Methode AMethod allein besteht; nil bei mehr oder anderem.</summary>
function TWillRaiseCheck.SingleCallee(AMethod: TSyntaxNode): TSyntaxNode;
var
  mBlock, mStatement: TSyntaxNode;
begin
  Result := nil;
  if AMethod.Kind <> TSyntaxKind.AnonymousMethod then
  begin
    Exit;
  end;
  mBlock := AMethod.FindChild(TSyntaxKind.Block);
  if (mBlock = nil) or (mBlock.ChildCount <> 1) then
  begin
    Exit;
  end;
  mStatement := mBlock[0];
  if (mStatement.Kind <> TSyntaxKind.CallStatement) or (mStatement.ChildCount <> 1) then
  begin
    Exit;
  end;
  Result := mStatement[0];
  if Result.Kind = TSyntaxKind.Call then
  begin
    Result := Result[0];
  end;
  if not (Result.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    (Result.FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Result := nil;
  end;
end;

/// <summary>Steht die Klasse AName unter diesem Namen in der Unit zur Verfügung?</summary>
function TWillRaiseCheck.VisibleClass(const AName: string): Boolean;
var
  mType: TResolvedSymbol;
begin
  Result := (AName <> '') and FScope.Resolver.ResolveTypeTextFrom(TRuleDerived.UnitIndex(FDerived, FContext), AName,
    mType) and not mType.Builtin;
end;

/// <summary>Klassen, die der einzige Aufruf der anonymen Methode auslösen kann; nil, wenn die Analyse nicht
/// vollständig ist, nichts oder zu viel findet.</summary>
function TWillRaiseCheck.RaisedClasses(AMethod: TSyntaxNode): TArray<string>;
var
  mCallee: TSyntaxNode;
  mCandidates: TArray<TResolvedSymbol>;
  mRaises: TRaisedExceptions;
  mItem: TRaisedException;
begin
  Result := nil;
  mCallee := SingleCallee(AMethod);
  if (mCallee = nil) or (FContext.Index = nil) then
  begin
    Exit;
  end;
  mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, mCallee);
  if (Length(mCandidates) <> 1) or mCandidates[0].Builtin or not FScope.DeclarationSure(mCandidates[0], mCallee) then
  begin
    Exit;
  end;
  mRaises := TRaiseAnalysis.Collect(TRaiseSource.Create(FScope.Resolver, FContext.Index, ReadText, nil, nil,
    TRaiseAnalysis.cDefaultDepth), mCandidates[0]);
  if not mRaises.IsComplete or (Length(mRaises.Items) = 0) or (Length(mRaises.Items) > cMaxClasses) then
  begin
    Exit;
  end;
  for mItem in mRaises.Items do
  begin
    if (mItem.Origin <> TRaiseOrigin.Statement) or not VisibleClass(mItem.ClassName) then
    begin
      Exit(nil);
    end;
    Result := Result + [mItem.ClassName];
  end;
end;

function TWillRaiseCheck.FixesFor(ACall: TSyntaxNode; AShape: Integer;
  const AClasses: TArray<string>): TArray<TRuleFix>;
var
  mClass: string;
  mEdits: TArray<TTextEdit>;
  mFix: TRuleFix;
begin
  Result := nil;
  for mClass in AClasses do
  begin
    mEdits := nil;
    case AShape of
      1:
        mEdits := [TTextEdit.Create(TTextRange.Create(ACall[1].EndPos, ACall[1].EndPos), ', ' + mClass)];
      2:
        mEdits := [TTextEdit.Create(TTextRange.Create(ACall[2].StartPos, ACall[2].EndPos), mClass)];
    else
      mEdits := [TTextEdit.Create(TTextRange.Create(ACall[0].StartPos, ACall[0].EndPos), 'Assert.WillRaise'),
        TTextEdit.Create(TTextRange.Create(ACall[1].EndPos, ACall[1].EndPos), ', ' + mClass)];
    end;
    mFix := TRuleFix.Create(cTexts[TWillRaiseText.UseClass].Fmt([mClass]), mEdits, Length(AClasses) = 1);
    mFix.Alternative := Length(AClasses) > 1;
    Result := Result + [mFix];
  end;
end;

procedure TWillRaiseCheck.CheckCall(ACall: TSyntaxNode);
var
  mShape: Integer;
  mTarget: TSyntaxNode;
  mText: TWillRaiseText;
begin
  mShape := ShapeOf(ACall, mTarget);
  if mShape = 0 then
  begin
    Exit;
  end;
  mText := TWillRaiseText.NoClass;
  if mShape = 3 then
  begin
    mText := TWillRaiseText.AnyException;
  end;
  FReport.Add(TTextRange.Create(ACall[0].StartPos, ACall[0].EndPos), cTexts[mText].Text, TRuleConfidence.High,
    FixesFor(ACall, mShape, RaisedClasses(ACall[1])));
end;

{ TDUnitXWillRaiseAnyRule }

function TDUnitXWillRaiseAnyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDUnitXWillRaiseAnyRuleId, TRuleSeverity.Hint, cTexts[TWillRaiseText.Title].Text);
end;

procedure TDUnitXWillRaiseAnyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TWillRaiseCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'WillRaise') or
    not UsesFramework(AContext) then
  begin
    Exit;
  end;
  mCheck := TWillRaiseCheck.Create(AContext, AReport);
  try
    mCheck.RunCalls;
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Testing.WillRaise', cTexts);

end.
