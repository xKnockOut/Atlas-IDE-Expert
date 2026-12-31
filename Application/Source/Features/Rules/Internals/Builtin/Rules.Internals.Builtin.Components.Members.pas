/// <summary>Prüfregeln getter-side-effect und equals-without-gethashcode.</summary>
/// <remarks>
/// Prüfregeln zu Zugriffsmethoden und Gleichheit (Teil von Rules.Internals.Builtin.Components, dort
/// registriert): getter-side-effect, equals-without-gethashcode.
/// </remarks>
unit Rules.Internals.Builtin.Components.Members;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TGetterSideEffectRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TEqualsWithoutGetHashCodeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Hashwert des Felds AField vom Typ ATypeName, verkettet mit AInitial; ACompare ist die Funktion, in
    /// der Equals das Feld vergleicht (SameText: ohne Groß-/Kleinschreibung, also auch der Hashwert).</summary>
    class function HashExpression(const AField, ATypeName, ACompare, AInitial: string): string; static;
  end;


implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Index.Contract,
  Rules.Internals.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.Components.Model,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TComponentsMembersText = (GetterTitle, GetterChanges, EqualsTitle, OverrideHash, EqualsOnly, HashOnly, RecordEqual);

const
  cTexts: array[TComponentsMembersText] of TAtlasText = (
    (De: 'Getter verändert den Zustand'; En: 'Getter changes the state'),
    (De: 'Der Getter %s verändert %s; schon das Anzeigen im Debugger ändert den Zustand.';
     En: 'The getter %s changes %s; even displaying it in the debugger changes the state.'),
    (De: 'Equals ohne GetHashCode'; En: 'Equals without GetHashCode'),
    (De: 'GetHashCode mit %s überschreiben (THashBobJenkins)'; En: 'Override GetHashCode with %s (THashBobJenkins)'),
    (De: 'Equals ist überschrieben, GetHashCode nicht; als Schlüssel in TDictionary finden sich gleiche Objekte nicht.';
     En: 'Equals is overridden, GetHashCode is not; as keys in TDictionary equal objects are not found.'),
    (De: 'GetHashCode ist überschrieben, Equals nicht; als Schlüssel in TDictionary gelten gleiche Objekte weiter ' +
      'als verschieden.';
     En: 'GetHashCode is overridden, Equals is not; as keys in TDictionary equal objects still count as different.'),
    (De: '%s hat class operator Equal, %s vergleicht Schlüssel ohne Comparer aber Byte für Byte; gleiche Schlüssel ' +
      'finden sich nicht.';
     En: '%s has class operator Equal, but %s compares keys without a comparer byte by byte; equal keys are not ' +
      'found.'));

{$SCOPEDENUMS OFF}

{ TGetterSideEffectRule }

function TGetterSideEffectRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('getter-side-effect', TRuleSeverity.Warning,
    cTexts[TComponentsMembersText.GetterTitle].Text);
end;

/// <summary>Namen (F, Self.F, Result, lokale Variablen), denen unter ANode zugewiesen wird.</summary>
procedure CollectAssignedNames(ANode: TSyntaxNode; var ANames: TArray<string>);
var
  mIndex: Integer;
  mName: string;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount > 0) then
      begin
        mName := TSyntaxNodes.FieldName(mNode[0]);
        if mName <> '' then
        begin
          ANames := ANames + [mName];
        end;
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

