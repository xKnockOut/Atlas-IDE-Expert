/// <summary>Vorfahren einer Klasse über Datei und Index, Grundlage der Vererbungs- und Komponentenregeln und der
/// Code-Abfragen.</summary>
/// <remarks>
/// Vorfahren einer Klasse über die Datei und den Index (TAncestry): Grundlage der Vererbungsregeln, der
/// Komponentenregeln und der Code-Abfragen (inherits). Die Hilfen nur der Regeln (Methoden der Datei, Korrekturen
/// für Direktiven und Anweisungen) stehen in Rules.Internals.Builtin.Inheritance.Ancestry.</remarks>
unit Atlas.Common.Semantics.Ancestry;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract;

type
  /// <summary>Eine Methodendeklaration einer Klasse der geprüften Datei.</summary>
  TMethodDecl = record
    ClassName: string;
    Header: TSyntaxNode;
    Symbol: TIndexSymbol;
    /// <summary>procedure, function, constructor, destructor (klein).</summary>
    Keyword: string;
    Directives: TArray<string>;
    /// <summary>Trägt die Methode die Direktive ADirective (Groß-/Kleinschreibung egal)?</summary>
    function Has(const ADirective: string): Boolean;
  end;

  /// <summary>Gefundene virtuelle Methode eines Vorfahren.</summary>
  TInherited = record
    Found: Boolean;
    TypeName: string;
    Symbol: TIndexSymbol;
    SameSignature: Boolean;
    /// <summary>Datei der gefundenen Methode (eine $I-Datei, sonst die Unit des Typs); '' = die geprüfte Datei
    /// (#2569).</summary>
    FileName: string;
  end;

  /// <summary>Löst Vorfahren über die Datei und den Index auf; auch für die Komponentenregeln (#55).</summary>
  TAncestry = class
  private
    FIndex: ISymbolIndex;
    FLocal: TUnitIndex;
    // Symbole je Datei aus dem Index (FindFile kopierte je Abfrage den ganzen TUnitIndex) und Mitglieder je Typ
    // (vorher je Abfrage über alle Symbole der Unit, jedes als Kopie): Regeln fragen dieselben Klassen oft.
    FUnitSymbols: TDictionary<string, TArray<TIndexSymbol>>;
    FMembers: TDictionary<string, TArray<TIndexSymbol>>;
    /// <summary>Felder und Properties je Typ und Name (Schlüssel Typ #0 Name in Großbuchstaben): Indizes in
    /// MemberList, aufsteigend. FindMember suchte sonst je Name linear über alle Mitglieder; eine Klasse mit
    /// 1.000 Methoden machte shadowed-name quadratisch.</summary>
    FFieldsByName: TDictionary<string, TArray<Integer>>;
    /// <summary>Typen, deren Felder und Properties schon in FFieldsByName stehen.</summary>
    FFieldsIndexed: TDictionary<string, Boolean>;
    /// <summary>uses-Listen (interface und implementation) je Datei in Kleinschreibung, '' = diese Datei.</summary>
    FUnitUses: TDictionary<string, TArray<string>>;
    /// <summary>Methoden und Konstruktoren dieser Datei je Anfang (Zeile:Spalte): Indizes in FLocal.Symbols,
    /// aufsteigend; erst bei Bedarf angelegt. Je Methodendeklaration über alle Symbole gesucht war das quadratisch.
    /// </summary>
    FLocalMethodsAt: TDictionary<string, TArray<Integer>>;
    /// <summary>Legt FLocalMethodsAt an, falls es noch fehlt.</summary>
    procedure IndexLocalMethods;
    /// <summary>Symbole der Datei AFileName ('' = diese Datei); False, wenn der Index sie nicht kennt.</summary>
    function SymbolsOf(const AFileName: string; out ASymbols: TArray<TIndexSymbol>): Boolean;
    /// <summary>Felder, Properties, Methoden, Konstruktoren und Destruktoren von AType, je Typ einmal gesucht.
    /// </summary>
    function MemberList(const AType: TSymbolLocation): TArray<TIndexSymbol>;
    /// <summary>Indizes der Felder und Properties namens AName in MemberList(AType), aufsteigend.</summary>
    function FieldsNamed(const AType: TSymbolLocation; const AName: string): TArray<Integer>;
    /// <summary>Sucht den Typ AName; generische Argumente werden abgetrennt und nur als Stelligkeit beachtet. False,
    /// wenn er nicht gefunden wird.</summary>
    function FindType(const AName: string; out AType: TSymbolLocation): Boolean;
    /// <summary>Klasse AName mit AArity Typparametern (#1326: THorseChannel und THorseChannel&lt;T&gt; sind zwei
    /// Typen); AArity &lt; 0 = Zahl unbekannt, jede passt.
    /// AFromFile: Datei, deren uses gelten ('' = diese Datei); ihre eigene Klasse geht vor, gleichnamige aus Units,
    /// die sie nicht einbindet, treten hinter die sichtbaren zurück.</summary>
    function FindTypeOf(const AName: string; AArity: Integer; const AFromFile: string;
      out AType: TSymbolLocation): Boolean;
    /// <summary>Klasse AName aus dem Index; AExcept: Datei, deren Klassen nicht gemeint sind ('' = keine), dann zählen
    /// nur von AFromFile aus sichtbare. False auch bei mehreren gleich guten mit verschiedenen Vorfahren.</summary>
    function FindIndexed(const AName: string; AArity: Integer; const AFromFile, AExcept: string;
      out AType: TSymbolLocation): Boolean;
    /// <summary>uses-Listen der Datei AFileName ('' = diese Datei).</summary>
    function UsesOf(const AFileName: string): TArray<string>;
    /// <summary>Liegt ALocation in AFromFile oder in einer Unit aus deren uses?</summary>
    function Visible(const ALocation: TSymbolLocation; const AFromFile: string): Boolean;
    /// <summary>Rang von ALocation aus Sicht von AFromFile: 2 = aus dieser Datei, 1 = aus einer Unit ihrer uses, sonst
    /// 0.</summary>
    function VisibilityRank(const ALocation: TSymbolLocation; const AFromFile: string): Integer;
    /// <summary>Direkter Vorfahr von AType, mit der Zahl seiner Typargumente aufgelöst; TObject ohne Angabe.
    /// Gesucht aus Sicht der Unit von AType: Nur sie bestimmt, welche gleichnamige Klasse gemeint ist. False, wenn er
    /// nicht im Index steht oder mehrdeutig ist. AName: sein Name ohne Unit und Typargumente, auch bei False.
    /// </summary>
    function ParentLocation(const AType: TSymbolLocation; out AName: string; out AParent: TSymbolLocation): Boolean;
    /// <summary>Ist der Treffer aus dem Index von dieser Datei aus sichtbar? Typen aus dem implementation-Teil
    /// anderer Units nicht (sonst wurde TFrame einer fremden Unit zum Vorfahren von VCL-Frames).</summary>
    function Reachable(const ALocation: TSymbolLocation): Boolean;
    /// <summary>Deklariert AType selbst _AddRef oder _Release, zählt also anders als sein Vorfahr?</summary>
    function DeclaresCounting(const AType: TSymbolLocation): Boolean;
    /// <summary>Methoden und Konstruktoren namens AName im Typ AType selbst (ohne Vorfahren); leer, wenn es keine
    /// gibt.</summary>
    function MethodsOf(const AType: TSymbolLocation; const AName: string): TArray<TIndexSymbol>;
  public
    /// <summary>ALocal ist der Index der geprüften Datei (TRuleDerived.UnitIndex).</summary>
    constructor Create(const AIndex: ISymbolIndex; const ALocal: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Name des direkten Vorfahren; TObject ohne Angabe; '' wenn der Typ unbekannt ist.</summary>
    function ParentOf(const ATypeName: string): string;
    /// <summary>Erbt ATypeName (auch über mehrere Stufen) von AAncestor? False, wenn die Kette abbricht; ein Vorfahr,
    /// der nicht im Index steht, zählt noch mit seinem Namen.</summary>
    function DescendsFrom(const ATypeName, AAncestor: string): Boolean;
    /// <summary>Zählt die Klasse AClassName Verweise wie TInterfacedObject? Die Kette muss TInterfacedObject
    /// erreichen, ohne dass eine Stufe _AddRef oder _Release selbst deklariert (TComponent, eigene Zählung).</summary>
    function IsReferenceCounted(const AClassName: string): Boolean;
    /// <summary>Deklariert die Klasse ATypeName selbst einen Konstruktor (Datei oder Index, #919)?</summary>
    function HasConstructor(const ATypeName: string): Boolean;
    /// <summary>Deklariert die Klasse ATypeName selbst einen Destruktor Destroy (Datei oder Index)?</summary>
    function HasDestructor(const ATypeName: string): Boolean;
    /// <summary>Nächste gleichnamige Methode in den Vorfahren, falls sie virtuell ist.</summary>
    function InheritedVirtual(const AMethod: TMethodDecl): TInherited;
    /// <summary>Methode oder Konstruktor der Klasse ATypeName in dieser Datei, der bei APos beginnt.</summary>
    function LocalMethodAt(const ATypeName: string; const APos: TTextPosition; out ASymbol: TIndexSymbol): Boolean;
    /// <summary>Feld oder Property AName in ATypeName oder einem Vorfahren, das dort sichtbar ist (#934).
    /// Bricht die Kette ab, steht in AUnresolved der Vorfahr, der weder in der Datei noch im Index steht.</summary>
    function FindMember(const ATypeName, AName: string; out AMember: TIndexSymbol; out AUnresolved: string): Boolean;
      overload;
    /// <summary>Wie oben; AUnitName nennt die Unit der Klasse, die das Mitglied deklariert ('' für diese Datei).
    /// </summary>
    function FindMember(const ATypeName, AName: string; out AMember: TIndexSymbol; out AUnresolved,
      AUnitName: string): Boolean; overload;
    /// <summary>Vorfahren von ATypeName vom direkten an aufwärts (#997). AComplete: die Kette reicht bis TObject;
    /// AObjectMissing: TObject selbst steht weder in der Datei noch im Index.</summary>
    function Ancestors(const ATypeName: string; out AComplete, AObjectMissing: Boolean): TArray<TSymbolLocation>;
      overload;
    /// <summary>Wie oben ab dem schon gefundenen Typ AType (#1326): Bei gleichnamigen Typen mit und ohne
    /// Typparameter gilt so der richtige.</summary>
    function Ancestors(const AType: TSymbolLocation; out AComplete, AObjectMissing: Boolean): TArray<TSymbolLocation>;
      overload;
    /// <summary>Klasse dieser Datei, in deren Rumpf das Mitglied AMember steht (#1326); False ohne.</summary>
    function OwnerOf(const AMember: TIndexSymbol; out AType: TSymbolLocation): Boolean;
    /// <summary>Klasse AName aus der Datei oder eindeutig aus dem Index (#999).</summary>
    function FindClass(const AName: string; out AType: TSymbolLocation): Boolean;
    /// <summary>Methoden, Konstruktoren und Destruktoren der Klasse AType (#997).</summary>
    function Methods(const AType: TSymbolLocation): TArray<TIndexSymbol>;
    /// <summary>Abstrakte Methoden von AType und seinen Vorfahren, die keine nähere Stufe neu deklariert; AOwners
    /// nennt je Methode die Klasse (W1020, #1380). Überladungen unterscheidet die Zahl der Parameter. Bricht die
    /// Kette ab, fehlen nur die Methoden jenseits der Lücke.</summary>
    function OpenAbstractMethods(const AType: TSymbolLocation; out AOwners: TArray<string>): TArray<TIndexSymbol>;
    /// <summary>Ist AName in der Datei oder im Index als Typalias deklariert (type TModus = Integer)?</summary>
    function IsTypeAlias(const AName: string): Boolean;
    /// <summary>Ist AName in der Datei oder im Index als eigener Typ deklariert (Klasse, Record, Aufzählung,
    /// Interface), also kein Alias?</summary>
    function IsDeclaredType(const AName: string): Boolean;
    /// <summary>Typ AName jeder Art (Klasse, Record, Interface, Aufzählung, Alias) aus der Datei oder dem Index
    /// (#1001); bei mehreren gleichnamigen der erste aus einer eingebundenen Unit, sonst der erste.</summary>
    function FindAnyType(const AName: string; out AType: TSymbolLocation): Boolean;
    /// <summary>In AOwner dieser Unit geschachtelter Typ AName; geht vor gleichnamigen Typen anderer Units.</summary>
    function FindNestedType(const AOwner, AName: string; out AType: TSymbolLocation): Boolean;
    /// <summary>Felder, Properties, Methoden und Konstruktoren des Typs AType (#1001).</summary>
    function Members(const AType: TSymbolLocation): TArray<TIndexSymbol>;
    /// <summary>Bezeichnen A und B denselben Typ? Synonyme (Longint, Integer) gleich; Typparameter aus
    /// AWildcards und Aliase der Datei oder des Index passen zu allem (#997, #1001).</summary>
    function SameType(const A, B: string; const AWildcards: TArray<string>): Boolean;
    /// <summary>Steht der Typ sicher für sich (eingebaut oder als Klasse, Record, Aufzählung deklariert)?</summary>
    function KnownType(const AName: string): Boolean;
    /// <summary>Index der eigenen Unit, in der die Suche beginnt.</summary>
    property Local: TUnitIndex read FLocal;
  end;

const
  // Virtuelle Instanzmethoden von TObject, falls System nicht im Index steht.
  cObjectVirtualNames: array[0..9] of string = ('AfterConstruction', 'BeforeDestruction', 'Dispatch',
    'DefaultHandler', 'FreeInstance', 'Destroy', 'SafeCallException', 'ToString', 'Equals', 'GetHashCode');

/// <summary>Liegt die Zeile ALine im Bereich ARange?</summary>
function ContainsLine(const ARange: TTextRange; ALine: Integer): Boolean;
/// <summary>Gleiche Parameter (Zahl, Typen ohne Unit) und gleiches Ergebnis?</summary>
function SameSignature(const A, B: TIndexSymbol): Boolean;
/// <summary>Ein Mitglied ASymbol der Stufe ALocation ist für Nachfahren unsichtbar: strict private, oder private in
/// einer anderen Unit.</summary>
function InvisibleToDescendant(const ALocation: TSymbolLocation; const ASymbol: TIndexSymbol): Boolean;

implementation

uses
  Atlas.Common.Index.Files,
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

{ TMethodDecl }

function TMethodDecl.Has(const ADirective: string): Boolean;
begin
  Result := MatchText(ADirective, Directives);
end;

function ContainsLine(const ARange: TTextRange; ALine: Integer): Boolean;
begin
  Result := (ALine >= ARange.StartPos.Line) and (ALine <= ARange.EndPos.Line);
end;

function SameSignature(const A, B: TIndexSymbol): Boolean;
var
  mIndex: Integer;
begin
  Result := (A.MaxArgs = B.MaxArgs) and (Length(A.ParamTypes) = Length(B.ParamTypes)) and
    SameText(A.TypeName, B.TypeName);
  if Result then
  begin
    for mIndex := 0 to High(A.ParamTypes) do
    begin
      if not SameText(TTextNames.BareTypeName(A.ParamTypes[mIndex]), TTextNames.BareTypeName(B.ParamTypes[mIndex])) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

const
  // Gleiche Typen unter anderem Namen: Name=Grundname.
  cTypeSynonyms: array[0..17] of string = ('longint=integer', 'int32=integer', 'longword=cardinal',
    'uint32=cardinal', 'dword=cardinal', 'unicodestring=string', 'widechar=char', 'pwidechar=pchar',
    'intptr=nativeint', 'uintptr=nativeuint', 'int16=smallint', 'int8=shortint', 'uint8=byte', 'uint16=word',
    'real=double', 'tobject=tobject', 'system.tobject=tobject', 'hresult=hresult');
  // Eingebaute Typen, die sicher kein Alias eines anderen sind.
  cBuiltinTypes: array[0..25] of string = ('integer', 'cardinal', 'int64', 'uint64', 'string', 'ansistring',
    'shortstring', 'widestring', 'char', 'ansichar', 'boolean', 'double', 'single', 'extended', 'currency', 'byte',
    'word', 'smallint', 'shortint', 'pointer', 'variant', 'tobject', 'nativeint', 'nativeuint', 'pchar',
    'tdatetime');

  /// <summary>So vielen Vorfahren folgt die Suche höchstens (Schutz vor Schleifen in unvollständigem Quelltext).
  /// </summary>
  cMaxDepth = 64;

function CanonicalType(const AName: string): string;
var
  mPair: string;
begin
  Result := LowerCase(TTextNames.BareTypeName(AName));
  for mPair in cTypeSynonyms do
  begin
    if StartsStr(Result + '=', mPair) then
    begin
      Exit(Copy(mPair, Length(Result) + 2, MaxInt));
    end;
  end;
end;

{ TAncestry }

constructor TAncestry.Create(const AIndex: ISymbolIndex; const ALocal: TUnitIndex);
begin
  inherited Create;
  FIndex := AIndex;
  FLocal := ALocal;
  FUnitSymbols := TDictionary<string, TArray<TIndexSymbol>>.Create;
  FMembers := TDictionary<string, TArray<TIndexSymbol>>.Create;
  FFieldsByName := TDictionary<string, TArray<Integer>>.Create;
  FFieldsIndexed := TDictionary<string, Boolean>.Create;
  FUnitUses := TDictionary<string, TArray<string>>.Create;
end;

/// <summary>Schlüssel einer Stelle für FLocalMethodsAt.</summary>
function PositionKey(const APos: TTextPosition): string;
begin
  Result := IntToStr(APos.Line) + ':' + IntToStr(APos.Character);
end;

destructor TAncestry.Destroy;
begin
  FLocalMethodsAt.Free;
  FUnitUses.Free;
  FFieldsIndexed.Free;
  FFieldsByName.Free;
  FMembers.Free;
  FUnitSymbols.Free;
  inherited;
end;

procedure TAncestry.IndexLocalMethods;
var
  mIndex: Integer;
  mKey: string;
  mFound: TArray<Integer>;
begin
  if FLocalMethodsAt <> nil then
  begin
    Exit;
  end;
  FLocalMethodsAt := TDictionary<string, TArray<Integer>>.Create;
  for mIndex := 0 to High(FLocal.Symbols) do
  begin
    if FLocal.Symbols[mIndex].Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_] then
    begin
      mKey := PositionKey(FLocal.Symbols[mIndex].Range.StartPos);
      if not FLocalMethodsAt.TryGetValue(mKey, mFound) then
      begin
        mFound := nil;
      end;
      FLocalMethodsAt.AddOrSetValue(mKey, mFound + [mIndex]);
    end;
  end;
