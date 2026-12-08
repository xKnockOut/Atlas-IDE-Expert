unit Rules.Builtin.Ownership.ConstInterfaceArgs;

// Leckregel für Objekte mit Referenzzählung an const-Interface-Parametern (#3324):
//   create-to-const-interface-param  Ein neues Objekt (TFoo.Create(...)) einer Klasse mit Referenzzählung wird direkt
//                                    an einen const-Parameter mit Interface-Typ übergeben. Bei const erhöht Delphi
//                                    den Zähler nicht: Das Objekt bleibt bei 0 und wird nie freigegeben (Leck, oder
//                                    eine Freigabe mitten im Aufruf, wenn die Routine das Interface weiterreicht und
//                                    wieder loslässt). Nur wenn der Rumpf den Parameter bloß liest: Hält ihn die
//                                    Routine in einem Feld oder gibt sie ihn weiter (Bind(…), Konstruktor), zählt die
//                                    Referenz dort und es ist kein Leck. Die Routine wird über den Index aufgelöst (auch in anderen
//                                    Units, bei Überladungen müssen alle in Frage kommenden Parameter const und
//                                    Interface sein). Still bei Parametern ohne const, mit var/out, bei
//                                    (T.Create as IFoo), bei Klassen ohne Referenzzählung (TComponent, eigenes
//                                    _AddRef) und bei nicht sicher aufgelösten Routinen. Korrektur (sicher): eine
//                                    Interface-Variable vor der Anweisung (var mFoo: IFoo := TFoo.Create;), wenn
//                                    die Anweisung ein Aufruf oder eine Zuweisung in einem begin-end-Block ist.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cCreateToConstInterfaceParamRuleId = 'create-to-const-interface-param';

type
  TCreateToConstInterfaceParamRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert create-to-const-interface-param.</summary>
procedure RegisterOwnershipConstInterfaceRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.ParamOwnership,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Derived,
  Rules.TypedScope,
  Rules.Builtin.TypeMismatch.ProcShapes,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConstInterfaceText = (Title, Leak, UseVariable);