/// <summary>Nennt ANode einen der Namen (F oder Self.F)?</summary>
function MentionsName(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
var
  mIndex: Integer;
  mName: string;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mName := TSyntaxNodes.FieldName(mNode);
      if (mName <> '') and MatchText(mName, ANames) then
      begin
        Exit(True);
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

/// <summary>Enthält ANode einen Konstruktoraufruf (X.Create, X.Create(…))?</summary>
function ContainsCreate(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.MemberAccess) and StartsText('Create', mNode.Name) then
      begin
        Exit(True);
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

/// <summary>Lazy-Initialisierung: Ein umschließendes if (bis ARoot) prüft in der Bedingung etwas, das im Zweig
/// mit ANode zugewiesen wird (if FListe = nil then FListe := …, if Result = nil then … FX := Result).</summary>
function IsLazyInit(ANode, ARoot: TSyntaxNode): Boolean;
var
  mBranch, mCondition: TSyntaxNode;
  mAssignedNames: TArray<string>;
begin
  mBranch := ANode;
  while (mBranch <> nil) and (mBranch <> ARoot) and (mBranch.Parent <> nil) do
  begin
    mCondition := nil;
    if (mBranch.Parent.Kind = TSyntaxKind.IfStatement) and (mBranch.Parent.ChildCount > 1) and
      (mBranch.Parent[0] <> mBranch) then
    begin
      mCondition := mBranch.Parent[0];
    end;
    if mCondition <> nil then
    begin
      mAssignedNames := nil;
      CollectAssignedNames(mBranch, mAssignedNames);
      if MentionsName(mCondition, mAssignedNames) then
      begin
        Exit(True);
      end;
    end;
    mBranch := mBranch.Parent;
  end;
  Result := False;
end;

/// <summary>read-Methoden der Properties von AInfo, ohne Doppelte.</summary>
function GetterNames(AModel: TComponentModel; const AInfo: TClassInfo): TArray<string>;
var
  mProp: TPropertyInfo;
begin
  Result := nil;
  for mProp in AModel.Properties(AInfo) do
  begin
    if (mProp.ReadName <> '') and not MatchText(mProp.ReadName, Result) then
    begin
      Result := Result + [mProp.ReadName];
    end;
  end;
end;

/// <summary>Eigene Felder und Properties der Klasse AInfo.</summary>
function StateMembers(const AInfo: TClassInfo): TArray<string>;
var
  mIndex: Integer;
begin
  Result := OwnFields(AInfo);
  for mIndex := 0 to AInfo.Body.ChildCount - 1 do
  begin
    if AInfo.Body[mIndex].Kind = TSyntaxKind.PropertyDecl then
    begin
      Result := Result + [AInfo.Body[mIndex].Name];
    end;
  end;
end;

procedure TGetterSideEffectRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mModel: TComponentModel;
  mCache: IRuleDerivedCache;
  mAllowLazyInit: Boolean;
  mInfo: TClassInfo;
  mParent: string;
  mMembers, mLocals, mReported: TArray<string>;

  // Feld oder Property des Objekts: eigene aus der Klasse, geerbte über TAncestry.
  function IsState(const AName: string): Boolean;
  var
    mMember: TIndexSymbol;
    mUnresolved: string;
  begin
    if (AName = '') or SameText(AName, 'Result') or SameText(AName, 'Self') or MatchText(AName, mLocals) then
    begin
      Exit(False);
    end;
    if MatchText(AName, mMembers) then
    begin
      Exit(True);
    end;
    Result := (mParent <> '') and mModel.Ancestry.FindMember(mParent, AName, mMember, mUnresolved) and
      (mMember.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_]);
  end;

  // Geändertes Mitglied an ANode: Ziel einer Zuweisung, Inc/Dec/Include/Exclude, Methode eines Felds mit neu
  // angelegtem Objekt als Argument (FListe.Add(TEintrag.Create)); nil ohne.
  function ChangedTarget(ANode: TSyntaxNode): TSyntaxNode;
  var
    mIndex: Integer;
  begin
    Result := nil;
    if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount > 0) then
    begin
      Result := ANode[0];
    end
    else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
      (ANode[0].Kind = TSyntaxKind.Identifier) and MatchText(ANode[0].Name, ['Inc', 'Dec', 'Include', 'Exclude']) then
    begin
      Result := ANode[1];
    end
    else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
      (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1) then
    begin
      for mIndex := 1 to ANode.ChildCount - 1 do
      begin
        if ContainsCreate(ANode[mIndex]) then
        begin
          Exit(ANode[0][0]);
        end;
      end;
    end;
  end;

  procedure Visit(ANode, ARoot: TSyntaxNode; const AGetter: string);
  var
    mNode, mTarget: TSyntaxNode;
    mName: string;
    mIndex: Integer;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ANode);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if mNode.Kind = TSyntaxKind.AnonymousMethod then
        begin
          Continue;
        end;
        mTarget := ChangedTarget(mNode);
        if mTarget <> nil then
        begin
          mName := TSyntaxNodes.FieldName(mTarget);
          if IsState(mName) and not MatchText(mName, mReported) and not (mAllowLazyInit and IsLazyInit(mNode, ARoot)) then
          begin
            mReported := mReported + [mName];
            AReport.Add(TTextRange.Create(mTarget.StartPos, mTarget.EndPos),
              cTexts[TComponentsMembersText.GetterChanges].Fmt([AGetter, mName]),
              TRuleConfidence.Medium);
          end;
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

