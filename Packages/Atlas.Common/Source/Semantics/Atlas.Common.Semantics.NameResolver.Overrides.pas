/// <summary>Überschriebene und umgesetzte Methoden je Methode einer Unit.</summary>
/// <remarks>
/// Zu jeder Methode der Klassen einer Unit die Methoden, die sie überschreibt oder umsetzt (SCIP-Export):
/// - override: die gleiche Methode (Name und Signatur über TResolverSignatureKeys) in jedem Klassenvorfahren, der sie
///   deklariert, bis zu der Stufe, die sie einführt (virtual, dynamic, abstract ohne override);
/// - Interface-Methoden aus der Vorfahrenliste der Klasse samt den Vorfahren der Interfaces, bei override auch die der
///   Klassenvorfahren bis zur Einführung: Deren Methodentabelle ruft die überschreibende Methode auf. Eine
///   Methodenzuordnung (procedure IFoo.Bar = Baz) geht dem gleichen Namen vor.
/// Nur was sicher feststeht: Bricht die Vorfahrenkette ab oder weicht die Signatur ab, fehlt der Eintrag. Verdeckende
/// Methoden (reintroduce, ohne override) überschreiben nichts. Interfaces, die eine Property mit implements übernimmt,
/// bleiben weg, ebenso Interface-Methoden, die eine Klasse nur mit einer geerbten Methode umsetzt: Die geerbte Methode
/// kennt das Interface nicht.</remarks>
unit Atlas.Common.Semantics.NameResolver.Overrides;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Expressions,
  Atlas.Common.Semantics.NameResolver.SignatureKeys;

type
  /// <summary>Überschriebene und umgesetzte Methoden je Symbol einer Unit, parallel zu TUnitIndex.Symbols; nächste
  /// Stufe zuerst.</summary>
  TResolvedOverrides = TArray<TArray<TResolvedSymbol>>;

  /// <summary>Sammelt für einen Aufruf die überschriebenen und umgesetzten Methoden einer Unit.</summary>
  TResolverOverrides = class
  private type
    /// <summary>Methode der Klasse, deren Vorfahren gerade durchlaufen werden.</summary>
    TOwnMethod = record
      /// <summary>Stelle in den Symbolen der Unit.</summary>
      Position: Integer;
      /// <summary>Signaturschlüssel; '' solange ihn niemand braucht.</summary>
      Key: string;
      /// <summary>override, dessen einführende Methode noch nicht gefunden ist.</summary>
      Open: Boolean;
    end;
    /// <summary>Klasse oder Interface einer Stufe mit ihrer Unit und den Bindungen ohne Unit-Präfixe.</summary>
    TLevel = record
      TypeSymbol: TResolvedSymbol;
      OwnerUnit: TUnitIndex;
      Bindings: TArray<string>;
    end;
  private
    FParts: TResolverParts;
    FKeys: TResolverSignatureKeys;
    FUnit: TUnitIndex;
    FMethods: TArray<TOwnMethod>;
    FResult: TResolvedOverrides;
    /// <summary>Per implements übernommene Interfaces der Stufe samt Vorfahren (Name groß).</summary>
    FDelegated: TDictionary<string, Boolean>;
    /// <summary>Methodenzuordnungen der Stufe ("IFoo.Bar=Baz").</summary>
    FResolutions: TArray<string>;
    /// <summary>Stufe zu AType aus der Unit AOwnerUnit.</summary>
    function LevelOf(const AType: TResolvedSymbol; const AOwnerUnit: TUnitIndex): TLevel;
    /// <summary>Signaturschlüssel der eigenen Methode AMethod.</summary>
    function OwnKey(AMethod: Integer): string;
    /// <summary>Trägt AFound als überschrieben bzw. umgesetzt von der eigenen Methode AMethod ein, jede Stelle
    /// einmal.</summary>
    procedure Add(AMethod: Integer; const AFound: TResolvedSymbol);
    /// <summary>Merkt die in der Klasse AClass deklarierten Methoden (ohne Rümpfe); AMembers: Stellen der Methoden mit
    /// diesem Container. False ohne Methoden.</summary>
    function ReadMethods(const AClass: TResolvedSymbol; const AMembers: TArray<Integer>): Boolean;
    /// <summary>Virtuelle Methoden der Stufe ALevel, die offene Methoden überschreiben.</summary>
    procedure MatchVirtuals(const ALevel: TLevel);
    /// <summary>Methodenzuordnungen und delegierte Interfaces der Klasse der Stufe ALevel.</summary>
    procedure ReadClauses(const ALevel: TLevel);
    /// <summary>Trägt das per implements übernommene Interface AName der Stufe ALevel samt Vorfahren ein, bis zu
    /// einem, den die Klasse selbst aufführt.</summary>
    procedure AddDelegated(const ALevel: TLevel; const AName: string);
    /// <summary>Name der Methode, die AMethod des Interfaces AInterface umsetzt; AListed: Interface aus der
    /// Vorfahrenliste, über das es erreicht wurde.</summary>
    function ImplementingName(const AListed, AInterface: TResolvedSymbol; const AMethod: string): string;
    /// <summary>Methoden des Interfaces AInterface, die eigene Methoden umsetzen; AOwn: Stufe der Klasse selbst.
    /// </summary>
    procedure MatchInterface(const AListed: TResolvedSymbol; const AInterface: TLevel; AOwn: Boolean);
    /// <summary>Alle Interfaces der Stufe ALevel mit ihren Vorfahren.</summary>
    procedure MatchInterfaces(const ALevel: TLevel; AOwn: Boolean);
    /// <summary>Ist noch eine eigene Methode offen?</summary>
    function AnyOpen: Boolean;
    /// <summary>Durchläuft die Klasse an APosition und ihre Vorfahren.</summary>
    procedure CollectClass(APosition: Integer; const AMembers: TArray<Integer>);
  public
    /// <summary>Sammler über die Teile AParts; sie gehören weiter dem Aufrufer.</summary>
    constructor Create(const AParts: TResolverParts);
    destructor Destroy; override;
    /// <summary>Überschriebene und umgesetzte Methoden je Symbol von AUnit; leer bei allem, was keine Methode einer
    /// Klasse ist.</summary>
    function Collect(const AUnit: TUnitIndex): TResolvedOverrides;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

