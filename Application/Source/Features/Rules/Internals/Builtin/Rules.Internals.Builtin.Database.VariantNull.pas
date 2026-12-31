/// <summary>Regel variant-null-to-scalar: Variant-Wert eines Datenbankfelds ohne Null-Prüfung an einen skalaren
/// Typ.</summary>
/// <remarks>
/// Regel variant-null-to-scalar (#3398): Ein Variant-Wert aus der Datenbank (TField.Value, TParam.Value,
/// TDataSet.FieldValues[], TDataSet.Lookup) wird direkt einer Variablen, einem Feld, Result oder einem Parameter mit
/// skalarem Typ zugewiesen (Ganzzahl, Gleitkomma, Currency, TDateTime, Boolean, string). Ist der Wert Null, löst die
/// Umwandlung EVariantTypeCastError aus. Die Quellen stehen in der Option sources als Typ.Mitglied. Still bei einer
/// Prüfung davor (IsNull, VarIsNull, VarIsClear, VarIsEmpty, = Null) desselben Ausdrucks, bei einer Umwandlung wie
/// VarToStr dazwischen (dann ist die Quelle nicht der ganze Ausdruck), bei einem Variant-Ziel, bei Feldern, die die
/// Formulardatei als Required kennt, innerhalb eines try mit except und bei string-Zielen, wenn die Datei
/// NullStrictConvert abschaltet. Korrektur für .Value: das passende As… (AsInteger, AsFloat, …) liefert bei Null
/// 0, False bzw. leer.
/// </remarks>
unit Rules.Internals.Builtin.Database.VariantNull;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cVariantNullToScalarRuleId = 'variant-null-to-scalar';

type
  TVariantNullToScalarRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert variant-null-to-scalar.</summary>
procedure RegisterVariantNullRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ExpectedTypes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin.Expressions,
  Rules.Internals.Builtin.Expressions.NullCompare,
  Rules.Internals.Builtin.MemberSources,
  Rules.Internals.Builtin.RoutineScans,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TVariantNullText = (Title, Message, UseAs, FixTitle, ZeroNumber, ZeroBoolean, ZeroString);