var
  mMethod: TMethodImpl;
  mGetters: TArray<string>;
begin
  mCache := TRuleDerived.Open(AContext);
  if not PrepareModel(mCache, AContext, mModel) then
  begin
    Exit;
  end;
  mAllowLazyInit := TRuleOptions.Bool(AContext.Options, 'allowLazyInit', True);
  for mInfo in mModel.Classes do
  begin
    mGetters := GetterNames(mModel, mInfo);
    if mGetters = nil then
    begin
      Continue;
    end;
    mParent := DeclaredParent(mInfo);
    mMembers := StateMembers(mInfo);
    for mMethod in mModel.Methods do
    begin
      if SameText(mMethod.ClassName, mInfo.Name) and MatchText(mMethod.MethodName, mGetters) and
        not mModel.HasToken(mMethod.Block, ['with']) then
      begin
        mLocals := MethodLocalNames(mMethod);
        mReported := nil;
        Visit(mMethod.Block, mMethod.Block, mMethod.MethodName);
      end;
    end;
  end;
end;

{ TEqualsWithoutGetHashCodeRule }

const
  // Feldtypen, bei denen der Standard-Comparer für Records (Byte für Byte) nicht zu Equal passt.
  cBinaryUnsafeTypes: array[0..12] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString',
    'RawByteString', 'UTF8String', 'ShortString', 'Variant', 'OleVariant', 'Double', 'Single', 'Extended', 'Real');
  // Ganzzahlen und Verwandte: Gleiche Werte haben gleiche Bytes.
  cOrdinalTypes: array[0..23] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt', 'Byte',
    'Word', 'ShortInt', 'SmallInt', 'LongInt', 'LongWord', 'Int8', 'UInt8', 'Int16', 'UInt16', 'Int32', 'UInt32',
    'FixedInt', 'FixedUInt', 'Char', 'AnsiChar', 'WideChar', 'Boolean');
  // Texte: GetHashValue bildet den Hashwert aus ihrem Inhalt.
  cHashedTexts: array[0..5] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString', 'RawByteString',
    'UTF8String');
  // Generische Sammlungen, deren erster Typparameter der Schlüssel ist.
  cHashedCollections: array[0..3] of string = ('TDictionary', 'TObjectDictionary', 'THashSet', 'TMultiMap');

{ TEqualsWithoutGetHashCodeRule }

function TEqualsWithoutGetHashCodeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('equals-without-gethashcode', TRuleSeverity.Warning,
    cTexts[TComponentsMembersText.EqualsTitle].Text);
end;

/// <summary>Kopf AName im Klassen- bzw. Record-Rumpf ABody; nil ohne.</summary>
function MemberHeader(ABody: TSyntaxNode; const AName: string): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if (ABody[mIndex].Kind = TSyntaxKind.RoutineHeader) and SameText(ABody[mIndex].Name, AName) then
    begin
      Exit(ABody[mIndex]);
    end;
  end;
  Result := nil;
end;