const
  /// <summary>Methoden, die überschreiben können.</summary>
  cMethodKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];
  /// <summary>Klausel einer Property, die ein Interface übernimmt.</summary>
  cImplements = ' implements ';

/// <summary>Interfaces hinter implements im Kopf ASignature einer Property; leer ohne.</summary>
function ImplementedNames(const ASignature: string): TArray<string>;
var
  mStart, mIndex: Integer;
  mText: string;
begin
  Result := nil;
  mStart := Pos(cImplements, LowerCase(ASignature));
  if mStart = 0 then
  begin
    Exit;
  end;
  mText := Copy(ASignature, mStart + Length(cImplements), MaxInt);
  if Pos(';', mText) > 0 then
  begin
    mText := Copy(mText, 1, Pos(';', mText) - 1);
  end;
  Result := TResolverText.SplitArgs(mText);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Trim(Result[mIndex]);
  end;
end;

/// <summary>Steht AMember aus AOwnerUnit in der Deklaration AType und nicht als Rumpf dahinter oder in einem
/// gleichnamigen Typ mit anderen Typparametern (IRepo neben IRepo&lt;T&gt;)? In verschiedenen Dateien ({$I} im Typ)
/// gilt das Mitglied als deklariert.</summary>
function DeclaredIn(const AType: TResolvedSymbol; const AOwnerUnit: TUnitIndex; const AMember: TIndexSymbol): Boolean;
begin
  Result := SameText(AMember.Container, AType.QualifiedName) and
    (not TPathKeys.Same(AType.FileName, AOwnerUnit.SymbolFile(AMember)) or
    AType.Range.Encloses(AMember.SelectionRange.StartPos));
end;

/// <summary>Führt AType das Interface AName in seiner Vorfahrenliste auf?</summary>
function ListsAncestor(const AType: TResolvedSymbol; const AName: string): Boolean;
var
  mAncestor: string;
begin
  Result := False;
  for mAncestor in AType.Ancestors do
  begin
    Result := Result or SameText(TResolverText.BareTypeName(mAncestor), AName);
  end;
end;

{ TResolverOverrides }