end;

function TAncestry.SymbolsOf(const AFileName: string; out ASymbols: TArray<TIndexSymbol>): Boolean;
var
  mKey: string;
  mUnit: TUnitIndex;
begin
  if AFileName = '' then
  begin
    ASymbols := FLocal.Symbols;
    Exit(True);
  end;
  mKey := TPathKeys.KeyOf(AFileName);
  if FUnitSymbols.TryGetValue(mKey, ASymbols) then
  begin
    Exit(True);
  end;
  // Ein Typ aus einer $I-Datei nennt sie als Datei; seine Mitglieder stehen in der einbindenden Unit.
  Result := TIndexFiles.UnitOf(FIndex, AFileName, mUnit);
  if not Result then
  begin
    Exit;
  end;
  ASymbols := mUnit.Symbols;
  FUnitSymbols.Add(mKey, ASymbols);
end;

function TAncestry.Reachable(const ALocation: TSymbolLocation): Boolean;
begin
  Result := ALocation.Symbol.InInterface or (ALocation.FileName = '') or
    TPathKeys.Same(ALocation.FileName, FLocal.FileName);
end;

/// <summary>Schlüssel eines Typs für die Caches von TAncestry.</summary>
function TypeKey(const AType: TSymbolLocation): string;
begin
  Result := TPathKeys.KeyOf(AType.FileName) + '|' + AnsiLowerCase(AType.Symbol.Name) + '|' +
    IntToStr(AType.Symbol.Range.StartPos.Line) + ':' + IntToStr(AType.Symbol.Range.EndPos.Line);
