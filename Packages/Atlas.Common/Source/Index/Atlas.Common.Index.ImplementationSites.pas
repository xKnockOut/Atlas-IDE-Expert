/// <summary>Umsetzungen einer virtuellen oder Interface-Methode (#2635), gemeinsam für Navigation, Aufrufhierarchie und
/// find_implementations.</summary>
/// <remarks>
/// Umsetzungen einer virtuellen oder Interface-Methode (#2635), gemeinsam für „Gehe zu Implementierung“
/// (TImplementations.Targets), die Zahl der Umsetzungen in der Aufrufhierarchie (#1122) und das
/// MCP-Werkzeug find_implementations, damit alle drei dieselben Stellen sehen.
/// - Virtuelle Methode: der eigene Rumpf (bei abstract die Deklaration) und jede Nachfahrenklasse, die die
///   Methode neu deklariert (override, reintroduce oder verdeckend).
/// - Interface-Methode: je Klasse, die das Interface (auch über dessen Nachfahren) umsetzt,
///   - die gleichnamige Methode,
///   - die Methodenzuordnung „procedure IFoo.Bar = MyBar“ (TIndexSymbol.Resolutions),
///   - die Delegation „property … implements IFoo“: die Methode in der Klasse des Feldes; bei einem Feld vom
///     Typ eines Interfaces ist die Umsetzung statisch unbekannt, dann die Property selbst,
///   - sonst die geerbte Methode eines Klassenvorfahren, wenn die Klasse das Interface selbst nennt.
///   Nachfahren einer umsetzenden Klasse zählen nur, wenn sie die Methode neu deklarieren.
/// - Bei Überladungen gelten alle Fassungen des Namens; wer die aufgerufene kennt, nennt in
///   TImplementationMethod.ParamTypes ihre Parametertypen und bekommt nur deren Umsetzungen.
/// Dieselbe Stelle über zwei Wege zählt einmal.</remarks>
unit Atlas.Common.Index.ImplementationSites;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Wie eine Klasse die Methode umsetzt.</summary>
  TImplementationKind = (
    /// <summary>Rumpf der virtuellen Methode selbst.</summary>
    Own,
    /// <summary>Gleichnamige Methode einer Klasse, die das Interface umsetzt.</summary>
    Implements,
    /// <summary>override in einer Nachfahrenklasse.</summary>
    Overrides,
    /// <summary>Deklaration mit abstract, ohne Rumpf.</summary>
    Abstract_,
    /// <summary>reintroduce in einer Nachfahrenklasse.</summary>
    Reintroduces,
    /// <summary>Gleichnamige Methode ohne override: verdeckt die Methode des Vorfahren.</summary>
    Hides,
    /// <summary>Methodenzuordnung procedure IFoo.Bar = MyBar.</summary>
    Mapped,
    /// <summary>Methode eines Klassenvorfahren, die Klasse nennt das Interface selbst.</summary>
    Inherited_,
    /// <summary>property … implements IFoo mit einem Feld vom Typ einer Klasse: deren Methode.</summary>
    Delegated,
    /// <summary>property … implements IFoo mit einem Feld vom Typ eines Interfaces: Umsetzung unbekannt.</summary>
    DelegatedToField);

  TImplementationSite = record
    /// <summary>Klasse, die die Methode umsetzt (bei Delegated die Klasse mit der Property).</summary>
    TypeName: string;
    /// <summary>Klasse, in der die Methode steht; bei Delegated und Inherited_ eine andere als TypeName.</summary>
    DeclaringType: string;
    /// <summary>Name der Methode dort, bei Mapped abweichend vom Namen im Interface; bei DelegatedToField die
    /// Property.</summary>
    MethodName: string;
    Kind: TImplementationKind;
    /// <summary>Property bei Delegated und DelegatedToField; sonst ''.</summary>
    Via: string;
    UnitName: string;
    FileName: string;
    /// <summary>Rumpf, ohne Rumpf die Deklaration (bei DelegatedToField die Property).</summary>
    Range: TTextRange;
    SelectionRange: TTextRange;
    HasBody: Boolean;
  end;

  /// <summary>Gesuchte Methode.</summary>
  TImplementationMethod = record
    Container: string;
    Name: string;
    /// <summary>Datei der Deklaration, in der der eigene Rumpf einer virtuellen Methode gesucht wird; '' = über den
    /// Index.</summary>
    OwnerFile: string;
    /// <summary>Container ist ein Interface.</summary>
    OfInterface: Boolean;
    /// <summary>Überladen: Nur die Fassung mit den Parametertypen ParamTypes zählt.</summary>
    Overloaded: Boolean;
    ParamTypes: TArray<string>;
    /// <summary>Methode AName von AContainer in allen Fassungen.</summary>
    class function Create(const AContainer, AName, AOwnerFile: string; AInterface: Boolean): TImplementationMethod;
      static;
  end;

  /// <summary>Unit der Datei AFileName; für den Editor die Datei aus dem Editor statt aus dem Index.</summary>
  TImplementationUnitFunc = reference to function(const AFileName: string; out AUnit: TUnitIndex): Boolean;

  TImplementationSites = class
  public const
    cMaxSites = 500;
  public
    /// <summary>Umsetzungen der Methode AName von AContainer (siehe Kopf der Unit), in der Reihenfolge der
    /// Vererbung. AInterface: AContainer ist ein Interface. AUnitOf = nil liest alle Units aus dem Index.
    /// </summary>
    class function Find(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
      const AContainer, AName: string; AInterface: Boolean): TArray<TImplementationSite>; overload; static;
    /// <summary>Wie oben; den eigenen Rumpf der virtuellen Methode sucht es in AOwnerFile (Datei der Deklaration,
    /// auch eine nur im Editor geöffnete), '' = über den Index.</summary>
    class function Find(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
      const AContainer, AName, AOwnerFile: string; AInterface: Boolean): TArray<TImplementationSite>; overload;
      static;
    /// <summary>Wie oben für AMethod, bei Überladungen nur deren Fassung; alle Units aus dem Index.</summary>
    class function Find(const AIndex: ISymbolIndex; const AMethod: TImplementationMethod):
      TArray<TImplementationSite>; overload; static;
    /// <summary>Alle Nachfahren von ATypeName über alle Stufen, Kreise erkannt.</summary>
    class function AllDescendants(const AIndex: ISymbolIndex; const ATypeName: string): TArray<TSymbolLocation>;
      static;
    /// <summary>Name der Art für JSON: own, implements, overrides, abstract …</summary>
    class function KindName(AKind: TImplementationKind): string; static;
  end;