const
  cTexts: array[TVariantNullText] of TAtlasText = (
    (De: 'Variant-Wert aus der Datenbank (kann Null sein) an einen skalaren Typ';
     En: 'Database Variant value (can be Null) used as a scalar type'),
    (De: '%s kann Null sein; als %s verwendet löst es dann EVariantTypeCastError aus. Vorher mit IsNull prüfen%s.';
     En: '%s can be Null; used as %s it then raises EVariantTypeCastError. Check with IsNull first%s.'),
    (De: ' oder %s lesen (liefert bei Null %s: die Bedeutung ändert sich, es gibt keine Ausnahme mehr)';
     En: ' or read %s (returns %s for Null: the meaning changes, there is no exception any more)'),
    (De: 'Mit %s lesen'; En: 'Read with %s'),
    (De: '0'; En: '0'),
    (De: 'False'; En: 'False'),
    (De: 'einen leeren Text'; En: 'an empty text'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Vorgabe von sources: Typ.Mitglied.</summary>
  cDefaultSources: array[0..4] of string = ('TField.Value', 'TParam.Value', 'TFDParam.Value',
    'TDataSet.FieldValues', 'TDataSet.Lookup');
  /// <summary>Skalare Typen, die ein Variant mit Null nicht annehmen.</summary>
  cScalarTypes: array[0..29] of string = ('integer', 'int64', 'cardinal', 'longint', 'longword', 'smallint',
    'shortint', 'byte', 'word', 'uint64', 'nativeint', 'nativeuint', 'double', 'single', 'extended', 'real',
    'currency', 'tdatetime', 'tdate', 'ttime', 'boolean', 'bytebool', 'wordbool', 'longbool', 'string',
    'unicodestring', 'ansistring', 'widestring', 'shortstring', 'comp');
  /// <summary>Geprüfte Zugriffe: Aufrufe, die ein Feld bzw. einen Parameter liefern.</summary>
  cFieldGetters: array[0..3] of string = ('FieldByName', 'FindField', 'ParamByName', 'FindParam');
  cNullChecks: array[0..2] of string = ('VarIsNull', 'VarIsClear', 'VarIsEmpty');
  cDataSetSuffixes: array[0..4] of string = ('DataSet', 'Query', 'Table', 'StoredProc', 'Cds');

type
  TSourceKind = (Value, FieldValues, Lookup);
  /// <summary>Ergebnis der Auflösung über den Index.</summary>
  TVerdict = (Yes, No, Unknown);

  /// <summary>Eine Prüfung einer Datei.</summary>
  TVariantNullCheck = class(TTypedExpressionRun)
  private
    FSources: TArray<TMemberSource>;
    FDeclared: TDeclaredTypes;
    FForm: TDfmDocument;
    FFormLoaded: Boolean;
    FStrictString: Boolean;
    function KindOf(ANode: TSyntaxNode; out AKind: TSourceKind): Boolean;
    function Verdict(ANode: TSyntaxNode; AKind: TSourceKind): TVerdict;
    function Looks(ANode: TSyntaxNode; AKind: TSourceKind): Boolean;
    function IsSource(ANode: TSyntaxNode; AKind: TSourceKind): Boolean;
    function DeclaredReceiver(ANode: TSyntaxNode): string;
    /// <summary>Kann AList (Fields, Params) Felder oder Parameter einer Datenmenge halten? Nein, wenn die Datei sie
    /// als Liste oder Array von etwas anderem deklariert (Fields: TArray&lt;TFieldState&gt;).</summary>
    function HoldsDataItems(AList: TSyntaxNode): Boolean;
    function ArgumentType(ACall, AArgument: TSyntaxNode): string;
    function TargetType(ASource: TSyntaxNode): string;
    function Normal(ANode: TSyntaxNode): string;
    function GuardedBefore(ASource: TSyntaxNode; AKind: TSourceKind): Boolean;
    function RequiredInForm(ASource: TSyntaxNode; AKind: TSourceKind): Boolean;
    function FixFor(ASource: TSyntaxNode; const ATypeName: string): TArray<TRuleFix>;
    procedure CheckNode(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

/// <summary>Namen ohne Unit-Vorsatz, klein geschrieben.</summary>
function BareType(const ATypeName: string): string;
begin
  Result := LowerCase(Trim(Copy(ATypeName, LastDelimiter('.', ATypeName) + 1, MaxInt)));
end;

function IsScalarType(const ATypeName: string): Boolean;
begin
  Result := MatchText(BareType(ATypeName), cScalarTypes);
end;

/// <summary>Die As…-Eigenschaft von TField und TParam für den Zieltyp; '' ohne passende (Cardinal, UInt64, AnsiString
/// …).</summary>
function AsPropertyOf(const ATypeName: string): string;
var
  mName: string;
begin
  mName := BareType(ATypeName);
  Result := '';
  if MatchText(mName, ['integer', 'longint', 'smallint', 'shortint', 'word', 'byte']) then
  begin
    Result := 'AsInteger';
  end
  else if SameText(mName, 'int64') then
  begin
    Result := 'AsLargeInt';
  end
  else if MatchText(mName, ['double', 'single', 'extended', 'real']) then
  begin
    Result := 'AsFloat';
  end
  else if SameText(mName, 'currency') then
  begin
    Result := 'AsCurrency';
  end
  else if MatchText(mName, ['tdatetime', 'tdate', 'ttime']) then
  begin
    Result := 'AsDateTime';
  end
  else if SameText(mName, 'boolean') then
  begin
    Result := 'AsBoolean';
  end
  else if MatchText(mName, ['string', 'unicodestring']) then
  begin
    Result := 'AsString';
  end;
end;

{ TVariantNullCheck }

constructor TVariantNullCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mEntry: string;
  mDefaults: TArray<string>;
begin
  inherited Create(AContext, AReport);
  FDeclared := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  mDefaults := nil;
  for mEntry in cDefaultSources do
  begin
    mDefaults := mDefaults + [mEntry];
  end;
  FSources := TMemberSources.Parse(TRuleOptions.Strings(AContext.Options, 'sources', mDefaults));
  // Schaltet die Datei NullStrictConvert ab, wird Null zu '' und string-Ziele sind sicher.
  FStrictString := Pos('nullstrictconvert:=false', LowerCase(StringReplace(AContext.Text, ' ', '', [rfReplaceAll]))) = 0;
end;

destructor TVariantNullCheck.Destroy;
begin
  FForm.Free;
  FDeclared.Free;
  inherited Destroy;
end;

/// <summary>Quelltext von ANode ohne Leerraum, klein geschrieben: zum Vergleichen gleicher Ausdrücke.</summary>
function TVariantNullCheck.Normal(ANode: TSyntaxNode): string;
begin
  Result := LowerCase(StringReplace(FScope.Text(ANode), ' ', '', [rfReplaceAll]));
end;

/// <summary>Hat ANode die Form einer Quelle: X.Value, X.FieldValues[…] oder X.Lookup(…), und steht das Mitglied in
/// sources?</summary>
function TVariantNullCheck.KindOf(ANode: TSyntaxNode; out AKind: TSourceKind): Boolean;
var
  mMember: string;
begin
  AKind := TSourceKind.Value;
  mMember := '';
  if (ANode.Kind = TSyntaxKind.MemberAccess) and not ((ANode.Parent <> nil) and
    (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode)) and SameText(ANode.Name, 'Value') then
  begin
    mMember := 'Value';
  end
  else if (ANode.Kind = TSyntaxKind.IndexAccess) and (ANode.ChildCount > 1) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, 'FieldValues') then
  begin
    AKind := TSourceKind.FieldValues;
    mMember := 'FieldValues';
  end
  else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, 'Lookup') then
  begin
    AKind := TSourceKind.Lookup;
    mMember := 'Lookup';
  end;
  Result := (mMember <> '') and TMemberSources.HasMember(FSources, mMember);
end;

/// <summary>Löst die Quelle über den Index auf: Yes, wenn jede Deklaration eine Quelle meint (TField.Value), No bei
/// einer anderen Deklaration (eigene Eigenschaft Value), Unknown, wenn der Index sie nicht kennt.</summary>
function TVariantNullCheck.Verdict(ANode: TSyntaxNode; AKind: TSourceKind): TVerdict;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
  mTarget: TSyntaxNode;
begin
  mCandidates := nil;
  mTarget := ANode;
  if AKind = TSourceKind.FieldValues then
  begin
    mTarget := ANode[0];
  end;
  if AKind = TSourceKind.Lookup then
  begin
    mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ANode[0]);
  end
  else if FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, mTarget, mSymbol, mType, mTypeFound) and
    mSymbol.Found then
  begin
    mCandidates := [mSymbol];
  end;
  if Length(mCandidates) = 0 then
  begin
    Exit(TVerdict.Unknown);
  end;
  Result := TVerdict.Yes;
  for mCandidate in mCandidates do
  begin
    if not TMemberSources.MatchesAny(FSources, mCandidate, FContext.Index) or
      not FScope.DeclarationSure(mCandidate, ANode) then
    begin
      Result := TVerdict.No;
    end;
  end;