end;

/// <summary>Steht AMember in der Deklaration von AType und nicht als Rumpf in implementation? Aus verschiedenen Dateien
/// (Klassenteil aus einer $I-Datei) sind die Zeilen nicht vergleichbar; dann entscheidet der Abschnitt.</summary>
function InDeclaration(const AType, AMember: TIndexSymbol): Boolean;
begin
  if TPathKeys.Same(AType.FileName, AMember.FileName) then
  begin
    Result := ContainsLine(AType.Range, AMember.Range.StartPos.Line);
  end
  else
  begin
    Result := AType.InInterface = AMember.InInterface;
  end;
end;

function TAncestry.MemberList(const AType: TSymbolLocation): TArray<TIndexSymbol>;
var
  mKey, mOwner: string;
  mSymbols: TArray<TIndexSymbol>;
  mFound: TList<TIndexSymbol>;
  mIndex: Integer;
begin
  mKey := TypeKey(AType);
  // Member geschachtelter Typen tragen den ganzen Pfad als Container (TAussen.TInnen).
  mOwner := AType.Symbol.Name;
  if AType.Symbol.Container <> '' then
  begin
    mOwner := AType.Symbol.Container + '.' + mOwner;
  end;
  if FMembers.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if SymbolsOf(AType.FileName, mSymbols) then
  begin
    mFound := TList<TIndexSymbol>.Create;
    try
      // Über den Index, damit nur die Treffer kopiert werden.
      for mIndex := 0 to High(mSymbols) do
      begin
        if (mSymbols[mIndex].Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method,
          TIndexSymbolKind.Constructor_]) and SameText(mSymbols[mIndex].Container, mOwner) and
          InDeclaration(AType.Symbol, mSymbols[mIndex]) then
        begin
          mFound.Add(mSymbols[mIndex]);
        end;
      end;
      Result := mFound.ToArray;
    finally
      mFound.Free;
    end;
  end;
  FMembers.Add(mKey, Result);