implementation

uses
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType];
  cClassKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType];
  cMaxDepth = 32;
  cKindNames: array[TImplementationKind] of string = ('own', 'implements', 'overrides', 'abstract', 'reintroduces',
    'hides', 'mapped', 'inherited', 'delegated', 'delegatedToField');

type
  /// <summary>Gefundene Methode einer Klasse: Deklaration und, wenn vorhanden, Rumpf.</summary>
  TFoundMethod = record
    UnitIndex: TUnitIndex;
    Declaration: TIndexSymbol;
    Body: TIndexSymbol;
    HasBody: Boolean;
  end;

  /// <summary>Eine Suche nach Umsetzungen mit Liste und Doppelten-Erkennung.</summary>
  TSiteSearch = class
  private
    FIndex: ISymbolIndex;
    FUnitOf: TImplementationUnitFunc;
    FMethod: TImplementationMethod;
    /// <summary>Typparameter des Typs, der die Methode deklariert; nur bei Überladungen.</summary>
    FTypeParams: TArray<string>;
    FSites: TList<TImplementationSite>;
    FSeen: TDictionary<string, Boolean>;
    function UnitOf(const AFileName: string; out AUnit: TUnitIndex): Boolean;
    function IsWanted(const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Alle Fassungen der Methode AName des Typs ATypeName, jede mit ihrem Rumpf.</summary>
    function FindMethods(const AUnit: TUnitIndex; const ATypeName, AName: string): TArray<TFoundMethod>;
    function FindType(const ATypeName: string; out AUnit: TUnitIndex; out AType: TIndexSymbol): Boolean;
    function Extends(const AInterface: string): Boolean;
    function NamesInterface(const AType: TIndexSymbol): Boolean;
    function MappedName(const AType: TIndexSymbol; out AName: string): Boolean;
    procedure Add(const AFound: TFoundMethod; const ATypeName: string; AKind: TImplementationKind;
      const AVia: string);
    /// <summary>Trägt alle AFound als AKind ein; False ohne eine.</summary>
    function AddAll(const AFound: TArray<TFoundMethod>; const ATypeName: string; AKind: TImplementationKind;
      const AVia: string): Boolean;
    procedure AddProperty(const AUnit: TUnitIndex; const AProperty: TIndexSymbol; const ATypeName: string);
    function AddInherited(const AType: TIndexSymbol): Boolean;
    function DelegatesInterface(const AProperty: TIndexSymbol): Boolean;
    function AddDelegated(const AUnit: TUnitIndex; const AType: TIndexSymbol): Boolean;
    procedure AddOwn;
    procedure AddVirtualIn(const ALocation: TSymbolLocation);
    procedure AddInterfaceIn(const ALocation: TSymbolLocation);
  public
    constructor Create(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
      const AMethod: TImplementationMethod);
    destructor Destroy; override;
    function Run: TArray<TImplementationSite>;
  end;

/// <summary>Name ohne Typargumente und ohne Unit-Präfix: "Unit.IList&lt;T&gt;" → "IList".</summary>
function ShortTypeName(const AName: string): string;
var
  mAt: Integer;
begin
  Result := AName;
  mAt := Pos('<', Result);
  if mAt > 0 then
  begin
    Result := Copy(Result, 1, mAt - 1);
  end;
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt).Trim;
end;

