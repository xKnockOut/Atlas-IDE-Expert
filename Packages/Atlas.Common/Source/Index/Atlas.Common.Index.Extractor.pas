/// <summary>Liest aus dem Syntaxbaum einer Unit die Einträge des Symbolindex: Typen samt Mitgliedern, Konstanten,
/// Variablen, Routinen und uses.</summary>
/// <remarks>
/// Liest aus dem Syntaxbaum einer Unit die Einträge für den Symbolindex:
/// Typen mit Mitgliedern und Vorfahren, Konstanten, Variablen, Routinen und
/// die uses-Listen. Lokale Deklarationen in Routinen gehören nicht dazu; nur
/// lokale Routinen der Projekt-Units stehen getrennt in LocalRoutines
/// (Atlas.Common.Index.Extractor.LocalRoutines, für die Projekt-Symbolsuche).
///
/// Vor dem Parsen werden die inaktiven Zweige der bedingten Kompilierung
/// durch Leerzeichen ersetzt (Zeilenumbrüche bleiben), damit nur aktive
/// Deklarationen erscheinen und alle Positionen stimmen.
///
/// Mit Include-Auflösung kommen die Deklarationen aktiver $I-Dateien dazu
/// (#500): Jede Datei wird für sich geparst (ein Fragment ohne unit-Kopf
/// liefert seine Deklarationen), ihre Symbole tragen die .inc als FileName
/// und zählen zum Abschnitt, in dem die Direktive steht. Steht die Direktive
/// mitten in einem type-, const- oder var-Abschnitt und beginnt die Datei
/// nicht selbst mit einem Abschnitt, wird das Schlüsselwort vorangestellt.
/// Zyklen und zu tiefe Verschachtelung überspringt der Extractor; die
/// Diagnose dazu kommt aus dem Präprozessor.
///
/// Vorwärtsdeklarationen (TFoo = class;) erscheinen nur, wenn die Unit den Typ
/// nicht vollständig deklariert. Sonst fänden Hover, Vererbungskette und
/// Gehe zu Definition die Vorwärtsdeklaration (ohne Vorfahren) statt des Typs.
///
/// Tokens liest Atlas.Common.Index.Extractor.Tokens, Typtexte Atlas.Common.Index.Extractor.TypeText, bedingte
/// Kompilierung Atlas.Common.Index.Internals.Extractor.Conditions, inline-Rümpfe
/// Atlas.Common.Index.Extractor.InlineRefs, Besitz je Parameter Atlas.Common.Index.Extractor.ParamOwnership, Units aus
/// inaktiven uses-Zweigen Atlas.Common.Index.Internals.Extractor.InactiveUses und Folgemuster
/// Atlas.Common.Index.Extractor.Patterns.</remarks>
unit Atlas.Common.Index.Extractor;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor.Tokens;