end;

function TAncestry.FieldsNamed(const AType: TSymbolLocation; const AName: string): TArray<Integer>;
var
  mType, mKey: string;
  mMembers: TArray<TIndexSymbol>;
  mIndex: Integer;
  mFound: TArray<Integer>;
begin
  mType := TypeKey(AType);
  if not FFieldsIndexed.ContainsKey(mType) then
  begin
    mMembers := MemberList(AType);
    for mIndex := 0 to High(mMembers) do
    begin
      if mMembers[mIndex].Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_] then
      begin
        mKey := mType + #0 + UpperCase(mMembers[mIndex].Name);
        if not FFieldsByName.TryGetValue(mKey, mFound) then
        begin
          mFound := nil;
        end;
        FFieldsByName.AddOrSetValue(mKey, mFound + [mIndex]);
      end;
    end;
    FFieldsIndexed.Add(mType, True);
  end;
  if not FFieldsByName.TryGetValue(mType + #0 + UpperCase(AName), Result) then
  begin
    Result := nil;
  end;
end;

function TAncestry.MethodsOf(const AType: TSymbolLocation; const AName: string): TArray<TIndexSymbol>;
var
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  for mSymbol in Methods(AType) do
  begin
    if SameText(mSymbol.Name, AName) then
    begin
      Result := Result + [mSymbol];
    end;
  end;
end;

/// <summary>Zahl der Einträge in einer Liste von Typparametern bzw. -argumenten ("K, V", "string, TList&lt;T&gt;");
/// 0 bei ''.</summary>
function GenericArity(const AList: string): Integer;
var
  mIndex, mDepth: Integer;
begin
  Result := 0;
  if Trim(AList) = '' then
  begin
    Exit;
  end;
  Result := 1;
  mDepth := 0;
  for mIndex := 1 to Length(AList) do
    case AList[mIndex] of
      '<', '(', '[':
        Inc(mDepth);
      '>', ')', ']':
        Dec(mDepth);
      ',':
        if mDepth = 0 then
        begin
          Inc(Result);
        end;
    end;
end;

/// <summary>Zahl der Typargumente in einem Namen wie "TFoo&lt;T, U&gt;"; -1 ohne spitze Klammern (unbekannt: Die
/// Regeln geben Klassen generischer Typen oft ohne Parameter weiter).</summary>
function NameArity(const AName: string): Integer;
var
  mOpen: Integer;
begin
  mOpen := Pos('<', AName);
  if mOpen = 0 then
  begin
    Exit(-1);
  end;
  Result := GenericArity(Copy(AName, mOpen + 1, LastDelimiter('>', AName) - mOpen - 1));
end;

function TAncestry.FindType(const AName: string; out AType: TSymbolLocation): Boolean;
var
  mName: string;
begin
  mName := AName;
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  Result := FindTypeOf(mName, NameArity(AName), '', AType);
end;

/// <summary>Klasse AName auf oberster Ebene mit AArity Typparametern (AArity &lt; 0: jede Zahl)?</summary>
function IsClassNamed(const ASymbol: TIndexSymbol; const AName: string; AArity: Integer): Boolean;
begin
  Result := (ASymbol.Kind = TIndexSymbolKind.ClassType) and (ASymbol.Container = '') and SameText(ASymbol.Name, AName);
  Result := Result and ((AArity < 0) or (GenericArity(ASymbol.TypeParams) = AArity));
end;

/// <summary>Haben die gleichnamigen Klassen A und B verschiedene direkte Vorfahren?</summary>
function OtherAncestors(const A, B: TIndexSymbol): Boolean;
begin
  Result := (Length(A.Ancestors) > 0) <> (Length(B.Ancestors) > 0);
  Result := Result or ((Length(B.Ancestors) > 0) and not SameText(TTextNames.BareTypeName(A.Ancestors[0]),
    TTextNames.BareTypeName(B.Ancestors[0])));
end;

function TAncestry.UsesOf(const AFileName: string): TArray<string>;
var
  mKey, mName: string;
  mUnit: TUnitIndex;
  mIndex: Integer;
begin
  mKey := '';
  if not TPathKeys.Same(AFileName, FLocal.FileName) then
  begin
    mKey := TPathKeys.KeyOf(AFileName);
  end;
  if FUnitUses.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mUnit := FLocal;
  if (mKey <> '') and not TIndexFiles.UnitOf(FIndex, AFileName, mUnit) then
  begin
    mUnit := Default(TUnitIndex);
  end;
  Result := nil;
  SetLength(Result, Length(mUnit.InterfaceUses) + Length(mUnit.ImplementationUses));
  mIndex := 0;
  for mName in mUnit.InterfaceUses + mUnit.ImplementationUses do
  begin
    Result[mIndex] := AnsiLowerCase(mName);
    Inc(mIndex);
  end;
  FUnitUses.Add(mKey, Result);
end;

function TAncestry.Visible(const ALocation: TSymbolLocation; const AFromFile: string): Boolean;
var
  mUnitName, mEntry: string;
begin
  if (ALocation.FileName = '') or TPathKeys.Same(ALocation.FileName, AFromFile) or
    ((AFromFile = '') and TPathKeys.Same(ALocation.FileName, FLocal.FileName)) then
  begin
    Exit(True);
  end;
  // Unitname aus dem Dateinamen; uses-Einträge auch mit Namensraum (System.SysUtils für SysUtils.pas).
  // Dateiname nach dem letzten \ oder / (Index unter Windows und Linux).
  mUnitName := Copy(ALocation.FileName, LastDelimiter('\/', ALocation.FileName) + 1, MaxInt);
  mUnitName := AnsiLowerCase(ChangeFileExt(mUnitName, ''));
  if (ALocation.Symbol.FileName <> '') and (ALocation.UnitName <> '') then
  begin
    // Aus einer $I-Datei: Sichtbar macht den Typ die Unit, die sie einbindet.
    mUnitName := AnsiLowerCase(ALocation.UnitName);
  end;
  for mEntry in UsesOf(AFromFile) do
  begin
    if (mEntry = mUnitName) or mEntry.EndsWith('.' + mUnitName) or mUnitName.EndsWith('.' + mEntry) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAncestry.VisibilityRank(const ALocation: TSymbolLocation; const AFromFile: string): Integer;
begin
  Result := Ord(Visible(ALocation, AFromFile));
  if (AFromFile <> '') and TPathKeys.Same(ALocation.FileName, AFromFile) then
  begin
    Result := 2;
  end;
end;

function TAncestry.FindTypeOf(const AName: string; AArity: Integer; const AFromFile: string;
  out AType: TSymbolLocation): Boolean;
var
  mIndex: Integer;
begin
  // Über die Namenstabelle der Datei (aufsteigend, also derselbe erste Treffer wie ein Lauf über alle Symbole);
  // ohne Tabelle sucht SymbolsNamed linear. Je Methode einen Lauf über die ganze Datei kostete bei großen Units
  // quadratisch viel.
  if (AFromFile = '') or TPathKeys.Same(AFromFile, FLocal.FileName) then
  begin
    for mIndex in FLocal.SymbolsNamed(AName) do
    begin
      if IsClassNamed(FLocal.Symbols[mIndex], AName, AArity) then
      begin
        AType := Default(TSymbolLocation);
        AType.Symbol := FLocal.Symbols[mIndex];
        Exit(True);
      end;
    end;
  end;
  Result := FindIndexed(AName, AArity, AFromFile, '', AType);
end;

function TAncestry.FindIndexed(const AName: string; AArity: Integer; const AFromFile, AExcept: string;
  out AType: TSymbolLocation): Boolean;
var
  mLocation: TSymbolLocation;
  mFound, mAmbiguous: Boolean;
  mRank, mFoundRank: Integer;
begin
  Result := False;
  if FIndex = nil then
  begin
    Exit;
  end;
  // Sichtbar heißt: in AFromFile oder einer Unit aus deren uses. Eine gleichnamige Klasse einer anderen Unit
  // des Projekts (TSQLRestServer in mORMot und SynCrossPlatformREST) verdeckt die eingebundene nicht.
  mFound := False;
  mFoundRank := 0;
  mAmbiguous := False;
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if not IsClassNamed(mLocation.Symbol, AName, AArity) or not Reachable(mLocation) then
    begin
      Continue;
    end;
    mRank := VisibilityRank(mLocation, AFromFile);
    if (AExcept <> '') and ((mRank = 0) or TPathKeys.Same(mLocation.FileName, AExcept)) then
    begin
      Continue;
    end;
    if not mFound or (mRank > mFoundRank) then
    begin
      AType := mLocation;
      mFound := True;
      mFoundRank := mRank;
      mAmbiguous := False;
    end
    // Mehrere gleich sichtbare Klassen mit verschiedenen Vorfahren: keine Aussage.
    else if (mRank = mFoundRank) and OtherAncestors(mLocation.Symbol, AType.Symbol) then
    begin
      mAmbiguous := True;
    end;
  end;
  Result := mFound and not mAmbiguous;
end;

function TAncestry.ParentLocation(const AType: TSymbolLocation; out AName: string;
  out AParent: TSymbolLocation): Boolean;
var
  mArity: Integer;
  mFile: string;
begin
  if Length(AType.Symbol.Ancestors) = 0 then
  begin
    AName := 'TObject';
    mArity := 0;
  end
  else
  begin
    AName := TTextNames.BareTypeName(AType.Symbol.Ancestors[0]);
    // Ohne Typargumente ist der Vorfahr nicht generisch: class(THorseChannel) neben THorseChannel<T>.
    mArity := 0;
    if Length(AType.Symbol.AncestorArgs) > 0 then
    begin
      mArity := GenericArity(AType.Symbol.AncestorArgs[0]);
    end;
  end;
  Result := FindTypeOf(AName, mArity, AType.FileName, AParent);
  // TKnopf = class(Andere.TKnopf): Die eigene Klasse geht vor, ist hier aber nicht gemeint; welche Unit vor dem Namen
  // stand, weiß der Index nicht. Gemeint ist die gleichnamige aus den uses.
  if Result and TPathKeys.Same(AParent.FileName, AType.FileName) and
    (AParent.Symbol.Range.StartPos.Line = AType.Symbol.Range.StartPos.Line) and
    SameText(AParent.Symbol.Name, AType.Symbol.Name) then
  begin
    mFile := AType.FileName;
    if mFile = '' then
    begin
      mFile := FLocal.FileName;
    end;
    Result := FindIndexed(AName, mArity, AType.FileName, mFile, AParent);
  end;
end;

function TAncestry.ParentOf(const ATypeName: string): string;
var
  mLocation: TSymbolLocation;
begin
  if not FindType(ATypeName, mLocation) then
  begin
    Exit('');
  end;
  if Length(mLocation.Symbol.Ancestors) = 0 then
  begin
    Result := 'TObject';
  end
  else
  begin
    Result := TTextNames.BareTypeName(mLocation.Symbol.Ancestors[0]);
  end;
end;

function TAncestry.DeclaresCounting(const AType: TSymbolLocation): Boolean;
var
  mMethod: TIndexSymbol;
begin
  for mMethod in Methods(AType) do
  begin
    if MatchText(mMethod.Name, ['_AddRef', '_Release']) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAncestry.IsReferenceCounted(const AClassName: string): Boolean;
const
  cCounting = 'TInterfacedObject';
var
  mName: string;
  mType, mParent: TSymbolLocation;
  mDepth: Integer;
  mFound: Boolean;
begin
  if SameText(AClassName, cCounting) then
  begin
    Exit(True);
  end;
  Result := False;
  mFound := FindType(AClassName, mType);
  mDepth := 0;
  while mFound and not Result and (mDepth < cMaxDepth) and not DeclaresCounting(mType) do
  begin
    mFound := ParentLocation(mType, mName, mParent);
    Result := SameText(mName, cCounting);
    mType := mParent;
    Inc(mDepth);
  end;
end;

function TAncestry.DescendsFrom(const ATypeName, AAncestor: string): Boolean;
var
  mName: string;
  mType, mParent: TSymbolLocation;
  mDepth: Integer;
  mFound: Boolean;
begin
  Result := False;
  mFound := FindType(ATypeName, mType);
  mDepth := 0;
  while mFound and not Result and (mDepth < cMaxDepth) do
  begin
    mFound := ParentLocation(mType, mName, mParent) and not SameText(mName, 'TObject');
    Result := SameText(mName, AAncestor);
    mType := mParent;
    Inc(mDepth);
  end;
end;

function TAncestry.HasConstructor(const ATypeName: string): Boolean;
var
  mLocation: TSymbolLocation;
  mMembers: TArray<TIndexSymbol>;
  mIndex: Integer;
begin
  Result := False;
  if not FindType(ATypeName, mLocation) then
  begin
    Exit;
  end;
  mMembers := MemberList(mLocation);
  for mIndex := 0 to High(mMembers) do
  begin
    // Der Index führt Destruktoren ebenfalls als Constructor_.
    if (mMembers[mIndex].Kind = TIndexSymbolKind.Constructor_) and not SameText(mMembers[mIndex].Name, 'Destroy') then
    begin
      Exit(True);
    end;
  end;
end;

function TAncestry.HasDestructor(const ATypeName: string): Boolean;
var
  mLocation: TSymbolLocation;
  mMembers: TArray<TIndexSymbol>;
  mIndex: Integer;
begin
  Result := False;
  if not FindType(ATypeName, mLocation) then
  begin
    Exit;
  end;
  mMembers := MemberList(mLocation);
  for mIndex := 0 to High(mMembers) do
  begin
    // Der Index führt Destruktoren als Constructor_.
    if (mMembers[mIndex].Kind = TIndexSymbolKind.Constructor_) and SameText(mMembers[mIndex].Name, 'Destroy') then
    begin
      Exit(True);
    end;
  end;
end;

function TAncestry.LocalMethodAt(const ATypeName: string; const APos: TTextPosition;
  out ASymbol: TIndexSymbol): Boolean;
var
  mIndex: Integer;
  mFound: TArray<Integer>;
begin
  IndexLocalMethods;
  if FLocalMethodsAt.TryGetValue(PositionKey(APos), mFound) then
  begin
    for mIndex in mFound do
    begin
      if SameText(FLocal.Symbols[mIndex].Container, ATypeName) then
      begin
        ASymbol := FLocal.Symbols[mIndex];
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TAncestry.FindMember(const ATypeName, AName: string; out AMember: TIndexSymbol;
  out AUnresolved: string): Boolean;
var
  mUnitName: string;
begin
  Result := FindMember(ATypeName, AName, AMember, AUnresolved, mUnitName);
end;

function TAncestry.Ancestors(const ATypeName: string; out AComplete, AObjectMissing: Boolean): TArray<TSymbolLocation>;
var
  mOwn: TSymbolLocation;
begin
  Result := nil;
  AComplete := False;
  AObjectMissing := False;
  if FindType(ATypeName, mOwn) then
  begin
    Result := Ancestors(mOwn, AComplete, AObjectMissing);
  end;
end;

function TAncestry.Ancestors(const AType: TSymbolLocation; out AComplete,
  AObjectMissing: Boolean): TArray<TSymbolLocation>;
var
  mName: string;
  mCurrent, mLocation: TSymbolLocation;
  mDepth: Integer;
begin
  Result := nil;
  AComplete := False;
  AObjectMissing := False;
  mCurrent := AType;
  for mDepth := 0 to 63 do
  begin
    if not ParentLocation(mCurrent, mName, mLocation) then
    begin
      AObjectMissing := SameText(mName, 'TObject');
      AComplete := AObjectMissing;
      Exit;
    end;
    Result := Result + [mLocation];
    if SameText(mName, 'TObject') then
    begin
      AComplete := True;
      Exit;
    end;
    mCurrent := mLocation;
  end;
end;

function TAncestry.OwnerOf(const AMember: TIndexSymbol; out AType: TSymbolLocation): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FLocal.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.ClassType) and SameText(mSymbol.QualifiedName, AMember.Container) and
      ContainsLine(mSymbol.Range, AMember.Range.StartPos.Line) then
    begin
      AType := Default(TSymbolLocation);
      AType.Symbol := mSymbol;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAncestry.FindClass(const AName: string; out AType: TSymbolLocation): Boolean;
