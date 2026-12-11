unit Rules.Builtin.Ownership.CreateResult;

// Leckregel für den Zugriff auf ein neues Objekt, das nirgends gespeichert wird (#3839):
//   create-result-discarded  T.Create(…).Name (Methode oder Eigenschaft) einer Klasse ohne Owner: Das Objekt wird nur
//                            für diesen einen Zugriff angelegt und nie freigegeben. Bei einer Klasse mit
//                            Referenzzählung (TInterfacedObject) hängt es an keiner Interface-Referenz, der Zähler
//                            bleibt bei 0 (T.Create.Name ist ein Zugriff über die Klasse, nicht über ein Interface).
//   Abgrenzung               create-without-assignment meldet T.Create als eigene Anweisung, create-to-const-interface-
//                            param (#3324) das Objekt als Argument eines const-Interface-Parameters. Beide sehen
//                            den Zugriff auf das frische Objekt nicht; keine doppelte Meldung, weil die Anweisung
//                            hier mit dem Zugriff endet bzw. das Objekt Empfänger statt Argument ist.
// Gemeldet wird nur, wenn der Zugriff das Objekt sicher nicht selbst zurückgibt: eine Prozedur oder ein Mitglied mit
// einem Werttyp (string, Zahl, Boolean, Record, Aufzählung). Liefert das Mitglied eine Klasse oder ein Interface
// (Builder- und fluente Aufrufe wie TStringBuilder.Create.Append(…) liefern oft Self), ist die Art nicht sicher zu
// bestimmen (nicht im Index, überladen) oder gibt der Zugriff frei (Free, Destroy, DisposeOf, Release), schweigt die
// Regel. Still auch bei Komponenten mit Owner, Threads, Records und Klassen, deren Vorfahren nicht bis TObject
// bekannt sind. Korrektur (sicher): (T.Create as IX).Name, wenn die Klasse in der Datei oder im Index genau ein
// Interface hat, das den Namen deklariert.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cCreateResultDiscardedRuleId = 'create-result-discarded';

type
  TCreateResultDiscardedRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert create-result-discarded.</summary>
procedure RegisterOwnershipCreateResultRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Text.Names,
  Rules.Derived,
  Rules.TypedScope,
  Rules.Builtin.Ownership.LocalObjects,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TCreateResultText = (Title, Leak, LeakCounted, CastToInterface);

  /// <summary>Was ein Zugriff auf ein Mitglied zurückgibt: Unclear = nicht sicher zu sagen, ObjectLike = Klasse oder
  /// Interface (kann Self sein), Value = Werttyp, Nothing = Prozedur.</summary>
  TMemberResult = (Unclear, ObjectLike, Value, Nothing);

const
  cTexts: array[TCreateResultText] of TAtlasText = (
    (De: 'Zugriff auf ein neues Objekt, das nirgends gespeichert wird';
     En: 'Access to a new object that is never stored'),
    (De: '%s wird nur für diesen Zugriff angelegt und nirgends gespeichert: Das Objekt wird nie freigegeben. ' +
      'In einer lokalen Variablen halten und mit try … finally freigeben.';
     En: '%s is created only for this access and stored nowhere: the object is never released. ' +
      'Keep it in a local variable and release it with try … finally.'),
    (De: '%s wird nur für diesen Zugriff angelegt und hängt an keiner Interface-Referenz: Der Zähler bleibt bei 0, ' +
      'das Objekt wird nie freigegeben. Über das Interface zugreifen.';
     En: '%s is created only for this access and is held by no interface reference: the reference count stays at ' +
      '0 and the object is never released. Access it through the interface.'),
    (De: 'Auf %s umwandeln: (… as %s)'; En: 'Cast to %s: (… as %s)'));

  /// <summary>Zugriffe, die das Objekt selbst freigeben.</summary>
  cReleasing: array[0..4] of string = ('Free', 'Destroy', 'DisposeOf', 'Release', 'FreeInstance');

  /// <summary>Werttypen der RTL, die nie das Objekt selbst sind.</summary>
  cValueTypes: array[0..24] of string = ('string', 'UnicodeString', 'AnsiString', 'WideString', 'ShortString',
    'Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt', 'SmallInt', 'ShortInt', 'Byte', 'Word',
    'LongInt', 'LongWord', 'Boolean', 'Char', 'Double', 'Single', 'Extended', 'Currency', 'TDateTime', 'Variant');