/// <summary>Kind der Deklaration ADeclaration in einer Nachfahrenklasse: abstract, override, reintroduce oder
/// verdeckend.</summary>
function RedeclarationKind(const ADeclaration: TIndexSymbol): TImplementationKind;
begin
  if ADeclaration.HasDirective('abstract') then
  begin
    Result := TImplementationKind.Abstract_;
  end
  else if ADeclaration.HasDirective('override') then
  begin
    Result := TImplementationKind.Overrides;
  end
  else if ADeclaration.HasDirective('reintroduce') then
  begin
    Result := TImplementationKind.Reintroduces;
  end
  else
  begin
    Result := TImplementationKind.Hides;
  end;
end;

{ TImplementationMethod }

class function TImplementationMethod.Create(const AContainer, AName, AOwnerFile: string; AInterface: Boolean):
  TImplementationMethod;
begin
  Result := Default(TImplementationMethod);
  Result.Container := AContainer;
  Result.Name := AName;
  Result.OwnerFile := AOwnerFile;
  Result.OfInterface := AInterface;
end;

{ TSiteSearch }

constructor TSiteSearch.Create(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
  const AMethod: TImplementationMethod);
var
  mUnit: TUnitIndex;
  mType: TIndexSymbol;
begin
  inherited Create;
  FIndex := AIndex;
  FUnitOf := AUnitOf;
  FMethod := AMethod;
  FSites := TList<TImplementationSite>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
  if FMethod.Overloaded and FindType(FMethod.Container, mUnit, mType) and (mType.TypeParams <> '') then
  begin
    FTypeParams := mType.TypeParams.Split([',']);
  end;
end;

destructor TSiteSearch.Destroy;
begin
  FSeen.Free;
  FSites.Free;
  inherited;
end;

function TSiteSearch.UnitOf(const AFileName: string; out AUnit: TUnitIndex): Boolean;
begin
  if Assigned(FUnitOf) then
  begin
    Result := FUnitOf(AFileName, AUnit);
  end
  else
  begin
    Result := FIndex.FindFile(AFileName, AUnit);
  end;
end;

/// <summary>Kommt einer der Typparameter ANames im Typtext AType vor (T in TArray&lt;T&gt;)?</summary>
function UsesTypeParam(const AType: string; const ANames: TArray<string>): Boolean;
var
  mPart: string;
begin
  for mPart in AType.Split(['<', '>', ',', ' ', '.']) do
  begin
    if MatchText(mPart, ANames) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ist ASymbol die gesuchte Fassung? Ein Parametertyp aus einem Typparameter passt zu jedem Typ, weil die
