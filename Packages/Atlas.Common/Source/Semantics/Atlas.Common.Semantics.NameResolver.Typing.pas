/// <summary>Typen der Namensauflösung: Typ eines Namens, Vorfahren, Helfer, Sichtbarkeit und Methodenklasse.</summary>
/// <remarks>
/// Typen der Namensauflösung: Typ eines aufgelösten Namens (Aliase verfolgt, Inline-Variablen aus ihrem
/// Ausdruck), Vorfahren, Helfer, Klassenreferenzen, Sichtbarkeit von Mitgliedern und die Klasse der Methode an der
/// Stelle.</remarks>
unit Atlas.Common.Semantics.NameResolver.Typing;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Place,
  Atlas.Common.Semantics.NameResolver.Units,
  Atlas.Common.Semantics.NameResolver.Lookup,
  Atlas.Common.Semantics.NameResolver.Locals;

type
  TResolverTyping = class
  private
    FPlace: TResolverPlace;
    FUnits: TResolverUnits;
    FLookup: TResolverLookup;
    FInfer: TResolverInferFunc;
    FLocals: TResolverLocals;
    // Je Baum: Helfer je Typname und aufgelöste Vorfahren je Typ (sonst läuft jeder Mitgliedszugriff
    // die ganze Vererbungskette neu durch). Gelten, solange FCacheEpoch dem Stand der Stelle entspricht.
    FHelpers: TDictionary<string, TResolvedSymbol>;
    FAncestors: TDictionary<string, TResolvedSymbol>;
    // Je Ort (Datei, Unit, Abschnitt): Namen der Units aus uses, die überhaupt Helfer deklarieren, in der Reihenfolge
    // von ScopeUnits. HelperFor kopierte sonst für jeden neuen Typ alle Units der uses-Liste: Eine Unit, die 800
    // Formulare einbindet und deren Methoden aufruft, kostete 800 × 800 Kopien (unused-public-member, 15.12.2026).
    FHelperUnits: TDictionary<string, TArray<string>>;
    // Je Klasse (Datei, Name, Typargumente) die geschachtelten Typen aller Vorfahren: Jede Frage nach dem Typ eines
    // Mitglieds sucht dort, und fast alle Klassen erben keinen.
    FInheritedTypes: TDictionary<string, TArray<TResolvedSymbol>>;
    FCacheEpoch: Integer;
    // Klasse der umgebenden Methode, einmal je Ortswechsel (FClassMove): 0 = noch nicht ermittelt, 1 = keine,
    // 2 = FClass, 3 = wird gerade ermittelt. FClasses: dazu die umgebenden Typen (MethodClasses).
    FClassState: Integer;
    FClass: TResolvedSymbol;
    FClasses: TArray<TResolvedSymbol>;
    FClassMove: Integer;
    /// <summary>Leert die baumbezogenen Zwischenspeicher, wenn die Stelle den Baum gewechselt hat.</summary>
    procedure SyncCaches;
    /// <summary>Units aus uses am Ort APlaceKey, die Helfer deklarieren (FHelperUnits).</summary>
    function HelperUnits(const APlaceKey: string): TArray<string>;
    /// <summary>Letzter für AType sichtbarer Helfer in AUnit (AHelper); False ohne.</summary>
    function HelperIn(const AUnit: TUnitIndex; const AType: TResolvedSymbol; out AHelper: TResolvedSymbol): Boolean;
    /// <summary>Typ, von dem TypeOf ausgeht, bevor Aliase verfolgt werden.</summary>
    function StartType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>TFoo.Create liefert ein TFoo.</summary>
    function ConstructedType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>Inline-Variable ohne Typangabe: Typ des Ausdrucks.</summary>
    function InferredType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>Deklarierter Typ samt Typargumenten, in der Unit der Deklaration aufgelöst.</summary>
    function DeclaredType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>Typtext AText eines Typs oder Namens AResolved: lokaler Typ der Routine, verschachtelter Typ des
    /// Mitglieds, sonst in der Unit AFromUnit aufgelöst.</summary>
    function ResolveDeclared(const AResolved: TResolvedSymbol; const AText: string; const AFromUnit: TUnitIndex;
      AWithImplementation: Boolean; out AType: TResolvedSymbol): Boolean;
    /// <summary>Sieht die Deklaration ASymbol aus AUnit das uses und die Typen des implementation-Teils? Es zählt ihr
    /// Abschnitt, nicht der der Anfrage (#2811).</summary>
    function SeesImplementation(const ASymbol: TResolvedSymbol; const AUnit: TUnitIndex): Boolean;
    /// <summary>Generischer Typtext AText der Deklaration ADeclaration, lokale und geschachtelte Typen darin
    /// eindeutig (QualifiedName): In der Unit des generischen Typs kann derselbe Name etwas anderes heißen.</summary>
    function QualifiedText(const ADeclaration: TResolvedSymbol; const AText: string): string;
    /// <summary>Name ATypeName mit AArity Typparametern an ADeclaration: geschachtelte Typen (auch TFoo.TItem) mit
    /// Unit und umgebendem Typ, lokale (und solche in generischen Typen) mit cUnnamed davor, andere
    /// unverändert.</summary>
    function QualifiedName(const ADeclaration: TResolvedSymbol; const ATypeName: string; AArity: Integer): string;
    /// <summary>Vorfahr AText von AType, wenn der bloße Name AType selbst trifft (TButton = class(Vcl.StdCtrls.TButton);
    /// der Index kennt die Unit davor nicht): der gleichnamige Typ aus den uses.</summary>
    function NamesakeAncestor(const AType: TResolvedSymbol; const AText: string; const AFromUnit: TUnitIndex;
      AWithImplementation: Boolean; out AAncestor: TResolvedSymbol): Boolean;
    /// <summary>AText mit eingesetzten Typargumenten ABindings; darin steht cUnnamed vor jedem Namen ohne Unit: Er
    /// galt an einer anderen Stelle und darf hier nicht nachgeschlagen werden.</summary>
    function Substituted(const AText: string; const ABindings: TArray<string>): string;
    /// <summary>Typ mit dem Namen TFoo.TItem ohne Unit davor, wie ihn ADeclaration meint; TFoo darf auch ein Alias
    /// oder ein Nachfahre des umgebenden Typs sein.</summary>
    function RelativeType(const ADeclaration: TResolvedSymbol; const ATypeName: string; AArity: Integer;
      out AType: TResolvedSymbol): Boolean;
    /// <summary>MemberNestedType bzw. LocalNestedType für einen Typ mit AArity Typparametern (0 = beliebig).</summary>
    function NestedTypeFor(const ADeclaration: TResolvedSymbol; const ATypeName: string; AArity: Integer;
      out AType: TResolvedSymbol): Boolean;
    /// <summary>Geschachtelter Typ ATypeName im Bereich des Typs AContainer aus AUnit, von innen nach außen: je Stufe
    /// erst die eigenen, dann die geerbten. AMember selbst zählt nicht.</summary>
    function NestedInScope(const AUnit: TUnitIndex; const AContainer: string; const AMember: TResolvedSymbol;
      const ATypeName: string; AArity: Integer; out AType: TResolvedSymbol): Boolean;
    /// <summary>Eine Stufe von NestedInScope: nur AContainer mit seinen Vorfahren.</summary>
    function NestedInType(const AUnit: TUnitIndex; const AContainer: string; const AMember: TResolvedSymbol;
      const ATypeName: string; AArity: Integer; out AType: TResolvedSymbol): Boolean;
    /// <summary>Geschachtelte Typen, die der Typ AContainer aus AUnit mit den Typargumenten ABindings erbt, vom
    /// nächsten Vorfahren an.</summary>
    function InheritedTypes(const AUnit: TUnitIndex; const AContainer: string;
      const ABindings: TArray<string>): TArray<TResolvedSymbol>;
    /// <summary>In AAncestor deklarierte Typen, die ein Nachfahre in der Datei AFileName sieht; ihre Bindungen sind die
    /// von AAncestor.</summary>
    function VisibleTypesOf(const AAncestor: TResolvedSymbol; const AFileName: string): TArray<TResolvedSymbol>;
    /// <summary>Verfolgt Aliase von AStart bis zum Grundtyp.</summary>
    function FollowAliases(const AStart: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>Name des Typs der umgebenden Methode (TFoo in TFoo.Bar) bzw. der Property-Deklaration; ''
    /// sonst.</summary>
    function MethodTypeName: string;
    /// <summary>Verschachtelte Typen aus dem Kopf (TAussen.TInnen), innerster zuerst; nil, wenn der Pfad nicht
    /// aufgeht.</summary>
    function NestedMethodClasses(const ATypeName: string): TArray<TResolvedSymbol>;
    /// <summary>Reicht die Vorfahrenkette von AType ohne unbekannten Vorfahren bis TObject bzw. ans Ende?
    /// </summary>
    function ReachesRoot(const AType: TResolvedSymbol): Boolean;
    /// <summary>Stammt einer der Typen AClasses von AOwner ab (oder ist es)?</summary>
    function OneDescendsFrom(const AClasses: TArray<TResolvedSymbol>; const AOwner: TResolvedSymbol): Boolean;
  public
    /// <summary>Typisierung über Stelle, Units und Nachschlagen des Namensauflösers (gehören dem Aufrufer) mit leeren
    /// Merktabellen für Helfer und Vorfahren.</summary>
    constructor Create(APlace: TResolverPlace; AUnits: TResolverUnits; ALookup: TResolverLookup);
    destructor Destroy; override;
    /// <summary>Typ eines aufgelösten Namens, Aliase verfolgt (Typen sind ihr eigener Typ, TFoo.Create ein TFoo).
    /// </summary>
    function TypeOf(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
    /// <summary>Typ mit dem Text ATypeText (Name, auch mit Typargumenten), wie ihn die Deklaration ADeclaration
    /// meint: lokale, geschachtelte und geerbte Typen, dann die Unit in ihrem Abschnitt. Aliase bleiben Aliase.
    /// </summary>
    function DeclaredTypeOf(const ADeclaration: TResolvedSymbol; const ATypeText: string;
      out AType: TResolvedSymbol): Boolean;
    /// <summary>Direkter Vorfahr eines Typs (ohne Angabe TObject bzw. IInterface); False ohne oder bei
    /// Helfern.</summary>
    function AncestorOf(const AType: TResolvedSymbol; out AAncestor: TResolvedSymbol): Boolean;
    /// <summary>Klasse, auf die die Klassenreferenz AType zeigt (class of …), aufgelöst in der Unit von AType.
    /// </summary>
    function ClassRefTargetOf(const AType: TResolvedSymbol; out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Ist AType AAncestor oder stammt davon ab?</summary>
    function DescendsFrom(const AType, AAncestor: TResolvedSymbol): Boolean;
    /// <summary>Ist ASymbol (Mitglied von AOwner aus AOwnerUnit) an der Stelle sichtbar? ALocalChain: Ein Typ
    /// zwischen dem Empfänger und AOwner ist in der aktuellen Unit deklariert; dann sind protected-Mitglieder
    /// sichtbar wie in der Unit von AOwner (TKlasse(Control).Click, #1008).</summary>
    function IsVisible(const ASymbol: TIndexSymbol; const AOwnerUnit: TUnitIndex; const AOwner: TResolvedSymbol;
      ALocalChain: Boolean): Boolean;
    /// <summary>Klasse der umgebenden Methode, einmal je Ortswechsel ermittelt.</summary>
    function CurrentClass(out AType: TResolvedSymbol): Boolean;
    /// <summary>Klasse der umgebenden Methode und die sie umgebenden Typen, innerster zuerst (MethodClasses),
    /// einmal je Ortswechsel ermittelt; leer außerhalb von Methoden.</summary>
    function CurrentClasses: TArray<TResolvedSymbol>;
    /// <summary>Zuletzt sichtbarer Helfer für AType an der Stelle: eigene Unit, dann uses von hinten.</summary>
    function HelperFor(const AType: TResolvedSymbol; out AHelper: TResolvedSymbol): Boolean;
    /// <summary>Vorfahr-Helfer eines Helfers (class helper (TBaseHelper) for T, #848); False ohne.</summary>
    function HelperParent(const AHelper: TResolvedSymbol; out AParent: TResolvedSymbol): Boolean;
    /// <summary>Im Typ AOuter selbst deklarierter Typ AName, ohne Sichtbarkeitsprüfung (Pfad im
    /// Methodenkopf).</summary>
    function NestedType(const AOuter: TResolvedSymbol; const AName: string; out AResult: TResolvedSymbol): Boolean;
    /// <summary>Eingebetteter Typ ATypeName der Methodenklasse oder einer ihrer äußeren Klassen für einen Parameter
    /// bzw. eine lokale Variable ALocal (#2811); False außerhalb von Methoden.</summary>
    function LocalNestedType(const ALocal: TResolvedSymbol; const ATypeName: string;
      out AType: TResolvedSymbol): Boolean;
    /// <summary>Im Typ, zu dem AMember gehört, oder einem ihn umgebenden Typ deklarierter oder geerbter Typ
    /// ATypeName. Solche verschachtelten Typen verdecken gleichnamige Typen der Unit-Ebene und aus dem uses (Feld vom
    /// Typ TKarte.TBytes8 neben Typen.TBytes8). False bei Typtext mit Präfix, Typargumenten oder Zeiger.</summary>
    function MemberNestedType(const AMember: TResolvedSymbol; const ATypeName: string;
      out AType: TResolvedSymbol): Boolean;
    /// <summary>Innerster Typ aus MethodClasses.</summary>
    function MethodClass(out AType: TResolvedSymbol): Boolean;
    /// <summary>Typ der umgebenden Methode und bei verschachtelten Typen (TAussen.TInnen.Methode) die
    /// äußeren Typen, innerster zuerst; ihre Mitglieder sind dort ohne Präfix sichtbar. In einer
    /// Property-Deklaration deren Typ (#690).</summary>
    function MethodClasses: TArray<TResolvedSymbol>;
    /// <summary>Bricht die Vorfahrenkette der umgebenden Klasse an einem unbekannten Typ ab?</summary>
    function HasUnknownAncestor: Boolean;
    /// <summary>Namen ohne Unit von AClass und seinen Vorfahren, AClass zuerst (#483); bricht die Kette ab,
    /// zuletzt der Name des unbekannten Vorfahren. AComplete: Die Kette reicht ohne unbekannten Vorfahren bis zum
    /// Ende (#1326).</summary>
    function AncestorNames(const AClass: TResolvedSymbol; out AComplete: Boolean): TArray<string>;
    /// <summary>Typ eines Ausdrucks für Inline-Variablen ohne Typangabe (TResolverExpressions.ExprSymbol).</summary>
    property Infer: TResolverInferFunc read FInfer write FInfer;
    /// <summary>Lokale Namen: Typen aus dem type-Abschnitt einer Routine verdecken gleichnamige Typen der Unit.
    /// </summary>
    property Locals: TResolverLocals read FLocals write FLocals;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.SyntaxTree,
  System.SysUtils,
  Atlas.Common.Diagnostics.RequestScope;

const
  /// <summary>Vor dem Namen eines Typs, den es nur an seiner Deklaration gibt (QualifiedName): Kein Nachschlagen in
  /// einer Unit trifft ihn. Steht nie in Bindings und fällt keinem Trim zum Opfer.</summary>
  cUnnamed = '?';

{ TResolverTyping }

constructor TResolverTyping.Create(APlace: TResolverPlace; AUnits: TResolverUnits; ALookup: TResolverLookup);
begin
  inherited Create;
  FPlace := APlace;
  FUnits := AUnits;
  FLookup := ALookup;
  FHelpers := TDictionary<string, TResolvedSymbol>.Create;
  FAncestors := TDictionary<string, TResolvedSymbol>.Create;
  FHelperUnits := TDictionary<string, TArray<string>>.Create;
  FInheritedTypes := TDictionary<string, TArray<TResolvedSymbol>>.Create;
  FCacheEpoch := APlace.CacheEpoch;
  FClassMove := APlace.MoveCount;
end;

destructor TResolverTyping.Destroy;
begin
  FInheritedTypes.Free;
  FHelperUnits.Free;
  FAncestors.Free;
  FHelpers.Free;
  inherited;
end;

procedure TResolverTyping.SyncCaches;
begin
  if FCacheEpoch <> FPlace.CacheEpoch then
  begin
    FHelpers.Clear;
    FAncestors.Clear;
    FHelperUnits.Clear;
    FInheritedTypes.Clear;
    FCacheEpoch := FPlace.CacheEpoch;
  end;
end;

function TResolverTyping.StartType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
begin
  // Typen sind ihr eigener Typ; Aliase werden danach verfolgt.
  Result := True;
  if AResolved.IsType then
  begin
    AType := AResolved;
  end
  else if Length(AResolved.Constructed) > 0 then
  begin
    AType := AResolved.Constructed[0];
  end
  else if (AResolved.SymbolKind = TIndexSymbolKind.Constructor_) and (AResolved.Container <> '') then
  begin
    Result := ConstructedType(AResolved, AType);
  end
  else if AResolved.TypeName = '' then
  begin
    Result := InferredType(AResolved, AType);
  end
  else
  begin
    Result := DeclaredType(AResolved, AType);
  end;
end;

function TResolverTyping.ConstructedType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
var
  mFromUnit: TUnitIndex;
begin
  Result := FUnits.UnitOf(AResolved, mFromUnit) and FLookup.ResolveTypeName(AResolved.Container, mFromUnit,
    FPlace.IsCurrentFile(mFromUnit.FileName), AType);
  if Result then
  begin
    AType.Bindings := AResolved.Bindings;
  end;
end;

function TResolverTyping.InferredType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
var
  mValue: TResolvedSymbol;
  mSavedOffset: Integer;
begin
  if (AResolved.Initializer = nil) or (FPlace.InferDepth >= cMaxInferDepth) or (FPlace.Tree = nil) or
    not Assigned(FInfer) then
  begin
    Exit(False);
  end;
  mSavedOffset := FPlace.Offset;
  FPlace.InferDepth := FPlace.InferDepth + 1;
  try
    FPlace.Offset := AResolved.Initializer.StartOffset;
    Result := FInfer(AResolved.Initializer, mValue) and TypeOf(mValue, AType);
  finally
    FPlace.InferDepth := FPlace.InferDepth - 1;
    FPlace.Offset := mSavedOffset;
  end;
end;

function TResolverTyping.DeclaredType(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
begin
  Result := DeclaredTypeOf(AResolved, TResolverText.Substitute(TResolverText.FullType(AResolved.TypeName,
    AResolved.TypeArgs), AResolved.Bindings), AType);
end;

function TResolverTyping.DeclaredTypeOf(const ADeclaration: TResolvedSymbol; const ATypeText: string;
  out AType: TResolvedSymbol): Boolean;
var
  mFromUnit: TUnitIndex;
begin
  Result := FUnits.UnitOf(ADeclaration, mFromUnit) and
    ResolveDeclared(ADeclaration, ATypeText, mFromUnit, SeesImplementation(ADeclaration, mFromUnit), AType);
end;

function TResolverTyping.SeesImplementation(const ASymbol: TResolvedSymbol; const AUnit: TUnitIndex): Boolean;
begin
  // Ein Feld FBitmap: TBitmap im interface-Teil sieht Winapi.Windows aus dem implementation-uses nicht, auch wenn ein
  // Methodenrumpf fragt. Ebenso ein Alias, ein Vorfahr und class of.
  Result := (ASymbol.Kind = TResolvedKind.Local) or
    (FPlace.IsCurrentFile(AUnit.FileName) and FPlace.InImplementationAt(ASymbol.Range.StartPos));
end;

function TResolverTyping.ResolveDeclared(const AResolved: TResolvedSymbol; const AText: string;
  const AFromUnit: TUnitIndex; AWithImplementation: Boolean; out AType: TResolvedSymbol): Boolean;
var
  mIndex: Integer;
begin
  if Pos('<', AText) > 0 then
  begin
    Result := FLookup.ResolveTypeText(QualifiedText(AResolved, AText), AFromUnit, AWithImplementation, AType);
    if Result then
    begin
      for mIndex := 0 to High(AType.Bindings) do
      begin
        AType.Bindings[mIndex] := StringReplace(AType.Bindings[mIndex], cUnnamed, '', [rfReplaceAll]);
      end;
    end;
    Exit;
  end;
  // Lokaler type-Abschnitt (procedure P; type TArt = (...); var A: TArt): Wie bei dcc verdeckt der lokale Typ einen
  // gleichnamigen Typ der Unit.
  Result := ((FLocals <> nil) and FLocals.LocalType(AResolved, AText, AType)) or
    MemberNestedType(AResolved, AText, AType) or LocalNestedType(AResolved, AText, AType) or
    RelativeType(AResolved, AText, 0, AType) or
    FLookup.ResolveTypeText(AText, AFromUnit, AWithImplementation, AType);
end;

function TResolverTyping.QualifiedText(const ADeclaration: TResolvedSymbol; const AText: string): string;
var
  mBase, mArgs: string;
  mArgList: TArray<string>;
  mIndex: Integer;
begin
  TResolverText.SplitGeneric(AText, mBase, mArgs);
  mArgList := TResolverText.SplitArgs(mArgs);
  Result := QualifiedName(ADeclaration, mBase, Length(mArgList));
  if Length(mArgList) > 0 then
  begin
    for mIndex := 0 to High(mArgList) do
    begin
      mArgList[mIndex] := QualifiedText(ADeclaration, mArgList[mIndex]);
    end;
    Result := Result + '<' + string.Join(',', mArgList) + '>';
  end;
end;

function TResolverTyping.Substituted(const AText: string; const ABindings: TArray<string>): string;
var
  mBindings: TArray<string>;
  mBinding, mIndex, mStart: Integer;
  mChain, mText: string;
begin
  mBindings := Copy(ABindings);
  for mBinding := 0 to High(mBindings) do
  begin
    mText := mBindings[mBinding];
    mIndex := Pos('=', mText) + 1;
    mBindings[mBinding] := Copy(mText, 1, mIndex - 1);
    while mIndex <= Length(mText) do
    begin
      mStart := mIndex;
      while (mIndex <= Length(mText)) and TResolverText.IsChainChar(mText[mIndex]) do
      begin
        Inc(mIndex);
      end;
      mChain := Copy(mText, mStart, mIndex - mStart);
      if (mChain <> '') and not FUnits.StartsWithUnit(mChain) then
      begin
        mChain := cUnnamed + mChain;
      end;
      mBindings[mBinding] := mBindings[mBinding] + mChain + Copy(mText, mIndex, 1);
      Inc(mIndex);
    end;
  end;
  Result := TResolverText.Substitute(AText, mBindings);
end;

function TResolverTyping.RelativeType(const ADeclaration: TResolvedSymbol; const ATypeName: string;
  AArity: Integer; out AType: TResolvedSymbol): Boolean;
var
  mDot: Integer;
  mStart, mOuter: TResolvedSymbol;
  mUnit: TUnitIndex;
begin
  mDot := LastDelimiter('.', ATypeName);
  Result := (mDot > 1) and not FUnits.StartsWithUnit(ATypeName) and
    DeclaredTypeOf(ADeclaration, Copy(ATypeName, 1, mDot - 1), mStart) and FollowAliases(mStart, mOuter) and
    not mOuter.Builtin and FUnits.UnitOf(mOuter, mUnit) and
    NestedInType(mUnit, mOuter.QualifiedName, mOuter, Copy(ATypeName, mDot + 1, MaxInt), AArity, AType);
end;

/// <summary>Ist einer der Typen des Pfads AContainer (TAussen.TInnen) aus AUnit generisch?</summary>
function HasGenericType(const AUnit: TUnitIndex; const AContainer: string): Boolean;
var
  mContainer, mOuter: string;
  mPosition: Integer;
begin
  Result := False;
  mContainer := AContainer;
  while mContainer <> '' do
  begin
    mOuter := Copy(mContainer, 1, LastDelimiter('.', mContainer) - 1);
    for mPosition in AUnit.SymbolsNamed(TResolverText.LastPart(mContainer)) do
    begin
      Result := Result or ((AUnit.Symbols[mPosition].Kind in cTypeKinds) and
        (AUnit.Symbols[mPosition].TypeParams <> '') and SameText(AUnit.Symbols[mPosition].Container, mOuter));
    end;
    mContainer := mOuter;
  end;
end;

function TResolverTyping.QualifiedName(const ADeclaration: TResolvedSymbol; const ATypeName: string;
  AArity: Integer): string;
var
  mType: TResolvedSymbol;
  mUnit: TUnitIndex;
begin
  Result := ATypeName;
  if (AArity = 0) and (FLocals <> nil) and FLocals.LocalType(ADeclaration, ATypeName, mType) then
  begin
    Result := cUnnamed + ATypeName;
  end
  else if (NestedTypeFor(ADeclaration, ATypeName, AArity, mType) or
    RelativeType(ADeclaration, ATypeName, AArity, mType)) and FUnits.UnitOf(mType, mUnit) then
  begin
    // TKiste<T>.TItem hat ohne die Typargumente von TKiste keinen eindeutigen Namen.
    Result := cUnnamed + ATypeName;
    if not HasGenericType(mUnit, mType.Container) then
    begin
      Result := mType.UnitName + '.' + mType.QualifiedName;
    end;
  end;
end;

function TResolverTyping.FollowAliases(const AStart: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
var
  mCurrent, mNext: TResolvedSymbol;
  mFromUnit: TUnitIndex;
  mDepth: Integer;
  mText: string;
begin
  mCurrent := AStart;
  mDepth := 0;
  while not mCurrent.Builtin and (mCurrent.SymbolKind = TIndexSymbolKind.TypeAlias) and (mCurrent.TypeName <> '') and
    (mDepth < cMaxDepth) do
  begin
    // Eigene Variable: der out-Parameter würde mCurrent.TypeName vor dem Aufruf leeren.
    mText := Substituted(TResolverText.FullType(mCurrent.TypeName, mCurrent.TypeArgs), mCurrent.Bindings);
    if not FUnits.UnitOf(mCurrent, mFromUnit) or
      not ResolveDeclared(mCurrent, mText, mFromUnit, SeesImplementation(mCurrent, mFromUnit), mNext) then
    begin
      Exit(False);
    end;
    mCurrent := mNext;
    Inc(mDepth);
  end;
  AType := mCurrent;
  Result := True;
end;

function TResolverTyping.MethodTypeName: string;
var
  mRoutines: TArray<TSyntaxNode>;
  mName: string;
  mDot: Integer;
begin
  Result := '';
  if FPlace.Tree = nil then
  begin
    Exit;
  end;
  // Äußerste Routine mit Punkt im Namen: procedure TFoo.Bar
  mRoutines := FPlace.EnclosingRoutines;
  if Length(mRoutines) = 0 then
  begin
    // Zugriffe einer Property (read FName write SetName, #690) und Typen in Mitgliedsdeklarationen stehen im
    // Bereich ihres Typs: Ohne das blieben Zugriffe unaufgelöst, und ein gleichnamiger Typ der Unit verdeckte einen
    // verschachtelten Typ des umgebenden Typs (signature-mismatch wie E2037).
    Exit(FPlace.MemberClassName);
  end;
  mName := mRoutines[High(mRoutines)].Name;
  mDot := LastDelimiter('.', mName);
  if mDot > 0 then
  begin
    Result := Copy(mName, 1, mDot - 1);
  end;
end;

function TResolverTyping.NestedMethodClasses(const ATypeName: string): TArray<TResolvedSymbol>;
var
  mParts: TArray<string>;
  mIndex: Integer;
  mCurrent, mInner: TResolvedSymbol;
begin
  Result := nil;
  mParts := ATypeName.Split(['.']);
  if (Length(mParts) <= 1) or not FLookup.ResolveTypeName(mParts[0], FPlace.Current, True, mCurrent) then
  begin
    Exit;
  end;
  Result := [mCurrent];
  for mIndex := 1 to High(mParts) do
  begin
    // Der Pfad im Kopf benennt den deklarierenden Typ, unabhängig von seiner Sichtbarkeit (strict private
    // verschachtelte Typen werden genauso implementiert). FindMember prüfte die Sichtbarkeit über
    // CurrentClass, das hierher zurückführte.
    if not NestedType(mCurrent, mParts[mIndex], mInner) then
    begin
      Exit(nil);
    end;
    mCurrent := mInner;
    Result := [mCurrent] + Result;
  end;
end;

function TResolverTyping.ReachesRoot(const AType: TResolvedSymbol): Boolean;
var
  mNext, mAncestor: TResolvedSymbol;
  mDepth: Integer;
begin
  mNext := AType;
  for mDepth := 0 to cMaxDepth do
  begin
    if (Length(mNext.Ancestors) = 0) or TResolverText.IsObjectRoot(mNext.Ancestors[0]) then
    begin
      Break;
    end;
    if not AncestorOf(mNext, mAncestor) then
    begin
      Exit(False);
    end;
    mNext := mAncestor;
  end;
  Result := True;
end;

function TResolverTyping.TypeOf(const AResolved: TResolvedSymbol; out AType: TResolvedSymbol): Boolean;
var
  mStart: TResolvedSymbol;
begin
  Result := not AResolved.IsTypeParameter and StartType(AResolved, mStart) and FollowAliases(mStart, AType);
end;

/// <summary>Dieselbe Deklaration? Gleichnamige Typen anderer Units und solche mit anderen Typparametern sind andere
/// Typen.</summary>
function IsSameType(const A, B: TResolvedSymbol): Boolean;
begin
  Result := SameText(A.QualifiedName, B.QualifiedName) and TPathKeys.Same(A.FileName, B.FileName) and
    SameText(A.TypeParams, B.TypeParams);
end;

function TResolverTyping.NamesakeAncestor(const AType: TResolvedSymbol; const AText: string;
  const AFromUnit: TUnitIndex; AWithImplementation: Boolean; out AAncestor: TResolvedSymbol): Boolean;
var
  mBase, mArgs: string;
  mArity: Integer;
  mFound: TResolvedSymbol;
  mUnit: TUnitIndex;
begin
  TResolverText.SplitGeneric(AText, mBase, mArgs);
  mArity := Length(TResolverText.SplitArgs(mArgs));
  if mArity = 0 then
  begin
    mArity := cNonGenericArity;
  end;
  Result := FLookup.LookupInUses(AFromUnit, mBase, AWithImplementation, True, mFound, mArity) and
    FUnits.UnitOf(mFound, mUnit) and
    ResolveDeclared(AType, mUnit.UnitName + '.' + AText, AFromUnit, AWithImplementation, AAncestor);
end;

function TResolverTyping.AncestorOf(const AType: TResolvedSymbol; out AAncestor: TResolvedSymbol): Boolean;
var
  mFromUnit: TUnitIndex;
  mAlias: TResolvedSymbol;
  mName, mKey: string;
  mWithImplementation: Boolean;
begin
  Result := False;
  // Helfer: der "Vorfahr" ist der erweiterte Typ, nicht der Elterntyp.
  if AType.Builtin or not FUnits.UnitOf(AType, mFromUnit) or (AType.SymbolKind = TIndexSymbolKind.HelperType) then
  begin
    Exit;
  end;
  if Length(AType.Ancestors) > 0 then
  begin
    mName := Substituted(AType.AncestorText(0), AType.Bindings);
  end
  else if (AType.SymbolKind = TIndexSymbolKind.ClassType) and not SameText(AType.Name, 'TObject') then
  begin
    mName := 'TObject';
  end
  else if (AType.SymbolKind = TIndexSymbolKind.InterfaceType) and not SameText(AType.Name, 'IInterface') then
  begin
    mName := 'IInterface';
  end
  else
  begin
    Exit;
  end;
  SyncCaches;
  // Die Sichtbarkeit des implementation-Teils gehört zum Schlüssel: Der Cache überdauert ResolveTypeFrom,
  // dort ist Current eine andere Unit.
  mWithImplementation := SeesImplementation(AType, mFromUnit);
  // Ein geschachtelter Vorfahr (TBlatt = class(TKnoten) in TBaum<T>) erbt die Typargumente, ohne sie zu nennen.
  mKey := TPathKeys.KeyOf(mFromUnit.FileName) + UpperCase('|' + AType.QualifiedName + '|' + mName + '|' +
    string.Join(',', AType.Bindings)) + '|' +
    BoolToStr(mWithImplementation, True);
  if FAncestors.TryGetValue(mKey, AAncestor) then
  begin
    Exit(AAncestor.Found);
  end;
  Result := ResolveDeclared(AType, mName, mFromUnit, mWithImplementation, AAncestor) and (not IsSameType(AAncestor,
    AType) or NamesakeAncestor(AType, mName, mFromUnit, mWithImplementation, AAncestor)) and not AAncestor.Builtin;
  // class(TAlias) mit TAlias = TEcht: Vorfahr ist TEcht, der Alias selbst hat keine Member.
  if Result and (AAncestor.SymbolKind = TIndexSymbolKind.TypeAlias) then
  begin
    mAlias := AAncestor;
    Result := FollowAliases(mAlias, AAncestor) and not AAncestor.Builtin and
      not IsSameType(AAncestor, AType);
  end;
  if not Result then
  begin
    AAncestor := TResolvedSymbol.Empty;
  end;
  FAncestors.AddOrSetValue(mKey, AAncestor);
end;

function TResolverTyping.ClassRefTargetOf(const AType: TResolvedSymbol; out ATarget: TResolvedSymbol): Boolean;
var
  mName: string;
  mUnit: TUnitIndex;
begin
  Result := False;
  ATarget := TResolvedSymbol.Empty;
  if AType.Builtin or (AType.SymbolKind <> TIndexSymbolKind.ClassType) or (Length(AType.Ancestors) > 0) then
  begin
    Exit;
  end;
  mName := TResolverText.ClassRefTarget(AType.Signature);
  if (mName = '') or not FUnits.UnitOf(AType, mUnit) then
  begin
    Exit;
  end;
  Result := FLookup.ResolveTypeText(mName, mUnit, SeesImplementation(AType, mUnit), ATarget) and
    not ATarget.Builtin and (ATarget.SymbolKind = TIndexSymbolKind.ClassType) and
    not SameText(ATarget.QualifiedName, AType.QualifiedName);
  if not Result then
  begin
    ATarget := TResolvedSymbol.Empty;
  end;
end;

function TResolverTyping.DescendsFrom(const AType, AAncestor: TResolvedSymbol): Boolean;
var
  mCurrent, mNext: TResolvedSymbol;
  mDepth: Integer;
begin
  mCurrent := AType;
  for mDepth := 0 to cMaxDepth do
  begin
    if SameText(mCurrent.QualifiedName, AAncestor.QualifiedName) and
      SameText(mCurrent.UnitName, AAncestor.UnitName) then
    begin
      Exit(True);
    end;
    if not AncestorOf(mCurrent, mNext) then
    begin
      Exit(False);
    end;
    mCurrent := mNext;
  end;
  Result := False;
end;

/// <summary>Ist einer der Typen AClasses AOwner selbst?</summary>
function OneIs(const AClasses: TArray<TResolvedSymbol>; const AOwner: TResolvedSymbol): Boolean;
var
  mClass: TResolvedSymbol;
begin
  for mClass in AClasses do
  begin
    if SameText(mClass.QualifiedName, AOwner.QualifiedName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverTyping.OneDescendsFrom(const AClasses: TArray<TResolvedSymbol>;
  const AOwner: TResolvedSymbol): Boolean;
var
  mClass: TResolvedSymbol;
begin
  for mClass in AClasses do
  begin
    if DescendsFrom(mClass, AOwner) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverTyping.IsVisible(const ASymbol: TIndexSymbol; const AOwnerUnit: TUnitIndex;
  const AOwner: TResolvedSymbol; ALocalChain: Boolean): Boolean;
var
  mSameUnit: Boolean;
begin
  mSameUnit := FPlace.IsCurrentFile(AOwnerUnit.FileName);
  // Aus anderen Units sind nur Deklarationen im interface sichtbar, keine Rümpfe.
  if not mSameUnit and not ASymbol.InInterface then
  begin
    Exit(False);
  end;
  case ASymbol.Visibility of
    TIndexVisibility.Private:
      Result := mSameUnit;
    // Wie bei dcc gehören verschachtelte Typen zum Bereich der umgebenden Typen: Methoden von TAussen.TInnen
    // sehen strict private von TAussen (Aufruf eines strict private verschachtelten Typs) und protected bzw.
    // strict protected der Vorfahren von TAussen.
    TIndexVisibility.StrictPrivate:
      Result := mSameUnit and OneIs(CurrentClasses, AOwner);
    TIndexVisibility.Protected:
      Result := mSameUnit or ALocalChain or OneDescendsFrom(CurrentClasses, AOwner);
    TIndexVisibility.StrictProtected:
      Result := OneDescendsFrom(CurrentClasses, AOwner);
  else
    Result := True;
  end;
end;

function TResolverTyping.CurrentClass(out AType: TResolvedSymbol): Boolean;
begin
  // Einmal je Ortswechsel: Klasse der umgebenden Methode.
  if FClassMove <> FPlace.MoveCount then
  begin
    FClassMove := FPlace.MoveCount;
    FClassState := 0;
  end;
  if FClassState = 3 then
  begin
    // Sicherheitsnetz, zusätzlich zur Ursachenbehebung in MethodClasses: Führt das Ermitteln
    // der Klasse wieder hierher, gilt „keine Klasse“ statt einer Rekursion bis zum Stapelüberlauf. Im
    // Diagnoselog als „resolve classRecursion“ sichtbar, damit ein neuer Weg dorthin auffällt.
    TRequestDiagnostics.ResolveFailed('classRecursion');
    AType := TResolvedSymbol.Empty;
    Exit(False);
  end;
  if FClassState = 0 then
  begin
    FClassState := 3;
    try
      FClasses := nil;
      if FPlace.Tree <> nil then
      begin
        FClasses := MethodClasses;
      end;
      if Length(FClasses) > 0 then
      begin
        FClass := FClasses[0];
        FClassState := 2;
      end
      else
      begin
        FClassState := 1;
      end;
    except
      // Abbruch der Anfrage: beim nächsten Aufruf neu ermitteln, nicht als Rekursion werten.
      FClassState := 0;
      raise;
    end;
  end;
  AType := FClass;
  Result := FClassState = 2;
end;

function TResolverTyping.CurrentClasses: TArray<TResolvedSymbol>;
var
  mClass: TResolvedSymbol;
begin
  Result := nil;
  if CurrentClass(mClass) then
  begin
    Result := FClasses;
  end;
end;

function TResolverTyping.HelperIn(const AUnit: TUnitIndex; const AType: TResolvedSymbol;
  out AHelper: TResolvedSymbol): Boolean;
var
  mPosition: Integer;
begin
  Result := False;
  AHelper := TResolvedSymbol.Empty;
  // Nur die vorab ermittelten Helfer-Typen der Unit prüfen statt aller Symbole; in einer Unit gilt der letzte.
  for mPosition in FUnits.HelperPositions(AUnit) do
  begin
    if TResolverText.HelperTargets(AUnit.Symbols[mPosition].Ancestors[High(AUnit.Symbols[mPosition].Ancestors)],
      AType) and (AUnit.Symbols[mPosition].InInterface or FPlace.IsCurrentFile(AUnit.FileName)) then
    begin
      AHelper := TResolvedSymbol.FromIndex(AUnit, AUnit.Symbols[mPosition]);
      Result := True;
    end;
  end;
end;

function TResolverTyping.HelperUnits(const APlaceKey: string): TArray<string>;
var
  mUnitName: string;
  mUsed: PUnitIndex;
begin
  if FHelperUnits.TryGetValue(APlaceKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  for mUnitName in FUnits.ScopeUnits(FPlace.Current, FPlace.InImplementation) do
  begin
    // Über den Verweis: FindUnit kopierte je Unit den ganzen Eintrag.
    if FUnits.FindUnitRef(mUnitName, mUsed) and (FUnits.HelperPositions(mUsed^) <> nil) then
    begin
      Result := Result + [mUnitName];
    end;
  end;
  FHelperUnits.Add(APlaceKey, Result);
end;

function TResolverTyping.HelperFor(const AType: TResolvedSymbol; out AHelper: TResolvedSymbol): Boolean;
var
  mPlaceKey, mKey, mUnitName: string;
  mUsed: PUnitIndex;
begin
  SyncCaches;
  // Welche Helfer sichtbar sind, hängt an der Unit und am Abschnitt (uses von interface bzw.
  // implementation); der Cache überdauert ResolveTypeFrom und Abschnittswechsel.
  mPlaceKey := TPathKeys.KeyOf(FPlace.Current.FileName) + UpperCase('|' + FPlace.Current.UnitName) + '|' +
    BoolToStr(FPlace.InImplementation, True);
  mKey := UpperCase(AType.UnitName + '.' + AType.QualifiedName) + '|' + mPlaceKey;
  if FHelpers.TryGetValue(mKey, AHelper) then
  begin
    Exit(AHelper.Found);
  end;
  // Nur der zuletzt sichtbare Helfer wirkt: eigene Unit, dann uses von hinten (nur Units mit Helfern).
  if not HelperIn(FPlace.Current, AType, AHelper) then
  begin
    for mUnitName in HelperUnits(mPlaceKey) do
    begin
      if FUnits.FindUnitRef(mUnitName, mUsed) and HelperIn(mUsed^, AType, AHelper) then
      begin
        Break;
      end;
    end;
  end;
  FHelpers.AddOrSetValue(mKey, AHelper);
  Result := AHelper.Found;
end;

function TResolverTyping.HelperParent(const AHelper: TResolvedSymbol; out AParent: TResolvedSymbol): Boolean;
var
  mFromUnit: TUnitIndex;
begin
  AParent := TResolvedSymbol.Empty;
  if (AHelper.SymbolKind <> TIndexSymbolKind.HelperType) or (Length(AHelper.Ancestors) < 2) or
    not FUnits.UnitOf(AHelper, mFromUnit) then
  begin
    Exit(False);
  end;
  Result := FLookup.ResolveTypeText(AHelper.Ancestors[0], mFromUnit, SeesImplementation(AHelper, mFromUnit),
    AParent) and (AParent.SymbolKind = TIndexSymbolKind.HelperType) and
    not SameText(AParent.QualifiedName, AHelper.QualifiedName);
  if not Result then
  begin
    AParent := TResolvedSymbol.Empty;
  end;
end;

function TResolverTyping.NestedType(const AOuter: TResolvedSymbol; const AName: string;
  out AResult: TResolvedSymbol): Boolean;
var
  mOwnerUnit: TUnitIndex;
  mPosition: Integer;
begin
  Result := False;
  if AOuter.Builtin or not FUnits.UnitOf(AOuter, mOwnerUnit) then
  begin
    Exit;
  end;
  for mPosition in mOwnerUnit.SymbolsNamed(AName) do
  begin
    if (mOwnerUnit.Symbols[mPosition].Kind in cTypeKinds) and
      SameText(mOwnerUnit.Symbols[mPosition].Container, AOuter.QualifiedName) then
    begin
      AResult := TResolvedSymbol.FromIndex(mOwnerUnit, mOwnerUnit.Symbols[mPosition]);
      AResult.Bindings := AOuter.Bindings;
      Exit(True);
    end;
  end;
end;

/// <summary>Hat der Typ mit den Typparametern AParams (T, U) genau AArity davon? 0 = beliebig.</summary>
function HasArity(const AParams: string; AArity: Integer): Boolean;
begin
  Result := (AArity = 0) or (Length(TResolverText.SplitArgs(AParams)) = AArity);
end;

/// <summary>Geschachtelter Typ ATypeName mit AArity Typparametern (0 = beliebig) direkt in AContainer; -1 ohne.
/// AMember selbst zählt nicht: Ein Alias, der auf sich zeigte, wäre eine Schleife.</summary>
function NestedPosition(const AUnit: TUnitIndex; const AContainer, ATypeName: string; AArity: Integer;
  const AMember: TResolvedSymbol): Integer;
var
  mPosition: Integer;
begin
  for mPosition in AUnit.SymbolsNamed(ATypeName) do
  begin
    if (AUnit.Symbols[mPosition].Kind in cTypeKinds) and SameText(AUnit.Symbols[mPosition].Container, AContainer) and
      not (SameText(ATypeName, AMember.Name) and SameText(AContainer, AMember.Container)) and
      HasArity(AUnit.Symbols[mPosition].TypeParams, AArity) then
    begin
      Exit(mPosition);
    end;
  end;
  Result := -1;
end;

function TResolverTyping.VisibleTypesOf(const AAncestor: TResolvedSymbol;
  const AFileName: string): TArray<TResolvedSymbol>;
var
  mUnit: TUnitIndex;
  mPosition: Integer;
  mType: TResolvedSymbol;
begin
  Result := nil;
  if not FUnits.UnitOf(AAncestor, mUnit) then
  begin
    Exit;
  end;
  for mPosition in FUnits.NestedTypePositions(mUnit) do
  begin
    // Private Typen gelten nur in ihrer Unit.
    if SameText(mUnit.Symbols[mPosition].Container, AAncestor.QualifiedName) and
      (mUnit.Symbols[mPosition].Visibility <> TIndexVisibility.StrictPrivate) and
      ((mUnit.Symbols[mPosition].Visibility <> TIndexVisibility.Private) or
        TPathKeys.Same(mUnit.FileName, AFileName)) then
    begin
      mType := TResolvedSymbol.FromIndex(mUnit, mUnit.Symbols[mPosition]);
      mType.Bindings := AAncestor.Bindings;
      Result := Result + [mType];
    end;
  end;
end;

function TResolverTyping.InheritedTypes(const AUnit: TUnitIndex; const AContainer: string;
  const ABindings: TArray<string>): TArray<TResolvedSymbol>;
var
  mKey: string;
  mPosition, mDepth: Integer;
  mCurrent, mNext: TResolvedSymbol;
begin
  SyncCaches;
  // Ohne Baum gilt für die Vorfahren der Abschnitt der Stelle statt ihres eigenen (SeesImplementation).
  mKey := TPathKeys.KeyOf(AUnit.FileName) + UpperCase('|' + AContainer) + '|' + string.Join(',', ABindings) + '|' +
    BoolToStr(FPlace.IsCurrentFile(AUnit.FileName), True) + BoolToStr(FPlace.Tree = nil, True) +
    BoolToStr(FPlace.InImplementation, True);
  if FInheritedTypes.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  // Schon eingetragen, solange gesucht wird: class(TFoo.TAlias) in TFoo selbst fragte sonst ohne Ende.
  FInheritedTypes.AddOrSetValue(mKey, nil);
  for mPosition in AUnit.SymbolsNamed(TResolverText.LastPart(AContainer)) do
  begin
    mCurrent := TResolvedSymbol.FromIndex(AUnit, AUnit.Symbols[mPosition]);
    if mCurrent.IsType and SameText(mCurrent.QualifiedName, AContainer) then
    begin
      mCurrent.Bindings := ABindings;
      mDepth := 0;
      while (mDepth < cMaxDepth) and AncestorOf(mCurrent, mNext) and not TResolverText.IsObjectRoot(mNext.Name) do
      begin
        Result := Result + VisibleTypesOf(mNext, AUnit.FileName);
        mCurrent := mNext;
        Inc(mDepth);
      end;
    end;
  end;
  FInheritedTypes.AddOrSetValue(mKey, Result);
end;

function TResolverTyping.NestedInScope(const AUnit: TUnitIndex; const AContainer: string;
  const AMember: TResolvedSymbol; const ATypeName: string; AArity: Integer; out AType: TResolvedSymbol): Boolean;
var
  mContainer: string;
begin
  Result := False;
  mContainer := AContainer;
  while not Result and (mContainer <> '') do
  begin
    Result := NestedInType(AUnit, mContainer, AMember, ATypeName, AArity, AType);
    mContainer := Copy(mContainer, 1, LastDelimiter('.', mContainer) - 1);
  end;
end;

function TResolverTyping.NestedInType(const AUnit: TUnitIndex; const AContainer: string;
  const AMember: TResolvedSymbol; const ATypeName: string; AArity: Integer; out AType: TResolvedSymbol): Boolean;
var
  mInherited: TResolvedSymbol;
  mPosition: Integer;
begin
  mPosition := NestedPosition(AUnit, AContainer, ATypeName, AArity, AMember);
  if mPosition >= 0 then
  begin
    AType := TResolvedSymbol.FromIndex(AUnit, AUnit.Symbols[mPosition]);
    AType.Bindings := AMember.Bindings;
    Exit(True);
  end;
  // Der Bereich einer Klasse umfasst ihre Vorfahren.
  for mInherited in InheritedTypes(AUnit, AContainer, AMember.Bindings) do
  begin
    if SameText(mInherited.Name, ATypeName) and HasArity(mInherited.TypeParams, AArity) then
    begin
      AType := mInherited;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverTyping.MemberNestedType(const AMember: TResolvedSymbol; const ATypeName: string;
  out AType: TResolvedSymbol): Boolean;
begin
  Result := (AMember.Kind <> TResolvedKind.Local) and NestedTypeFor(AMember, ATypeName, 0, AType);
end;

function TResolverTyping.LocalNestedType(const ALocal: TResolvedSymbol; const ATypeName: string;
  out AType: TResolvedSymbol): Boolean;
begin
  Result := (ALocal.Kind = TResolvedKind.Local) and NestedTypeFor(ALocal, ATypeName, 0, AType);
end;

function TResolverTyping.NestedTypeFor(const ADeclaration: TResolvedSymbol; const ATypeName: string;
  AArity: Integer; out AType: TResolvedSymbol): Boolean;
var
  mClass: TResolvedSymbol;
  mOwnerUnit: TUnitIndex;
begin
  Result := False;
  if ADeclaration.Builtin or (ATypeName = '') or (LastDelimiter('.<>^[ ', ATypeName) > 0) then
  begin
    Exit;
  end;
  if ADeclaration.Kind <> TResolvedKind.Local then
  begin
    // Vom Typ des Mitglieds nach außen (TAussen.TInnen, dann TAussen).
    Result := (ADeclaration.Container <> '') and FUnits.UnitOf(ADeclaration, mOwnerUnit) and
      NestedInScope(mOwnerUnit, ADeclaration.Container, ADeclaration, ATypeName, AArity, AType);
    Exit;
  end;
  // Parameter und lokale Variablen einer Methode (#2811): procedure TAussen.Fill(var APanel: TPanel) meint den
  // eingebetteten TAussen.TPanel vor einem gleichnamigen Typ aus uses, wie bei dcc. Von der Methodenklasse nach
  // außen (TAussen.TInnen, dann TAussen).
  for mClass in MethodClasses do
  begin
    if not mClass.Builtin and FUnits.UnitOf(mClass, mOwnerUnit) and
      NestedInScope(mOwnerUnit, mClass.QualifiedName, mClass, ATypeName, AArity, AType) then
    begin
      Exit(True);
    end;
  end;
end;

function TResolverTyping.MethodClass(out AType: TResolvedSymbol): Boolean;
var
  mClasses: TArray<TResolvedSymbol>;
begin
  mClasses := MethodClasses;
  Result := Length(mClasses) > 0;
  if Result then
  begin
    AType := mClasses[0];
  end;
end;

function TResolverTyping.MethodClasses: TArray<TResolvedSymbol>;
var
  mTypeName: string;
  mCurrent: TResolvedSymbol;
begin
  Result := nil;
  mTypeName := MethodTypeName;
  if mTypeName = '' then
  begin
    Exit;
  end;
  // Verschachtelte Typen zuerst (procedure TAussen.TInnen.Methode): TAussen.TInnen sonst als Unit
  // TAussen gesucht, mit Nachladen über alle Suchpfade, und die Felder blieben unaufgelöst (#647).
  Result := NestedMethodClasses(mTypeName);
  if (Result = nil) and FLookup.ResolveTypeName(mTypeName, FPlace.Current, True, mCurrent) then
  begin
    Result := [mCurrent];
  end;
end;

function TResolverTyping.HasUnknownAncestor: Boolean;
var
  mClass: TResolvedSymbol;
begin
  for mClass in MethodClasses do
  begin
    if not ReachesRoot(mClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TResolverTyping.AncestorNames(const AClass: TResolvedSymbol; out AComplete: Boolean): TArray<string>;
var
  mCurrent, mNext: TResolvedSymbol;
  mDepth: Integer;
begin
  Result := nil;
  AComplete := False;
  if not AClass.Found then
  begin
    Exit;
  end;
  mCurrent := AClass;
  for mDepth := 0 to cMaxDepth do
  begin
    Result := Result + [mCurrent.Name];
    if Length(mCurrent.Ancestors) = 0 then
    begin
      AComplete := True;
      Exit;
    end;
    if not AncestorOf(mCurrent, mNext) then
    begin
      Result := Result + [TResolverText.LastPart(mCurrent.Ancestors[0])];
      Exit;
    end;
    mCurrent := mNext;
  end;
end;

end.
