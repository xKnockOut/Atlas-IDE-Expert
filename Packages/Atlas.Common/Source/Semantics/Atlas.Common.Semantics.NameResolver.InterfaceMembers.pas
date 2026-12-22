/// <summary>Findet Interface-Methoden, die eine Klasse noch nicht implementiert.</summary>
/// <remarks>
/// Fehlende Interface-Methoden einer Klasse: Methoden der Interfaces aus der Vorfahrenliste (samt deren Vorfahren),
/// die weder die Klasse noch eine Vorfahrklasse implementiert, nicht per Zuordnung (procedure IFoo.Bar = Baz) und
/// nicht über ein delegiertes Interface (implements). Signaturen werden ohne Unit-Präfixe verglichen (#466).</remarks>
unit Atlas.Common.Semantics.NameResolver.InterfaceMembers;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Expressions,
  Atlas.Common.Semantics.NameResolver.SignatureKeys;

type
  /// <summary>Sammelt für einen Aufruf die fehlenden Interface-Methoden einer Klasse.</summary>
  TResolverInterfaceMembers = class
  private
    FParts: TResolverParts;
    FOwnUnitName: string;
    FKeys: TResolverSignatureKeys;
    // Signaturschlüssel implementierter Methoden, Namen von Methoden der RTL-Basis ohne Index, Zuordnungen
    // ("ifoo.bar"), schon besuchte und delegierte Interfaces.
    FImplemented: TDictionary<string, Boolean>;
    FByName: TDictionary<string, Boolean>;
    FResolutions: TDictionary<string, Boolean>;
    FSeenInterfaces: TDictionary<string, Boolean>;
    FDelegated: TDictionary<string, Boolean>;
    FList: TList<TResolvedSymbol>;
    FComplete: Boolean;
    /// <summary>Trägt die Methoden einer RTL-Basis ohne Index (TObject, TInterfacedObject und Verwandte) nach Namen
    /// ein; False, wenn ABase keine bekannte Wurzel ist.</summary>
    function AddRoot(const ABase: string): Boolean;
    /// <summary>Trägt das per implements übernommene Interface AName und seine Vorfahren als erledigt ein.</summary>
    procedure AddDelegated(const AName: string; const AUnit: TUnitIndex);
    /// <summary>Merkt die Methodenzuordnungen (IFoo.Bar = Baz) der Klasse ASymbol.</summary>
    procedure AddResolutions(const ASymbol: TIndexSymbol);
    /// <summary>Merkt die Methoden der Klasse AClass als umgesetzt, dazu ihre Methodenzuordnungen.</summary>
    procedure CollectClassLevel(const AClass: TResolvedSymbol; const AUnit: TUnitIndex);
    /// <summary>Schließt die Klassenkette bei AClass ab: Methoden der RTL-Basis eintragen; eine unbekannte Basis macht
    /// das Ergebnis unvollständig.</summary>
    procedure CloseChain(const AClass: TResolvedSymbol);
    /// <summary>Merkt die Methoden von AOwn und allen Vorfahrklassen als umgesetzt; ein unbekannter Vorfahr macht das
    /// Ergebnis unvollständig.</summary>
    procedure CollectImplemented(const AOwn: TResolvedSymbol);
    /// <summary>Ist AIntf neu, im Index und nicht per implements übernommen? Merkt es dann als besucht; AUnit ist seine
    /// Unit.</summary>
    function EnterInterface(const AIntf: TResolvedSymbol; out AUnit: TUnitIndex): Boolean;
    /// <summary>Ist die Interface-Methode ASymbol schon umgesetzt: gleiche Signatur, Name einer RTL-Basis oder
    /// Methodenzuordnung?</summary>
    function IsCovered(const AKey: string; const AIntf: TResolvedSymbol; const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Nimmt die Methoden von AIntf, die noch nicht umgesetzt sind, mit ihren Typbindungen in die Liste
    /// auf.</summary>
    procedure CollectInterfaceLevel(const AIntf: TResolvedSymbol; const AUnit: TUnitIndex);
    /// <summary>Sammelt die fehlenden Methoden des Interfaces AName und seiner Vorfahren; anderes als ein Interface
    /// bleibt wirkungslos.</summary>
    procedure CollectInterface(const AName: string; const AOwnerUnit: TUnitIndex);
  public
    /// <summary>Sammler über die Teile AParts (gehören weiter dem Aufrufer); AOwnUnitName ist die Unit der
    /// Klasse.</summary>
    constructor Create(const AParts: TResolverParts; const AOwnUnitName: string);
    destructor Destroy; override;
    /// <summary>Fehlende Methoden der Klasse AOwn aus AOwnerUnit. AAncestors: Vorfahrenliste (leer = die von AOwn),
    /// ADelegated: per implements übernommene Interfaces; AComplete: Die Klassenkette war ganz bekannt.</summary>
    function Collect(const AOwn: TResolvedSymbol; const AOwnerUnit: TUnitIndex;
      const AAncestors, ADelegated: TArray<string>; out AComplete: Boolean): TArray<TResolvedSymbol>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  // Öffentliche Methoden von TObject: Sie können Interface-Methoden gleichen Namens implementieren.
  cObjectMethods: array[0..29] of string = ('Free', 'DisposeOf', 'ClassType', 'ClassName', 'ClassNameIs',
    'ClassParent', 'ClassInfo', 'InstanceSize', 'InheritsFrom', 'MethodAddress', 'MethodName', 'QualifiedClassName',
    'FieldAddress', 'GetInterface', 'GetInterfaceEntry', 'GetInterfaceTable', 'UnitName', 'UnitScope', 'Equals',
    'GetHashCode', 'ToString', 'SafeCallException', 'AfterConstruction', 'BeforeDestruction', 'Dispatch',
    'DefaultHandler', 'NewInstance', 'FreeInstance', 'Destroy', 'InitInstance');
  // RTL-Basen, die IInterface implementieren; ohne Index gelten sie als Wurzel der Kette.
  cInterfacedRoots: array[0..4] of string = ('TInterfacedObject', 'TAggregatedObject', 'TContainedObject',
    'TSingletonImplementation', 'TNoRefCountObject');
  cInterfaceMethods: array[0..2] of string = ('QueryInterface', '_AddRef', '_Release');

/// <summary>Interfaces, deren Methoden fehlen können: AAncestors, sonst die Vorfahren von AOwn mit eingesetzten
/// Typargumenten. Erst sie binden die Typparameter des Interfaces (IComparer&lt;TKunde&gt;: T=TKunde), sonst
/// weichen alle Köpfe mit T ab.</summary>
function InterfaceNames(const AOwn: TResolvedSymbol; const AAncestors: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := AAncestors;
  if Length(Result) > 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AOwn.Ancestors) do
  begin
    Result := Result + [TResolverText.Substitute(AOwn.AncestorText(mIndex), AOwn.Bindings)];
  end;
end;

/// <summary>Trägt alle Namen aus ANames klein geschrieben in ATarget ein.</summary>
procedure AddNames(ATarget: TDictionary<string, Boolean>; const ANames: array of string);
var
  mName: string;
begin
  for mName in ANames do
  begin
    ATarget.AddOrSetValue(LowerCase(mName), True);
  end;
end;

{ TResolverInterfaceMembers }

constructor TResolverInterfaceMembers.Create(const AParts: TResolverParts; const AOwnUnitName: string);
begin
  inherited Create;
  FParts := AParts;
  FOwnUnitName := AOwnUnitName;
  FKeys := TResolverSignatureKeys.Create(AParts);
  FImplemented := TDictionary<string, Boolean>.Create;
  FByName := TDictionary<string, Boolean>.Create;
  FResolutions := TDictionary<string, Boolean>.Create;
  FSeenInterfaces := TDictionary<string, Boolean>.Create;
  FDelegated := TDictionary<string, Boolean>.Create;
  FList := TList<TResolvedSymbol>.Create;
end;

destructor TResolverInterfaceMembers.Destroy;
begin
  FList.Free;
  FDelegated.Free;
  FSeenInterfaces.Free;
  FResolutions.Free;
  FByName.Free;
  FImplemented.Free;
  FKeys.Free;
  inherited;
end;

function TResolverInterfaceMembers.AddRoot(const ABase: string): Boolean;
var
  mInterfaced: Boolean;
begin
  // Methoden einer RTL-Basis ohne Index nach Namen; False, wenn ABase keine bekannte Wurzel ist.
  mInterfaced := (ABase <> '') and MatchText(TResolverText.BareTypeName(ABase), cInterfacedRoots);
  Result := (ABase = '') or SameText(TResolverText.BareTypeName(ABase), 'TObject') or mInterfaced;
  if not Result then
  begin
    Exit;
  end;
  AddNames(FByName, cObjectMethods);
  if mInterfaced then
  begin
    AddNames(FByName, cInterfaceMethods);
  end;
end;

procedure TResolverInterfaceMembers.AddDelegated(const AName: string; const AUnit: TUnitIndex);
var
  mDelegate, mParent: TResolvedSymbol;
  mLevel: Integer;
begin
  // Interface AName und seine Vorfahren als übernommen eintragen.
  FDelegated.AddOrSetValue(UpperCase(TResolverText.BareTypeName(AName)), True);
  if not FParts.Lookup.ResolveTypeText(AName, AUnit, True, mDelegate) then
  begin
    Exit;
  end;
  for mLevel := 0 to cMaxDepth do
  begin
    FDelegated.AddOrSetValue(UpperCase(mDelegate.Name), True);
    if not FParts.Typing.AncestorOf(mDelegate, mParent) or (mParent.SymbolKind <> TIndexSymbolKind.InterfaceType) then
    begin
      Break;
    end;
    mDelegate := mParent;
  end;
end;

procedure TResolverInterfaceMembers.AddResolutions(const ASymbol: TIndexSymbol);
var
  mName, mKey: string;
  mDot: Integer;
begin
  for mName in ASymbol.Resolutions do
  begin
    // "IFoo.Bar=Baz": Schlüssel ifoo.bar ohne Unit-Präfix vor IFoo.
    mKey := Copy(mName, 1, Pos('=', mName) - 1);
    mDot := LastDelimiter('.', mKey);
    FResolutions.AddOrSetValue(LowerCase(TResolverText.BareTypeName(Copy(mKey, 1, mDot - 1)) +
      Copy(mKey, mDot, MaxInt)), True);
  end;
end;

procedure TResolverInterfaceMembers.CollectClassLevel(const AClass: TResolvedSymbol; const AUnit: TUnitIndex);
var
  mBindings: TArray<string>;
  mSymbol: TIndexSymbol;
begin
  // Methoden der Klasse, dazu Zuordnungen "IFoo.Bar = Baz".
  mBindings := FKeys.Unqualified(AClass.Bindings, FOwnUnitName);
  for mSymbol in AUnit.Symbols do
  begin
    if SameText(mSymbol.Container, AClass.QualifiedName) and (mSymbol.Kind in cRoutineKinds) then
    begin
      FImplemented.AddOrSetValue(FKeys.KeyOf(mSymbol, mBindings, AUnit), True);
    end
    else if SameText(mSymbol.QualifiedName, AClass.QualifiedName) then
    begin
      AddResolutions(mSymbol);
    end;
  end;
end;

procedure TResolverInterfaceMembers.CloseChain(const AClass: TResolvedSymbol);
var
  mParent: string;
  mAncestor: TResolvedSymbol;
begin
  // Kette zu Ende: ohne Vorfahr bzw. nur mit Interfaces gilt TObject, sonst eine bekannte RTL-Basis.
  mParent := '';
  if (Length(AClass.Ancestors) > 0) and not (FParts.Typing.AncestorOf(AClass, mAncestor) and
    (mAncestor.SymbolKind = TIndexSymbolKind.InterfaceType)) then
  begin
    mParent := AClass.Ancestors[0];
  end;
  if not AddRoot(mParent) then
  begin
    FComplete := False;
  end;
end;

procedure TResolverInterfaceMembers.CollectImplemented(const AOwn: TResolvedSymbol);
var
  mCurrent, mAncestor: TResolvedSymbol;
  mUnit: TUnitIndex;
  mDepth: Integer;
begin
  // Methoden der Klasse und ihrer Vorfahrklassen.
  mCurrent := AOwn;
  for mDepth := 0 to cMaxDepth do
  begin
    if (mCurrent.SymbolKind = TIndexSymbolKind.InterfaceType) or not FParts.Units.UnitOf(mCurrent, mUnit) then
    begin
      FComplete := False;
      Exit;
    end;
    CollectClassLevel(mCurrent, mUnit);
    if not FParts.Typing.AncestorOf(mCurrent, mAncestor) or
      (mAncestor.SymbolKind = TIndexSymbolKind.InterfaceType) then
    begin
      CloseChain(mCurrent);
      Exit;
    end;
    mCurrent := mAncestor;
  end;
end;

function TResolverInterfaceMembers.EnterInterface(const AIntf: TResolvedSymbol; out AUnit: TUnitIndex): Boolean;
var
  mKey: string;
begin
  mKey := UpperCase(AIntf.QualifiedName);
  Result := not FSeenInterfaces.ContainsKey(mKey) and FParts.Units.UnitOf(AIntf, AUnit);
  if Result then
  begin
    FSeenInterfaces.Add(mKey, True);
    Result := not FDelegated.ContainsKey(UpperCase(AIntf.Name));
  end;
end;

function TResolverInterfaceMembers.IsCovered(const AKey: string; const AIntf: TResolvedSymbol;
  const ASymbol: TIndexSymbol): Boolean;
begin
  Result := FImplemented.ContainsKey(AKey) or FByName.ContainsKey(LowerCase(ASymbol.Name)) or
    FResolutions.ContainsKey(LowerCase(TResolverText.BareTypeName(AIntf.Name) + '.' + ASymbol.Name));
end;

procedure TResolverInterfaceMembers.CollectInterfaceLevel(const AIntf: TResolvedSymbol; const AUnit: TUnitIndex);
var
  mBindings: TArray<string>;
  mSymbol: TIndexSymbol;
  mKey: string;
  mMember: TResolvedSymbol;
begin
  mBindings := FKeys.Unqualified(AIntf.Bindings, FOwnUnitName);
  for mSymbol in AUnit.Symbols do
  begin
    if not SameText(mSymbol.Container, AIntf.QualifiedName) or not (mSymbol.Kind in cRoutineKinds) then
    begin
      Continue;
    end;
    mKey := FKeys.KeyOf(mSymbol, mBindings, AUnit);
    if IsCovered(mKey, AIntf, mSymbol) then
    begin
      Continue;
    end;
    FImplemented.Add(mKey, True);
    mMember := TResolvedSymbol.FromIndex(AUnit, mSymbol);
    mMember.Bindings := mBindings;
    FList.Add(mMember);
  end;
end;

procedure TResolverInterfaceMembers.CollectInterface(const AName: string; const AOwnerUnit: TUnitIndex);
var
  mIntf, mAncestor: TResolvedSymbol;
  mUnit: TUnitIndex;
  mDepth: Integer;
begin
  // Das Interface mit seinen Vorfahren.
  if not FParts.Lookup.ResolveTypeText(AName, AOwnerUnit, True, mIntf) or
    (mIntf.SymbolKind <> TIndexSymbolKind.InterfaceType) then
  begin
    Exit;
  end;
  mDepth := 0;
  while (mDepth <= cMaxDepth) and EnterInterface(mIntf, mUnit) do
  begin
    CollectInterfaceLevel(mIntf, mUnit);
    if not FParts.Typing.AncestorOf(mIntf, mAncestor) or (mAncestor.SymbolKind <> TIndexSymbolKind.InterfaceType) then
    begin
      Break;
    end;
    mIntf := mAncestor;
    Inc(mDepth);
  end;
end;

function TResolverInterfaceMembers.Collect(const AOwn: TResolvedSymbol; const AOwnerUnit: TUnitIndex;
  const AAncestors, ADelegated: TArray<string>; out AComplete: Boolean): TArray<TResolvedSymbol>;
var
  mName: string;
begin
  FComplete := True;
  CollectImplemented(AOwn);
  for mName in ADelegated do
  begin
    AddDelegated(mName, AOwnerUnit);
  end;
  for mName in InterfaceNames(AOwn, AAncestors) do
  begin
    CollectInterface(mName, AOwnerUnit);
  end;
  AComplete := FComplete;
  Result := FList.ToArray;
end;

end.