/// <summary>Deklariert der Feldknoten AField (auch "FA, FB: T") das Feld AName?</summary>
function DeclaresField(AField: TSyntaxNode; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in AField.Name.Split([',']) do
  begin
    Result := Result or SameText(Trim(mName), AName);
  end;
end;

/// <summary>Typ des Felds AName im Rumpf ABody (Field "A,B" mit TypeReference); '' ohne.</summary>
function FieldTypeName(ABody: TSyntaxNode; const AName: string): string;
var
  mIndex: Integer;
  mTypeRef: TSyntaxNode;
begin
  Result := '';
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if (ABody[mIndex].Kind = TSyntaxKind.Field) and DeclaresField(ABody[mIndex], AName) then
    begin
      mTypeRef := ABody[mIndex].FindChild(TSyntaxKind.TypeReference);
      if mTypeRef <> nil then
      begin
        Result := mTypeRef.Name;
      end;
      Exit;
    end;
  end;
end;

class function TEqualsWithoutGetHashCodeRule.HashExpression(const AField, ATypeName, ACompare,
  AInitial: string): string;
var
  mValue: string;
begin
  if MatchText(ATypeName, cHashedTexts) then
  begin
    // Vergleicht Equals ohne Groß-/Kleinschreibung, muss der Hashwert es ebenso tun.
    mValue := AField;
    if MatchText(ACompare, ['SameText', 'CompareText']) then
    begin
      mValue := 'LowerCase(' + AField + ')';
    end
    else if MatchText(ACompare, ['AnsiSameText', 'AnsiCompareText']) then
    begin
      mValue := 'AnsiLowerCase(' + AField + ')';
    end;
    Result := Format('THashBobJenkins.GetHashValue(%s, %s)', [mValue, AInitial]);
  end
  else
  begin
    Result := Format('THashBobJenkins.GetHashValue(%s, SizeOf(%s), %s)', [AField, AField, AInitial]);
  end;
end;

/// <summary>Steht ANode als Seite eines Vergleichs mit = oder &lt;&gt;?</summary>
function IsComparedDirectly(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.BinaryExpr) and
    MatchText(ANode.Parent.Name, ['=', '<>']);
end;

/// <summary>Darf ein Hashwert aus den Bytes des Felds AField vom Typ ATypeName kommen? Bei Ganzzahlen immer, bei
/// anderen Typen nur, wenn Equals (Rumpf ABlock) das Feld allein mit = oder &lt;&gt; vergleicht: Vergleicht es den
/// Inhalt eines Objekts oder Arrays, hätten gleiche Objekte verschiedene Hashwerte. Nie bei Variant und ShortString.
/// </summary>
function IsHashedByBytes(ABlock: TSyntaxNode; const AField, ATypeName: string): Boolean;
var
  mResult: Boolean;
begin
  if MatchText(ATypeName, cOrdinalTypes) then
  begin
    Exit(True);
  end;
  mResult := not MatchText(ATypeName, ['Variant', 'OleVariant', 'ShortString']);
  ABlock.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and SameText(ANode.Name, AField) and
        not IsComparedDirectly(ANode) then
      begin
        mResult := False;
      end;
      Result := mResult;
    end);
  Result := mResult;
end;

/// <summary>Letzte Implementierung AClassName.AMethodName der Datei; False ohne.</summary>
function LastMethod(AModel: TComponentModel; const AClassName, AMethodName: string; out AMethod: TMethodImpl): Boolean;
var
  mMethod: TMethodImpl;
begin
  Result := False;
  for mMethod in AModel.Methods do
  begin
    if SameText(mMethod.ClassName, AClassName) and SameText(mMethod.MethodName, AMethodName) then
    begin
      AMethod := mMethod;
      Result := True;
    end;
  end;
end;

/// <summary>Rumpf von GetHashCode: je Feld aus ANames ein Hashwert, verkettet über Result.</summary>
function HashBody(const AInfo: TClassInfo; const ANames, ACompares: TArray<string>; const ALineBreak: string): string;
var
  mIndex: Integer;
  mInitial: string;
begin
  Result := '';
  mInitial := '0';
  for mIndex := 0 to High(ANames) do
  begin
    Result := Result + '  Result := ' + TEqualsWithoutGetHashCodeRule.HashExpression(ANames[mIndex],
      FieldTypeName(AInfo.Body, ANames[mIndex]), ACompares[mIndex], mInitial) + ';' + ALineBreak;
    mInitial := 'Result';
  end;
end;

/// <summary>Vergleicht der Byte-Vergleich einen Wert des Typs ATypeName falsch (string, Variant, Gleitkomma,
/// Interface, TArray)?</summary>
function IsBinaryUnsafe(const ATypeName: string): Boolean;
begin
  Result := MatchText(ATypeName, cBinaryUnsafeTypes) or SameText(ATypeName, 'TArray') or
    ((Length(ATypeName) > 1) and (ATypeName[1] = 'I') and CharInSet(ATypeName[2], ['A'..'Z']));