end;

/// <summary>Deklarierter Typ des Bezeichners ANode (lokal, Feld, Parameter); '' sonst.</summary>
function TVariantNullCheck.DeclaredReceiver(ANode: TSyntaxNode): string;
begin
  Result := TypeNameOf(ANode);
  if (Result = '') and (ANode.Kind = TSyntaxKind.Identifier) then
  begin
    Result := FDeclared.DeclaredType(ANode.Name, ANode.StartPos);
  end;
end;

function TVariantNullCheck.HoldsDataItems(AList: TSyntaxNode): Boolean;
const
  cArrayOf = 'array of ';
var
  mType: string;
  mStart: Integer;
begin
  mType := Trim(FDeclared.ChainType(FScope.Text(AList), AList.StartPos));
  mStart := Pos('<', mType);
  if (mStart > 0) and EndsStr('>', mType) then
  begin
    Exit(TNullCompareRule.IsDataType(Copy(mType, mStart + 1, Length(mType) - mStart - 1)));
  end;
  Result := not StartsText(cArrayOf, mType) or
    TNullCompareRule.IsDataType(Copy(mType, Length(cArrayOf) + 1, MaxInt));
end;

/// <summary>Ohne Auflösung: Sieht ANode nach einer Quelle aus? Value braucht ein Feld oder einen Parameter davor
/// (FieldByName(…), Fields[…], ParamByName(…), Params[…] oder eine Variable vom Typ …Field/…Param), FieldValues
/// einen Empfänger, der kein anderer Typ als eine Datenmenge ist, Lookup eine Datenmenge als deklarierten
/// Empfänger.</summary>
function TVariantNullCheck.Looks(ANode: TSyntaxNode; AKind: TSourceKind): Boolean;
var
  mReceiver: TSyntaxNode;
  mType: string;
  mSuffix: string;