begin
  Result := FindType(AName, AType);
end;

function TAncestry.Methods(const AType: TSymbolLocation): TArray<TIndexSymbol>;
var
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  for mSymbol in Members(AType) do
  begin
    if mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_] then
    begin
      Result := Result + [mSymbol];
    end;
  end;
end;

function TAncestry.OpenAbstractMethods(const AType: TSymbolLocation; out AOwners: TArray<string>):
  TArray<TIndexSymbol>;
var
  mChain: TArray<TSymbolLocation>;
  mLocation: TSymbolLocation;
  mSymbol: TIndexSymbol;
  mSeen, mLevel: TArray<string>;
  mKey: string;
  mComplete, mObjectMissing: Boolean;
begin
  Result := nil;
  AOwners := nil;
  mSeen := nil;
  mChain := [AType] + Ancestors(AType, mComplete, mObjectMissing);
  for mLocation in mChain do
  begin
    mLevel := nil;
    for mSymbol in Methods(mLocation) do
    begin
      // Überladungen unterscheidet die Zahl der Parameter; gleich viele gelten als dieselbe Methode.
      mKey := LowerCase(mSymbol.Name) + '/' + IntToStr(mSymbol.MaxArgs);
      if mSymbol.HasDirective('abstract') and (IndexText(mKey, mSeen) < 0) then
      begin
        Result := Result + [mSymbol];
        AOwners := AOwners + [mLocation.Symbol.Name];
      end;
      mLevel := mLevel + [mKey];
    end;
    mSeen := mSeen + mLevel;
  end;