end;

/// <summary>Hat der Record-Rumpf ABody ein Feld, das der Byte-Vergleich falsch vergleicht?</summary>
function HasUnsafeField(ABody: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if ABody[mIndex].Kind = TSyntaxKind.Field then
    begin
      Result := Result or IsBinaryUnsafe(FieldTypeName(ABody, Trim(ABody[mIndex].Name.Split([','])[0])));
    end;
  end;
end;

/// <summary>Ist die Typdeklaration ANode ein Record mit class operator Equal und einem Feld, das der Byte-Vergleich
/// falsch vergleicht?</summary>
function IsEqualRecord(AModel: TComponentModel; ANode: TSyntaxNode): Boolean;
var
  mBody, mHeader: TSyntaxNode;
begin
  Result := False;
  mBody := ANode.FindChild(TSyntaxKind.RecordType);
  if mBody <> nil then
  begin
    mHeader := MemberHeader(mBody, 'Equal');
    Result := (mHeader <> nil) and ContainsText(AModel.NodeText(mHeader), 'operator') and HasUnsafeField(mBody);
  end;
end;

/// <summary>Argumente ohne möglichen Comparer: nur Literale und Mengen (Kapazität, Besitz).</summary>
function OnlyConstants(ACall: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    Result := Result and (ACall[mIndex].Kind in [TSyntaxKind.Literal, TSyntaxKind.SetConstructor]);
  end;
end;

/// <summary>Schlüsseltyp, wenn ANode TDictionary&lt;K, …&gt;.Create &amp; Co. ist (ACollection: der Typ); '' sonst.
/// </summary>
function HashedCreateKey(ANode: TSyntaxNode; out ACollection: TSyntaxNode): string;
var
  mArgs: TSyntaxNode;
begin
  Result := '';
  ACollection := nil;
  if (ANode.Kind <> TSyntaxKind.MemberAccess) or not SameText(ANode.Name, 'Create') or (ANode.ChildCount <> 1) or
    (ANode[0].Kind <> TSyntaxKind.MemberAccess) or not MatchText(ANode[0].Name, cHashedCollections) then
  begin
    Exit;
  end;
  ACollection := ANode[0];
  mArgs := ACollection.FindChild(TSyntaxKind.GenericArgs);
  if (mArgs <> nil) and (mArgs.ChildCount > 0) then
  begin
    Result := mArgs[0].Name;
  end;
end;

/// <summary>Legt ANode (TDictionary&lt;…&gt;.Create) die Sammlung ohne Comparer an: ohne Klammern oder nur mit
/// Konstanten?</summary>
function WithoutComparer(ANode: TSyntaxNode): Boolean;
begin
  Result := not ((ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode)) or
    OnlyConstants(ANode.Parent);
end;

type
  /// <summary>Ein Lauf von TEqualsWithoutGetHashCodeRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TEqualsWithoutGetHashCodeScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FModel: TComponentModel;
    function AncestorOverrides(const AClass, AName: string; out AKnown: Boolean): Boolean;
    procedure CollectFields(ARoot: TSyntaxNode; const AFields: TArray<string>; var ANames, ACompares: TArray<string>);
    function HashFix(const AInfo: TClassInfo; AHeader: TSyntaxNode; out AFix: TRuleFix): Boolean;
    procedure ReportEqualsOnly(const AInfo: TClassInfo);
    procedure ReportHashOnly(const AInfo: TClassInfo);
    procedure CheckClasses;
    procedure CollectRecords(ARoot: TSyntaxNode; var ANames: TArray<string>);
    procedure CheckCreates(ARoot: TSyntaxNode; const ARecords: TArray<string>);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TEqualsWithoutGetHashCodeScan }

constructor TEqualsWithoutGetHashCodeScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

// Überschreibt ein Vorfahr (ohne TObject) die Methode AName? AKnown: die Kette ist bekannt.
function TEqualsWithoutGetHashCodeScan.AncestorOverrides(const AClass, AName: string; out AKnown: Boolean): Boolean;
var
  mChain: TArray<TSymbolLocation>;
  mLocation: TSymbolLocation;
  mMember: TIndexSymbol;
  mObjectMissing: Boolean;
begin
  Result := False;
  mChain := FModel.Ancestry.Ancestors(AClass, AKnown, mObjectMissing);
  for mLocation in mChain do
  begin
    if not SameText(mLocation.Symbol.Name, 'TObject') then
    begin
      for mMember in FModel.Ancestry.Methods(mLocation) do
      begin
        if SameText(mMember.Name, AName) and mMember.HasDirective('override') then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
end;

// Eigene Felder in der Reihenfolge, in der Equals sie nennt, je mit dem Vergleich (SameText …), in dem sie stehen.
procedure TEqualsWithoutGetHashCodeScan.CollectFields(ARoot: TSyntaxNode; const AFields: TArray<string>; var ANames,
  ACompares: TArray<string>);
var
  mIndex: Integer;
  mCompare: string;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); Vorordnung, damit die Reihenfolge der Felder bleibt.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and MatchText(mNode.Name, AFields) and
        not MatchText(mNode.Name, ANames) then
      begin
        mCompare := '';
        if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.Call) and (mNode.Parent[0] <> mNode) then
        begin
          mCompare := mNode.Parent.Name;
        end;
        ANames := ANames + [mNode.Name];
        ACompares := ACompares + [mCompare];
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