type
  /// <summary>Zustand beim Lesen der Deklarationen, den Add für das nächste Symbol braucht.</summary>
  TIndexDeclarationState = record
    InInterface: Boolean;
    Visibility: TIndexVisibility;
    /// <summary>Typargumente der Vorfahren für den nächsten Add aus AddType.</summary>
    AncestorArgs: TArray<string>;
    /// <summary>Der nächste Add aus AddType ist eine Vorwärtsdeklaration; FForwards hält deren Nummern.</summary>
    IsForward: Boolean;
    /// <summary>Zweig des varianten Record-Teils, in dem AddMembers gerade steht (#846).</summary>
    VariantBranch: string;
    /// <summary>AddMembers steht in einem Abschnitt "class var" (#1001).</summary>
    ClassVar: Boolean;
    /// <summary>Der nächste Add gehört zu einer Aufzählung unter {$SCOPEDENUMS ON} (#849).</summary>
    Scoped: Boolean;
    /// <summary>Nummer des Typs in FSymbols, dessen Rumpf AddMembers gerade liest; -1 ohne. Methodenzuordnungen
    /// landen in seinen Resolutions.</summary>
    ResolutionOwner: Integer;
  end;

  TIndexExtractor = class
  private
    FReader: TIndexTokenReader;
    FSymbols: TList<TIndexSymbol>;
    FForwards: TList<Integer>;
    FState: TIndexDeclarationState;
    /// <summary>Neues Symbol mit Name, Container und Art (ohne Escape-&amp;), Stelle, Abschnitt, Sichtbarkeit und
    /// Typparametern aus dem Stand.</summary>
    function NewSymbol(ANode: TSyntaxNode; const AName, AContainer: string; AKind: TIndexSymbolKind): TIndexSymbol;
    /// <summary>Typ, Typargumente und Signatur.</summary>
    procedure SetTypeInfo(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; const AName: string;
      AKind: TIndexSymbolKind);
    /// <summary>Parameterzahlen und -typen bei Routinen und Properties, dazu default- und virtual-Merkmal.</summary>
    procedure SetParamInfo(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; AKind: TIndexSymbolKind);
    /// <summary>Direktiven samt deprecated-Grund, default, Art des Prozedurtyps und "class" bei
    /// Klassenmitgliedern.</summary>
    procedure SetDirectives(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; AKind: TIndexSymbolKind;
      const AContainer: string);
    /// <summary>Trägt ein Symbol mit Typ, Parametern, Direktiven, XML-Kurztext und Begründung ein; ohne Namen nichts.
    /// Vorwärtsdeklarationen werden vermerkt.</summary>
    procedure Add(ANode: TSyntaxNode; const AName, AContainer: string; AKind: TIndexSymbolKind;
      const AAncestors: TArray<string>);
    /// <summary>Ein Symbol je Name der Deklaration ANode (A, B: Integer).</summary>
    procedure AddNames(ANode: TSyntaxNode; const AContainer: string; AKind: TIndexSymbolKind);
    /// <summary>Symbol des Typs ADecl mit Art und Vorfahren aus dem Rumpf ABody.</summary>
    procedure AddTypeSymbol(ADecl, ABody: TSyntaxNode; const AContainer: string);
    /// <summary>Die Werte der Aufzählung ABody mit dem Typ AQualified als Container.</summary>
    procedure AddEnumMembers(ABody: TSyntaxNode; const AQualified: string);
    /// <summary>Werte anonymer Aufzählungen im Typ von ANode (set of (a, b), Feld F: (a, b)).</summary>
    procedure AddAnonymousEnums(ANode: TSyntaxNode);
    /// <summary>Mitglieder des Rumpfs ABody; ACount: Nummer des Typs in FSymbols.</summary>
    procedure AddBodyMembers(ABody: TSyntaxNode; const AQualified: string; ACount: Integer);
    /// <summary>Typ ADecl samt Aufzählungswerten oder Mitgliedern und anonymen Aufzählungen.</summary>
    procedure AddType(ADecl: TSyntaxNode; const AContainer: string);
    /// <summary>Hängt die Methodenzuordnung AHeader als "IFoo.Bar=Baz" an die Resolutions des Typs an.</summary>
    procedure AddResolution(AHeader: TSyntaxNode);
    /// <summary>Routinenkopf AHeader als Methode oder Konstruktor; eine Methodenzuordnung geht an den Typ.</summary>
    procedure AddHeader(AHeader: TSyntaxNode; const AContainer: string);
    /// <summary>Zweig eines varianten Teils (#846); das Selektorfeld davor steht im äußeren Zweig.</summary>
    procedure AddCaseItem(AItem: TSyntaxNode; const AContainer: string);
    /// <summary>Ein Mitglied eines Typrumpfs: Sichtbarkeit, Abschnitte, Felder, Properties, Methoden, verschachtelte
    /// Typen und Zweige.</summary>
    procedure AddMember(AChild: TSyntaxNode; const AContainer: string);
    /// <summary>Alle Mitglieder des Rumpfs ABody.</summary>
    procedure AddMembers(ABody: TSyntaxNode; const AContainer: string);
    /// <summary>Deklarationen eines Abschnitts: Typen, Konstanten, Variablen und Routinen.</summary>
    procedure AddDeclarations(ANode: TSyntaxNode);
    /// <summary>Implementierung ANode als freie Routine oder (bei TFoo.Bar) als Methode oder Konstruktor von
    /// TFoo.</summary>
    procedure AddRoutine(ANode: TSyntaxNode);
    /// <summary>Vorwärtsdeklarationen entfernen, deren Typ in der Unit vollständig deklariert ist.</summary>
    procedure DropForwards;
    /// <summary>uses-Listen, Hinweise, Begründungen und Initialisierung der Unit.</summary>
    procedure ReadUnitInfo(ARoot: TSyntaxNode; var AUnit: TUnitIndex);
    /// <summary>Liest Unit-Angaben und alle Deklarationen in interface und implementation, entfernt
    /// Vorwärtsdeklarationen und trägt die inline-Verweise ein.</summary>
    procedure Walk(ARoot: TSyntaxNode; var AUnit: TUnitIndex);
  public
    /// <summary>Erster direkter Typverweis eines Knotens (A: TFoo, function F: TFoo); sonst ''.</summary>
    class function DeclaredType(ANode: TSyntaxNode): string; static;
    /// <summary>Knoten des ersten direkten Typverweises; sonst nil.</summary>
    class function DeclaredTypeNode(ANode: TSyntaxNode): TSyntaxNode; static;
    /// <summary>Typ als Text samt Typargumenten: TDictionary&lt;string, TList&lt;TKunde&gt;&gt; (#263).</summary>
    class function TypeText(ANode: TSyntaxNode): string; static;
    /// <summary>Typargumente eines Typverweises kommagetrennt ('' ohne).</summary>
    class function GenericArgsText(ATypeRef: TSyntaxNode): string; static;
    /// <summary>Parameterzahlen und -typen eines Routinenkopfs oder einer indizierten Property.</summary>
    class procedure ParamInfo(ANode: TSyntaxNode; out AMin, AMax: Integer; out ATypes: TArray<string>); static;
    /// <summary>Extraktor über die Tokens ATokens der Unit.</summary>
    constructor Create(const ATokens: TArray<TPascalToken>);
    destructor Destroy; override;
    /// <summary>Index-Eintrag aus einem fertigen Syntaxbaum (ohne Stamp und Hash).</summary>
    class function Extract(ATree: TSyntaxTree; const AFileName: string): TUnitIndex; static;
    /// <summary>Parst AText mit Symbolen, Include-Suche und Declared aus ASource und liefert den Eintrag; AUsages und
    /// APatterns wie unten.</summary>
    class function ExtractText(const AText: string; const ASource: TPascalSource; AUsages, APatterns: Boolean):
      TUnitIndex; overload; static;
    /// <summary>Parst AText mit den aktiven Symbolen ADefines und liefert den Eintrag. Mit AResolver werden
    /// $I-Dateien gelesen (#264): ihre $DEFINEs gelten, Includes listet sie auf. Mit AUsages kommen die
    /// Verwendungen der Bezeichner dazu (#492), mit APatterns (Projekt-Units) die Folgemuster der Anweisungen
    /// (#1890) und die lokalen Routinen.</summary>
    class function ExtractText(const AText, AFileName: string; const ADefines: TArray<string>;
      const AResolver: TIncludeResolver; AUsages, APatterns: Boolean): TUnitIndex; overload; static;
    /// <summary>Wie oben mit APatterns = False.</summary>
    class function ExtractText(const AText, AFileName: string; const ADefines: TArray<string>;
      const AResolver: TIncludeResolver; AUsages: Boolean): TUnitIndex; overload; static;
    /// <summary>Wie oben mit AUsages = False.</summary>
    class function ExtractText(const AText, AFileName: string; const ADefines: TArray<string>;
      const AResolver: TIncludeResolver): TUnitIndex; overload; static;
    /// <summary>Wie oben ohne $I-Dateien und Verwendungen (AResolver = nil, AUsages = False).</summary>
    class function ExtractText(const AText, AFileName: string; const ADefines: TArray<string>): TUnitIndex;
      overload; static;
    /// <summary>Ersetzt inaktive Zweige durch Leerzeichen; Zeilen und Spalten bleiben erhalten.</summary>
    class function BlankInactive(const AText: string; const ADefines: TArray<string>): string; static;
    /// <summary>Beginnt AName mit APrefix vor einem Großbuchstaben (FName, AValue, LIndex)?</summary>
    class function HasNamePrefix(const AName, APrefix: string): Boolean; static;
    /// <summary>Felder (auch in Records und var-Abschnitten von Klassen), Parameter und lokale Variablen
    /// (var-Abschnitte von Routinen und Inline-Variablen) unter ARoot, gezählt mit Präfix (#452).</summary>
    class function NamingOf(ARoot: TSyntaxNode): TNamingCounts; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Rationale.Contract,
  Atlas.Common.Rationale.Scanner,
  Atlas.Common.Index.Extractor.TypeText,
  Atlas.Common.Index.Internals.Extractor.Conditions,
  Atlas.Common.Index.Internals.Extractor.InactiveUses,
  Atlas.Common.Index.Extractor.InlineRefs,
  Atlas.Common.Index.Extractor.ParamOwnership,
  Atlas.Common.Index.Extractor.Patterns,
  Atlas.Common.Index.Extractor.LocalRoutines,
  Atlas.Text.Names,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Rationale.Entries;

const
  // Direktiven nach Routinenköpfen und Hinweise (wie im Parser); zählen nicht als Verwendung.
  cDirectiveWords: array[0..32] of string = (
    'abstract', 'assembler', 'cdecl', 'deprecated', 'dispid', 'dynamic', 'experimental',
    'export', 'external', 'far', 'final', 'forward', 'inline', 'library', 'local',
    'near', 'noreturn', 'overload', 'override', 'pascal', 'platform',
    'register', 'reintroduce', 'safecall', 'static', 'stdcall', 'unsafe', 'varargs',
    'virtual', 'winapi', 'delayed', 'sealed', 'nodefault');
  /// <summary>Arten mit Typverweis (A: TFoo, function F: TFoo, TAlias = TFoo).</summary>
  cTypedKinds = [TIndexSymbolKind.TypeAlias, TIndexSymbolKind.Constant, TIndexSymbolKind.Variable,
    TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method, TIndexSymbolKind.Routine];
  /// <summary>Rümpfe mit Mitgliedern.</summary>
  cMemberBodies = [TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.HelperType, TSyntaxKind.RecordType,
    TSyntaxKind.InterfaceType];
  /// <summary>Höchste Verschachtelung von $I-Dateien.</summary>
  cMaxIncludeDepth = 16;
  /// <summary>Name des Hilfstyps, in den AddIncluded eine .inc aus einem Klassenrumpf einbettet (#849).</summary>
  cIncludeHost = 'TAtlasIncludeHost__';

function VisibilityOf(const AText: string): TIndexVisibility;
var
  mText: string;
begin
  mText := LowerCase(Trim(AText));
  if mText = 'strict private' then
  begin
    Result := TIndexVisibility.StrictPrivate;
  end
  else if mText = 'private' then
  begin
    Result := TIndexVisibility.Private;
  end
  else if mText = 'strict protected' then
  begin
    Result := TIndexVisibility.StrictProtected;
  end
  else if mText = 'protected' then
  begin
    Result := TIndexVisibility.Protected;
  end
  else if mText = 'published' then
  begin
    Result := TIndexVisibility.Published;
  end
  else
  begin
    Result := TIndexVisibility.Public;
  end;