/// Umsetzung dort den konkreten nennt.</summary>
function TSiteSearch.IsWanted(const ASymbol: TIndexSymbol): Boolean;
var
  mIndex: Integer;
begin
  if not FMethod.Overloaded or TTextArrays.SameTexts(ASymbol.ParamTypes, FMethod.ParamTypes) then
  begin
    Exit(True);
  end;
  Result := Length(ASymbol.ParamTypes) = Length(FMethod.ParamTypes);
  for mIndex := 0 to High(FMethod.ParamTypes) do
  begin
    Result := Result and (SameText(ASymbol.ParamTypes[mIndex], FMethod.ParamTypes[mIndex]) or
      UsesTypeParam(FMethod.ParamTypes[mIndex], FTypeParams));
  end;
end;

/// <summary>Stelle der Deklaration in AFound, deren Rumpf ASymbol ist; -1, wenn ASymbol selbst eine ist.</summary>
function DeclarationOf(const AFound: TArray<TFoundMethod>; const ASymbol: TIndexSymbol): Integer;
begin
  for Result := 0 to High(AFound) do
  begin
    if not AFound[Result].HasBody and TTextArrays.SameTexts(AFound[Result].Declaration.ParamTypes,
      ASymbol.ParamTypes) then
    begin
      Exit;
    end;
  end;
  // Ohne Überladung darf der Rumpf die Parameter weglassen oder ihre Typen anders schreiben.
  Result := -1;
  if (Length(AFound) = 1) and not AFound[0].Declaration.HasDirective('overload') then
  begin
    Result := 0;
  end;
end;

function TSiteSearch.FindMethods(const AUnit: TUnitIndex; const ATypeName, AName: string): TArray<TFoundMethod>;
var
  mPosition, mAt: Integer;
  mFound: TFoundMethod;
begin
  // Die Deklarationen in der Klasse stehen vor den Rümpfen. Nur gleichnamige Symbole: Die Suche läuft je
  // Nachfahre, in großen Units mit vielen Klassen zählt jedes Symbol.
  Result := nil;
  for mPosition in AUnit.SymbolsNamed(AName) do
  begin
    if not (AUnit.Symbols[mPosition].Kind in cRoutineKinds) or
      not SameText(AUnit.Symbols[mPosition].Container, ATypeName) or not IsWanted(AUnit.Symbols[mPosition]) then
    begin
      Continue;
    end;
    mAt := DeclarationOf(Result, AUnit.Symbols[mPosition]);
    if mAt < 0 then
    begin
      mFound := Default(TFoundMethod);
      mFound.UnitIndex := AUnit;
      mFound.Declaration := AUnit.Symbols[mPosition];
      Result := Result + [mFound];
    end
    else
    begin
      Result[mAt].Body := AUnit.Symbols[mPosition];
      Result[mAt].HasBody := True;
    end;
  end;
end;

function TSiteSearch.FindType(const ATypeName: string; out AUnit: TUnitIndex; out AType: TIndexSymbol): Boolean;
var
  mLocation: TSymbolLocation;
  mShort: string;
begin
  mShort := ShortTypeName(ATypeName);
  for mLocation in FIndex.FindSymbols(mShort) do
  begin
    if (mLocation.Symbol.Kind in cTypeKinds) and SameText(ShortTypeName(mLocation.Symbol.QualifiedName), mShort) and
      UnitOf(mLocation.FileName, AUnit) then
    begin
      AType := mLocation.Symbol;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ist AInterface das gesuchte Interface oder einer seiner Nachfahren?</summary>
function TSiteSearch.Extends(const AInterface: string): Boolean;
var
  mUnit: TUnitIndex;
  mType: TIndexSymbol;
  mCurrent: string;
  mDepth: Integer;
begin
  mCurrent := AInterface;
  for mDepth := 0 to cMaxDepth do
  begin
    if SameText(ShortTypeName(mCurrent), ShortTypeName(FMethod.Container)) then
    begin
      Exit(True);
    end;
    if not (FindType(mCurrent, mUnit, mType) and (mType.Kind = TIndexSymbolKind.InterfaceType) and
      (Length(mType.Ancestors) > 0)) then
    begin
      Break;
    end;
    mCurrent := mType.Ancestors[0];
  end;
  Result := False;