constructor TResolverOverrides.Create(const AParts: TResolverParts);
begin
  inherited Create;
  FParts := AParts;
  FKeys := TResolverSignatureKeys.Create(AParts);
  FDelegated := TDictionary<string, Boolean>.Create;
end;

destructor TResolverOverrides.Destroy;
begin
  FDelegated.Free;
  FKeys.Free;
  inherited;
end;

function TResolverOverrides.LevelOf(const AType: TResolvedSymbol; const AOwnerUnit: TUnitIndex): TLevel;
begin
  Result.TypeSymbol := AType;
  Result.OwnerUnit := AOwnerUnit;
  Result.Bindings := FKeys.Unqualified(AType.Bindings, FUnit.UnitName);
end;

function TResolverOverrides.OwnKey(AMethod: Integer): string;
begin
  if FMethods[AMethod].Key = '' then
  begin
    FMethods[AMethod].Key := FKeys.KeyOf(FUnit.Symbols[FMethods[AMethod].Position], nil, FUnit);
  end;
  Result := FMethods[AMethod].Key;
end;

procedure TResolverOverrides.Add(AMethod: Integer; const AFound: TResolvedSymbol);
var
  mPosition, mIndex: Integer;
begin
  mPosition := FMethods[AMethod].Position;
  for mIndex := 0 to High(FResult[mPosition]) do
  begin
    if TPathKeys.Same(FResult[mPosition][mIndex].FileName, AFound.FileName) and
      SameText(FResult[mPosition][mIndex].UnitName, AFound.UnitName) and
      (FResult[mPosition][mIndex].SelectionRange.StartPos = AFound.SelectionRange.StartPos) then
    begin
      Exit;
    end;
  end;
  FResult[mPosition] := FResult[mPosition] + [AFound];
end;

function TResolverOverrides.ReadMethods(const AClass: TResolvedSymbol; const AMembers: TArray<Integer>): Boolean;
var
  mPosition, mCount: Integer;
begin
  FMethods := nil;
  SetLength(FMethods, Length(AMembers));
  mCount := 0;
  for mPosition in AMembers do
  begin
    if DeclaredIn(AClass, FUnit, FUnit.Symbols[mPosition]) then
    begin
      FMethods[mCount].Position := mPosition;
      FMethods[mCount].Open := FUnit.Symbols[mPosition].HasDirective('override');
      Inc(mCount);
    end;
  end;
  SetLength(FMethods, mCount);
  Result := mCount > 0;
end;

procedure TResolverOverrides.MatchVirtuals(const ALevel: TLevel);
var
  mMethod, mPosition: Integer;
  mSymbol: TIndexSymbol;
  mKind: TIndexSymbolKind;
begin
  for mMethod := 0 to High(FMethods) do
  begin
    if not FMethods[mMethod].Open then
    begin
      Continue;
    end;
    mKind := FUnit.Symbols[FMethods[mMethod].Position].Kind;
    for mPosition in ALevel.OwnerUnit.SymbolsNamed(FUnit.Symbols[FMethods[mMethod].Position].Name) do
    begin
      mSymbol := ALevel.OwnerUnit.Symbols[mPosition];
      if mSymbol.IsVirtual and (mSymbol.Kind = mKind) and
        DeclaredIn(ALevel.TypeSymbol, ALevel.OwnerUnit, mSymbol) and
        (FKeys.KeyOf(mSymbol, ALevel.Bindings, ALevel.OwnerUnit) = OwnKey(mMethod)) then
      begin
        Add(mMethod, TResolvedSymbol.FromIndex(ALevel.OwnerUnit, mSymbol));
        // Ohne override führt diese Stufe die Methode ein; Vorfahren darüber haben eine andere.
        FMethods[mMethod].Open := mSymbol.HasDirective('override');
        Break;
      end;
    end;
  end;
end;

procedure TResolverOverrides.AddDelegated(const ALevel: TLevel; const AName: string);
var
  mInterface, mNext: TResolvedSymbol;
  mDepth: Integer;