{$SCOPEDENUMS OFF}

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TCreateResultCheck = class(TTypedScopeRun)
  private
    FDerived: IRuleDerivedCache;
    FAncestry: TAncestry;
    FObjects: TOwnerlessObjects;
    function ClassOfType(const ATypeName: string): TMemberResult;
    function FindMember(const ATypeName, AMember: string; out ASymbol: TIndexSymbol): Boolean;
    function IsLost(const ACall: TConstructorCall): Boolean;
    function ResultOf(const AClassName, AMember: string): TMemberResult;
    function VisibleHere(const ATypeName: string): Boolean;
    function InterfaceFor(const AClassName, AMember: string): string;
    function FixFor(AReceiver: TSyntaxNode; const AClassName, AMember: string): TArray<TRuleFix>;
    procedure CheckAccess(AAccess: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TCreateResultCheck }

constructor TCreateResultCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FDerived := TRuleDerived.Open(AContext);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FDerived, AContext));
  FObjects := TOwnerlessObjects.Create(AContext.Tree.Root, FAncestry);
end;

destructor TCreateResultCheck.Destroy;
begin
  FAncestry.Free;
  inherited Destroy;
end;

/// <summary>Art des Ergebnistyps: Werttyp, Klasse oder Interface (kann Self sein), sonst unklar.</summary>
function TCreateResultCheck.ClassOfType(const ATypeName: string): TMemberResult;
var
  mType: TSymbolLocation;
begin
  Result := TMemberResult.Unclear;
  if MatchText(ATypeName, cValueTypes) then
  begin
    Result := TMemberResult.Value;
  end
  else if FAncestry.FindAnyType(ATypeName, mType) then
  begin
    case mType.Symbol.Kind of
      TIndexSymbolKind.RecordType, TIndexSymbolKind.EnumType:
        Result := TMemberResult.Value;
      TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType:
        Result := TMemberResult.ObjectLike;
    end;
  end;
end;

/// <summary>Das Mitglied AMember (Feld, Eigenschaft oder Methode) der Klasse oder des Interfaces ATypeName oder des
/// nächsten Vorfahren, der es deklariert. False, wenn es fehlt oder auf der Stufe mehrfach vorkommt (Überladung).
/// </summary>
function TCreateResultCheck.FindMember(const ATypeName, AMember: string; out ASymbol: TIndexSymbol): Boolean;
var
  mName: string;
  mType: TSymbolLocation;
  mFound: TArray<TIndexSymbol>;
  mSymbol: TIndexSymbol;
  mDepth: Integer;
begin
  Result := False;
  ASymbol := Default(TIndexSymbol);
  mName := ATypeName;
  mDepth := 0;
  while (mName <> '') and (mDepth < 64) and FAncestry.FindAnyType(mName, mType) do
  begin
    mFound := nil;
    for mSymbol in FAncestry.Members(mType) do
    begin
      if SameText(mSymbol.Name, AMember) then
      begin
        mFound := mFound + [mSymbol];
      end;
    end;
    if mFound <> nil then
    begin
      ASymbol := mFound[0];
      Result := (Length(mFound) = 1) and not MatchText('overload', ASymbol.Directives);
      Exit;
    end;
    mName := FAncestry.ParentOf(mName);
    Inc(mDepth);
  end;
end;

/// <summary>Bleibt das neue Objekt ohne Besitzer? Klassen mit Referenzzählung (Nachfahren von TInterfacedObject) gelten
/// auch ohne bekannte RTL als Klassen, deren Objekt nur ein Interface-Verweis hält; ein Argument Self oder Owner
/// lässt die Regel schweigen wie bei den Klassen ohne Referenzzählung.</summary>
function TCreateResultCheck.IsLost(const ACall: TConstructorCall): Boolean;
begin
  Result := FObjects.IsLost(ACall) or (FAncestry.IsReferenceCounted(ACall.ClassName) and
    (not ACall.HasArguments or not MatchText(ACall.FirstArgument, ['Self', 'Owner', 'AOwner', 'Application'])));
end;

/// <summary>Was gibt AClassName.AMember zurück? Überladene und unbekannte Mitglieder bleiben unklar.</summary>
function TCreateResultCheck.ResultOf(const AClassName, AMember: string): TMemberResult;
var
  mSymbol: TIndexSymbol;
begin
  Result := TMemberResult.Unclear;
  if not FindMember(AClassName, AMember, mSymbol) then
  begin
    Exit;
  end;
  case mSymbol.Kind of
    TIndexSymbolKind.Method:
      if StartsText('procedure', Trim(mSymbol.Signature)) then
      begin
        Result := TMemberResult.Nothing;
      end
      else if mSymbol.TypeName <> '' then
      begin
        Result := ClassOfType(mSymbol.TypeName);
      end;
    TIndexSymbolKind.Property_, TIndexSymbolKind.Field:
      Result := ClassOfType(mSymbol.TypeName);
  end;