begin
  Result := False;
  case AKind of
    TSourceKind.Value:
      begin
        mReceiver := ANode[0];
        Result := ((mReceiver.Kind = TSyntaxKind.Call) and (mReceiver.ChildCount > 0) and
          MatchText(mReceiver[0].Name, cFieldGetters)) or
          ((mReceiver.Kind = TSyntaxKind.IndexAccess) and (mReceiver.ChildCount > 0) and
          MatchText(mReceiver[0].Name, ['Fields', 'Params']) and HoldsDataItems(mReceiver[0])) or
          TNullCompareRule.IsDataType(DeclaredReceiver(mReceiver));
      end;
    TSourceKind.FieldValues:
      begin
        mType := DeclaredReceiver(ANode[0][0]);
        Result := mType = '';
        for mSuffix in cDataSetSuffixes do
        begin
          Result := Result or EndsText(mSuffix, mType);
        end;
      end;
    TSourceKind.Lookup:
      begin
        mType := DeclaredReceiver(ANode[0][0]);
        for mSuffix in cDataSetSuffixes do
        begin
          Result := Result or ((mType <> '') and EndsText(mSuffix, mType));
        end;
      end;
  end;
end;

function TVariantNullCheck.IsSource(ANode: TSyntaxNode; AKind: TSourceKind): Boolean;
begin
  case Verdict(ANode, AKind) of
    TVerdict.Yes:
      Result := True;
    TVerdict.No:
      Result := False;
  else
    Result := Looks(ANode, AKind);
  end;
end;

/// <summary>Typ des Parameters, an den ACall das Argument AArgument übergibt, wenn jede passende Überladung dort
/// denselben skalaren Typ erwartet; '' sonst (auch bei Variant, array of const oder unbekannter Routine).</summary>
function TVariantNullCheck.ArgumentType(ACall, AArgument: TSyntaxNode): string;
var
  mIndex, mArg: Integer;
  mCandidate: TResolvedSymbol;
  mType: string;
begin
  Result := '';
  mIndex := -1;
  for mArg := 1 to ACall.ChildCount - 1 do
  begin
    if ACall[mArg] = AArgument then
    begin
      mIndex := mArg - 1;
    end;
  end;
  if mIndex < 0 then
  begin
    Exit;
  end;
  for mCandidate in FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACall[0]) do
  begin
    if mIndex > High(mCandidate.ParamTypes) then
    begin
      Continue;
    end;
    mType := mCandidate.ParamTypes[mIndex];
    if not IsScalarType(mType) or ((Result <> '') and (BareType(Result) <> BareType(mType))) then
    begin
      Exit('');
    end;
    Result := mType;
  end;
end;

/// <summary>Skalarer Typ, an den die Quelle ASource als ganzer Ausdruck geht (Zuweisung, var X: T := …, Argument);
/// '' bei jeder anderen Verwendung oder bei einem nicht skalaren Ziel (Variant).</summary>
function TVariantNullCheck.TargetType(ASource: TSyntaxNode): string;
var
  mCurrent, mParent: TSyntaxNode;