end;

function FileNameToUnitName(const AFileName: string): string;
var
  mStart, mStop: Integer;
begin
  mStart := LastDelimiter('\/', AFileName) + 1;
  mStop := LastDelimiter('.', AFileName);
  if mStop < mStart then
  begin
    mStop := Length(AFileName) + 1;
  end;
  Result := Copy(AFileName, mStart, mStop - mStart);
end;

/// <summary>Höchstens TRationale.cMaxEntries Begründungen für den Index.</summary>
function RationaleOf(const AEntries: TArray<TRationaleEntry>): TArray<string>;
begin
  Result := TRationale.EncodeAll(Copy(AEntries, 0, TRationale.cMaxEntries));
end;

function KindOfBody(ABody: TSyntaxNode): TIndexSymbolKind;
begin
  Result := TIndexSymbolKind.TypeAlias;
  if ABody = nil then
  begin
    Exit;
  end;
  case ABody.Kind of
    TSyntaxKind.ClassType, TSyntaxKind.ClassOfType, TSyntaxKind.ForwardType:
      Result := TIndexSymbolKind.ClassType;
    TSyntaxKind.ObjectType:
      Result := TIndexSymbolKind.ObjectType;
    TSyntaxKind.HelperType:
      Result := TIndexSymbolKind.HelperType;
    TSyntaxKind.RecordType:
      Result := TIndexSymbolKind.RecordType;
    TSyntaxKind.InterfaceType:
      Result := TIndexSymbolKind.InterfaceType;
    TSyntaxKind.EnumType:
      Result := TIndexSymbolKind.EnumType;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

/// <summary>Vorfahren: direkte Typverweise des Rumpfs (class(TBase, IFoo), helper for T). AArgs: Typargumente
/// jedes Vorfahren, nil wenn keiner welche hat.</summary>
function AncestorsOf(ABody: TSyntaxNode; out AArgs: TArray<string>): TArray<string>;
var
  mIndex: Integer;
  mArgs: string;
  mWithArgs: Boolean;
begin
  Result := nil;
  AArgs := nil;
  mWithArgs := False;
  if (ABody = nil) or not (ABody.Kind in [TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.InterfaceType,
    TSyntaxKind.HelperType]) then
  begin
    Exit;
  end;
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if (ABody[mIndex].Kind = TSyntaxKind.TypeReference) and (ABody[mIndex].Name <> '') then
    begin
      // Typargumente jedes Vorfahren: IComparer<TKunde> an zweiter Stelle braucht sie für den
      // Vergleich der Signaturen genauso wie der erste.
      mArgs := TIndexTypeText.GenericArgsText(ABody[mIndex]);
      mWithArgs := mWithArgs or (mArgs <> '');
      AArgs := AArgs + [mArgs];
      Result := Result + [ABody[mIndex].Name];
    end;
  end;
  if not mWithArgs then
  begin
    AArgs := nil;
  end;
end;

{ TIndexExtractor }

constructor TIndexExtractor.Create(const ATokens: TArray<TPascalToken>);
begin
  inherited Create;
  FReader := TIndexTokenReader.Create(ATokens);
  FSymbols := TList<TIndexSymbol>.Create;
  FForwards := TList<Integer>.Create;
  FState := Default(TIndexDeclarationState);
  FState.ResolutionOwner := -1;
end;

destructor TIndexExtractor.Destroy;
begin
  FForwards.Free;
  FSymbols.Free;
  FReader.Free;
  inherited;
end;

function TIndexExtractor.NewSymbol(ANode: TSyntaxNode; const AName, AContainer: string;
  AKind: TIndexSymbolKind): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  // Der Index führt die Namen ohne Escape-&, wie die Namensauflösung sie sucht (#1137).
  Result.Name := TPascalLexer.PlainName(AName);
  Result.Container := TPascalLexer.PlainName(AContainer);
  Result.Kind := AKind;
  Result.Range := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  Result.SelectionRange := FReader.NameRange(ANode, Result.Name);
  Result.InInterface := FState.InInterface;
  // Erweiterungen für die Namensauflösung, Stufe 2 (#263).
  Result.AncestorArgs := FState.AncestorArgs;
  Result.TypeParams := TIndexTypeText.TypeParamsOf(ANode);
  Result.Visibility := TIndexVisibility.Public;
  if (AContainer <> '') and (AKind <> TIndexSymbolKind.EnumMember) then
  begin
    Result.Visibility := FState.Visibility;
  end;
  Result.VariantBranch := FState.VariantBranch;
  Result.ScopedEnum := FState.Scoped;
end;

procedure TIndexExtractor.SetTypeInfo(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; const AName: string;
  AKind: TIndexSymbolKind);
var
  mTypeNode: TSyntaxNode;
  mTypeText: string;
begin
  mTypeText := '';
  if AKind in cTypedKinds then
  begin
    mTypeNode := TIndexTypeText.DeclaredTypeNode(ANode);
    ASymbol.TypeName := TIndexTypeText.DeclaredType(ANode);
    // type AnsiString(Codepage) ist ein eigener Stringtyp (RawByteString, UTF8String): Die Namensauflösung darf
    // ihn nicht bis AnsiString verfolgen, sonst meldet z. B. suspicious-string-pointer-cast "R ist AnsiString".
    if (AKind = TIndexSymbolKind.TypeAlias) and SameText(ASymbol.TypeName, 'AnsiString') and
      (mTypeNode.ChildCount > 0) then
    begin
      ASymbol.TypeName := '';
    end;
    if ASymbol.TypeName <> '' then
    begin
      ASymbol.TypeArgs := TIndexTypeText.GenericArgsText(mTypeNode);
      mTypeText := TIndexTypeText.TypeText(mTypeNode);
    end;
  end;
  // Inhalt für Hover, Detailpanel und Verwendungen ohne erneutes Lesen der Datei (#492).
  ASymbol.Signature := FReader.SignatureOf(ANode, AKind, AName, mTypeText);
end;

procedure TIndexExtractor.SetParamInfo(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; AKind: TIndexSymbolKind);
begin
  if AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine,
    TIndexSymbolKind.Property_] then
  begin
    TIndexTypeText.ParamInfo(ANode, ASymbol.MinArgs, ASymbol.MaxArgs, ASymbol.ParamTypes);
  end;
  ASymbol.IsDefault := (AKind = TIndexSymbolKind.Property_) and FReader.IsDefaultProperty(ANode);
  ASymbol.IsVirtual := (AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) and
    TIndexTypeText.IsVirtualHeader(ANode);
end;

procedure TIndexExtractor.SetDirectives(var ASymbol: TIndexSymbol; ANode: TSyntaxNode; AKind: TIndexSymbolKind;
  const AContainer: string);
var
  mProcedureKind: string;