end;

/// <summary>Nennt die Klasse AType das gesuchte Interface (oder einen Nachfahren) in ihrer Vorfahrenliste?
/// </summary>
function TSiteSearch.NamesInterface(const AType: TIndexSymbol): Boolean;
var
  mAncestor: string;
begin
  for mAncestor in AType.Ancestors do
  begin
    if Extends(mAncestor) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Methodenzuordnung "IFoo.Bar=MyBar" der Klasse AType für die gesuchte Methode.</summary>
function TSiteSearch.MappedName(const AType: TIndexSymbol; out AName: string): Boolean;
var
  mResolution, mLeft: string;
  mAt: Integer;
begin
  for mResolution in AType.Resolutions do
  begin
    mAt := Pos('=', mResolution);
    mLeft := Trim(Copy(mResolution, 1, mAt - 1));
    if (mAt > 0) and SameText(Copy(mLeft, LastDelimiter('.', mLeft) + 1, MaxInt), FMethod.Name) and
      Extends(Copy(mLeft, 1, LastDelimiter('.', mLeft) - 1)) then
    begin
      AName := Trim(Copy(mResolution, mAt + 1, MaxInt));
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TSiteSearch.Add(const AFound: TFoundMethod; const ATypeName: string; AKind: TImplementationKind;
  const AVia: string);
var
  mSite: TImplementationSite;
  mSymbol: TIndexSymbol;
  mKey: string;
begin
  mSymbol := AFound.Declaration;
  if AFound.HasBody then
  begin
    mSymbol := AFound.Body;
  end;
  mKey := TPathKeys.KeyOf(AFound.UnitIndex.FileName) + '|' + IntToStr(mSymbol.SelectionRange.StartPos.Line) + '|' +
    IntToStr(mSymbol.SelectionRange.StartPos.Character);
  if FSeen.ContainsKey(mKey) or (FSites.Count >= TImplementationSites.cMaxSites) then
  begin
    Exit;
  end;
  FSeen.Add(mKey, True);
  mSite := Default(TImplementationSite);
  mSite.TypeName := ATypeName;
  mSite.DeclaringType := mSymbol.Container;
  mSite.MethodName := mSymbol.Name;
  mSite.Kind := AKind;
  if AFound.Declaration.HasDirective('abstract') then
  begin
    mSite.Kind := TImplementationKind.Abstract_;
  end;
  mSite.Via := AVia;
  mSite.UnitName := AFound.UnitIndex.UnitName;
  mSite.FileName := AFound.UnitIndex.FileName;
  mSite.Range := mSymbol.Range;
  mSite.SelectionRange := mSymbol.SelectionRange;
  mSite.HasBody := AFound.HasBody;
  FSites.Add(mSite);
end;

function TSiteSearch.AddAll(const AFound: TArray<TFoundMethod>; const ATypeName: string;
  AKind: TImplementationKind; const AVia: string): Boolean;
var
  mFound: TFoundMethod;
begin
  for mFound in AFound do
  begin
    Add(mFound, ATypeName, AKind, AVia);
  end;
  Result := AFound <> nil;
end;

procedure TSiteSearch.AddProperty(const AUnit: TUnitIndex; const AProperty: TIndexSymbol; const ATypeName: string);
var
  mFound: TFoundMethod;
begin
  mFound := Default(TFoundMethod);
  mFound.UnitIndex := AUnit;
  mFound.Declaration := AProperty;
  Add(mFound, ATypeName, TImplementationKind.DelegatedToField, AProperty.Name);
end;

/// <summary>Methode eines Klassenvorfahren von AType, wenn die Klasse das Interface selbst nennt.</summary>
function TSiteSearch.AddInherited(const AType: TIndexSymbol): Boolean;
var
  mUnit: TUnitIndex;
  mAncestor: TIndexSymbol;
  mCurrent: string;
  mDepth: Integer;
