/// <summary>Regel generic-constraint-violated: Typargument verletzt eine Einschränkung.</summary>
/// <remarks>
/// Regel generic-constraint-violated aus Rules.Internals.Builtin.Generics (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Generics.GenericConstraintViolated;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.Calls,
  Rules.Internals.Builtin.Generics.Shared;

const
  cGenericConstraintViolatedRuleId = 'generic-constraint-violated';

type
  TGenericConstraintViolatedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Typparameter aus dem Text ab dem ersten "&lt;" bis zum passenden "&gt;"; leer ohne "&lt;".
    /// </summary>
    class function ParseParams(const AText: string): TArray<TGenericParam>; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Derived,
  Atlas.Text.Names,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract;

const
  cManagedBuiltins: array[0..6] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString', 'RawByteString',
    'Variant', 'OleVariant');

type
  /// <summary>Art eines Typarguments, soweit sie sicher feststeht.</summary>
  TArgumentKind = (Unknown, ClassArg, ValueArg, ManagedArg, InterfaceArg);

{ TGenericConstraintViolatedRule }
function TGenericConstraintViolatedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cGenericConstraintViolatedRuleId, TRuleSeverity.Error,
    cTexts[TGenericsText.ConstraintTitle].Text);
end;

/// <summary>Einschränkungen einer Gruppe, an Kommas auf oberster Ebene getrennt (IComparer&lt;T, U&gt; bleibt
/// ganz); class, record und constructor klein geschrieben.</summary>
function SplitConstraints(const AText: string): TArray<string>;
var
  mIndex, mDepth, mStart: Integer;
  mPart: string;
begin
  Result := nil;
  mDepth := 0;
  mStart := 1;
  for mIndex := 1 to Length(AText) + 1 do
  begin
    if (mIndex > Length(AText)) or ((AText[mIndex] = ',') and (mDepth = 0)) then
    begin
      mPart := Trim(Copy(AText, mStart, mIndex - mStart));
      if MatchText(mPart, cKeywords) then
      begin
        mPart := LowerCase(mPart);
      end;
      if mPart <> '' then
      begin
        Result := Result + [mPart];
      end;
      mStart := mIndex + 1;
    end
    else if AText[mIndex] = '<' then
    begin
      Inc(mDepth);
    end
    else if AText[mIndex] = '>' then
    begin
      Dec(mDepth);
    end;
  end;
end;

/// <summary>Namen der Gruppe "T, U: Einschränkungen" ohne leere; AConstraints: der Text hinter dem
/// Doppelpunkt.</summary>
function GroupNames(const AGroup: string; out AConstraints: string): TArray<string>;
var
  mColon: Integer;
  mNames, mPart: string;
begin
  mColon := Pos(':', AGroup);
  mNames := AGroup;
  AConstraints := '';
  if mColon > 0 then
  begin
    mNames := Copy(AGroup, 1, mColon - 1);
    AConstraints := Copy(AGroup, mColon + 1, MaxInt);
  end;
  Result := nil;
  for mPart in mNames.Split([',']) do
  begin
    if Trim(mPart) <> '' then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TGenericConstraintViolatedRule.ParseParams(const AText: string): TArray<TGenericParam>;