const
  cTexts: array[TConstInterfaceText] of TAtlasText = (
    (De: 'Neues Objekt direkt an einen const-Interface-Parameter';
     En: 'New object passed directly to a const interface parameter'),
    (De: '%s geht an den const-Parameter %s (%s): Delphi zählt die Referenz nicht, das Objekt wird nie freigegeben. ' +
      'Erst einer Interface-Variablen zuweisen.';
     En: '%s is passed to the const parameter %s (%s): Delphi does not count the reference, the object is never ' +
      'released. Assign it to an interface variable first.'),
    (De: 'Interface-Variable %s anlegen'; En: 'Create interface variable %s'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Argument und der Parameter, den es füllt.</summary>
  TConstInterfaceTarget = record
    ParamName: string;
    TypeName: string;
  end;

  /// <summary>Eine Prüfung einer Datei.</summary>
  TConstInterfaceCheck = class(TTypedExpressionRun)
  private
    FDerived: IRuleDerivedCache;
    FAncestry: TAncestry;
    function ConstructedClass(AArgument: TSyntaxNode): string;
    function IsInterfaceParam(const ACandidate: TResolvedSymbol; const AParam: TSignatureParameter): Boolean;
    function OnlyRead(const ACandidate: TResolvedSymbol; AIndex: Integer): Boolean;
    function ParamAt(const ACandidate: TResolvedSymbol; AIndex, AArgCount: Integer;
      out AParam: TSignatureParameter): Boolean;
    function TargetOf(ACall: TSyntaxNode; AIndex: Integer; out ATarget: TConstInterfaceTarget): Boolean;
    function VisibleHere(const ATypeName: string): Boolean;
    function FreeName(ARoutine: TSyntaxNode; const ATypeName: string): string;
    function FixFor(ACall, AArgument: TSyntaxNode; const ATarget: TConstInterfaceTarget): TArray<TRuleFix>;
  protected
    procedure CheckCall(ACall: TSyntaxNode); override;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
  end;

/// <summary>Kommt AName in AText als ganzes Wort vor?</summary>
function HasWord(const AText, AName: string): Boolean;
var
  mPos: Integer;
begin
  Result := False;
  mPos := PosEx(AName, AText, 1);
  while (mPos > 0) and not Result do
  begin
    Result := ((mPos = 1) or not CharInSet(AText[mPos - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_'])) and
      ((mPos + Length(AName) > Length(AText)) or
      not CharInSet(AText[mPos + Length(AName)], ['A'..'Z', 'a'..'z', '0'..'9', '_']));
    mPos := PosEx(AName, AText, mPos + 1);
  end;
end;

{ TConstInterfaceCheck }

constructor TConstInterfaceCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FDerived := TRuleDerived.Open(AContext);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FDerived, AContext));
end;

destructor TConstInterfaceCheck.Destroy;
begin
  FAncestry.Free;
  inherited Destroy;
end;

/// <summary>Name der Klasse, wenn AArgument TFoo.Create(...) einer Klasse mit Referenzzählung ist; '' sonst.
/// </summary>
function TConstInterfaceCheck.ConstructedClass(AArgument: TSyntaxNode): string;
var
  mCallee: TSyntaxNode;
  mText: string;
  mDot: Integer;
  mClass: TSymbolLocation;
begin
  Result := '';
  // TFoo.Create ohne Klammern ist ein Elementzugriff, TFoo.Create(1) ein Aufruf davon.
  mCallee := AArgument;
  if (mCallee.Kind = TSyntaxKind.Call) and (mCallee.ChildCount > 0) then
  begin
    mCallee := mCallee[0];
  end;
  if (mCallee.Kind <> TSyntaxKind.MemberAccess) or (mCallee.FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  mText := StringReplace(FScope.Text(mCallee), ' ', '', [rfReplaceAll]);
  mDot := LastDelimiter('.', mText);
  if (mDot = 0) or not StartsText('Create', Copy(mText, mDot + 1, MaxInt)) then
  begin
    Exit;
  end;
  mText := Copy(mText, 1, mDot - 1);
  if FAncestry.FindClass(mText, mClass) and FAncestry.IsReferenceCounted(mText) then
  begin
    Result := mText;
  end;
end;

/// <summary>Ist der Typ des Parameters ein Interface (aufgelöst von der Unit der Routine aus)?</summary>
function TConstInterfaceCheck.IsInterfaceParam(const ACandidate: TResolvedSymbol;
  const AParam: TSignatureParameter): Boolean;
var
  mUnit: TUnitIndex;
  mType: TResolvedSymbol;
begin
  Result := (Trim(AParam.TypeName) <> '') and (TProcShapes.NormalizedModifier(AParam.Modifier) = 'const') and
    FScope.Resolver.DeclaringUnit(ACandidate, mUnit) and
    (FScope.Resolver.MemberNestedType(ACandidate, AParam.TypeName, mType) or
    FScope.Resolver.ResolveTypeTextFrom(mUnit, AParam.TypeName, mType)) and
    (mType.SymbolKind = TIndexSymbolKind.InterfaceType);
end;

/// <summary>Liest der Rumpf der Routine den Parameter AIndex nur (Zusammenfassung im Index), ohne ihn zu behalten?
/// Hält er ihn in einem Feld oder gibt ihn weiter, zählt die Referenz dort: kein Leck. Virtuelle Methoden und Routinen
/// ohne Zusammenfassung bleiben offen.</summary>
function TConstInterfaceCheck.OnlyRead(const ACandidate: TResolvedSymbol; AIndex: Integer): Boolean;
var
  mSummary: TParamSummary;
begin
  Result := not ACandidate.IsVirtual and TParamOwnership.Decode(ACandidate.ParamOwnership, AIndex, mSummary) and
    mSummary.OnlyRead;
end;

/// <summary>Parameter der Routine ACandidate an Stelle AIndex (0-basiert); False, wenn die Routine nicht mit
/// AArgCount Argumenten aufrufbar ist oder nicht fest steht.</summary>
function TConstInterfaceCheck.ParamAt(const ACandidate: TResolvedSymbol; AIndex, AArgCount: Integer;
  out AParam: TSignatureParameter): Boolean;
var
  mShape: TProcShape;
begin
  Result := False;
  if not (ACandidate.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine,
    TIndexSymbolKind.Constructor_]) or ACandidate.Builtin or (ACandidate.TypeParams <> '') or
    not TProcShapes.ParseShape(StringReplace(ACandidate.Signature, 'constructor', 'procedure', [rfIgnoreCase]), True,
    mShape) then
  begin
    Exit;
  end;
  Result := (AArgCount <= Length(mShape.Params)) and (AIndex < Length(mShape.Params));
  if Result then
  begin
    AParam := mShape.Params[AIndex];
  end;
end;

/// <summary>Parameter, den das Argument AIndex (0-basiert) von ACall füllt, wenn er in allen Überladungen, die mit
/// so vielen Argumenten aufrufbar sind, const und ein Interface ist.</summary>
function TConstInterfaceCheck.TargetOf(ACall: TSyntaxNode; AIndex: Integer;
  out ATarget: TConstInterfaceTarget): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mParam: TSignatureParameter;
  mFound: Boolean;
begin
  Result := False;
  ATarget := Default(TConstInterfaceTarget);
  mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACall[0]);
  mFound := False;
  for mCandidate in mCandidates do
  begin
    if ParamAt(mCandidate, AIndex, ACall.ChildCount - 1, mParam) then
    begin
      if not IsInterfaceParam(mCandidate, mParam) or not OnlyRead(mCandidate, AIndex) or
        not FScope.DeclarationSure(mCandidate, ACall[0]) then
      begin
        Exit;
      end;
      mFound := True;
      ATarget.ParamName := mParam.Name;
      ATarget.TypeName := Trim(mParam.TypeName);
    end
    else if not (mCandidate.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine,
      TIndexSymbolKind.Constructor_]) or mCandidate.Builtin then
    begin
      Exit;
    end;
  end;
  Result := mFound;
end;

/// <summary>Steht der Interface-Typ ATypeName unter diesem Namen auch in dieser Unit zur Verfügung?</summary>
function TConstInterfaceCheck.VisibleHere(const ATypeName: string): Boolean;
var
  mType: TResolvedSymbol;
begin
  Result := FScope.Resolver.ResolveTypeTextFrom(TRuleDerived.UnitIndex(FDerived, FContext), ATypeName, mType) and
    (mType.SymbolKind = TIndexSymbolKind.InterfaceType);
end;

/// <summary>Name für die neue Variable: m und der Typname ohne I (ICheckToken: mCheckToken), nicht in der Routine
/// ARoutine vorhanden.</summary>
function TConstInterfaceCheck.FreeName(ARoutine: TSyntaxNode; const ATypeName: string): string;
var
  mBase, mText: string;
  mNumber: Integer;
begin
  mBase := ATypeName;
  if (Length(mBase) > 1) and (mBase[1] = 'I') and CharInSet(mBase[2], ['A'..'Z']) then
  begin
    Delete(mBase, 1, 1);
  end;
  mText := '';
  if ARoutine <> nil then
  begin
    mText := FScope.Text(ARoutine);
  end;
  Result := 'm' + mBase;
  mNumber := 1;
  while HasWord(mText, Result) do
  begin
    Inc(mNumber);
    Result := 'm' + mBase + IntToStr(mNumber);
  end;
end;

/// <summary>Korrektur: var mFoo: IFoo := TFoo.Create; vor der Anweisung, das Argument durch mFoo ersetzt. Nur für
/// einen Aufruf oder eine Zuweisung als eigene Anweisung eines begin-end-Blocks, sonst keine.</summary>
function TConstInterfaceCheck.FixFor(ACall, AArgument: TSyntaxNode;
  const ATarget: TConstInterfaceTarget): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mName, mIndent, mBreak: string;
  mStart: TTextPosition;
begin
  Result := nil;
  mStatement := ACall;
  while (mStatement.Parent <> nil) and not (mStatement.Kind in [TSyntaxKind.CallStatement,
    TSyntaxKind.AssignStatement]) and (mStatement.Kind <> TSyntaxKind.Block) do
  begin
    mStatement := mStatement.Parent;
  end;
  if not (mStatement.Kind in [TSyntaxKind.CallStatement, TSyntaxKind.AssignStatement]) or
    (mStatement.Parent = nil) or (mStatement.Parent.Kind <> TSyntaxKind.Block) or not VisibleHere(ATarget.TypeName) then
  begin
    Exit;
  end;
  mName := FreeName(TSyntaxNodes.Enclosing(ACall, [TSyntaxKind.RoutineDecl]), ATarget.TypeName);
  mStart := mStatement.StartPos;
  mIndent := StringOfChar(' ', mStart.Character);
  mBreak := #10;
  if Pos(#13#10, FContext.Text) > 0 then
  begin
    mBreak := #13#10;
  end;
  Result := [TRuleFix.Create(cTexts[TConstInterfaceText.UseVariable].Fmt([mName]),
    [TTextEdit.Create(TTextRange.Create(mStart, mStart), 'var ' + mName + ': ' + ATarget.TypeName + ' := ' +
    FScope.Text(AArgument) + ';' + mBreak + mIndent),
    TTextEdit.Create(TTextRange.Create(AArgument.StartPos, AArgument.EndPos), mName)], True)];
end;

procedure TConstInterfaceCheck.CheckCall(ACall: TSyntaxNode);
var
  mIndex: Integer;
  mClass: string;
  mTarget: TConstInterfaceTarget;
begin
  if (ACall.ChildCount < 2) or not (ACall[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    (ACall[0].FindChild(TSyntaxKind.GenericArgs) <> nil) then
  begin
    Exit;
  end;
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    mClass := ConstructedClass(ACall[mIndex]);
    if (mClass <> '') and TargetOf(ACall, mIndex - 1, mTarget) then
    begin
      FReport.Add(TTextRange.Create(ACall[mIndex].StartPos, ACall[mIndex].EndPos),
        cTexts[TConstInterfaceText.Leak].Fmt([FScope.Text(ACall[mIndex]), mTarget.ParamName, mTarget.TypeName]),
        TRuleConfidence.Medium, FixFor(ACall, ACall[mIndex], mTarget));
    end;
  end;
end;

{ TCreateToConstInterfaceParamRule }

function TCreateToConstInterfaceParamRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCreateToConstInterfaceParamRuleId, TRuleSeverity.Warning,
    cTexts[TConstInterfaceText.Title].Text);
end;

procedure TCreateToConstInterfaceParamRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TConstInterfaceCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, '.Create') then
  begin
    Exit;
  end;
  mCheck := TConstInterfaceCheck.Create(AContext, AReport);
  try
    mCheck.RunCalls;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterOwnershipConstInterfaceRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TCreateToConstInterfaceParamRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Ownership.ConstInterfaceArgs', cTexts);

end.