begin
  Result := False;
  if not NamesInterface(AType) or (Length(AType.Ancestors) = 0) then
  begin
    Exit;
  end;
  mCurrent := AType.Ancestors[0];
  for mDepth := 1 to cMaxDepth do
  begin
    if not (FindType(mCurrent, mUnit, mAncestor) and (mAncestor.Kind in cClassKinds)) then
    begin
      Exit;
    end;
    if AddAll(FindMethods(mUnit, mAncestor.QualifiedName, FMethod.Name), AType.QualifiedName,
      TImplementationKind.Inherited_, '') then
    begin
      Exit(True);
    end;
    if Length(mAncestor.Ancestors) = 0 then
    begin
      Exit;
    end;
    mCurrent := mAncestor.Ancestors[0];
  end;
end;

/// <summary>Nennt die Property AProperty mit "implements" das gesuchte Interface (oder einen Nachfahren)?
/// </summary>
function TSiteSearch.DelegatesInterface(const AProperty: TIndexSymbol): Boolean;
var
  mMatch: TMatch;
  mInterface: string;
begin
  Result := False;
  mMatch := TRegEx.Match(AProperty.Signature, '\bimplements\s+([^;]+)', [TRegExOption.roIgnoreCase]);
  if mMatch.Success then
  begin
    for mInterface in mMatch.Groups[1].Value.Split([',']) do
    begin
      if Extends(Trim(mInterface)) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Delegation über "property … implements IFoo" in AType.</summary>
function TSiteSearch.AddDelegated(const AUnit: TUnitIndex; const AType: TIndexSymbol): Boolean;
var
  mSymbol, mFieldType: TIndexSymbol;
  mTypeUnit: TUnitIndex;
begin
  for mSymbol in AUnit.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Property_) and SameText(mSymbol.Container, AType.QualifiedName) and
      DelegatesInterface(mSymbol) then
    begin
      // Feld vom Typ einer Klasse: deren Methode; vom Typ eines Interfaces: statisch unbekannt.
      if not (FindType(mSymbol.TypeName, mTypeUnit, mFieldType) and (mFieldType.Kind in cClassKinds) and
        AddAll(FindMethods(mTypeUnit, mFieldType.QualifiedName, FMethod.Name), AType.QualifiedName,
        TImplementationKind.Delegated, mSymbol.Name)) then
      begin
        AddProperty(AUnit, mSymbol, AType.QualifiedName);
      end;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TSiteSearch.AddOwn;
var
  mUnit: TUnitIndex;
  mType: TIndexSymbol;
begin
  if FMethod.OwnerFile <> '' then
  begin
    if UnitOf(FMethod.OwnerFile, mUnit) then
    begin
      AddAll(FindMethods(mUnit, FMethod.Container, FMethod.Name), FMethod.Container, TImplementationKind.Own, '');
    end;
  end
  else if FindType(FMethod.Container, mUnit, mType) then
  begin
    AddAll(FindMethods(mUnit, mType.QualifiedName, FMethod.Name), mType.QualifiedName, TImplementationKind.Own, '');
  end;
end;

procedure TSiteSearch.AddVirtualIn(const ALocation: TSymbolLocation);
var
  mUnit: TUnitIndex;
  mFound: TFoundMethod;
begin
  if not UnitOf(ALocation.FileName, mUnit) then
  begin
    Exit;
  end;
  for mFound in FindMethods(mUnit, ALocation.Symbol.QualifiedName, FMethod.Name) do
  begin
    Add(mFound, ALocation.Symbol.QualifiedName, RedeclarationKind(mFound.Declaration), '');
  end;
end;

procedure TSiteSearch.AddInterfaceIn(const ALocation: TSymbolLocation);
var
  mUnit: TUnitIndex;
  mFound: TFoundMethod;
  mMethods: TArray<TFoundMethod>;
  mMapped: string;
  mKind: TImplementationKind;