// Korrektur: GetHashCode hinter Equals deklarieren und hinter dem Rumpf von Equals umsetzen. False, wenn sich zu einem
// Feld kein Hashwert bilden lässt, der zu Equals passt.
function TEqualsWithoutGetHashCodeScan.HashFix(const AInfo: TClassInfo; AHeader: TSyntaxNode;
  out AFix: TRuleFix): Boolean;
var
  mEquals_: TMethodImpl;
  mNames, mCompares: TArray<string>;
  mBody, mName, mTypeName: string;
  mEdit, mUsesEdit: TTextEdit;
  mEdits: TArray<TTextEdit>;
  mPosition: TTextPosition;
begin
  Result := False;
  if not LastMethod(FModel, AInfo.Name, 'Equals', mEquals_) then
  begin
    Exit;
  end;
  mNames := nil;
  mCompares := nil;
  CollectFields(mEquals_.Block, OwnFields(AInfo), mNames, mCompares);
  if mNames = nil then
  begin
    Exit;
  end;
  for mName in mNames do
  begin
    mTypeName := FieldTypeName(AInfo.Body, mName);
    if not MatchText(mTypeName, cHashedTexts) and not IsHashedByBytes(mEquals_.Block, mName, mTypeName) then
    begin
      Exit;
    end;
  end;
  mBody := HashBody(AInfo, mNames, mCompares, FModel.LineBreak);
  // Edits in Textreihenfolge: Deklaration, uses der Implementierung, Rumpf.
  mPosition := TTextPosition.Create(AHeader.EndPos.Line + 1, 0);
  mEdits := [TTextEdit.Create(TTextRange.Create(mPosition, mPosition), StringOfChar(' ', AHeader.StartPos.Character) +
    'function GetHashCode: Integer; override;' + FModel.LineBreak)];
  if not TPascalUses.IsUsed(TPascalUses.UsedUnits(FContext.Tree.Tokens), 'System.Hash', FContext.Namespaces) and
    TPascalUsesEdits.AddUnit(FContext.Tree.Tokens, mEquals_.Decl.StartOffset, 'System.Hash', FModel.LineBreak,
    mUsesEdit) then
  begin
    if mUsesEdit.Range.StartPos.Line < AHeader.StartPos.Line then
    begin
      mEdits := [mUsesEdit] + mEdits;
    end
    else
    begin
      mEdits := mEdits + [mUsesEdit];
    end;
  end;
  mPosition := TTextPosition.Create(mEquals_.Decl.EndPos.Line + 1, 0);
  mEdit := TTextEdit.Create(TTextRange.Create(mPosition, mPosition), FModel.LineBreak + 'function ' + AInfo.Name +
    '.GetHashCode: Integer;' + FModel.LineBreak + 'begin' + FModel.LineBreak + mBody + 'end;' + FModel.LineBreak);
  mEdits := mEdits + [mEdit];
  AFix := TRuleFix.Create(cTexts[TComponentsMembersText.OverrideHash].Fmt([string.Join(', ', mNames)]), mEdits);
  Result := True;