begin
  FDelegated.AddOrSetValue(UpperCase(TResolverText.BareTypeName(AName)), True);
  if not FParts.Lookup.ResolveTypeText(AName, ALevel.OwnerUnit, True, mInterface) then
  begin
    Exit;
  end;
  for mDepth := 0 to cMaxDepth do
  begin
    FDelegated.AddOrSetValue(UpperCase(mInterface.Name), True);
    // Einen selbst aufgeführten Vorfahren setzt die Klasse um, samt dessen Vorfahren.
    if not FParts.Typing.AncestorOf(mInterface, mNext) or ListsAncestor(ALevel.TypeSymbol, mNext.Name) then
    begin
      Break;
    end;
    mInterface := mNext;
  end;
end;

procedure TResolverOverrides.ReadClauses(const ALevel: TLevel);
var
  mIndex: Integer;
  mName: string;
begin
  FDelegated.Clear;
  FResolutions := nil;
  // Über den Index statt for-in: keine Kopie jedes Symbols der Unit.
  for mIndex := 0 to High(ALevel.OwnerUnit.Symbols) do
  begin
    if ALevel.OwnerUnit.Symbols[mIndex].Kind = TIndexSymbolKind.Property_ then
    begin
      if DeclaredIn(ALevel.TypeSymbol, ALevel.OwnerUnit, ALevel.OwnerUnit.Symbols[mIndex]) then
      begin
        for mName in ImplementedNames(ALevel.OwnerUnit.Symbols[mIndex].Signature) do
        begin
          AddDelegated(ALevel, mName);
        end;
      end;
    end
    else if (ALevel.OwnerUnit.Symbols[mIndex].Resolutions <> nil) and
      SameText(ALevel.OwnerUnit.Symbols[mIndex].QualifiedName, ALevel.TypeSymbol.QualifiedName) and
      (ALevel.OwnerUnit.Symbols[mIndex].SelectionRange.StartPos = ALevel.TypeSymbol.SelectionRange.StartPos) then
    begin
      FResolutions := ALevel.OwnerUnit.Symbols[mIndex].Resolutions;
    end;
  end;
end;

function TResolverOverrides.ImplementingName(const AListed, AInterface: TResolvedSymbol;
  const AMethod: string): string;
var
  mResolution, mLeft, mOwner: string;
  mEqual, mDot: Integer;
begin
  Result := AMethod;
  for mResolution in FResolutions do
  begin
    // "IFoo.Bar=Baz": Baz setzt Bar aus IFoo um; IFoo darf auch das Interface sein, das Bar nur erbt.
    mEqual := Pos('=', mResolution);
    mLeft := Trim(Copy(mResolution, 1, mEqual - 1));
    mDot := LastDelimiter('.', mLeft);
    mOwner := TResolverText.BareTypeName(Copy(mLeft, 1, mDot - 1));
    if SameText(Copy(mLeft, mDot + 1, MaxInt), AMethod) and
      (SameText(mOwner, AInterface.Name) or SameText(mOwner, AListed.Name)) then
    begin
      Exit(Trim(Copy(mResolution, mEqual + 1, MaxInt)));
    end;
  end;
end;

procedure TResolverOverrides.MatchInterface(const AListed: TResolvedSymbol; const AInterface: TLevel;
  AOwn: Boolean);
var
  mIndex, mMethod: Integer;
  mNamed, mSymbol: TIndexSymbol;
begin
  for mIndex := 0 to High(AInterface.OwnerUnit.Symbols) do
  begin
    if (AInterface.OwnerUnit.Symbols[mIndex].Kind <> TIndexSymbolKind.Method) or
      not DeclaredIn(AInterface.TypeSymbol, AInterface.OwnerUnit, AInterface.OwnerUnit.Symbols[mIndex]) then
    begin
      Continue;
    end;
    mSymbol := AInterface.OwnerUnit.Symbols[mIndex];
    mNamed := mSymbol;
    mNamed.Name := ImplementingName(AListed, AInterface.TypeSymbol, mSymbol.Name);
    for mMethod := 0 to High(FMethods) do
    begin
      if (AOwn or FMethods[mMethod].Open) and
        SameText(FUnit.Symbols[FMethods[mMethod].Position].Name, mNamed.Name) and
        not FUnit.Symbols[FMethods[mMethod].Position].HasDirective('class') and
        (FKeys.KeyOf(mNamed, AInterface.Bindings, AInterface.OwnerUnit) = OwnKey(mMethod)) then
      begin
        Add(mMethod, TResolvedSymbol.FromIndex(AInterface.OwnerUnit, mSymbol));
      end;
    end;
  end;