end;

/// <summary>Steht der Interface-Typ ATypeName unter diesem Namen auch in dieser Unit zur Verfügung?</summary>
function TCreateResultCheck.VisibleHere(const ATypeName: string): Boolean;
var
  mType: TResolvedSymbol;
begin
  Result := FScope.Resolver.ResolveTypeTextFrom(TRuleDerived.UnitIndex(FDerived, FContext), ATypeName, mType) and
    (mType.SymbolKind = TIndexSymbolKind.InterfaceType);
end;

/// <summary>Das einzige Interface der Klasse, das AMember deklariert; '' bei keinem oder mehreren.</summary>
function TCreateResultCheck.InterfaceFor(const AClassName, AMember: string): string;
var
  mClass, mType: TSymbolLocation;
  mIndex, mCount: Integer;
  mName: string;
  mSymbol: TIndexSymbol;
begin
  Result := '';
  mCount := 0;
  if not FAncestry.FindClass(AClassName, mClass) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mClass.Symbol.Ancestors) do
  begin
    mName := TTextNames.BareTypeName(mClass.Symbol.Ancestors[mIndex]);
    if (mClass.Symbol.Ancestors[mIndex] = mName) and FAncestry.FindAnyType(mName, mType) and
      (mType.Symbol.Kind = TIndexSymbolKind.InterfaceType) and
      FindMember(mName, AMember, mSymbol) then
    begin
      Result := mName;
      Inc(mCount);
    end;
  end;
  if (mCount <> 1) or not VisibleHere(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Korrektur: (T.Create as IX).Name, nur bei einer Klasse mit Referenzzählung.</summary>
function TCreateResultCheck.FixFor(AReceiver: TSyntaxNode; const AClassName, AMember: string): TArray<TRuleFix>;
var
  mInterface: string;
begin
  Result := nil;
  mInterface := '';
  if FAncestry.IsReferenceCounted(AClassName) then
  begin
    mInterface := InterfaceFor(AClassName, AMember);
  end;
  if mInterface <> '' then
  begin
    Result := [TRuleFix.Create(cTexts[TCreateResultText.CastToInterface].Fmt([mInterface, mInterface]),
      [TTextEdit.Create(TTextRange.Create(AReceiver.StartPos, AReceiver.EndPos),
      '(' + FScope.Text(AReceiver) + ' as ' + mInterface + ')')], True)];
  end;
end;

procedure TCreateResultCheck.CheckAccess(AAccess: TSyntaxNode);
var
  mCall: TConstructorCall;
  mReceiver: TSyntaxNode;
  mText: TCreateResultText;
  mResult: TMemberResult;
begin
  if (AAccess.ChildCount = 0) or not ConstructorCall(AAccess[0], mCall) or MatchText(AAccess.Name, cReleasing) or
    not IsLost(mCall) then
  begin
    Exit;
  end;
  mResult := ResultOf(mCall.ClassName, AAccess.Name);
  if not (mResult in [TMemberResult.Value, TMemberResult.Nothing]) then
  begin
    Exit;
  end;
  mReceiver := AAccess[0];
  mText := TCreateResultText.Leak;
  if FAncestry.IsReferenceCounted(mCall.ClassName) then
  begin
    mText := TCreateResultText.LeakCounted;
  end;
  FReport.Add(TTextRange.Create(mReceiver.StartPos, mReceiver.EndPos), cTexts[mText].Fmt([FScope.Text(mReceiver)]),
    TRuleConfidence.Medium, FixFor(mReceiver, mCall.ClassName, AAccess.Name));
end;

procedure TCreateResultCheck.Run;
var
  mAccess: TSyntaxNode;
begin
  for mAccess in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.MemberAccess) do
  begin
    CheckAccess(mAccess);
  end;
end;

{ TCreateResultDiscardedRule }

function TCreateResultDiscardedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCreateResultDiscardedRuleId, TRuleSeverity.Warning,
    cTexts[TCreateResultText.Title].Text);
end;

procedure TCreateResultDiscardedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TCreateResultCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, '.Create') then
  begin
    Exit;
  end;
  mCheck := TCreateResultCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterOwnershipCreateResultRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TCreateResultDiscardedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Ownership.CreateResult', cTexts);

end.