end;

// Equals ohne GetHashCode: melden, mit Korrektur.
procedure TEqualsWithoutGetHashCodeScan.ReportEqualsOnly(const AInfo: TClassInfo);
var
  mHeader: TSyntaxNode;
  mKnown: Boolean;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  if AncestorOverrides(AInfo.Name, 'GetHashCode', mKnown) or not mKnown then
  begin
    Exit;
  end;
  mHeader := MemberHeader(AInfo.Body, 'Equals');
  mFixes := nil;
  if HashFix(AInfo, mHeader, mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(TTextRange.Create(mHeader.StartPos, mHeader.EndPos), cTexts[TComponentsMembersText.EqualsOnly].Text,
    TRuleConfidence.High, mFixes);
end;

// GetHashCode ohne Equals: melden.
procedure TEqualsWithoutGetHashCodeScan.ReportHashOnly(const AInfo: TClassInfo);
var
  mHeader: TSyntaxNode;
  mKnown: Boolean;
begin
  if AncestorOverrides(AInfo.Name, 'Equals', mKnown) or not mKnown then
  begin
    Exit;
  end;
  mHeader := MemberHeader(AInfo.Body, 'GetHashCode');
  FReport.Add(TTextRange.Create(mHeader.StartPos, mHeader.EndPos), cTexts[TComponentsMembersText.HashOnly].Text,
    TRuleConfidence.High);
end;

procedure TEqualsWithoutGetHashCodeScan.CheckClasses;
var
  mInfo: TClassInfo;
  mHasEquals, mHasHash: Boolean;
begin
  for mInfo in FModel.Classes do
  begin
    mHasEquals := FModel.DeclaredWith(mInfo, 'Equals', 'override');
    mHasHash := FModel.DeclaredWith(mInfo, 'GetHashCode', 'override');
    if mHasEquals and not mHasHash then
    begin
      ReportEqualsOnly(mInfo);
    end
    else if mHasHash and not mHasEquals then
    begin
      ReportHashOnly(mInfo);
    end;
  end;
end;

// Records der Datei mit class operator Equal und einem Feld, das der Byte-Vergleich falsch vergleicht.
procedure TEqualsWithoutGetHashCodeScan.CollectRecords(ARoot: TSyntaxNode; var ANames: TArray<string>);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.TypeDecl) and IsEqualRecord(FModel, mNode) then
      begin
        ANames := ANames + [mNode.Name];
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

procedure TEqualsWithoutGetHashCodeScan.CheckCreates(ARoot: TSyntaxNode; const ARecords: TArray<string>);
var
  mIndex: Integer;
  mNode, mCollection: TSyntaxNode;
  mKey: string;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mKey := HashedCreateKey(mNode, mCollection);
      if (mKey <> '') and MatchText(mKey, ARecords) and WithoutComparer(mNode) then
      begin
        FReport.Add(TTextRange.Create(mCollection.StartPos, mCollection.EndPos),
          cTexts[TComponentsMembersText.RecordEqual].Fmt(
          [mKey, mCollection.Name]), TRuleConfidence.High);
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

procedure TEqualsWithoutGetHashCodeScan.Run;
var
  mCache: IRuleDerivedCache;
  mRecords: TArray<string>;
begin
  mCache := TRuleDerived.Open(FContext);
  if not PrepareModel(mCache, FContext, FModel) then
  begin
    Exit;
  end;
  if ContainsText(FContext.Text, 'Equals') or ContainsText(FContext.Text, 'GetHashCode') then
  begin
    CheckClasses;
  end;
  if ContainsText(FContext.Text, 'operator') then
  begin
    mRecords := nil;
    CollectRecords(FContext.Tree.Root, mRecords);
    if mRecords <> nil then
    begin
      CheckCreates(FContext.Tree.Root, mRecords);
    end;
  end;
end;

procedure TEqualsWithoutGetHashCodeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TEqualsWithoutGetHashCodeScan;
begin
  mScan := TEqualsWithoutGetHashCodeScan.Create(AContext, AReport);
  mScan.Run;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Components.Members', cTexts);

end.