begin
  Result := '';
  mCurrent := ASource;
  mParent := mCurrent.Parent;
  while (mParent <> nil) and (mParent.Kind = TSyntaxKind.ParenExpr) do
  begin
    mCurrent := mParent;
    mParent := mCurrent.Parent;
  end;
  if mParent = nil then
  begin
    Exit;
  end;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent.ChildCount = 2) and (mParent[1] = mCurrent) then
  begin
    Result := TExpectedTypes.At(FScope.Resolver, FContext.Tree, FScope.FileName, mCurrent.StartPos);
    if Result = '' then
    begin
      Result := TypeNameOf(mParent[0]);
    end;
  end
  else if (mParent.Kind = TSyntaxKind.InlineVar) and (mParent.ChildCount = 2) and (mParent[1] = mCurrent) then
  begin
    Result := FScope.Text(mParent[0]);
  end
  else if (mParent.Kind = TSyntaxKind.Call) and (mParent[0] <> mCurrent) then
  begin
    Result := ArgumentType(mParent, mCurrent);
  end;
  if not IsScalarType(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Stand derselbe Ausdruck schon vorher in der Routine in einer Prüfung auf Null (X.IsNull, VarIsNull(X.Value),
/// VarIsClear, VarIsEmpty, X.Value = Null, X.Value &lt;&gt; Unassigned)?</summary>
function TVariantNullCheck.GuardedBefore(ASource: TSyntaxNode; AKind: TSourceKind): Boolean;
var
  mKey, mValueKey: string;
begin
  mKey := Normal(ASource);
  mValueKey := mKey;
  if AKind = TSourceKind.Value then
  begin
    mKey := Normal(ASource[0]);
    mValueKey := mKey + '.value';
  end;
  Result := TRoutineScans.AnyBefore(ASource, FContext.Tree.Root,
    function(ANode: TSyntaxNode): Boolean
    var
      mLeft, mRight: string;
    begin
      Result := ((ANode.Kind = TSyntaxKind.MemberAccess) and SameText(ANode.Name, 'IsNull') and
        (Normal(ANode[0]) = mKey)) or ((ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
        MatchText(ANode[0].Name, cNullChecks) and (Normal(ANode[1]) = mValueKey));
      if not Result and (ANode.Kind = TSyntaxKind.BinaryExpr) and (ANode.ChildCount = 2) and
        MatchText(ANode.Name, ['=', '<>']) then
      begin
        mLeft := Normal(ANode[0]);
        mRight := Normal(ANode[1]);
        Result := ((mLeft = mValueKey) and MatchText(mRight, ['null', 'unassigned'])) or
          ((mRight = mValueKey) and MatchText(mLeft, ['null', 'unassigned']));
      end;
    end);
end;

/// <summary>Ist ein persistentes Feld der Formulardatei mit diesem Namen als Required = True bekannt?</summary>
function RequiredField(AObject: TDfmObject; const AFieldName: string): Boolean;
var
  mProperty: TDfmProperty;
  mChild: TDfmObject;
  mName: string;
  mRequired: Boolean;
begin
  Result := False;
  if EndsText('Field', AObject.TypeName) then
  begin
    mName := '';
    mRequired := False;
    for mProperty in AObject.Properties do
    begin
      if SameText(mProperty.Name, 'FieldName') then
      begin
        mName := TPascalLexer.UnquotedString(mProperty.Value);
      end
      else if SameText(mProperty.Name, 'Required') then
      begin
        mRequired := SameText(mProperty.Value, 'True');
      end;
    end;
    Result := mRequired and SameText(mName, AFieldName);
  end;
  for mChild in AObject.Children do
  begin
    Result := Result or RequiredField(mChild, AFieldName);
  end;
end;

/// <summary>Nennt die Quelle (FieldByName('Name').Value, FindField('Name').Value, FieldValues['Name']) ein Feld, das
/// die Formulardatei neben der Unit als Required kennt? Dann ist es nie Null.</summary>
function TVariantNullCheck.RequiredInForm(ASource: TSyntaxNode; AKind: TSourceKind): Boolean;
var
  mArgument: TSyntaxNode;
begin
  Result := False;
  mArgument := nil;
  if FContext.FormText = '' then
  begin
    Exit;
  end;
  if (AKind = TSourceKind.Value) and (ASource[0].Kind = TSyntaxKind.Call) and (ASource[0].ChildCount = 2) and
    MatchText(ASource[0][0].Name, ['FieldByName', 'FindField']) then
  begin
    mArgument := ASource[0][1];
  end
  else if (AKind = TSourceKind.FieldValues) and (ASource.ChildCount = 2) then
  begin
    mArgument := ASource[1];
  end;
  if (mArgument = nil) or (mArgument.Kind <> TSyntaxKind.Literal) or (Copy(mArgument.Name, 1, 1) <> '''') then
  begin
    Exit;
  end;
  if not FFormLoaded then
  begin
    FFormLoaded := True;
    FForm := TDfmParser.Parse(FContext.FormText);
  end;
  Result := (FForm <> nil) and (FForm.Root <> nil) and
    RequiredField(FForm.Root, TPascalLexer.UnquotedString(mArgument.Name));
end;

/// <summary>Korrektur für X.Value: das passende As… (AsInteger, AsFloat, …), das bei Null 0, False bzw. leer liefert.
/// Die Bedeutung ändert sich (keine Ausnahme mehr), steht in der Meldung.</summary>
function TVariantNullCheck.FixFor(ASource: TSyntaxNode; const ATypeName: string): TArray<TRuleFix>;
var
  mProperty: string;
  mFix: TRuleFix;
  mEnd: TTextPosition;
begin
  Result := nil;
  mProperty := AsPropertyOf(ATypeName);
  if (mProperty = '') or not EndsText('.Value', Normal(ASource)) or (ASource.StartPos.Line <> ASource.EndPos.Line) then
  begin
    Exit;
  end;
  mEnd := ASource.EndPos;
  mFix := TRuleFix.Create(cTexts[TVariantNullText.FixTitle].Fmt(['.' + mProperty]),
    [TTextEdit.Create(TTextRange.Create(mEnd.Line, mEnd.Character - Length('Value'), mEnd.Line, mEnd.Character),
    mProperty)]);
  mFix.Safe := True;
  Result := [mFix];
end;

procedure TVariantNullCheck.CheckNode(ANode: TSyntaxNode);
var
  mKind: TSourceKind;
  mType, mHint, mZero: string;
  mFixes: TArray<TRuleFix>;
begin
  if not KindOf(ANode, mKind) then
  begin
    Exit;
  end;
  mType := TargetType(ANode);
  if (mType = '') or (SameText(BareType(mType), 'string') and not FStrictString) or not IsSource(ANode, mKind) or
    TRoutineScans.InCatchingTry(ANode) or GuardedBefore(ANode, mKind) or RequiredInForm(ANode, mKind) then
  begin
    Exit;
  end;
  mFixes := nil;
  mHint := '';
  if mKind = TSourceKind.Value then
  begin
    mFixes := FixFor(ANode, mType);
  end;
  if mFixes <> nil then
  begin
    mZero := cTexts[TVariantNullText.ZeroNumber].Text;
    if SameText(BareType(mType), 'boolean') then
    begin
      mZero := cTexts[TVariantNullText.ZeroBoolean].Text;
    end
    else if MatchText(BareType(mType), ['string', 'unicodestring']) then
    begin
      mZero := cTexts[TVariantNullText.ZeroString].Text;
    end;
    mHint := cTexts[TVariantNullText.UseAs].Fmt(['.' + AsPropertyOf(mType), mZero]);
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
    cTexts[TVariantNullText.Message].Fmt([FScope.Text(ANode), mType, mHint]), TRuleConfidence.Medium, mFixes);
end;

procedure TVariantNullCheck.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Call]) do
  begin
    CheckNode(mNode);
  end;
end;

{ TVariantNullToScalarRule }

function TVariantNullToScalarRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cVariantNullToScalarRuleId, TRuleSeverity.Warning,
    cTexts[TVariantNullText.Title].Text);
end;

procedure TVariantNullToScalarRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TVariantNullCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TVariantNullCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterVariantNullRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TVariantNullToScalarRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Database.VariantNull', cTexts);

end.