begin
  if not UnitOf(ALocation.FileName, mUnit) then
  begin
    Exit;
  end;
  if MappedName(ALocation.Symbol, mMapped) then
  begin
    AddAll(FindMethods(mUnit, ALocation.Symbol.QualifiedName, mMapped), ALocation.Symbol.QualifiedName,
      TImplementationKind.Mapped, '');
    Exit;
  end;
  mMethods := FindMethods(mUnit, ALocation.Symbol.QualifiedName, FMethod.Name);
  for mFound in mMethods do
  begin
    // Nennt die Klasse das Interface, setzt sie es um; sonst überschreibt bzw. verdeckt sie die Umsetzung
    // eines Vorfahren.
    mKind := TImplementationKind.Implements;
    if not NamesInterface(ALocation.Symbol) then
    begin
      mKind := RedeclarationKind(mFound.Declaration);
    end;
    Add(mFound, ALocation.Symbol.QualifiedName, mKind, '');
  end;
  if (mMethods = nil) and not AddDelegated(mUnit, ALocation.Symbol) then
  begin
    AddInherited(ALocation.Symbol);
  end;
end;

function TSiteSearch.Run: TArray<TImplementationSite>;
var
  mLocation: TSymbolLocation;
begin
  if not FMethod.OfInterface then
  begin
    AddOwn;
  end;
  for mLocation in TImplementationSites.AllDescendants(FIndex, FMethod.Container) do
  begin
    if not (mLocation.Symbol.Kind in cClassKinds) then
    begin
      Continue;
    end;
    if FMethod.OfInterface then
    begin
      AddInterfaceIn(mLocation);
    end
    else
    begin
      AddVirtualIn(mLocation);
    end;
  end;
  Result := FSites.ToArray;
end;

{ TImplementationSites }

class function TImplementationSites.Find(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
  const AContainer, AName: string; AInterface: Boolean): TArray<TImplementationSite>;
begin
  Result := Find(AIndex, AUnitOf, AContainer, AName, '', AInterface);
end;

/// <summary>Umsetzungen von AMethod; Units über AUnitOf, ohne sie aus dem Index.</summary>
function Search(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
  const AMethod: TImplementationMethod): TArray<TImplementationSite>;
var
  mSearch: TSiteSearch;
begin
  Result := nil;
  if (AIndex = nil) or (AMethod.Container = '') then
  begin
    Exit;
  end;
  mSearch := TSiteSearch.Create(AIndex, AUnitOf, AMethod);
  try
    Result := mSearch.Run;
  finally
    mSearch.Free;
  end;
end;

class function TImplementationSites.Find(const AIndex: ISymbolIndex; const AUnitOf: TImplementationUnitFunc;
  const AContainer, AName, AOwnerFile: string; AInterface: Boolean): TArray<TImplementationSite>;
begin
  Result := Search(AIndex, AUnitOf, TImplementationMethod.Create(AContainer, AName, AOwnerFile, AInterface));
end;

class function TImplementationSites.Find(const AIndex: ISymbolIndex; const AMethod: TImplementationMethod):
  TArray<TImplementationSite>;
begin
  Result := Search(AIndex, nil, AMethod);
end;

class function TImplementationSites.AllDescendants(const AIndex: ISymbolIndex;
  const ATypeName: string): TArray<TSymbolLocation>;
var
  mPending: TQueue<TPair<string, Integer>>;
  mSeen: TDictionary<string, Boolean>;
  mCurrent: TPair<string, Integer>;
  mLocation: TSymbolLocation;
  mKey: string;
begin
  Result := nil;
  mPending := TQueue<TPair<string, Integer>>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    mPending.Enqueue(TPair<string, Integer>.Create(ATypeName, 0));
    while mPending.Count > 0 do
    begin
      mCurrent := mPending.Dequeue;
      if mCurrent.Value >= cMaxDepth then
      begin
        Continue;
      end;
      for mLocation in AIndex.Descendants(mCurrent.Key) do
      begin
        if not (mLocation.Symbol.Kind in cTypeKinds) then
        begin
          Continue;
        end;
        mKey := TPathKeys.KeyOf(mLocation.FileName) + UpperCase('|' + mLocation.Symbol.QualifiedName);
        if mSeen.ContainsKey(mKey) then
        begin
          Continue;
        end;
        mSeen.Add(mKey, True);
        Result := Result + [mLocation];
        mPending.Enqueue(TPair<string, Integer>.Create(mLocation.Symbol.QualifiedName, mCurrent.Value + 1));
      end;
    end;
  finally
    mSeen.Free;
    mPending.Free;
  end;
end;

class function TImplementationSites.KindName(AKind: TImplementationKind): string;
begin
  Result := cKindNames[AKind];
end;

end.