end;

procedure TResolverOverrides.MatchInterfaces(const ALevel: TLevel; AOwn: Boolean);
var
  mIndex, mDepth: Integer;
  mListed, mInterface, mNext: TResolvedSymbol;
  mUnit: TUnitIndex;
begin
  for mIndex := 0 to High(ALevel.TypeSymbol.Ancestors) do
  begin
    if not FParts.Lookup.ResolveTypeText(TResolverText.Substitute(ALevel.TypeSymbol.AncestorText(mIndex),
      ALevel.TypeSymbol.Bindings), ALevel.OwnerUnit, True, mListed) then
    begin
      Continue;
    end;
    mInterface := mListed;
    mDepth := 0;
    while (mInterface.SymbolKind = TIndexSymbolKind.InterfaceType) and not mInterface.Builtin and
      (mDepth < cMaxDepth) and not FDelegated.ContainsKey(UpperCase(mInterface.Name)) and
      FParts.Units.UnitOf(mInterface, mUnit) do
    begin
      MatchInterface(mListed, LevelOf(mInterface, mUnit), AOwn);
      if not FParts.Typing.AncestorOf(mInterface, mNext) then
      begin
        Break;
      end;
      mInterface := mNext;
      Inc(mDepth);
    end;
  end;
end;

function TResolverOverrides.AnyOpen: Boolean;
var
  mMethod: Integer;
begin
  for mMethod := 0 to High(FMethods) do
  begin
    if FMethods[mMethod].Open then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TResolverOverrides.CollectClass(APosition: Integer; const AMembers: TArray<Integer>);
var
  mCurrent, mNext: TResolvedSymbol;
  mUnit: TUnitIndex;
  mLevel: TLevel;
  mDepth: Integer;
begin
  mCurrent := TResolvedSymbol.FromIndex(FUnit, FUnit.Symbols[APosition]);
  if not ReadMethods(mCurrent, AMembers) then
  begin
    Exit;
  end;
  mUnit := FUnit;
  for mDepth := 0 to cMaxDepth do
  begin
    mLevel := LevelOf(mCurrent, mUnit);
    if Length(mCurrent.Ancestors) > 0 then
    begin
      ReadClauses(mLevel);
      MatchInterfaces(mLevel, mDepth = 0);
    end;
    if mDepth > 0 then
    begin
      MatchVirtuals(mLevel);
    end;
    if not AnyOpen or not FParts.Typing.AncestorOf(mCurrent, mNext) or
      (mNext.SymbolKind <> TIndexSymbolKind.ClassType) or not FParts.Units.UnitOf(mNext, mUnit) then
    begin
      Break;
    end;
    mCurrent := mNext;
  end;
end;

function TResolverOverrides.Collect(const AUnit: TUnitIndex): TResolvedOverrides;
var
  mMembers: TObjectDictionary<string, TList<Integer>>;
  mList: TList<Integer>;
  mIndex: Integer;
begin
  FUnit := AUnit;
  FResult := nil;
  SetLength(FResult, Length(AUnit.Symbols));
  FParts.Place.MoveToUnit(AUnit);
  mMembers := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    for mIndex := 0 to High(AUnit.Symbols) do
    begin
      if (AUnit.Symbols[mIndex].Kind in cMethodKinds) and (AUnit.Symbols[mIndex].Container <> '') then
      begin
        if not mMembers.TryGetValue(UpperCase(AUnit.Symbols[mIndex].Container), mList) then
        begin
          mList := TList<Integer>.Create;
          mMembers.Add(UpperCase(AUnit.Symbols[mIndex].Container), mList);
        end;
        mList.Add(mIndex);
      end;
    end;
    for mIndex := 0 to High(AUnit.Symbols) do
    begin
      if (AUnit.Symbols[mIndex].Kind = TIndexSymbolKind.ClassType) and
        mMembers.TryGetValue(UpperCase(AUnit.Symbols[mIndex].QualifiedName), mList) then
      begin
        CollectClass(mIndex, mList.ToArray);
      end;
    end;
  finally
    mMembers.Free;
  end;
  Result := FResult;
  FResult := nil;
end;

end.