begin
  ASymbol.Directives := FReader.DirectivesOf(ANode, AKind, ASymbol.DeprecatedText);
  if ASymbol.IsDefault and (IndexText('default', ASymbol.Directives) < 0) then
  begin
    ASymbol.Directives := ASymbol.Directives + ['default'];
  end;
  // Methodenzeiger und Methodenreferenzen als Merkmal (#1326): Die Signatur kann bei langen Parameterlisten
  // vor "of object" abgeschnitten sein (TIndexSymbol.cMaxSignature).
  if AKind = TIndexSymbolKind.TypeAlias then
  begin
    mProcedureKind := FReader.ProcedureKindOf(TIndexTypeText.ProcedureTypeOf(ANode));
    if mProcedureKind <> '' then
    begin
      ASymbol.Directives := ASymbol.Directives + [mProcedureKind];
    end;
  end;
  // Klassenmitglieder (class var, class property, class function) tragen "class" vorn, damit Regeln wie
  // property-accessor-invalid (#1001) sie ohne die Datei erkennen.
  if (AContainer <> '') and (((AKind = TIndexSymbolKind.Field) and FState.ClassVar) or
    ((AKind in [TIndexSymbolKind.Property_, TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) and
    FReader.IsClassMember(ANode))) then
  begin
    ASymbol.Directives := ['class'] + ASymbol.Directives;
  end;
end;

procedure TIndexExtractor.Add(ANode: TSyntaxNode; const AName, AContainer: string; AKind: TIndexSymbolKind;
  const AAncestors: TArray<string>);
var
  mSymbol: TIndexSymbol;
begin
  if AName = '' then
  begin
    Exit;
  end;
  mSymbol := NewSymbol(ANode, AName, AContainer, AKind);
  mSymbol.Ancestors := AAncestors;
  SetTypeInfo(mSymbol, ANode, AName, AKind);
  SetParamInfo(mSymbol, ANode, AKind);
  SetDirectives(mSymbol, ANode, AKind, AContainer);
  mSymbol.Summary := FReader.SummaryOf(ANode);
  mSymbol.Rationale := RationaleOf(TRationaleScanner.ForNode(FReader.Tokens, ANode));
  if FState.IsForward then
  begin
    FForwards.Add(FSymbols.Count);
  end;
  FSymbols.Add(mSymbol);
end;

procedure TIndexExtractor.AddNames(ANode: TSyntaxNode; const AContainer: string; AKind: TIndexSymbolKind);
var
  mName: string;
begin
  // A, B: Integer
  for mName in ANode.Name.Split([',']) do
  begin
    Add(ANode, mName.Trim, AContainer, AKind, nil);
  end;
end;

procedure TIndexExtractor.AddTypeSymbol(ADecl, ABody: TSyntaxNode; const AContainer: string);
var
  mKind: TIndexSymbolKind;
  mAncestors, mArgs: TArray<string>;
begin
  mKind := KindOfBody(ABody);
  mAncestors := AncestorsOf(ABody, mArgs);
  FState.AncestorArgs := mArgs;
  FState.IsForward := (ABody <> nil) and (ABody.Kind = TSyntaxKind.ForwardType);
  FState.Scoped := (mKind = TIndexSymbolKind.EnumType) and FReader.ScopedAt(ADecl.StartOffset);
  try
    Add(ADecl, ADecl.Name, AContainer, mKind, mAncestors);
  finally
    FState.AncestorArgs := nil;
    FState.IsForward := False;
  end;
end;

procedure TIndexExtractor.AddEnumMembers(ABody: TSyntaxNode; const AQualified: string);
var
  mIndex: Integer;
begin
  // Enum-Werte sind ohne SCOPEDENUMS auch auf Unit-Ebene sichtbar; der
  // Container hält den Typ fest, ScopedEnum den Schalter (#849), die Namensauflösung entscheidet.
  try
    for mIndex := 0 to ABody.ChildCount - 1 do
    begin
      if ABody[mIndex].Kind = TSyntaxKind.Identifier then
      begin
        Add(ABody[mIndex], ABody[mIndex].Name, AQualified, TIndexSymbolKind.EnumMember, nil);
      end;
    end;
  finally
    FState.Scoped := False;
  end;
end;

procedure TIndexExtractor.AddAnonymousEnums(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  // Wie dcc: Die Werte sind ohne Typnamen in der Unit sichtbar. Ohne Container haben sie keinen Typ und keine
  // Position, die Namensauflösung findet sie aber (set of (ufImpl, ufDLL); if ufDLL in AFlags).
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    case mChild.Kind of
      TSyntaxKind.EnumType:
        AddEnumMembers(mChild, '');
      TSyntaxKind.SetType, TSyntaxKind.ArrayType:
        AddAnonymousEnums(mChild);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

procedure TIndexExtractor.AddBodyMembers(ABody: TSyntaxNode; const AQualified: string; ACount: Integer);
var
  mVisibility: TIndexVisibility;
  mOwner: Integer;
begin
  // Verschachtelte Typen haben ihre eigene Sichtbarkeit; danach gilt wieder die äußere.
  mVisibility := FState.Visibility;
  mOwner := FState.ResolutionOwner;
  FState.Visibility := TIndexVisibility.Public;
  FState.ResolutionOwner := -1;
  if FSymbols.Count > ACount then
  begin
    FState.ResolutionOwner := ACount;
  end;
  try
    AddMembers(ABody, AQualified);
  finally
    FState.Visibility := mVisibility;
    FState.ResolutionOwner := mOwner;
  end;
end;

procedure TIndexExtractor.AddType(ADecl: TSyntaxNode; const AContainer: string);
var
  mBody: TSyntaxNode;
  mCount: Integer;
begin
  mBody := TSyntaxNodes.FirstChildExcept(ADecl, [TSyntaxKind.GenericParams, TSyntaxKind.Attribute]);
  mCount := FSymbols.Count;
  AddTypeSymbol(ADecl, mBody, AContainer);
  if mBody = nil then
  begin
    Exit;
  end;
  if mBody.Kind = TSyntaxKind.EnumType then
  begin
    AddEnumMembers(mBody, TTextNames.Qualified(AContainer, ADecl.Name));
  end
  else if mBody.Kind in cMemberBodies then
  begin
    AddBodyMembers(mBody, TTextNames.Qualified(AContainer, ADecl.Name), mCount);
  end
  else
  begin
    AddAnonymousEnums(ADecl);
  end;
end;

procedure TIndexExtractor.AddResolution(AHeader: TSyntaxNode);
var
  mSymbol: TIndexSymbol;
begin
  if (FState.ResolutionOwner < 0) or (AHeader.Name = '') or (AHeader.ResolutionTarget = '') then
  begin
    Exit;
  end;
  mSymbol := FSymbols[FState.ResolutionOwner];
  mSymbol.Resolutions := mSymbol.Resolutions + [AHeader.Name + '=' + AHeader.ResolutionTarget];
  FSymbols[FState.ResolutionOwner] := mSymbol;
end;

procedure TIndexExtractor.AddHeader(AHeader: TSyntaxNode; const AContainer: string);
begin
  // Methodenzuordnung procedure IFoo.Bar = MyBar ist kein Mitglied (#849), sondern steht am Typ.
  if AHeader.IsMethodResolution then
  begin
    AddResolution(AHeader);
  end
  else if FReader.IsConstructor(AHeader) then
  begin
    Add(AHeader, AHeader.Name, AContainer, TIndexSymbolKind.Constructor_, nil);
  end
  else
  begin
    Add(AHeader, AHeader.Name, AContainer, TIndexSymbolKind.Method, nil);
  end;
end;

procedure TIndexExtractor.AddCaseItem(AItem: TSyntaxNode; const AContainer: string);
var
  mOuter: string;
begin
  mOuter := FState.VariantBranch;
  if FState.VariantBranch = '' then
  begin
    FState.VariantBranch := AItem.Name;
  end
  else
  begin
    FState.VariantBranch := FState.VariantBranch + ' › ' + AItem.Name;
  end;
  try
    AddMembers(AItem, AContainer);
  finally
    FState.VariantBranch := mOuter;
  end;
end;

procedure TIndexExtractor.AddMember(AChild: TSyntaxNode; const AContainer: string);
var
  mClassVar: Boolean;
begin
  case AChild.Kind of
    TSyntaxKind.Visibility:
      begin
        FState.Visibility := VisibilityOf(AChild.Name);
        AddMembers(AChild, AContainer);
      end;
    TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VariantPart:
      AddMembers(AChild, AContainer);
    TSyntaxKind.VarSection:
      begin
        mClassVar := FState.ClassVar;
        FState.ClassVar := (AContainer <> '') and FReader.IsClassMember(AChild);
        try
          AddMembers(AChild, AContainer);
        finally
          FState.ClassVar := mClassVar;
        end;
      end;
    TSyntaxKind.CaseItem:
      AddCaseItem(AChild, AContainer);
    TSyntaxKind.TypeDecl:
      AddType(AChild, AContainer);
    TSyntaxKind.ConstDecl:
      Add(AChild, AChild.Name, AContainer, TIndexSymbolKind.Constant, nil);
    TSyntaxKind.VarDecl, TSyntaxKind.Field:
      begin
        AddNames(AChild, AContainer, TIndexSymbolKind.Field);
        AddAnonymousEnums(AChild);
      end;
    TSyntaxKind.PropertyDecl:
      Add(AChild, AChild.Name, AContainer, TIndexSymbolKind.Property_, nil);
    TSyntaxKind.RoutineHeader:
      AddHeader(AChild, AContainer);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TIndexExtractor.AddMembers(ABody: TSyntaxNode; const AContainer: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    AddMember(ABody[mIndex], AContainer);
  end;
end;

procedure TIndexExtractor.AddDeclarations(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    case mChild.Kind of
      TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection:
        AddDeclarations(mChild);
      TSyntaxKind.TypeDecl:
        AddType(mChild, '');
      TSyntaxKind.ConstDecl:
        Add(mChild, mChild.Name, '', TIndexSymbolKind.Constant, nil);
      TSyntaxKind.VarDecl:
        begin
          AddNames(mChild, '', TIndexSymbolKind.Variable);
          AddAnonymousEnums(mChild);
        end;
      TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl:
        AddRoutine(mChild);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

procedure TIndexExtractor.AddRoutine(ANode: TSyntaxNode);
var
  mName: string;
  mDot: Integer;
begin
  // TFoo.Bar in implementation: Methode von TFoo; sonst freie Routine.
  mName := ANode.Name;
  mDot := mName.LastIndexOf('.');
  if mDot < 0 then
  begin
    Add(ANode, mName, '', TIndexSymbolKind.Routine, nil);
  end
  else if FReader.IsConstructor(ANode) then
  begin
    Add(ANode, mName.Substring(mDot + 1), mName.Substring(0, mDot), TIndexSymbolKind.Constructor_, nil);
  end
  else
  begin
    Add(ANode, mName.Substring(mDot + 1), mName.Substring(0, mDot), TIndexSymbolKind.Method, nil);
  end;
end;

procedure TIndexExtractor.DropForwards;
var
  mIndex: Integer;
  mForwards: TArray<Boolean>;
  mFull: TDictionary<string, Boolean>;
begin
  if FForwards.Count = 0 then
  begin
    Exit;
  end;
  SetLength(mForwards, FSymbols.Count);
  for mIndex in FForwards do
  begin
    mForwards[mIndex] := True;
  end;
  mFull := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to FSymbols.Count - 1 do
    begin
      if not mForwards[mIndex] then
      begin
        mFull.AddOrSetValue(UpperCase(FSymbols[mIndex].QualifiedName), True);
      end;
    end;
    for mIndex := FForwards.Count - 1 downto 0 do
    begin
      if mFull.ContainsKey(UpperCase(FSymbols[FForwards[mIndex]].QualifiedName)) then
      begin
        FSymbols.Delete(FForwards[mIndex]);
      end;
    end;
  finally
    mFull.Free;
  end;
  FForwards.Clear;
end;

procedure TIndexExtractor.ReadUnitInfo(ARoot: TSyntaxNode; var AUnit: TUnitIndex);
begin
  AUnit.InterfaceUses := nil;
  AUnit.ImplementationUses := nil;
  AUnit.Directives := nil;
  AUnit.DeprecatedText := '';
  AUnit.Rationale := RationaleOf(TRationaleScanner.ForUnit(FReader.Tokens, ARoot));
  AUnit.HasInitialization := (ARoot.FindChild(TSyntaxKind.InitializationSection) <> nil) or
    (ARoot.FindChild(TSyntaxKind.FinalizationSection) <> nil);
  if ARoot.Kind = TSyntaxKind.UnitFile then
  begin
    FReader.UnitHints(AUnit);
    AUnit.InterfaceUses := TIndexTypeText.UsesOf(ARoot.FindChild(TSyntaxKind.InterfaceSection));
    AUnit.ImplementationUses := TIndexTypeText.UsesOf(ARoot.FindChild(TSyntaxKind.ImplementationSection));
  end
  else
  begin
    // program, library, package: alles gilt als implementation.
    AUnit.ImplementationUses := TIndexTypeText.UsesOf(ARoot);
  end;
end;

procedure TIndexExtractor.Walk(ARoot: TSyntaxNode; var AUnit: TUnitIndex);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mInlineRefs: TIndexInlineRefs;
begin
  ReadUnitInfo(ARoot, AUnit);
  for mIndex := 0 to ARoot.ChildCount - 1 do
  begin
    mChild := ARoot[mIndex];
    if mChild.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection] then
    begin
      FState.InInterface := mChild.Kind = TSyntaxKind.InterfaceSection;
      AddDeclarations(mChild);
    end;
  end;
  if ARoot.Kind <> TSyntaxKind.UnitFile then
  begin
    FState.InInterface := False;
    AddDeclarations(ARoot);
  end;
  DropForwards;
  if ARoot.Kind = TSyntaxKind.UnitFile then
  begin
    mInlineRefs := TIndexInlineRefs.Create(FSymbols, FReader);
    try
      mInlineRefs.Add(ARoot.FindChild(TSyntaxKind.ImplementationSection));
    finally
      mInlineRefs.Free;
    end;
    TIndexParamOwnership.Add(FSymbols, ARoot.FindChild(TSyntaxKind.ImplementationSection));
  end;
  AUnit.Symbols := FSymbols.ToArray;
  AUnit.Naming := TIndexTypeText.NamingOf(ARoot);
end;

class function TIndexExtractor.DeclaredType(ANode: TSyntaxNode): string;
begin
  Result := TIndexTypeText.DeclaredType(ANode);
end;

class function TIndexExtractor.DeclaredTypeNode(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := TIndexTypeText.DeclaredTypeNode(ANode);
end;

class function TIndexExtractor.TypeText(ANode: TSyntaxNode): string;
begin
  Result := TIndexTypeText.TypeText(ANode);
end;

class function TIndexExtractor.GenericArgsText(ATypeRef: TSyntaxNode): string;
begin
  Result := TIndexTypeText.GenericArgsText(ATypeRef);
end;

class procedure TIndexExtractor.ParamInfo(ANode: TSyntaxNode; out AMin, AMax: Integer; out ATypes: TArray<string>);
begin
  TIndexTypeText.ParamInfo(ANode, AMin, AMax, ATypes);
end;

class function TIndexExtractor.Extract(ATree: TSyntaxTree; const AFileName: string): TUnitIndex;
var
  mExtractor: TIndexExtractor;
begin
  Result := Default(TUnitIndex);
  Result.FileName := AFileName;
  Result.UnitName := ATree.Root.Name;
  if Result.UnitName = '' then
  begin
    Result.UnitName := FileNameToUnitName(AFileName);
  end;
  mExtractor := TIndexExtractor.Create(ATree.Tokens);
  try
    mExtractor.Walk(ATree.Root, Result);
  finally
    mExtractor.Free;
  end;
end;

class function TIndexExtractor.ExtractText(const AText, AFileName: string;
  const ADefines: TArray<string>; const AResolver: TIncludeResolver; AUsages: Boolean): TUnitIndex;
begin
  Result := ExtractText(AText, AFileName, ADefines, AResolver, AUsages, False);
end;

class function TIndexExtractor.ExtractText(const AText, AFileName: string; const ADefines: TArray<string>;
  const AResolver: TIncludeResolver): TUnitIndex;
begin
  Result := ExtractText(AText, AFileName, ADefines, AResolver, False);
end;

class function TIndexExtractor.ExtractText(const AText, AFileName: string;
  const ADefines: TArray<string>): TUnitIndex;
begin
  Result := ExtractText(AText, AFileName, ADefines, nil, False);
end;

type
  TUsageBucket = class
    FName: string;
    FPositions: TList<TTextPosition>;
    FAccesses: TList<TIndexAccess>;
    constructor Create(const AName: string);
    destructor Destroy; override;
  end;

{ TUsageBucket }

constructor TUsageBucket.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FPositions := TList<TTextPosition>.Create;
  FAccesses := TList<TIndexAccess>.Create;
end;

destructor TUsageBucket.Destroy;
begin
  FAccesses.Free;
  FPositions.Free;
  inherited;
end;

function PositionKey(const APosition: TTextPosition): Int64;
begin
  Result := (Int64(APosition.Line) shl 32) or Cardinal(APosition.Character);
end;

/// <summary>Name der Verwendung am Token AToken ohne Escape-&amp;; '' für Schlüsselwörter, Direktiven, Self, Result
/// und Deklarationsstellen (ADeclared).</summary>
function UsageName(const AToken: TPascalToken; ADeclared: TDictionary<Int64, Boolean>): string;
begin
  if AToken.Kind <> TPascalTokenKind.Identifier then
  begin
    Exit('');
  end;
  Result := AToken.Text;
  if Result.StartsWith('&') then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
  if MatchText(Result, ['Self', 'Result']) or (IndexText(Result, cDirectiveWords) >= 0) or
    ADeclared.ContainsKey(PositionKey(AToken.StartPos)) then
  begin
    Result := '';
  end;
end;

/// <summary>Verwendungen aus ABuckets, nach Name sortiert.</summary>
function UsagesOf(ABuckets: TObjectDictionary<string, TUsageBucket>): TArray<TIndexUsage>;
var
  mNames: TArray<string>;
  mBucket: TUsageBucket;
  mIndex: Integer;
begin
  mNames := ABuckets.Keys.ToArray;
  TArray.Sort<string>(mNames);
  SetLength(Result, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    mBucket := ABuckets[mNames[mIndex]];
    Result[mIndex].Name := mBucket.FName;
    Result[mIndex].Positions := mBucket.FPositions.ToArray;
    Result[mIndex].Accesses := mBucket.FAccesses.ToArray;
  end;
end;

/// <summary>Verwendungen aller Bezeichner in ATree außer an den Deklarationsstellen von ASymbols
/// (#492), nach Name sortiert, je Stelle mit ihrer Art (#2994); Schlüsselwörter, Direktiven, Self und Result
/// zählen nicht. Übergaben an var/out kennt die Art nur bei Routinen derselben Datei und Standardroutinen.
/// </summary>
function CollectUsages(ATree: TSyntaxTree; const ASymbols: TArray<TIndexSymbol>): TArray<TIndexUsage>;
var
  mDeclared: TDictionary<Int64, Boolean>;
  mBuckets: TObjectDictionary<string, TUsageBucket>;
  mBucket: TUsageBucket;
  mSymbol: TIndexSymbol;
  mTokens: TArray<TPascalToken>;
  mLookup: TFlowSignatureLookup;
  mIndex: Integer;
  mName: string;
begin
  mTokens := ATree.Tokens;
  mLookup := TFlowSignatures.FromTree(ATree.Root);
  mDeclared := TDictionary<Int64, Boolean>.Create;
  mBuckets := TObjectDictionary<string, TUsageBucket>.Create([doOwnsValues]);
  try
    // Die Deklaration selbst ist keine Verwendung; Symbole aus $I-Dateien stehen woanders.
    for mSymbol in ASymbols do
    begin
      if mSymbol.FileName = '' then
      begin
        mDeclared.AddOrSetValue(PositionKey(mSymbol.SelectionRange.StartPos), True);
      end;
    end;
    for mIndex := 0 to High(mTokens) do
    begin
      mName := UsageName(mTokens[mIndex], mDeclared);
      if mName = '' then
      begin
        Continue;
      end;
      if not mBuckets.TryGetValue(UpperCase(mName), mBucket) then
      begin
        mBucket := TUsageBucket.Create(mName);
        mBuckets.Add(UpperCase(mName), mBucket);
      end;
      mBucket.FPositions.Add(mTokens[mIndex].StartPos);
      mBucket.FAccesses.Add(TIndexAccesses.At(ATree, mIndex, mLookup));
    end;
    Result := UsagesOf(mBuckets);
  finally
    mBuckets.Free;
    mDeclared.Free;
  end;
end;

/// <summary>Position hinter dem Schluss AClose ab AIndex; hinter dem Text, wenn er fehlt.</summary>
function ClosingAfter(const AText, AClose: string; AIndex: Integer): Integer;
begin
  Result := PosEx(AClose, AText, AIndex);
  if Result = 0 then
  begin
    Result := Length(AText) + 1;
  end
  else
  begin
    Inc(Result, Length(AClose));
  end;
end;

/// <summary>Erstes Zeichen hinter dem Leerzeichen oder Kommentar an AIndex; AIndex, wenn dort keins beginnt.
/// </summary>
function TriviaEnd(const AText: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  if CharInSet(AText[AIndex], [#1..' ']) then
  begin
    Result := AIndex + 1;
  end
  else if AText[AIndex] = '{' then
  begin
    Result := ClosingAfter(AText, '}', AIndex);
  end
  else if Copy(AText, AIndex, 2) = '(*' then
  begin
    Result := ClosingAfter(AText, '*)', AIndex);
  end
  else if Copy(AText, AIndex, 2) = '//' then
  begin
    while (Result <= Length(AText)) and not CharInSet(AText[Result], [#10, #13]) do
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Erstes Wort von AText hinter Leerraum und Kommentaren, klein.</summary>
function FirstWord(const AText: string): string;
var
  mIndex, mNext, mStart: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mNext := TriviaEnd(AText, mIndex);
    if mNext = mIndex then
    begin
      Break;
    end;
    mIndex := mNext;
  end;
  mStart := mIndex;
  while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
  begin
    Inc(mIndex);
  end;
  Result := LowerCase(Copy(AText, mStart, mIndex - mStart));
end;

function Shifted(const APosition: TTextPosition; ALines: Integer): TTextPosition;
begin
  Result := TTextPosition.Create(APosition.Line - ALines, APosition.Character);
end;

/// <summary>Innerster Rumpf (class, object, record, interface, helper) unter ANode, der AOffset enthält; sonst nil.
/// </summary>
function BodyAt(ANode: TSyntaxNode; AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
  mInner: TSyntaxNode;
begin
  Result := nil;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if (ANode[mIndex].StartOffset < AOffset) and (AOffset < ANode[mIndex].EndOffset) then
    begin
      if ANode[mIndex].Kind in cMemberBodies then
      begin
        Result := ANode[mIndex];
      end;
      mInner := BodyAt(ANode[mIndex], AOffset);
      if mInner <> nil then
      begin
        Result := mInner;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Kopf des Hilfstyps für eine .inc an AOffset in ABody: Art des Rumpfs und die dort geltende
/// Sichtbarkeit, z. B. "type TAtlasIncludeHost__ = class public" und ein Zeilenumbruch.</summary>
function HostHead(ABody: TSyntaxNode; AOffset: Integer): string;
var
  mIndex: Integer;
  mVisibility: string;
begin
  mVisibility := '';
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    if (ABody[mIndex].Kind = TSyntaxKind.Visibility) and (ABody[mIndex].StartOffset < AOffset) then
    begin
      mVisibility := ABody[mIndex].Name;
    end;
  end;
  case ABody.Kind of
    TSyntaxKind.RecordType:
      Result := 'record';
    TSyntaxKind.InterfaceType:
      Result := 'interface';
    TSyntaxKind.ObjectType:
      Result := 'object';
  else
    Result := 'class';
  end;
  Result := 'type' + #10 + cIncludeHost + ' = ' + Result + ' ' + mVisibility + #10;
end;

/// <summary>Inhalt einer .inc als eine Zeile für die Signatur einer Konstanten (#849).</summary>
function OneLine(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    if CharInSet(Result[mIndex], [#9, #10, #13]) then
    begin
      Result[mIndex] := ' ';
    end;
  end;
  Result := Trim(Result);
  while Pos('  ', Result) > 0 do
  begin
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  end;
  while Result.EndsWith(';') do
  begin
    Result := Copy(Result, 1, Length(Result) - 1).TrimRight;
  end;
end;

/// <summary>Zuletzt geöffneter Deklarationsabschnitt hinter AToken, für Dateien ohne eigenes Schlüsselwort.
/// </summary>
function SectionAfter(const AToken: TPascalToken; const ASection: string): string;
begin
  Result := ASection;
  if (AToken.Kind = TPascalTokenKind.Keyword) and
    MatchText(AToken.Text, ['type', 'const', 'var', 'resourcestring', 'threadvar']) then
  begin
    Result := LowerCase(AToken.Text);
  end
  else if AToken.IsKeyword('begin') or AToken.IsKeyword('implementation') or AToken.IsKeyword('interface') then
  begin
    Result := '';
  end;
end;

/// <summary>Typ eines Symbols aus einer .inc im Hilfstyp: TAtlasIncludeHost__ wird zum umgebenden Typ AHost.
/// </summary>
function HostContainer(const AContainer, AHost: string): string;
begin
  Result := AContainer;
  if AHost = '' then
  begin
    Exit;
  end;
  if SameText(AContainer, cIncludeHost) then
  begin
    Result := AHost;
  end
  else if StartsText(cIncludeHost + '.', AContainer) then
  begin
    Result := AHost + Copy(AContainer, Length(cIncludeHost) + 1, MaxInt);
  end;
end;

/// <summary>Symbol ASymbol aus der .inc AFile an seinen Platz in der Unit: Typ, Datei und um AShift Zeilen
/// verschobene Stellen (für die vorangestellten Zeilen).</summary>
function Relocated(const ASymbol: TIndexSymbol; const AFile, AHost: string; AShift: Integer;
  AInInterface: Boolean): TIndexSymbol;
begin
  Result := ASymbol;
  Result.Container := HostContainer(ASymbol.Container, AHost);
  if Result.FileName = '' then
  begin
    Result.FileName := AFile;
    Result.Range := TTextRange.Create(Shifted(Result.Range.StartPos, AShift), Shifted(Result.Range.EndPos, AShift));
    Result.SelectionRange := TTextRange.Create(Shifted(Result.SelectionRange.StartPos, AShift),
      Shifted(Result.SelectionRange.EndPos, AShift));
  end;
  Result.InInterface := AInInterface;
end;

{$SCOPEDENUMS ON}

type
  /// <summary>Was die Extraktion außer den Deklarationen sammelt: Verwendungen bzw. Folgemuster.</summary>
  TExtractExtra = (Usages, Patterns);

{$SCOPEDENUMS OFF}

  TExtractExtras = set of TExtractExtra;

  /// <summary>Fügt die Deklarationen aktiver $I-Dateien in den Eintrag einer Unit ein (#500).</summary>
  TIncludeMerger = class
  private
    FTree: TSyntaxTree;
    FSource: TPascalSource;
    FStack: TArray<string>;
    FSymbols: TList<TIndexSymbol>;
    FIncludes: TArray<string>;
    FImplementationOffset: Integer;
    procedure AddInclude(const AFile: string);
    /// <summary>Wert einer Konstanten (V = {$I commit.inc};, #849): Inhalt in die Signatur, keine Deklarationen.
    /// </summary>
    procedure ReplaceValue(const AToken: TPascalToken; const AText: string);
    procedure AddSymbols(const AIncluded: TUnitIndex; const AFile, AHost: string; AShift: Integer;
      AInInterface: Boolean);
    procedure AddFile(const AToken: TPascalToken; const ASection, AFile, AText: string);
    procedure TakeDirective(const AToken, APrevious: TPascalToken; const ASection: string);
  public
    constructor Create(ATree: TSyntaxTree; const ASource: TPascalSource; const AStack: TArray<string>);
    destructor Destroy; override;
    procedure Merge(var AUnit: TUnitIndex);
    class function ExtractLevel(const AText: string; const ASource: TPascalSource; const AStack: TArray<string>;
      AExtras: TExtractExtras): TUnitIndex; static;
  end;

{ TIncludeMerger }

constructor TIncludeMerger.Create(ATree: TSyntaxTree; const ASource: TPascalSource; const AStack: TArray<string>);
var
  mToken: TPascalToken;
begin
  inherited Create;
  FTree := ATree;
  FSource := ASource;
  FStack := AStack;
  FSymbols := TList<TIndexSymbol>.Create;
  FImplementationOffset := MaxInt;
  for mToken in ATree.Tokens do
  begin
    if mToken.IsKeyword('implementation') then
    begin
      FImplementationOffset := mToken.Offset;
      Break;
    end;
  end;
end;

destructor TIncludeMerger.Destroy;
begin
  FSymbols.Free;
  inherited;
end;

procedure TIncludeMerger.AddInclude(const AFile: string);
begin
  if IndexText(AFile, FIncludes) < 0 then
  begin
    FIncludes := FIncludes + [AFile];
  end;
end;

procedure TIncludeMerger.ReplaceValue(const AToken: TPascalToken; const AText: string);
var
  mPosition: Integer;
  mSymbol: TIndexSymbol;
begin
  for mPosition := 0 to FSymbols.Count - 1 do
  begin
    mSymbol := FSymbols[mPosition];
    if (mSymbol.Kind = TIndexSymbolKind.Constant) and (mSymbol.FileName = '') and
      TIndexConditions.InRange(AToken.StartPos, mSymbol.Range) then
    begin
      mSymbol.Signature := TIndexTokenReader.Shortened(StringReplace(mSymbol.Signature, AToken.Text,
        OneLine(AText), []), TIndexSymbol.cMaxSignature);
      FSymbols[mPosition] := mSymbol;
    end;
  end;
end;

procedure TIncludeMerger.AddSymbols(const AIncluded: TUnitIndex; const AFile, AHost: string; AShift: Integer;
  AInInterface: Boolean);
var
  mSymbol: TIndexSymbol;
  mName: string;
begin
  for mSymbol in AIncluded.Symbols do
  begin
    // Der Hilfstyp selbst gehört nicht in den Index.
    if (AHost = '') or not SameText(mSymbol.Container, '') or not SameText(mSymbol.Name, cIncludeHost) then
    begin
      FSymbols.Add(Relocated(mSymbol, AFile, AHost, AShift, AInInterface));
    end;
  end;
  for mName in AIncluded.Includes do
  begin
    AddInclude(mName);
  end;
end;

procedure TIncludeMerger.AddFile(const AToken: TPascalToken; const ASection, AFile, AText: string);
var
  mBody: TSyntaxNode;
  mText, mHost: string;
  mShift: Integer;
  mSource: TPascalSource;
begin
  mText := AText;
  mHost := '';
  mShift := 0;
  mBody := BodyAt(FTree.Root, AToken.Offset);
  if mBody <> nil then
  begin
    // Mitten im Klassenrumpf (#849): die .inc in einen Hilfstyp derselben Art einbetten; ihre
    // Mitglieder gehören danach zum umgebenden Typ.
    mHost := mBody.EnclosingTypeName;
    mText := HostHead(mBody, AToken.Offset) + AText + #10 + 'end;';
    mShift := 2;
  end
  else if (ASection <> '') and not MatchText(FirstWord(AText), ['type', 'const', 'var', 'resourcestring',
    'threadvar', 'procedure', 'function', 'constructor', 'destructor', 'class', 'operator', 'uses', 'begin',
    'exports']) then
  begin
    mText := ASection + #10 + AText;
    mShift := 1;
  end;
  mSource := FSource;
  mSource.FileName := AFile;
  AddSymbols(ExtractLevel(mText, mSource, FStack + [AFile], []), AFile, mHost, mShift,
    (FTree.Root.Kind = TSyntaxKind.UnitFile) and (AToken.Offset < FImplementationOffset));
end;

procedure TIncludeMerger.TakeDirective(const AToken, APrevious: TPascalToken; const ASection: string);
var
  mName, mFile, mText: string;
begin
  if not TPascalPreprocessor.IncludeFileOf(AToken.Text, mName) then
  begin
    Exit;
  end;
  // Nicht gefunden oder Zyklus: überspringen, die Diagnose kommt aus dem Präprozessor.
  if not FSource.ResolveInclude(mName, FSource.FileName, mFile, mText) or (IndexText(mFile, FStack) >= 0) then
  begin
    Exit;
  end;
  AddInclude(mFile);
  if TPascalParser.IncludeAsValue(APrevious) then
  begin
    ReplaceValue(AToken, mText);
  end
  else
  begin
    AddFile(AToken, ASection, mFile, mText);
  end;
end;

procedure TIncludeMerger.Merge(var AUnit: TUnitIndex);
var
  mToken, mPrevious: TPascalToken;
  mSection: string;
begin
  FSymbols.AddRange(AUnit.Symbols);
  FIncludes := AUnit.Includes;
  mSection := '';
  mPrevious := Default(TPascalToken);
  mPrevious.Kind := TPascalTokenKind.Unknown;
  for mToken in FTree.Tokens do
  begin
    mSection := SectionAfter(mToken, mSection);
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      TakeDirective(mToken, mPrevious, mSection);
    end
    else if mToken.Kind <> TPascalTokenKind.Comment then
    begin
      mPrevious := mToken;
    end;
  end;
  AUnit.Symbols := FSymbols.ToArray;
  AUnit.Includes := FIncludes;
end;

/// <summary>Gibt es in der Hauptdatei einen Zweig, der unter den Symbolen nicht gilt?</summary>
function HasInactiveBranch(const AConditionals: TArray<TConditionalRange>): Boolean;
var
  mConditional: TConditionalRange;
begin
  Result := False;
  for mConditional in AConditionals do
  begin
    if (mConditional.FileIndex = 0) and not mConditional.Active then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Zeile (ab 1) des ersten Parserfehlers; 0 ohne. Meldungen der Prüfungen am fertigen Baum zählen nicht:
/// Dort ist der Baum vollständig.</summary>
function FirstParseErrorLine(ATree: TSyntaxTree): Integer;
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := 0;
  for mDiagnostic in ATree.Diagnostics do
  begin
    if not mDiagnostic.TreeIntact then
    begin
      Exit(mDiagnostic.StartPos.Line + 1);
    end;
  end;
end;

class function TIncludeMerger.ExtractLevel(const AText: string; const ASource: TPascalSource;
  const AStack: TArray<string>; AExtras: TExtractExtras): TUnitIndex;
var
  mTree: TSyntaxTree;
  mIncludes: TArray<string>;
  mConditionals: TArray<TConditionalRange>;
  mMerger: TIncludeMerger;
begin
  mTree := TSyntaxTreeCache.Parse(TIndexConditions.BlankInactive(AText, ASource, mIncludes, mConditionals));
  try
    Result := TIndexExtractor.Extract(mTree, ASource.FileName);
    Result.Includes := mIncludes;
    TIndexConditions.AnnotateConditions(Result, AText, mConditionals);
    Result.ParseErrorLine := FirstParseErrorLine(mTree);
    if HasInactiveBranch(mConditionals) then
    begin
      Result.InactiveUses := TIndexInactiveUses.Collect(AText, Result.InterfaceUses + Result.ImplementationUses);
    end;
    if TExtractExtra.Usages in AExtras then
    begin
      Result.Usages := CollectUsages(mTree, Result.Symbols);
      Result.UsagesIndexed := True;
    end;
    if TExtractExtra.Patterns in AExtras then
    begin
      Result.Patterns := TIndexFollowPatterns.Collect(mTree);
      Result.LocalRoutines := TIndexLocalRoutines.Collect(mTree);
    end;
    if Assigned(ASource.ResolveInclude) and (Length(AStack) <= cMaxIncludeDepth) then
    begin
      mMerger := TIncludeMerger.Create(mTree, ASource, AStack);
      try
        mMerger.Merge(Result);
      finally
        mMerger.Free;
      end;
    end;
  finally
    mTree.Free;
  end;
end;

class function TIndexExtractor.ExtractText(const AText, AFileName: string;
  const ADefines: TArray<string>; const AResolver: TIncludeResolver; AUsages, APatterns: Boolean): TUnitIndex;
begin
  Result := ExtractText(AText, TPascalSource.Create(AFileName, ADefines, AResolver), AUsages, APatterns);
end;

class function TIndexExtractor.ExtractText(const AText: string; const ASource: TPascalSource;
  AUsages, APatterns: Boolean): TUnitIndex;
var
  mExtras: TExtractExtras;
begin
  mExtras := [];
  if AUsages then
  begin
    Include(mExtras, TExtractExtra.Usages);
  end;
  if APatterns then
  begin
    Include(mExtras, TExtractExtra.Patterns);
  end;
  Result := TIncludeMerger.ExtractLevel(AText, ASource, [ASource.FileName], mExtras);
end;

class function TIndexExtractor.BlankInactive(const AText: string; const ADefines: TArray<string>): string;
var
  mIncludes: TArray<string>;
  mConditionals: TArray<TConditionalRange>;
begin
  Result := TIndexConditions.BlankInactive(AText, TPascalSource.Create('', ADefines, nil), mIncludes,
    mConditionals);
end;

class function TIndexExtractor.HasNamePrefix(const AName, APrefix: string): Boolean;
begin
  Result := TIndexTypeText.HasNamePrefix(AName, APrefix);
end;

class function TIndexExtractor.NamingOf(ARoot: TSyntaxNode): TNamingCounts;
begin
  Result := TIndexTypeText.NamingOf(ARoot);
end;

end.