end;

function TAncestry.IsTypeAlias(const AName: string): Boolean;
var
  mIndex: Integer;
  mLocation: TSymbolLocation;
begin
  for mIndex := 0 to High(FLocal.Symbols) do
  begin
    if (FLocal.Symbols[mIndex].Kind = TIndexSymbolKind.TypeAlias) and SameText(FLocal.Symbols[mIndex].Name, AName) then
    begin
      Exit(True);
    end;
  end;
  if FIndex <> nil then
  begin
    for mLocation in FIndex.FindSymbols(AName) do
    begin
      if (mLocation.Symbol.Kind = TIndexSymbolKind.TypeAlias) and Reachable(mLocation) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TAncestry.IsDeclaredType(const AName: string): Boolean;
const
  cKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType];
var
  mIndex: Integer;
  mLocation: TSymbolLocation;
begin
  for mIndex := 0 to High(FLocal.Symbols) do
  begin
    if (FLocal.Symbols[mIndex].Kind in cKinds) and (FLocal.Symbols[mIndex].Container = '') and
      SameText(FLocal.Symbols[mIndex].Name, AName) then
    begin
      Exit(True);
    end;
  end;
  if FIndex <> nil then
  begin
    for mLocation in FIndex.FindSymbols(AName) do
    begin
      if (mLocation.Symbol.Kind in cKinds) and (mLocation.Symbol.Container = '') and Reachable(mLocation) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TAncestry.FindAnyType(const AName: string; out AType: TSymbolLocation): Boolean;