var
  mPosition, mDepth, mGroupStart: Integer;

  procedure AddGroup(AEnd: Integer);
  var
    mConstraintText, mName: string;
    mInner: Integer;
    mNames, mConstraints: TArray<string>;
    mParam: TGenericParam;
  begin
    mNames := GroupNames(Copy(AText, mGroupStart, AEnd - mGroupStart), mConstraintText);
    mConstraints := SplitConstraints(mConstraintText);
    // Hinter dem letzten Zeichen der Gruppe, ohne folgende Leerzeichen.
    mInner := AEnd - 1;
    while (mInner > mGroupStart) and CharInSet(AText[mInner], [' ', #9, #10, #13]) do
    begin
      Dec(mInner);
    end;
    for mName in mNames do
    begin
      mParam := Default(TGenericParam);
      mParam.Name := mName;
      mParam.Constraints := mConstraints;
      mParam.Single := Length(mNames) = 1;
      mParam.GroupEnd := mInner;
      Result := Result + [mParam];
    end;
  end;

begin
  Result := nil;
  mPosition := Pos('<', AText);
  if mPosition = 0 then
  begin
    Exit;
  end;
  mDepth := 0;
  mGroupStart := mPosition + 1;
  while mPosition <= Length(AText) do
  begin
    case AText[mPosition] of
      '<':
        Inc(mDepth);
      '>':
        begin
          Dec(mDepth);
          if mDepth = 0 then
          begin
            AddGroup(mPosition);
            Exit;
          end;
        end;
      ';':
        if mDepth = 1 then
        begin
          AddGroup(mPosition);
          mGroupStart := mPosition + 1;
        end;
    end;
    Inc(mPosition);
  end;
end;

type
  /// <summary>Ein Lauf von TGenericConstraintViolatedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TGenericConstraintViolatedScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FResolver: TNameResolver;
    FCache: IRuleDerivedCache;
    FFileName: string;
    FLocal: TUnitIndex;
    FParamNames: TDictionary<string, Boolean>;
    /// <summary>Generische Typen der Datei (Name klein geschrieben, Deklaration); nur während CheckMethods.</summary>
    FGenericTypes: TDictionary<string, TSyntaxNode>;
    function NodeText(ANode: TSyntaxNode): string;
    function RangeOf(ANode: TSyntaxNode): TTextRange;
    function SameType(const A, B: TResolvedSymbol): Boolean;
    function KindOf(const AType: TResolvedSymbol): TArgumentKind;
    function Descends(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
    function ListedSupports(const AType, ATarget: TResolvedSymbol; out AStop: Boolean): Boolean;
    function Supports(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
    function KeywordViolation(const AGeneric: string; const AParam: TGenericParam; const AArgText: string;
      AKind: TArgumentKind): string;
    function MissesTarget(const AArg: TResolvedSymbol; AKind: TArgumentKind; const ATarget: TResolvedSymbol): Boolean;
    function TypeViolation(const AGeneric: string; const AParam: TGenericParam; const AArgText: string;
      const AArg: TResolvedSymbol; AKind: TArgumentKind): string;
    function Violation(const AGeneric: string; const AParam: TGenericParam; const AArgText: string;
      const AArg: TResolvedSymbol): string;
    procedure CheckArgument(AArg: TSyntaxNode; const AGeneric: string; const AParam: TGenericParam;
      const AArgText: string);
    function ArgumentTexts(AArgs: TSyntaxNode): TArray<string>;
    procedure CheckArguments(AArgs: TSyntaxNode);
    function ConstraintFix(const AParam: TGenericParam; AStart: Integer; const AText: string;
      out AFix: TRuleFix): Boolean;
    function ParamsOf(ANode: TSyntaxNode; out AStart: Integer): TArray<TGenericParam>;
    procedure CheckBody(ARoutine: TSyntaxNode; const AParams: TArray<TGenericParam>; const AStarts: TArray<Integer>);
    /// <summary>Merkt die generischen Typen ab ARoot in FGenericTypes; iterativ (tiefe Bäume sprengen den Stapel
    /// nicht).</summary>
    procedure CollectTypes(ARoot: TSyntaxNode);
    /// <summary>Kopf der Methode AName im Typ ATypeDecl, wenn es genau einen gibt.</summary>
    function MethodHeader(ATypeDecl: TSyntaxNode; const AName: string): TSyntaxNode;
    /// <summary>Typparameter von Klasse und Methode für die Methode ANode, dann ihr Rumpf.</summary>
    procedure CheckMethod(ANode: TSyntaxNode);
    /// <summary>Prüft alle Methoden ab ARoot; iterativ (tiefe Bäume sprengen den Stapel nicht).</summary>
    procedure VisitMethods(ARoot: TSyntaxNode);
    procedure CheckMethods;
    function CollectGenerics(out AArgsNodes: TArray<TSyntaxNode>): Boolean;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TGenericConstraintViolatedScan }
constructor TGenericConstraintViolatedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TGenericConstraintViolatedScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TGenericConstraintViolatedScan.RangeOf(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

function TGenericConstraintViolatedScan.SameType(const A, B: TResolvedSymbol): Boolean;
begin
  Result := SameText(A.Name, B.Name) and SameText(A.Container, B.Container) and SameText(A.UnitName, B.UnitName);
end;

function TGenericConstraintViolatedScan.KindOf(const AType: TResolvedSymbol): TArgumentKind;
begin
  Result := TArgumentKind.Unknown;
  if AType.Builtin then
  begin
    if MatchText(AType.Name, cManagedBuiltins) then
    begin
      Result := TArgumentKind.ManagedArg;
    end
    else
    begin
      Result := TArgumentKind.ValueArg;
    end;
    Exit;
  end;
  case AType.SymbolKind of
    TIndexSymbolKind.ClassType:
      Result := TArgumentKind.ClassArg;
    TIndexSymbolKind.RecordType, TIndexSymbolKind.EnumType:
      Result := TArgumentKind.ValueArg;
    TIndexSymbolKind.InterfaceType:
      Result := TArgumentKind.InterfaceArg;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

/// <summary>Erbt die Klasse bzw. das Interface AType von ATarget (oder ist es)? False mit AKnown = False, wenn
/// die Kette abbricht.</summary>
function TGenericConstraintViolatedScan.Descends(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
var
  mCurrent, mNext: TResolvedSymbol;
  mDepth: Integer;
begin
  AKnown := True;
  mCurrent := AType;
  for mDepth := 0 to 64 do
  begin
    if SameType(mCurrent, ATarget) then
    begin
      Exit(True);
    end;
    if (Length(mCurrent.Ancestors) = 0) or SameText(TTextNames.BareTypeName(mCurrent.Ancestors[0]), 'TObject') or
      SameText(TTextNames.BareTypeName(mCurrent.Ancestors[0]), 'IInterface') then
    begin
      Exit(SameText(ATarget.Name, 'TObject') or SameText(ATarget.Name, 'IInterface') or
        SameText(ATarget.Name, 'IUnknown'));
    end;
    if not FResolver.AncestorOf(mCurrent, mNext) then
    begin
      Break;
    end;
    mCurrent := mNext;
  end;
  AKnown := False;
  Result := False;
end;

/// <summary>Unterstützt eine der Interface-Listen von AType selbst (ohne Vorfahren) ATarget? AStop: das
/// Ergebnis steht fest, gefunden oder Kette abgebrochen.</summary>
function TGenericConstraintViolatedScan.ListedSupports(const AType, ATarget: TResolvedSymbol;
  out AStop: Boolean): Boolean;
var
  mIndex: Integer;
  mInterface: TResolvedSymbol;
  mKnown: Boolean;
begin
  Result := False;
  AStop := False;
  mIndex := 1;
  while not AStop and (mIndex <= High(AType.Ancestors)) do
  begin
    AStop := not FResolver.ResolveTypeTextFrom(FLocal, AType.Ancestors[mIndex], mInterface) or
      (mInterface.SymbolKind <> TIndexSymbolKind.InterfaceType);
    if not AStop then
    begin
      Result := Descends(mInterface, ATarget, mKnown);
      AStop := Result or not mKnown;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Unterstützt die Klasse AType das Interface ATarget (über die Interface-Listen der ganzen Kette und
/// deren Vorfahren)? AKnown = False, wenn eine Kette abbricht.</summary>
function TGenericConstraintViolatedScan.Supports(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
var
  mCurrent, mNext: TResolvedSymbol;
  mDepth: Integer;
  mStop: Boolean;
begin
  AKnown := False;
  mCurrent := AType;
  for mDepth := 0 to 64 do
  begin
    Result := ListedSupports(mCurrent, ATarget, mStop);
    if mStop then
    begin
      AKnown := Result;
      Exit;
    end;
    if (Length(mCurrent.Ancestors) = 0) or SameText(TTextNames.BareTypeName(mCurrent.Ancestors[0]), 'TObject') then
    begin
      AKnown := True;
      Exit;
    end;
    if not FResolver.AncestorOf(mCurrent, mNext) then
    begin
      Exit;
    end;
    mCurrent := mNext;
  end;
end;

/// <summary>Verletzt ein Typargument der Art AKind die Einschränkungen class, record oder constructor von
/// AParam? Dann die Meldung, sonst ''.</summary>
function TGenericConstraintViolatedScan.KeywordViolation(const AGeneric: string; const AParam: TGenericParam;
  const AArgText: string;
  AKind: TArgumentKind): string;
begin
  if AParam.Has('class') and (AKind <> TArgumentKind.ClassArg) then
  begin
    Result := cTexts[TGenericsText.NoClassType].Fmt([AArgText, AParam.Name,
      AGeneric]);
  end
  else if AParam.Has('record') and (AKind <> TArgumentKind.ValueArg) then
  begin
    Result := cTexts[TGenericsText.NoValueType].Fmt([AArgText, AParam.Name,
      AGeneric]);
  end
  else if AParam.Has('constructor') and not AParam.Has('record') and (AKind <> TArgumentKind.ClassArg) then
  begin
    Result := cTexts[TGenericsText.NoDefaultConstructor].Fmt([AArgText, AParam.Name, AGeneric]);
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Erfüllt AArg (Art AKind) die Klassen- bzw. Interface-Einschränkung ATarget sicher nicht?</summary>
function TGenericConstraintViolatedScan.MissesTarget(const AArg: TResolvedSymbol; AKind: TArgumentKind;
  const ATarget: TResolvedSymbol): Boolean;
var
  mKnown, mMissing: Boolean;
begin
  mKnown := True;
  mMissing := True;
  if ATarget.SymbolKind = TIndexSymbolKind.InterfaceType then
  begin
    if AKind = TArgumentKind.ClassArg then
    begin
      mMissing := not Supports(AArg, ATarget, mKnown);
    end
    else if AKind = TArgumentKind.InterfaceArg then
    begin
      mMissing := not Descends(AArg, ATarget, mKnown);
    end;
  end
  else if AKind = TArgumentKind.ClassArg then
  begin
    mMissing := not Descends(AArg, ATarget, mKnown);
  end;
  Result := mMissing and mKnown;
end;

/// <summary>Meldung für die erste Typ-Einschränkung von AParam, die AArg (Art AKind) nicht erfüllt; ''
/// sonst.</summary>
function TGenericConstraintViolatedScan.TypeViolation(const AGeneric: string; const AParam: TGenericParam;
  const AArgText: string;
  const AArg: TResolvedSymbol; AKind: TArgumentKind): string;
var
  mConstraint: string;
  mTarget: TResolvedSymbol;
begin
  Result := '';
  for mConstraint in AParam.TypeConstraints do
  begin
    if (Result <> '') or not FResolver.ResolveTypeTextFrom(FLocal, mConstraint, mTarget) or
      not (mTarget.SymbolKind in [TIndexSymbolKind.InterfaceType, TIndexSymbolKind.ClassType]) or
      not MissesTarget(AArg, AKind, mTarget) then
    begin
      Continue;
    end;
    if mTarget.SymbolKind = TIndexSymbolKind.InterfaceType then
    begin
      Result := cTexts[TGenericsText.NotSupported].Fmt([AArgText, mConstraint,
        AParam.Name, AGeneric, mConstraint]);
    end
    else
    begin
      Result := cTexts[TGenericsText.NotCompatible].Fmt([AArgText,
        mConstraint, AParam.Name, AGeneric, mConstraint]);
    end;
  end;
end;

/// <summary>Meldung für ein Typargument, das AParam des Typs AGeneric nicht erfüllt; '' wenn es passt oder
/// unklar ist.</summary>
function TGenericConstraintViolatedScan.Violation(const AGeneric: string; const AParam: TGenericParam;
  const AArgText: string;
  const AArg: TResolvedSymbol): string;
var
  mKind: TArgumentKind;
begin
  Result := '';
  mKind := KindOf(AArg);
  if mKind = TArgumentKind.Unknown then
  begin
    Exit;
  end;
  Result := KeywordViolation(AGeneric, AParam, AArgText, mKind);
  if Result = '' then
  begin
    Result := TypeViolation(AGeneric, AParam, AArgText, AArg, mKind);
  end;
end;

/// <summary>Prüft das Typargument AArg (Text AArgText) gegen AParam des Typs AGeneric.</summary>
procedure TGenericConstraintViolatedScan.CheckArgument(AArg: TSyntaxNode; const AGeneric: string;
  const AParam: TGenericParam;
  const AArgText: string);
var
  mArg: TResolvedSymbol;
  mMessage: string;
begin
  if (AParam.Constraints = nil) or (AArg.Kind <> TSyntaxKind.TypeReference) or
    FParamNames.ContainsKey(LowerCase(TTextNames.BareTypeName(AArgText))) or not FResolver.ResolveTypeTextFrom(FLocal, AArgText,
    mArg) then
  begin
    Exit;
  end;
  mMessage := Violation(AGeneric, AParam, AArgText, mArg);
  if mMessage <> '' then
  begin
    FReport.Add(RangeOf(AArg), mMessage, TRuleConfidence.High);
  end;
end;

function TGenericConstraintViolatedScan.ArgumentTexts(AArgs: TSyntaxNode): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AArgs.ChildCount - 1 do
  begin
    Result := Result + [Trim(NodeText(AArgs[mIndex]))];
  end;
end;

procedure TGenericConstraintViolatedScan.CheckArguments(AArgs: TSyntaxNode);
var
  mOwner: TSyntaxNode;
  mBase: string;
  mArgs: TArray<string>;
  mGeneric: TResolvedSymbol;
  mParams: TArray<TGenericParam>;
  mIndex: Integer;
begin
  mOwner := AArgs.Parent;
  if (mOwner = nil) or not (mOwner.Kind in [TSyntaxKind.TypeReference, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  mBase := Trim(Copy(FContext.Text, mOwner.StartOffset + 1, AArgs.StartOffset - mOwner.StartOffset));
  mArgs := ArgumentTexts(AArgs);
  if (mBase = '') or (mArgs = nil) or not FResolver.ResolveTypeTextFrom(FLocal, mBase + '<' +
    string.Join(',', mArgs) + '>', mGeneric) or not mGeneric.IsType then
  begin
    Exit;
  end;
  mParams := TGenericConstraintViolatedRule.ParseParams(mGeneric.Signature);
  if Length(mParams) <> Length(mArgs) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mArgs) do
  begin
    CheckArgument(AArgs[mIndex], mGeneric.Name, mParams[mIndex], mArgs[mIndex]);
  end;
end;

/// <summary>Korrektur, die an die Gruppe von AParam (Typparameter aus der Datei, Text ab AStart) AText hängt.
/// </summary>
function TGenericConstraintViolatedScan.ConstraintFix(const AParam: TGenericParam; AStart: Integer; const AText: string;
  out AFix: TRuleFix): Boolean;
var
  mOffset: Integer;
begin
  Result := AParam.Single;
  if not Result then
  begin
    Exit;
  end;
  mOffset := AStart + AParam.GroupEnd;
  AFix := TRuleFix.Create(cTexts[TGenericsText.AddConstraint].Text, [TTextEdit.Create(TRuleDerived.OffsetRange(FCache,
    FContext,
    mOffset, mOffset), AText)]);
end;

/// <summary>Typparameter des generischen Typs bzw. der Methode im Knoten ANode (TypeDecl oder RoutineHeader)
/// samt Offset des Texts, aus dem sie gelesen wurden.</summary>
function TGenericConstraintViolatedScan.ParamsOf(ANode: TSyntaxNode; out AStart: Integer): TArray<TGenericParam>;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  AStart := 0;
  mNode := ANode.FindChild(TSyntaxKind.GenericParams);
  if mNode = nil then
  begin
    Exit;
  end;
  AStart := mNode.StartOffset;
  Result := TGenericConstraintViolatedRule.ParseParams(NodeText(mNode));
end;

procedure TGenericConstraintViolatedScan.CheckBody(ARoutine: TSyntaxNode; const AParams: TArray<TGenericParam>;
  const AStarts: TArray<Integer>);

  function FindParam(const AName: string; out AIndex: Integer): Boolean;
  var
    mIndex: Integer;
  begin
    // Typparameter der Methode verdecken die der Klasse: sie stehen hinten.
    for mIndex := High(AParams) downto 0 do
    begin
      if SameText(AParams[mIndex].Name, AName) then
      begin
        AIndex := mIndex;
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // T.Create ohne constructor; eine Basisklasse oder record als Einschränkung lässt die Regel aus.
  procedure CheckCreate(ANode: TSyntaxNode; AIndex: Integer);
  var
    mParam: TGenericParam;
    mFix: TRuleFix;
    mFixes: TArray<TRuleFix>;
    mText: string;
  begin
    mParam := AParams[AIndex];
    if not SameText(ANode.Name, 'Create') or mParam.Has('constructor') or mParam.Has('record') or
      (mParam.TypeConstraints <> nil) then
    begin
      Exit;
    end;
    mFixes := nil;
    mText := ': class, constructor';
    if mParam.Constraints <> nil then
    begin
      mText := ', constructor';
    end;
    if ConstraintFix(mParam, AStarts[AIndex], mText, mFix) then
    begin
      mFixes := [mFix];
    end;
    FReport.Add(RangeOf(ANode), cTexts[TGenericsText.NoConstructorConstraint].Fmt([mParam.Name, mParam.Name]),
      TRuleConfidence.High, mFixes);
  end;

  // X.Mitglied, wenn X einen Typparameter ohne Einschränkung als Typ hat.
  procedure CheckValueMember(ANode, AReceiver: TSyntaxNode);
  var
    mSymbol: TResolvedSymbol;
    mIndex: Integer;
    mFix: TRuleFix;
    mFixes: TArray<TRuleFix>;
  begin
    mSymbol := FResolver.Resolve(FContext.Tree, FFileName, AReceiver.StartPos);
    if not mSymbol.Found or mSymbol.IsType or not FindParam(mSymbol.TypeName, mIndex) or
      (AParams[mIndex].Constraints <> nil) then
    begin
      Exit;
    end;
    mFixes := nil;
    if ConstraintFix(AParams[mIndex], AStarts[mIndex], ': class', mFix) then
    begin
      mFixes := [mFix];
    end;
    FReport.Add(RangeOf(ANode), cTexts[TGenericsText.NoClassConstraint].Fmt([AParams[mIndex].Name, AReceiver.Name,
      ANode.Name]), TRuleConfidence.High, mFixes);
  end;

  procedure CheckMember(ANode: TSyntaxNode);
  var
    mIndex: Integer;
  begin
    if (ANode.Kind <> TSyntaxKind.MemberAccess) or (ANode.ChildCount = 0) or
      (ANode[0].Kind <> TSyntaxKind.Identifier) then
    begin
      Exit;
    end;
    if FindParam(ANode[0].Name, mIndex) then
    begin
      CheckCreate(ANode, mIndex);
    end
    else
    begin
      CheckValueMember(ANode, ANode[0]);
    end;
  end;

  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  procedure Visit(ARoot: TSyntaxNode);
  var
    mPending: TStack<TSyntaxNode>;
    mNode: TSyntaxNode;
    mChild: Integer;
  begin
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        CheckMember(mNode);
        for mChild := mNode.ChildCount - 1 downto 0 do
        begin
          if mNode[mChild].Kind <> TSyntaxKind.AnonymousMethod then
          begin
            mPending.Push(mNode[mChild]);
          end;
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

var
  mChild: Integer;
begin
  for mChild := 0 to ARoutine.ChildCount - 1 do
  begin
    if ARoutine[mChild].Kind = TSyntaxKind.Block then
    begin
      Visit(ARoutine[mChild]);
    end;
  end;
end;

procedure TGenericConstraintViolatedScan.CollectTypes(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mChild: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.TypeDecl) and (mNode.FindChild(TSyntaxKind.GenericParams) <> nil) then
      begin
        FGenericTypes.AddOrSetValue(LowerCase(mNode.Name), mNode);
      end;
      if mNode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.Block] then
      begin
        Continue;
      end;
      for mChild := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mChild]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TGenericConstraintViolatedScan.MethodHeader(ATypeDecl: TSyntaxNode; const AName: string): TSyntaxNode;
var
  mBody: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mBody := ATypeDecl.FindChild(TSyntaxKind.ClassType);
  if mBody = nil then
  begin
    mBody := ATypeDecl.FindChild(TSyntaxKind.RecordType);
  end;
  if mBody = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mBody.ChildCount - 1 do
  begin
    if (mBody[mIndex].Kind = TSyntaxKind.RoutineHeader) and SameText(mBody[mIndex].Name, AName) then
    begin
      if Result <> nil then
      begin
        Exit(nil);
      end;
      Result := mBody[mIndex];
    end;
  end;
end;

procedure TGenericConstraintViolatedScan.CheckMethod(ANode: TSyntaxNode);
var
  mDot, mStart, mIndex: Integer;
  mTypeDecl, mHeader: TSyntaxNode;
  mParams, mOwn: TArray<TGenericParam>;
  mStarts: TArray<Integer>;
begin
  mDot := LastDelimiter('.', ANode.Name);
  if (mDot = 0) or not FGenericTypes.TryGetValue(LowerCase(Copy(ANode.Name, 1, mDot - 1)), mTypeDecl) then
  begin
    Exit;
  end;
  mParams := ParamsOf(mTypeDecl, mStart);
  mStarts := nil;
  for mIndex := 0 to High(mParams) do
  begin
    mStarts := mStarts + [mStart];
  end;
  mHeader := MethodHeader(mTypeDecl, Copy(ANode.Name, mDot + 1, MaxInt));
  if mHeader <> nil then
  begin
    mOwn := ParamsOf(mHeader, mStart);
    for mIndex := 0 to High(mOwn) do
    begin
      mStarts := mStarts + [mStart];
    end;
    mParams := mParams + mOwn;
  end;
  if mParams <> nil then
  begin
    CheckBody(ANode, mParams, mStarts);
  end;
end;

procedure TGenericConstraintViolatedScan.VisitMethods(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mChild: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        CheckMethod(mNode);
        Continue;
      end;
      for mChild := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mChild]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Methoden generischer Typen dieser Datei: Typparameter von Klasse und Methode, dann der Rumpf.
/// </summary>
procedure TGenericConstraintViolatedScan.CheckMethods;
begin
  FGenericTypes := TDictionary<string, TSyntaxNode>.Create;
  try
    CollectTypes(FContext.Tree.Root);
    if FGenericTypes.Count > 0 then
    begin
      VisitMethods(FContext.Tree.Root);
    end;
  finally
    FreeAndNil(FGenericTypes);
  end;
end;

// Sammelt die Typargument-Listen und die Namen aller Typparameter; True, wenn die Datei Typparameter
// deklariert.
function TGenericConstraintViolatedScan.CollectGenerics(out AArgsNodes: TArray<TSyntaxNode>): Boolean;
var
  mArgs: TArray<TSyntaxNode>;
  mHasParams: Boolean;
begin
  mArgs := nil;
  mHasParams := False;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mChild: Integer;
    begin
      if ANode.Kind = TSyntaxKind.GenericArgs then
      begin
        mArgs := mArgs + [ANode];
      end
      else if ANode.Kind = TSyntaxKind.GenericParams then
      begin
        mHasParams := True;
        for mChild := 0 to ANode.ChildCount - 1 do
        begin
          FParamNames.AddOrSetValue(LowerCase(ANode[mChild].Name), True);
        end;
      end;
      Result := True;
    end);
  AArgsNodes := mArgs;
  Result := mHasParams;
end;

procedure TGenericConstraintViolatedScan.Run;
var
  mArgsNodes: TArray<TSyntaxNode>;
  mNode: TSyntaxNode;
  mHasParams: Boolean;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FParamNames := TDictionary<string, Boolean>.Create;
  try
    mHasParams := CollectGenerics(mArgsNodes);
    if (mArgsNodes = nil) and not mHasParams then
    begin
      Exit;
    end;
    FFileName := FContext.ResolverFileName;
    // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
    FCache := TRuleDerived.Open(FContext);
    FResolver := TRuleDerived.Resolver(FCache, FContext);
    FResolver.PinTree(FContext.Tree, FFileName);
    try
      FLocal := FResolver.ExtractedUnit(FContext.Tree, FFileName);
      for mNode in mArgsNodes do
      begin
        CheckArguments(mNode);
      end;
      if mHasParams then
      begin
        CheckMethods;
      end;
    finally
      FResolver.UnpinTree;
    end;
  finally
    FParamNames.Free;
  end;
end;

procedure TGenericConstraintViolatedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TGenericConstraintViolatedScan;
begin
  mScan := TGenericConstraintViolatedScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