const
  cKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias];
var
  mIndex: Integer;
  mLocation: TSymbolLocation;
begin
  for mIndex := 0 to High(FLocal.Symbols) do
  begin
    if (FLocal.Symbols[mIndex].Kind in cKinds) and (FLocal.Symbols[mIndex].Container = '') and
      SameText(FLocal.Symbols[mIndex].Name, AName) then
    begin
      AType := Default(TSymbolLocation);
      AType.Symbol := FLocal.Symbols[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
  if FIndex = nil then
  begin
    Exit;
  end;
  // Gleichnamige Typen anderer Units (Record TAtlasFormLayout in Analysis, Klasse im Designer): Die eingebundene
  // geht vor; die Reihenfolge des Index entscheidet sonst je Lauf anders.
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind in cKinds) and (mLocation.Symbol.Container = '') and Reachable(mLocation) then
    begin
      if Visible(mLocation, '') then
      begin
        AType := mLocation;
        Exit(True);
      end;
      if not Result then
      begin
        AType := mLocation;
        Result := True;
      end;
    end;
  end;
end;

function TAncestry.FindNestedType(const AOwner, AName: string; out AType: TSymbolLocation): Boolean;
const
  cKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias];
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FLocal.Symbols) do
  begin
    if (FLocal.Symbols[mIndex].Kind in cKinds) and SameText(FLocal.Symbols[mIndex].Name, AName) and
      (AOwner <> '') and SameText(FLocal.Symbols[mIndex].Container, AOwner) then
    begin
      AType := Default(TSymbolLocation);
      AType.Symbol := FLocal.Symbols[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAncestry.Members(const AType: TSymbolLocation): TArray<TIndexSymbol>;
begin
  // Eigene Kopie: Aufrufer dürfen das Ergebnis ändern, ohne den Vorrat zu berühren.
  Result := Copy(MemberList(AType));
end;

function TAncestry.SameType(const A, B: string; const AWildcards: TArray<string>): Boolean;
begin
  Result := (CanonicalType(A) = CanonicalType(B)) or MatchText(TTextNames.BareTypeName(A), AWildcards) or
    MatchText(TTextNames.BareTypeName(B), AWildcards);
  // Ein Alias der Datei oder des Index kann auf den anderen Typ zeigen: keine Aussage.
  if not Result and (A <> '') and (B <> '') then
  begin
    Result := IsTypeAlias(TTextNames.BareTypeName(A)) or IsTypeAlias(TTextNames.BareTypeName(B));
  end;
end;

function InvisibleToDescendant(const ALocation: TSymbolLocation; const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Visibility = TIndexVisibility.StrictPrivate) or ((ALocation.FileName <> '') and
    (ASymbol.Visibility = TIndexVisibility.Private));
end;

/// <summary>Sieht der Nachfahre die Methode ACandidate des Vorfahren ALocation nicht (private einer fremden Unit)?
/// </summary>
function HiddenFromDescendant(const ALocation: TSymbolLocation; const ACandidate: TIndexSymbol): Boolean;
begin
  Result := (ALocation.FileName <> '') and (ACandidate.Visibility in [TIndexVisibility.Private,
    TIndexVisibility.StrictPrivate]);
end;

/// <summary>Übernimmt die virtuelle Methode ACandidate aus ALocation, wenn noch keine gefunden ist oder sie anders
/// als die bisherige dieselbe Signatur wie AMethod hat.</summary>
procedure TakeVirtual(var AResult: TInherited; const ALocation: TSymbolLocation; const ACandidate,
  AMethod: TIndexSymbol);
begin
  if not AResult.Found or (not AResult.SameSignature and SameSignature(ACandidate, AMethod)) then
  begin
    AResult.Found := True;
    AResult.TypeName := ALocation.Symbol.Name;
    AResult.Symbol := ACandidate;
    AResult.SameSignature := SameSignature(ACandidate, AMethod);
    AResult.FileName := ALocation.FileName;
    if ACandidate.FileName <> '' then
    begin
      AResult.FileName := ACandidate.FileName;
    end;
  end;
end;

function TAncestry.InheritedVirtual(const AMethod: TMethodDecl): TInherited;
var
  mOwn, mLocation: TSymbolLocation;
  mCandidate: TIndexSymbol;
  mAny, mComplete, mObjectMissing: Boolean;
begin
  Result := Default(TInherited);
  // Die Klasse, in deren Rumpf die Methode steht, nicht nur ihr Name (#1326).
  if not OwnerOf(AMethod.Symbol, mOwn) and not FindType(AMethod.ClassName, mOwn) then
  begin
    Exit;
  end;
  for mLocation in Ancestors(mOwn, mComplete, mObjectMissing) do
  begin
    mAny := False;
    for mCandidate in MethodsOf(mLocation, AMethod.Symbol.Name) do
    begin
      // Private Methoden fremder Units sieht der Nachfahre nicht.
      if HiddenFromDescendant(mLocation, mCandidate) then
      begin
        Continue;
      end;
      mAny := True;
      if mCandidate.IsVirtual then
      begin
        TakeVirtual(Result, mLocation, mCandidate, AMethod.Symbol);
      end;
    end;
    // Die nächste Stufe mit gleichnamiger Methode entscheidet.
    if mAny then
    begin
      Exit;
    end;
  end;
end;

function TAncestry.KnownType(const AName: string): Boolean;
begin
  Result := MatchText(CanonicalType(AName), cBuiltinTypes) or IsDeclaredType(TTextNames.BareTypeName(AName));
end;

/// <summary>Index des Felds oder der Property in AMembers, das ein Nachfahre ADepth Stufen tiefer sieht:
/// private nur in derselben Unit (ALocal), strict private nur in der Klasse selbst; -1 ohne. ANamed: Indizes der
/// gleichnamigen Felder und Properties (TAncestry.FieldsNamed), aufsteigend.</summary>
function VisibleMember(const AMembers: TArray<TIndexSymbol>; const ANamed: TArray<Integer>; ADepth: Integer;
  ALocal: Boolean): Integer;
var
  mIndex: Integer;
  mMember: TIndexSymbol;
begin
  for mIndex in ANamed do
  begin
    mMember := AMembers[mIndex];
    if (ADepth = 0) or (ALocal and (mMember.Visibility <> TIndexVisibility.StrictPrivate)) or
      not (mMember.Visibility in [TIndexVisibility.Private, TIndexVisibility.StrictPrivate]) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAncestry.FindMember(const ATypeName, AName: string; out AMember: TIndexSymbol; out AUnresolved,
  AUnitName: string): Boolean;
var
  mName: string;
  mLocation, mParent: TSymbolLocation;
  mMembers: TArray<TIndexSymbol>;
  mIndex, mDepth: Integer;
  mKnown: Boolean;
begin
  AMember := Default(TIndexSymbol);
  AUnresolved := '';
  AUnitName := '';
  if ATypeName = '' then
  begin
    Exit(False);
  end;
  mName := ATypeName;
  mKnown := FindType(mName, mLocation);
  mDepth := 0;
  while mDepth < 64 do
  begin
    if not mKnown then
    begin
      AUnresolved := mName;
      Exit(False);
    end;
    mMembers := MemberList(mLocation);
    mIndex := VisibleMember(mMembers, FieldsNamed(mLocation, AName), mDepth, mLocation.FileName = '');
    if mIndex >= 0 then
    begin
      AMember := mMembers[mIndex];
      if mLocation.FileName <> '' then
      begin
        AUnitName := mLocation.UnitName;
      end;
      Exit(True);
    end;
    if Length(mLocation.Symbol.Ancestors) = 0 then
    begin
      Break;
    end;
    mKnown := ParentLocation(mLocation, mName, mParent);
    mLocation := mParent;
    Inc(mDepth);
  end;
  Result := False;
end;

end.
