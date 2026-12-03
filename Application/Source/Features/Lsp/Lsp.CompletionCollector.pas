unit Lsp.CompletionCollector;

// Sammler der allgemeinen Vervollständigung: vorher 13
// verschachtelte Routinen in TCompletionLists.Collect mit 18 geteilten Variablen. Jeder Eintrag entsteht aus
// Name, Detail, Art, Strafpunkten und dem aufgelösten Symbol; Quelle und Merkmale kommen aus dem Symbol,
// nicht aus geteiltem Zustand. Bewertet wird nach Treffer (unscharf oder Anfang), Strafpunkten für die
// Gruppen (eingebunden, Schlüsselwörter, Projekt-Import, Bibliotheks-Import, nicht verfügbar), dann nach
// Reihenfolge der Gültigkeitsbereiche; passende Einträge zum erwarteten Typ (#417) kommen zuerst.
// Gestaffelt (#616) gibt SendStage den bisherigen Stand an den Aufrufer weiter.
//
// Root-Unit statt Internals: Der Sammler braucht TCompletionItem aus Atlas.Common.Completion.Request,
// und Internals dürfen das eigene Root nicht importieren (docs/Architektur.md, Importregeln).

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract;

const
  /// <summary>Abzüge vom Trefferwert, die die Gruppenreihenfolge festlegen: eingebunden vor
  /// Schlüsselwörtern vor Projekt-Import vor Bibliotheks-Import vor nicht verfügbaren Einträgen.</summary>
  cPenaltyKeyword = 50;
  cPenaltyProjectImport = 100;
  cPenaltyLibraryImport = 200;
  cPenaltyUnavailable = 500;
  /// <summary>Typen im Index (#31: Filter nach "class(", ":", "is", "as").</summary>
  cIndexTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
  /// <summary>Höchstzahl der Einträge einer Antwort (TLspCompletion.cMaxItems).</summary>
  cCompletionMaxItems = 1000;
  /// <summary>Höchstzahl der Vorschläge aus nicht eingebundenen Units (TLspCompletion.cMaxImportItems).</summary>
  cCompletionMaxImportItems = 200;
  /// <summary>So viele Zeichen muss der Name haben, bevor nicht eingebundene Units mitsuchen.</summary>
  cCompletionMinImportPrefix = 2;

type
  /// <summary>Vorfilter für Kandidaten und Symbole aus anderen Units (#465: nur Attributklassen).</summary>
  TCompletionAdmitFunc = reference to function(const ASymbol: TResolvedSymbol): Boolean;

  TScoredItem = record
    Item: TCompletionItem;
    Score: Integer;
    Order: Integer;
  end;

  TScoredItemComparer = class(TInterfacedObject, IComparer<TScoredItem>)
  public
    function Compare(const Left, Right: TScoredItem): Integer;
  end;

  TCompletionCollector = class
  private
    // Nicht besessen.
    FRequest: TCompletionRequest;
    FContext: TCompletionContext;
    FExpected: string;
    FOwnUnit: string;
    FOnPartial: TCompletionPartialProc;
    FList: TList<TScoredItem>;
    // Gestaffelt (#616): schon gesendete Einträge und ihre Namen.
    FSentNames: TDictionary<string, Boolean>;
    FSent: Integer;
    FDescends: TDictionary<string, Boolean>;
    FTruncated: Boolean;
    FImportsCapped: Boolean;
    FAnyFits: Boolean;
    // Typkonvertierung (#490): Grundtyp nach Aliasen und Aufzählungstypen je Typname.
    FBaseTypes: TDictionary<string, string>;
    FUsed: TArray<string>;
    FUsedReady: Boolean;
    FAdmit: TCompletionAdmitFunc;
    // Typ-Einträge (#3233): erwarteter Klassen- bzw. Interfacetyp (0 offen, 1 keiner, 2 FTarget), Metaklasse,
    // Passung je Typ, Zahl der Prüfungen, Wertposition (0 offen, 1 nein, 2 ja), Indexsymbol des Imports.
    FTargetState: Integer;
    FTarget: TResolvedSymbol;
    FTargetMeta: Boolean;
    // Erwartet wird ein Klassen- oder Interfacetyp (auch TObject und IInterface) bzw. genau TObject.
    FTargetReference: Boolean;
    FTargetObject: Boolean;
    // Framework des Projekts für die Vorschläge aus anderen Units (#3503); erst beim ersten Bedarf ermittelt.
    FFramework: TUnitFramework;
    FFrameworkKnown: Boolean;
    FTypeFits: TDictionary<string, Boolean>;
    FTypeChecks: Integer;
    FAbstractChecks: Integer;
    FValueState: Integer;
    FImportType: TResolvedSymbol;
    FAncestry: TAncestry;
    // Nachfahren bzw. Implementierer des erwarteten Typs aus dem Index (Handtest 2.3.1): "UNIT|NAME" und
    // "NAME", einmal je Liste ermittelt; nil = noch offen.
    FDescendantKeys: TDictionary<string, Boolean>;
    // Ziel der Zuweisung schon belegt (0 offen, 1 nein, 2 ja).
    FAssignedState: Integer;
    // Deklaration links vom ":=" (0 offen, 1 keine, 2 FAssignTarget).
    FAssignTargetState: Integer;
    FAssignTarget: TResolvedSymbol;
    FOwnRoutineState: Integer;
    FOwnRoutine: string;
    /// <summary>Passt die Unit AUnitName zum Framework des Projekts (keine FMX-Units im VCL-Projekt)?</summary>
    function UnitFits(const AUnitName: string): Boolean;
    /// <summary>Bei erwartetem TObject ein Mitglied von TObject selbst (ClassType, NewInstance): passt nur
    /// zufällig (#3503).</summary>
    function IsObjectMember(const ASymbol: TResolvedSymbol): Boolean;
    function IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>ASymbol ist die Funktion, deren Ergebnis gerade zugewiesen wird ("Result :=" bzw. "Name :=" in
    /// ihrem Rumpf): ein Aufruf ohne Argumente wäre Rekursion, kein passender Wert (#3435).</summary>
    function IsOwnFunction(const ASymbol: TResolvedSymbol): Boolean;
    function DescendantKeys: TDictionary<string, Boolean>;
    function TargetAlreadyAssigned: Boolean;
    function MemberFits(const AMember: TResolvedSymbol): Boolean;
    /// <summary>Einziger Klassen- oder Interfacetyp AName im Index (oberste Ebene); leer, wenn keiner oder mehrere.
    /// </summary>
    function UniqueIndexType(const AName: string): TResolvedSymbol;
    function ExpectedTarget(out ATarget: TResolvedSymbol): Boolean;
    function TypeEntryFits(const AType: TResolvedSymbol): Boolean;
    function AtValuePosition: Boolean;
    function IsAbstractType(const AType: TResolvedSymbol): Boolean;
    procedure MarkTypeEntry(const AType: TResolvedSymbol; var AItem: TCompletionItem);
    function TakeStage(AStaged: Boolean): TArray<TCompletionItem>;
  public
    /// <summary>ARequest liefert Baum, Resolver, Index, Datei und Matching; AExpected ist der erwartete Typ
    /// (#417), '' ohne. AOnPartial bekommt die Teilergebnisse von SendStage; nil = alles in Finish.</summary>
    constructor Create(ARequest: TCompletionRequest; const AContext: TCompletionContext; const AExpected: string;
      const AOnPartial: TCompletionPartialProc);
    destructor Destroy; override;
    /// <summary>Ein Eintrag AName; Quelle (FileName, SelectionRange) und Merkmale aus ASymbol, dessen Name ''
    /// „kein Symbol“ bedeutet (Schlüsselwörter, Units). False, wenn AName nicht zum Getippten passt.</summary>
    function Add(const AName, ADetail: string; AKind: Integer; const ASymbol: TResolvedSymbol): Boolean; overload;
    /// <summary>Wie oben, APenalty vom Trefferwert abgezogen.</summary>
    function Add(const AName, ADetail: string; AKind, APenalty: Integer;
      const ASymbol: TResolvedSymbol): Boolean; overload;
    /// <summary>Wie oben, mit weiteren Änderungen beim Annehmen (uses-Eintrag).</summary>
    function Add(const AName, ADetail: string; AKind, APenalty: Integer; const ASymbol: TResolvedSymbol;
      const AEdits: TArray<TTextEdit>): Boolean; overload;
    /// <summary>Fertiger Eintrag mit eigener Punktzahl (uses-Abschnitt, #469); kein Abgleich mit dem Getippten.
    /// </summary>
    procedure AddItem(const AItem: TCompletionItem; AScore: Integer);
    /// <summary>Letzten Eintrag als nicht verfügbar markieren (#476).</summary>
    procedure MarkLastUnavailable;
    /// <summary>Kandidaten des Resolvers; an Typpositionen (#31) nur Typen.</summary>
    procedure AddCandidates(const ACandidates: TArray<TResolvedSymbol>);
    /// <summary>Enthält den erwarteten Typ (#3233): je Objekt aus ACandidates, dessen Name zum Getippten passt,
    /// die nicht privaten Felder und Eigenschaften (eine Stufe), die zum erwarteten Typ passen, als
    /// "Objekt.Mitglied" mit ContainsVia.</summary>
    procedure AddContained(const ACandidates: TArray<TResolvedSymbol>);
    /// <summary>Mitglieder aus nicht geltenden Zweigen der Typen, deren Mitglieder AMembers schon zeigt (#476):
    /// abgeschwächt am Ende, wie die übrigen nicht verfügbaren Einträge.</summary>
    procedure AddUnavailableMembers(const AMembers: TArray<TResolvedSymbol>);
    /// <summary>Deklarationen der eigenen und eingebundener Units, die nur unter anderen Bedingungen existieren
    /// (#476): ans Ende, mit Bedingung und als nicht verfügbar markiert.</summary>
    procedure AddUnavailable;
    /// <summary>Symbole aus nicht eingebundenen Units (#180) mit uses-Eintrag; Projekt-Units vor Bibliotheken.
    /// </summary>
    procedure AddFromOtherUnits; overload;
    /// <summary>Nur die Symbole namens ANames aus nicht eingebundenen Units (#465: bekannte Attributklassen schon
    /// nach "[" ohne Eingabe); der Name muss zum getippten Anfang passen.</summary>
    procedure AddFromOtherUnits(const ANames: TArray<string>); overload;
    /// <summary>Nachfahren bzw. Implementierer des erwarteten Klassen- oder Interfacetyps aus nicht eingebundenen
    /// Units mit uses-Eintrag, auch ohne getippten Namen (Handtest 2.3.1: "L := " bot TStringList nicht an).
    /// </summary>
    procedure AddDescendantImports;
    /// <summary>Typen aus den Packages der IDE (TCompletionRequest.IdeTypes), die weder die Liste noch der Index
    /// bringt: aus eingebundenen Units ohne Quelltext direkt, sonst mit uses-Eintrag wie Bibliotheks-Importe.
    /// Ohne Vorfilter (SetAdmit), denn die Art des Typs ist unbekannt.</summary>
    procedure AddIdeTypes;
    /// <summary>Gleichnamige Bezeichner aus anderen Units (#475): je Eintrag aus einer eingebundenen Unit, dessen
    /// Name weitere Units deklarieren, diese Varianten direkt dahinter; der Eintrag selbst trägt „aktiv“.
    /// Nach den Units aus uses aufrufen, vor dem Senden ihrer Stufe.</summary>
    procedure AddSameNameVariants;
    /// <summary>Mitglieder von Helpern für ATypes (Typ und Vorfahren, nächster zuerst) aus nicht eingebundenen
    /// Units (#456) mit uses-Eintrag, hinter den übrigen Mitgliedern.</summary>
    procedure AddHelpersFromOtherUnits(const ATypes: TArray<TResolvedSymbol>);
    /// <summary>Schlüsselwörter (#31) mit PenaltyKeyword.</summary>
    procedure AddKeywords(const AWords: TArray<string>);
    /// <summary>Namen des eigenen Bereichs, die gleichnamige Deklarationen aus uses verdecken (#488): vor dem
    /// Senden der ersten Stufe vermerken, die zweite bringt diese Namen nicht mehr.</summary>
    procedure MarkUsedShadows;
    /// <summary>Vorfilter des Resolvers nach dem Getippten an (#616) bzw. aus.</summary>
    procedure SetNameFilter(AOn: Boolean);
    /// <summary>Nur Kandidaten (AddCandidates) und Symbole anderer Units (AddFromOtherUnits), für die AAdmit
    /// True liefert; nil = alle. Vor dem Kürzen auf die Höchstzahl, damit passende nicht wegfallen.</summary>
    procedure SetAdmit(const AAdmit: TCompletionAdmitFunc);
    /// <summary>Teilergebnis senden (#616); ohne AOnPartial bleibt alles für Finish liegen.</summary>
    procedure SendStage;
    /// <summary>Rest der Liste, sortiert und gekürzt. AIncomplete nur, wenn beim Weitertippen etwas dazukommen
    /// kann (#616): gekürzt, Importe gekappt oder noch nicht gesucht (zu kurzer Name).</summary>
    function Finish(out AIncomplete: Boolean): TArray<TCompletionItem>;
  end;

/// <summary>Eintrag aus dem nächsten Gültigkeitsbereich: lokal, Parameter, eigenes Mitglied (nicht geerbt)
/// oder eigene Unit; solche Einträge fallen beim Kürzen auf MaxItems nie heraus.</summary>
function IsNearItem(const AItem: TCompletionItem): Boolean;
/// <summary>Vorfilter des Resolvers (#616): nur Namen, die zu APrefix passen. GetEnumerator bleibt, weil die
/// Postfix-Vorlagen daran erkennen, ob der Typ aufzählbar ist; Add verwirft ihn ohne Treffer wieder.</summary>
function PrefixFilter(const APrefix: string; AMatching: TCompletionMatching): TCandidateNameFilter;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.ExpectedTypes,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Completion.FuzzyMatch,
  Lsp.CompletionSameNames,
  Atlas.Common.Pascal.TypeConversions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TypeTexts,
  Atlas.Common.Completion.SymbolKinds;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompletionCollectorText = (AddToUses);

const
  cTexts: array[TCompletionCollectorText] of TAtlasText = (
    (De: ' (uses ergänzen)'; En: ' (add to uses)'));
  /// <summary>Höchstzahl der Passungsprüfungen für Typ-Einträge je Liste (wie TypeGuards.cMaxDescentChecks).
  /// </summary>
  cMaxTypeFitChecks = 400;
  /// <summary>Höchstzahl der teuren Abstrakt-Prüfungen (Symbolsuche und offene abstrakte Methoden der
  /// Vorfahrenkette) je Liste; darüber gilt ein Typ ohne "class abstract" als konkret.</summary>
  cMaxAbstractChecks = 50;
  /// <summary>Höchstzahl der Nachfahren aus dem Index je Liste; darüber prüft TypeAssignable die übrigen Typen
  /// einzeln (bis cMaxTypeFitChecks). Bei TPersistent wären es sonst Zehntausende (#3504).</summary>
  cMaxDescendantKeys = 4000;

function IsNearItem(const AItem: TCompletionItem): Boolean;
begin
  Result := (AItem.Scope in [1, 2, 4]) or ((AItem.Scope = 3) and (AItem.Depth = 0));
end;

{ TScoredItemComparer }

function TScoredItemComparer.Compare(const Left, Right: TScoredItem): Integer;
begin
  // Höhere Punktzahl zuerst, sonst Reihenfolge der Gültigkeitsbereiche.
  if Left.Score <> Right.Score then
  begin
    Result := Right.Score - Left.Score;
  end
  else
  begin
    Result := Left.Order - Right.Order;
  end;
end;

function PrefixFilter(const APrefix: string; AMatching: TCompletionMatching): TCandidateNameFilter;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := (MatchScore(AName, APrefix, AMatching) <> TFuzzyMatch.cNoMatch) or SameText(AName, 'GetEnumerator');
    end;
end;

{ TCompletionCollector }

constructor TCompletionCollector.Create(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  const AExpected: string; const AOnPartial: TCompletionPartialProc);
begin
  inherited Create;
  FRequest := ARequest;
  FContext := AContext;
  FExpected := AExpected;
  FOnPartial := AOnPartial;
  // Name der eigenen Unit für die Bereichsstufe (#488).
  FOwnUnit := '';
  if ARequest.Tree <> nil then
  begin
    FOwnUnit := TPascalUses.OwnName(ARequest.Tree.Tokens);
  end;
  FDescends := TDictionary<string, Boolean>.Create;
  FTypeFits := TDictionary<string, Boolean>.Create;
  FBaseTypes := TDictionary<string, string>.Create;
  FSentNames := TDictionary<string, Boolean>.Create;
  FList := TList<TScoredItem>.Create(TScoredItemComparer.Create);
end;

destructor TCompletionCollector.Destroy;
begin
  FList.Free;
  FSentNames.Free;
  FBaseTypes.Free;
  FDescends.Free;
  FTypeFits.Free;
  FDescendantKeys.Free;
  FAncestry.Free;
  inherited;
end;

function TCompletionCollector.MemberFits(const AMember: TResolvedSymbol): Boolean;
var
  mTypeText: string;
  mCheckDescent: Boolean;
begin
  // Typ des Werts: Variablen, Felder, Eigenschaften, Funktionsergebnis; Aufzählungswerte über ihren Typ.
  if AMember.SymbolKind = TIndexSymbolKind.EnumMember then
  begin
    mTypeText := AMember.Container;
  end
  else if AMember.IsType then
  begin
    Exit(TypeEntryFits(AMember));
  end
  else
  begin
    mTypeText := AMember.TypeName;
  end;
  Result := TypeFits(mTypeText, FExpected, mCheckDescent);
  if Result or not mCheckDescent then
  begin
    Exit;
  end;
  // Klassen: Nachfahr des erwarteten Typs; je Typname einmal auflösen.
  if not FDescends.TryGetValue(LowerCase(mTypeText), Result) then
  begin
    Result := FRequest.Resolver.Queries.TypeDescendsFrom(FRequest.Tree, FRequest.FileName, FContext.Offset, mTypeText,
      FExpected);
    FDescends.Add(LowerCase(mTypeText), Result);
  end;
end;

function TCompletionCollector.UniqueIndexType(const AName: string): TResolvedSymbol;
var
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
  mFound: Boolean;
begin
  Result := TResolvedSymbol.Empty;
  if (FRequest.Index = nil) or (Pos('.', AName) > 0) then
  begin
    Exit;
  end;
  mFound := False;
  for mLocation in FRequest.Index.FindSymbols(AName) do
  begin
    if not (mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) or
      (mLocation.Symbol.Container <> '') or not SameText(mLocation.Symbol.Name, AName) then
    begin
      Continue;
    end;
    // Mehrdeutig (gleicher Name in mehreren Units): keine Passung statt einer geratenen. Dieselbe Unit zweimal
    // (Quelltext und Ersatz-Unit der IDE, #3503) ist nicht mehrdeutig.
    if mFound then
    begin
      if not SameText(Result.UnitName, mLocation.UnitName) then
      begin
        Exit(TResolvedSymbol.Empty);
      end;
      Continue;
    end;
    if FRequest.Index.FindUnit(mLocation.UnitName, mUnit) then
    begin
      Result := TResolvedSymbol.FromIndex(mUnit, mLocation.Symbol);
      mFound := True;
    end;
  end;
end;

function TCompletionCollector.ExpectedTarget(out ATarget: TResolvedSymbol): Boolean;
var
  mName: string;
  mSymbol, mRef: TResolvedSymbol;
begin
  if FTargetState = 0 then
  begin
    FTargetState := 1;
    // Generische Erwartung (TList<string>): Typargumente vergleicht die Passung nicht, und der Name ohne sie
    // träfe einen gleichnamigen nicht generischen Typ (System.Classes.TList); daher keine Typ-Passung.
    // FExpected kommt ohne die Typargumente der Variablen (G: TList<string> → TList); FullAt bringt sie mit.
    mName := FExpected;
    if (FRequest.Tree <> nil) and (mName <> '') and (Pos('<', mName) = 0) and (Pos('<',
      TExpectedTypes.FullAt(FRequest.Resolver, FRequest.Tree, FRequest.FileName, FRequest.Position)) = 0) then
    begin
      mSymbol := FRequest.Resolver.ResolveChain(FRequest.Tree, FRequest.FileName, mName.Split(['.']),
        FContext.Offset);
      // Unit des erwarteten Typs nicht in uses (mList: TStrings ohne System.Classes): Typ über den Index (#3435).
      if not mSymbol.Found then
      begin
        mSymbol := UniqueIndexType(mName);
      end;
      if mSymbol.Found and (mSymbol.SymbolKind = TIndexSymbolKind.ClassType) and
        FRequest.Resolver.Queries.ClassRefTarget(mSymbol, mRef) then
      begin
        FTargetMeta := True;
        mSymbol := mRef;
      end;
      FTargetReference := mSymbol.Found and (mSymbol.SymbolKind in [TIndexSymbolKind.ClassType,
        TIndexSymbolKind.InterfaceType]);
      FTargetObject := FTargetReference and not FTargetMeta and SameText(mSymbol.Name, 'TObject');
      // Bei TObject bzw. IInterface passte jeder Typ: keine Passung.
      if mSymbol.Found and (mSymbol.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) and
        not MatchText(mSymbol.Name, ['TObject', 'IInterface', 'IUnknown']) then
      begin
        FTarget := mSymbol;
        FTargetState := 2;
      end;
    end;
  end;
  ATarget := FTarget;
  Result := FTargetState = 2;
end;

/// <summary>Wirkung des Namens an AIndex auf die Belegung: 2 belegt ("X := Wert"), 1 frei ("X := nil",
/// "X.Free", "X.DisposeOf", "FreeAndNil(X)"), 0 keine. Mitglieder anderer Objekte (vor dem Namen ein Punkt) zählen
/// nicht.</summary>
function AssignmentEffect(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mPrevious, mNext, mAfter: Integer;
begin
  Result := 0;
  mPrevious := PreviousCode(ATokens, AIndex);
  if (mPrevious >= 0) and ATokens[mPrevious].IsSymbol('.') then
  begin
    Exit;
  end;
  if (mPrevious >= 0) and ATokens[mPrevious].IsSymbol('(') then
  begin
    mPrevious := PreviousCode(ATokens, mPrevious);
    if (mPrevious >= 0) and SameText(ATokens[mPrevious].Text, 'FreeAndNil') then
    begin
      Exit(1);
    end;
  end;
  mNext := NextCodeAfter(ATokens, AIndex);
  if mNext >= Length(ATokens) then
  begin
    Exit;
  end;
  mAfter := NextCodeAfter(ATokens, mNext);
  if mAfter >= Length(ATokens) then
  begin
    Exit;
  end;
  if ATokens[mNext].IsSymbol(':=') then
  begin
    Result := 2;
    if ATokens[mAfter].IsKeyword('nil') then
    begin
      Result := 1;
    end;
  end
  else if ATokens[mNext].IsSymbol('.') and MatchText(ATokens[mAfter].Text, ['Free', 'DisposeOf']) then
  begin
    Result := 1;
  end;
end;

/// <summary>"Ziel := Anf|" an APosition: Index des einfachen Namens links vom ":=" (keine Kette); -1 ohne.
/// </summary>
function AssignedNameIndex(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
var
  mAssign: Integer;
begin
  Result := -1;
  mAssign := PreviousCode(ATokens, TokenBeforePosition(ATokens, APosition) + 1);
  if (mAssign >= 0) and (ATokens[mAssign].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    (TTextPosition.Compare(APosition, ATokens[mAssign].EndPos) <= 0) then
  begin
    mAssign := PreviousCode(ATokens, mAssign);
  end;
  if (mAssign < 0) or not ATokens[mAssign].IsSymbol(':=') then
  begin
    Exit;
  end;
  mAssign := PreviousCode(ATokens, mAssign);
  if (mAssign >= 0) and (ATokens[mAssign].Kind = TPascalTokenKind.Identifier) and
    (AssignmentEffect(ATokens, mAssign) = 2) then
  begin
    Result := mAssign;
  end;
end;

/// <summary>Letzte Wirkung (AssignmentEffect) des Namens AName in [AFrom, ATo); 0 ohne.</summary>
function LastEffect(const ATokens: TArray<TPascalToken>; AFrom, ATo: Integer; const AName: string): Integer;
var
  mIndex, mEffect: Integer;
begin
  Result := 0;
  for mIndex := AFrom to ATo - 1 do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(ATokens[mIndex].Text, AName) then
    begin
      mEffect := AssignmentEffect(ATokens, mIndex);
      if mEffect > 0 then
      begin
        Result := mEffect;
      end;
    end;
  end;
end;

/// <summary>Beginn der Suche für das Ziel an AName: Kopf der Funktion bei Result, Deklaration einer lokalen
/// Variablen der Datei (keine Parameter, Felder, Eigenschaften); -1 sonst.</summary>
function AssignedSearchStart(const ARequest: TCompletionRequest; const ATokens: TArray<TPascalToken>;
  AName: Integer): Integer;
var
  mTarget: TResolvedSymbol;
begin
  Result := -1;
  if SameText(ATokens[AName].Text, 'Result') then
  begin
    Result := AName;
    while (Result >= 0) and not ATokens[Result].IsKeyword('function') do
    begin
      Dec(Result);
    end;
    Exit;
  end;
  mTarget := ARequest.Resolver.ResolveChain(ARequest.Tree, ARequest.FileName, [ATokens[AName].Text],
    ATokens[AName].Offset);
  if mTarget.Found and (mTarget.Kind = TResolvedKind.Local) and not mTarget.IsParameter and
    SameText(mTarget.FileName, ARequest.FileName) then
  begin
    Result := TokenBeforePosition(ATokens, mTarget.SelectionRange.StartPos) + 1;
  end;
end;

/// <summary>Kette links vom ":=" vor APosition ("Self.FList := |" → Self, FList); nil ohne Zuweisung. AOffset ist
/// der Anfang der Kette.</summary>
function AssignTargetChain(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
  out AOffset: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  AOffset := 0;
  mIndex := PreviousCode(ATokens, TokenBeforePosition(ATokens, APosition) + 1);
  if (mIndex >= 0) and (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    (TTextPosition.Compare(APosition, ATokens[mIndex].EndPos) <= 0) then
  begin
    mIndex := PreviousCode(ATokens, mIndex);
  end;
  if (mIndex < 0) or not ATokens[mIndex].IsSymbol(':=') then
  begin
    Exit;
  end;
  mIndex := PreviousCode(ATokens, mIndex);
  while (mIndex >= 0) and (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) do
  begin
    Result := [ATokens[mIndex].Text] + Result;
    AOffset := ATokens[mIndex].Offset;
    mIndex := PreviousCode(ATokens, mIndex);
    if (mIndex < 0) or not ATokens[mIndex].IsSymbol('.') then
    begin
      Break;
    end;
    mIndex := PreviousCode(ATokens, mIndex);
  end;
end;

function TCompletionCollector.IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
var
  mChain: TArray<string>;
  mOffset: Integer;
  mType: TResolvedSymbol;
begin
  if FAssignTargetState = 0 then
  begin
    FAssignTargetState := 1;
    // Nur bei Klassen, Interfaces und Metaklassen ist die Selbstzuweisung sinnlos; "Count := Count + 1" und
    // "S := S + 'x'" behalten das Ziel unter „Passt zu“.
    // ExpectedTarget füllt FTargetReference; auch TObject zählt (#3503).
    if (FRequest.Tree <> nil) and (ExpectedTarget(mType) or FTargetReference) then
    begin
      mChain := AssignTargetChain(FRequest.Tree.Tokens, FRequest.Position, mOffset);
      if mChain <> nil then
      begin
        FAssignTarget := FRequest.Resolver.ResolveChain(FRequest.Tree, FRequest.FileName, mChain, mOffset);
        if FAssignTarget.Found and (FAssignTarget.FileName <> '') then
        begin
          FAssignTargetState := 2;
        end;
      end;
    end;
  end;
  // Gleiche Deklaration (Datei und Stelle), nicht nur gleicher Name: ein verdecktes globales mList bleibt passend.
  Result := (FAssignTargetState = 2) and SameText(ASymbol.FileName, FAssignTarget.FileName) and
    (TTextPosition.Compare(ASymbol.SelectionRange.StartPos, FAssignTarget.SelectionRange.StartPos) = 0);
end;

function TCompletionCollector.IsObjectMember(const ASymbol: TResolvedSymbol): Boolean;
var
  mType: TResolvedSymbol;
begin
  // Bei TObject liefert ExpectedTarget False und füllt FTargetObject.
  Result := not ExpectedTarget(mType) and FTargetObject and SameText(ASymbol.Container, 'TObject');
end;

function TCompletionCollector.UnitFits(const AUnitName: string): Boolean;
begin
  if not FFrameworkKnown then
  begin
    FFrameworkKnown := True;
    FFramework := TUnitFramework.Unknown;
    // completion.showFmxUnits an: alle Units, wie bei den gleichnamigen Varianten.
    if (FRequest.Tree <> nil) and not FRequest.Settings.ShowFmxUnits then
    begin
      FFramework := TUnitFrameworks.OfProject(TPascalUses.UsedUnits(FRequest.Tree.Tokens), FRequest.Index);
    end;
  end;
  Result := TUnitFrameworks.Fits(AUnitName, FFramework);
end;

function TCompletionCollector.IsOwnFunction(const ASymbol: TResolvedSymbol): Boolean;
var
  mChain: TArray<string>;
  mOffset: Integer;
  mSymbol: TIndexSymbol;
  mName: string;
begin
  if FOwnRoutineState = 0 then
  begin
    FOwnRoutineState := 1;
    if (FRequest.Tree <> nil) and (FRequest.Resolver <> nil) then
    begin
      mChain := AssignTargetChain(FRequest.Tree.Tokens, FRequest.Position, mOffset);
      // Innerste Funktion, in deren Rumpf die Stelle steht.
      mName := '';
      for mSymbol in FRequest.Resolver.ExtractedUnit(FRequest.Tree, FRequest.FileName).Symbols do
      begin
        if (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) and (mSymbol.TypeName <> '') and
          (mSymbol.Range.StartPos.Line < FRequest.Position.Line) and
          (mSymbol.Range.EndPos.Line >= FRequest.Position.Line) then
        begin
          mName := mSymbol.Name;
        end;
      end;
      mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
      if (mName <> '') and (Length(mChain) = 1) and (SameText(mChain[0], 'Result') or SameText(mChain[0], mName))
        then
      begin
        FOwnRoutine := mName;
        FOwnRoutineState := 2;
      end;
    end;
  end;
  Result := (FOwnRoutineState = 2) and (ASymbol.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine])
    and SameText(ASymbol.Name, FOwnRoutine) and SameText(ASymbol.FileName, FRequest.FileName);
end;

function TCompletionCollector.TargetAlreadyAssigned: Boolean;
var
  mTokens: TArray<TPascalToken>;
  mName, mStart: Integer;
begin
  if FAssignedState = 0 then
  begin
    FAssignedState := 1;
    if FRequest.Tree = nil then
    begin
      Exit(False);
    end;
    mTokens := FRequest.Tree.Tokens;
    mName := AssignedNameIndex(mTokens, FRequest.Position);
    mStart := -1;
    if mName >= 0 then
    begin
      mStart := AssignedSearchStart(FRequest, mTokens, mName);
    end;
    // Nur die aktuelle Routine: ab Deklaration bzw. Funktionskopf bis zur Zuweisung.
    if (mStart >= 0) and (LastEffect(mTokens, mStart, mName, mTokens[mName].Text) = 2) then
    begin
      FAssignedState := 2;
    end;
  end;
  Result := FAssignedState = 2;
end;

function TCompletionCollector.DescendantKeys: TDictionary<string, Boolean>;
var
  mTarget: TResolvedSymbol;
  mPending: TList<string>;
  mPosition: Integer;
  mLocation: TSymbolLocation;
  mName: string;
begin
  if FDescendantKeys = nil then
  begin
    FDescendantKeys := TDictionary<string, Boolean>.Create;
    if (FRequest.Index <> nil) and ExpectedTarget(mTarget) then
    begin
      // Transitiv über die direkten Nachfahren des Index; die Namensliste verhindert Schleifen.
      mPending := TList<string>.Create;
      try
        mPending.Add(UpperCase(mTarget.Name));
        FDescendantKeys.Add(UpperCase(mTarget.Name), True);
        mPosition := 0;
        // Höchstens cMaxDescendantKeys; darüber prüft TypeAssignable einzeln (#3504).
        while (mPosition < mPending.Count) and (FDescendantKeys.Count < cMaxDescendantKeys) do
        begin
          for mLocation in FRequest.Index.Descendants(mPending[mPosition]) do
          begin
            if not (mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) then
            begin
              Continue;
            end;
            mName := UpperCase(mLocation.Symbol.Name);
            FDescendantKeys.AddOrSetValue(UpperCase(mLocation.UnitName) + '|' + mName, True);
            if not FDescendantKeys.ContainsKey(mName) then
            begin
              FDescendantKeys.Add(mName, True);
              mPending.Add(mName);
            end;
          end;
          Inc(mPosition);
        end;
      finally
        mPending.Free;
      end;
    end;
  end;
  Result := FDescendantKeys;
end;

function TCompletionCollector.TypeEntryFits(const AType: TResolvedSymbol): Boolean;
var
  mTarget: TResolvedSymbol;
  mKey: string;
begin
  Result := False;
  if not (AType.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) or
    not ExpectedTarget(mTarget) then
  begin
    Exit;
  end;
  // Erwartete Metaklasse: nur Klassen.
  if FTargetMeta and (AType.SymbolKind <> TIndexSymbolKind.ClassType) then
  begin
    Exit;
  end;
  mKey := UpperCase(AType.UnitName + '|' + AType.QualifiedName);
  if FTypeFits.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  // Nachfahren aus dem Index ohne Obergrenze (Handtest 2.3.1: bei leerem Präfix verbrauchten andere Typen die
  // Prüfungen, bevor TStringList drankam); die Einzelprüfung bleibt für Typen, die der Index so nicht kennt.
  if DescendantKeys.ContainsKey(UpperCase(AType.UnitName + '|' + AType.Name)) then
  begin
    FTypeFits.Add(mKey, True);
    Exit(True);
  end;
  if FTypeChecks >= cMaxTypeFitChecks then
  begin
    Exit(False);
  end;
  Inc(FTypeChecks);
  Result := FRequest.Resolver.Queries.TypeAssignable(AType, mTarget);
  FTypeFits.Add(mKey, Result);
end;

/// <summary>Steht vor dem Wort ein Token, hinter dem ein Typ und kein Wert folgt (is, as, class of, inherited,
/// Deklaration)? Typargumente erkennt der Kontext (Generic), nicht ein "&lt;", das auch ein Vergleich sein kann.</summary>
function IsTypeLead(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AIndex;
  // Verneinte Prüfung (is not) wie TypeGuards.
  if (mIndex >= 0) and ATokens[mIndex].IsKeyword('not') then
  begin
    mIndex := PreviousCode(ATokens, mIndex);
  end;
  Result := (mIndex >= 0) and (IsKeywordIn(ATokens[mIndex], ['is', 'as', 'of', 'inherited']) or
    ATokens[mIndex].IsSymbol(':'));
end;

/// <summary>Kontext, in dem nur Typen stehen: Typfilter, Typargument, Attribut, Exception-Klasse.</summary>
function TypeOnlyContext(const AContext: TCompletionContext): Boolean;
begin
  Result := (AContext.Filter <> TCompletionFilter.Any) or AContext.Generic or AContext.TypeArgument or
    AContext.Attribute or AContext.Exceptions;
end;

function TCompletionCollector.AtValuePosition: Boolean;
var
  mTokens: TArray<TPascalToken>;
  mFrom, mPrev, mNext: Integer;
  mEnd: TTextPosition;
begin
  if FValueState <> 0 then
  begin
    Exit(FValueState = 2);
  end;
  FValueState := 1;
  if (FRequest.Tree = nil) or TypeOnlyContext(FContext) then
  begin
    Exit(False);
  end;
  mTokens := FRequest.Tree.Tokens;
  // Über die Position, nicht den Text: Der Baum allein reicht (Request ohne Text).
  mFrom := TokenFromPosition(mTokens, FRequest.Position);
  mPrev := PreviousCode(mTokens, mFrom);
  mNext := NextCode(mTokens, mFrom);
  mEnd := FRequest.Position;
  // Das getippte Wort (auch mit dem Cursor mitten darin) überspringen.
  if (mPrev >= 0) and (mTokens[mPrev].Kind = TPascalTokenKind.Identifier) and
    (TTextPosition.Compare(mTokens[mPrev].EndPos, FRequest.Position) >= 0) then
  begin
    mEnd := mTokens[mPrev].EndPos;
    mNext := NextCode(mTokens, mPrev + 1);
    mPrev := PreviousCode(mTokens, mPrev);
  end;
  // Steht schon "." oder "(" direkt dahinter, schreibt der Benutzer selbst weiter.
  if IsTypeLead(mTokens, mPrev) or ((mNext <= High(mTokens)) and
    (TTextPosition.Compare(mTokens[mNext].StartPos, mEnd) = 0) and
    (mTokens[mNext].IsSymbol('.') or mTokens[mNext].IsSymbol('('))) then
  begin
    Exit(False);
  end;
  FValueState := 2;
  Result := True;
end;

/// <summary>Indexsymbol des Typs AType in seiner Unit (Unit, Container, Name und Position), nicht über den Namen
/// allein: Gleichnamige Klassen anderer Units bleiben außen vor.</summary>
function LocationOf(ARequest: TCompletionRequest; const AType: TResolvedSymbol; out ALocation: TSymbolLocation):
  Boolean;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  ALocation := Default(TSymbolLocation);
  if not ARequest.Index.FindUnit(AType.UnitName, mUnit) then
  begin
    mUnit := ARequest.UnitIndex;
    if not SameText(mUnit.UnitName, AType.UnitName) then
    begin
      Exit(False);
    end;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.ClassType) and SameText(mSymbol.Name, AType.Name) and
      SameText(mSymbol.Container, AType.Container) and
      (mSymbol.SelectionRange.StartPos.Line = AType.SelectionRange.StartPos.Line) then
    begin
      ALocation.UnitName := mUnit.UnitName;
      ALocation.FileName := mUnit.FileName;
      ALocation.Symbol := mSymbol;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TCompletionCollector.IsAbstractType(const AType: TResolvedSymbol): Boolean;
var
  mLocation: TSymbolLocation;
  mOwners: TArray<string>;
  mKey: string;
begin
  Result := ContainsText(AType.Signature, ' abstract');
  if Result or (FRequest.Index = nil) then
  begin
    Exit;
  end;
  // Im Passungs-Cache mitgeführt, eigener Schlüsselraum.
  mKey := 'ABSTRACT|' + UpperCase(AType.UnitName + '|' + AType.QualifiedName);
  if FTypeFits.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  // Bei vielen passenden Typen (erwartetes TComponent, kurzer Präfix) nicht jeden Tastendruck teuer prüfen.
  if FAbstractChecks >= cMaxAbstractChecks then
  begin
    Exit(False);
  end;
  Inc(FAbstractChecks);
  if FAncestry = nil then
  begin
    FAncestry := TAncestry.Create(FRequest.Index, FRequest.UnitIndex);
  end;
  Result := LocationOf(FRequest, AType, mLocation) and (FAncestry.OpenAbstractMethods(mLocation, mOwners) <> nil);
  FTypeFits.Add(mKey, Result);
end;

/// <summary>Passender Klassentyp (#3233): abstrakt markieren; an Wertpositionen als TTyp.Create übernehmen, bei
/// erwarteter Metaklasse nur den Namen.</summary>
procedure TCompletionCollector.MarkTypeEntry(const AType: TResolvedSymbol; var AItem: TCompletionItem);
var
  mName: string;
begin
  if AType.SymbolKind <> TIndexSymbolKind.ClassType then
  begin
    Exit;
  end;
  AItem.AbstractType := IsAbstractType(AType);
  // Abstrakte Klassen lassen sich nicht erzeugen: ohne .Create (#3503).
  if not FTargetMeta and not AItem.AbstractType and (AType.TypeParams = '') and AtValuePosition then
  begin
    mName := AItem.InsertText;
    if mName = '' then
    begin
      mName := AItem.Name;
    end;
    AItem.InsertText := mName + '.Create';
    AItem.FitsLate := TargetAlreadyAssigned;
  end;
end;

/// <summary>Eingebauter Typ oder TDateTime/TDate/TTime?</summary>
function KnownBaseType(const AText: string): Boolean;
begin
  Result := (TypeFamily(PlainType(AText)) <> TTypeFamily.None) or
    MatchText(PlainType(AText), ['tdatetime', 'tdate', 'ttime']);
end;

/// <summary>Zieltyp eines Alias ohne das Wort type ("TCaption = type string").</summary>
function AliasTarget(const ASymbol: TResolvedSymbol): string;
begin
  Result := Trim(ASymbol.TypeName);
  if Result.StartsWith('type ', True) then
  begin
    Result := Trim(Copy(Result, 6, MaxInt));
  end;
end;

/// <summary>Typ nach Aliasen bis zu einem eingebauten Typ oder TDateTime (TCaption → string); Aufzählungen mit dem
/// Präfix "enum:". Unbekannte bleiben, wie sie sind. Gemerkt in ACollector.FBaseTypes.</summary>
function BaseTypeOf(ACollector: TCompletionCollector; const AType: string): string;
var
  mCurrent: TResolvedSymbol;
  mDepth: Integer;
begin
  Result := AType;
  if (AType = '') or KnownBaseType(AType) then
  begin
    Exit;
  end;
  // Übliche Aliase der RTL und VCL auch ohne deren Quellen im Index.
  if MatchText(PlainType(AType), ['tcaption', 'tfilename']) then
  begin
    Exit('string');
  end;
  if ACollector.FBaseTypes.TryGetValue(LowerCase(AType), Result) then
  begin
    Exit;
  end;
  Result := AType;
  mCurrent := ACollector.FRequest.Resolver.ResolveChain(ACollector.FRequest.Tree, ACollector.FRequest.FileName,
    AType.Split(['.']), ACollector.FContext.Offset);
  mDepth := 0;
  while mCurrent.Found and mCurrent.IsType and (mDepth < 8) do
  begin
    if mCurrent.SymbolKind = TIndexSymbolKind.EnumType then
    begin
      Result := 'enum:' + AType;
      Break;
    end;
    if (mCurrent.SymbolKind <> TIndexSymbolKind.TypeAlias) or (mCurrent.TypeName = '') then
    begin
      Break;
    end;
    Result := AliasTarget(mCurrent);
    if KnownBaseType(Result) then
    begin
      Break;
    end;
    mCurrent := ACollector.FRequest.Resolver.ResolveChain(ACollector.FRequest.Tree, ACollector.FRequest.FileName,
      Result.Split(['.']), ACollector.FContext.Offset);
    Inc(mDepth);
  end;
  ACollector.FBaseTypes.AddOrSetValue(LowerCase(AType), Result);
end;

/// <summary>Ein Wert ohne Pflichtargumente; keine Typen und Aufzählungswerte.</summary>
function SymbolConvertible(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := (ASymbol.Name <> '') and not ASymbol.IsType and (ASymbol.SymbolKind <> TIndexSymbolKind.EnumMember) and
    (ASymbol.MinArgs = 0) and (ASymbol.TypeName <> '');
end;

/// <summary>Umwandlungen eingeschaltet, erwarteter Typ bekannt, gewöhnliche Liste mit Baum.</summary>
function ContextConvertible(ACollector: TCompletionCollector): Boolean;
begin
  Result := (ACollector.FRequest.Settings.TypeConversion <> TCompletionTypeConversion.Off) and
    (ACollector.FExpected <> '') and (ACollector.FContext.Filter = TCompletionFilter.Any) and
    (ACollector.FRequest.Tree <> nil);
end;

/// <summary>Eingesetzt wird die ganze Kette: "Lines.Cou" → "IntToStr(Lines.Count)"; AStart ist ihr Anfang.
/// </summary>
function ConversionExpression(ACollector: TCompletionCollector; const AName: string;
  out AStart: TTextPosition): string;
var
  mRequest: TCompletionRequest;
begin
  mRequest := ACollector.FRequest;
  if ACollector.FContext.Kind = TCompletionContextKind.Member then
  begin
    AStart := ACollector.FContext.ChainStart;
    Result := Copy(mRequest.Text, mRequest.OffsetAt(AStart) + 1, mRequest.OffsetAt(ACollector.FContext.DotPos) -
      mRequest.OffsetAt(AStart)) + '.' + AName;
  end
  else
  begin
    AStart := TTextPosition.Create(mRequest.Position.Line, mRequest.Position.Character -
      Length(ACollector.FContext.Prefix));
    Result := AName;
  end;
end;

/// <summary>uses-Einträge für AUnits an AItem, wie bei #180.</summary>
procedure AddConversionUnits(ACollector: TCompletionCollector; const AUnits: TArray<string>;
  var AItem: TCompletionItem);
var
  mUnitName: string;
  mEdit: TTextEdit;
begin
  if not ACollector.FUsedReady then
  begin
    ACollector.FUsed := TPascalUses.UsedUnits(ACollector.FRequest.Tree.Tokens);
    ACollector.FUsedReady := True;
  end;
  for mUnitName in AUnits do
  begin
    if not TPascalUses.IsUsed(ACollector.FUsed, mUnitName, ACollector.FRequest.Resolver.Namespaces) and
      not TPascalUses.IsUsed(ACollector.FUsed, mUnitName, ['System']) and
      TPascalUsesEdits.AddUnit(ACollector.FRequest.Tree.Tokens, ACollector.FContext.Offset, mUnitName, #13#10, mEdit) then
    begin
      AItem.AdditionalEdits := AItem.AdditionalEdits + [mEdit];
    end;
  end;
end;

/// <summary>Umwandlungseintrag zu AOriginal (#490) bzw. Hinweis Lossy daran; False ohne Umwandlung.</summary>
function ConversionOf(ACollector: TCompletionCollector; const AName: string; const ASymbol: TResolvedSymbol;
  var AOriginal: TScoredItem; out AConverted: TScoredItem): Boolean;
var
  mActual, mExpected, mEnumType, mExpression: string;
  mConverted, mDisplay: TTypeConversion;
  mHelper: Boolean;
  mStart: TTextPosition;
begin
  AConverted := Default(TScoredItem);
  // Nur Werte ohne Pflichtargumente; Typen, Aufzählungswerte und Importe mit eigenem uses-Eintrag nicht.
  Result := ContextConvertible(ACollector) and SymbolConvertible(ASymbol) and
    (AOriginal.Item.AdditionalEdits = nil) and not AOriginal.Item.Unavailable;
  mActual := '';
  mExpected := '';
  if Result then
  begin
    mActual := BaseTypeOf(ACollector, ASymbol.TypeName);
    mExpected := BaseTypeOf(ACollector, ACollector.FExpected);
  end;
  if not Result or mExpected.StartsWith('enum:') then
  begin
    Exit(False);
  end;
  mEnumType := '';
  if mActual.StartsWith('enum:') then
  begin
    mEnumType := ACollector.FRequest.Resolver.Queries.UnqualifyType(Copy(mActual, 6, MaxInt), ACollector.FOwnUnit);
    mActual := '';
  end;
  mHelper := ACollector.FRequest.Settings.TypeConversion = TCompletionTypeConversion.Helper;
  mExpression := ConversionExpression(ACollector, AName, mStart);
  if (mStart.Character < 0) or not TypeConversion(mActual, mExpected, mEnumType, mExpression, mHelper,
    mConverted) then
  begin
    Exit(False);
  end;
  if mConverted.Lossy then
  begin
    AOriginal.Item.Lossy := ASymbol.TypeName;
    Exit(False);
  end;
  // Gezeigt wird nur der Name.
  TypeConversion(mActual, mExpected, mEnumType, AName, mHelper, mDisplay);
  AConverted := AOriginal;
  AConverted.Item.Name := mDisplay.Text;
  AConverted.Item.FilterText := AName;
  AConverted.Item.Conversion := ACollector.FExpected;
  AConverted.Item.ConvertFrom := AName;
  AConverted.Item.Overloads := nil;
  AConverted.Item.HasParameters := False;
  AConverted.Item.HasTextEdit := True;
  AConverted.Item.TextEdit := TTextEdit.Create(TTextRange.Create(mStart, ACollector.FRequest.Position),
    mConverted.Text);
  AddConversionUnits(ACollector, mConverted.Units, AConverted.Item);
end;

/// <summary>Bereichsstufe (#488) für einen Eintrag aus AMember; 0 ohne Symbol oder nach einem Punkt.</summary>
function ScopeOf(ACollector: TCompletionCollector; const AMember: TResolvedSymbol; out AUnitName: string): Integer;
begin
  AUnitName := '';
  // Bereichsstufe nur im Gültigkeitsbereich, nicht nach einem Punkt (#488).
  Result := 0;
  if (ACollector.FContext.Kind <> TCompletionContextKind.Scope) or (AMember.Name = '') then
  begin
    Exit;
  end;
  if AMember.WithOrigin <> '' then
  begin
    // Mitglied eines with-Objekts (#481), auch wenn es zur eigenen Klasse gehört (with Self do); abgeschaltet
    // ohne Angabe statt einer falschen.
    if ACollector.FRequest.Settings.WithOrigin then
    begin
      Result := 6;
    end;
  end
  else if AMember.Kind = TResolvedKind.Local then
  begin
    if AMember.IsParameter then
    begin
      Result := 2;
    end
    else
    begin
      Result := 1;
    end;
  end
  else if AMember.Container <> '' then
  begin
    Result := 3;
  end
  else if (ACollector.FOwnUnit <> '') and SameText(AMember.UnitName, ACollector.FOwnUnit) then
  begin
    Result := 4;
  end
  else
  begin
    Result := 5;
    AUnitName := AMember.UnitName;
  end;
end;

/// <summary>Merkmale und Quelle des Eintrags aus ASymbol: gebundene Typparameter, Bereich, Überladungen.</summary>
procedure FillFromSymbol(ACollector: TCompletionCollector; const ASymbol: TResolvedSymbol;
  var AItem: TCompletionItem);
var
  mBinding, mParams, mUnitName: string;
  mRange: TTextRange;
begin
  // Gebundene Typparameter (#450): FItems: TObjectList<TKunde> zeigt Add(const Value: TKunde), ohne Unit davor.
  for mBinding in ASymbol.Bindings do
  begin
    AItem.Bindings := AItem.Bindings + [Copy(mBinding, 1, Pos('=', mBinding)) +
      ACollector.FRequest.Resolver.Queries.UnqualifyType(Copy(mBinding, Pos('=', mBinding) + 1, MaxInt),
      ACollector.FOwnUnit)];
  end;
  // Wo die Deklaration steht, für completionItem/resolve.
  AItem.SourceFile := ASymbol.FileName;
  AItem.SourcePosition := ASymbol.SelectionRange.StartPos;
  AItem.Container := ASymbol.Container;
  AItem.Depth := ASymbol.Depth;
  AItem.IsHelper := ASymbol.IsHelper;
  AItem.HasParameters := ASymbol.MaxArgs > 0;
  AItem.Condition := ASymbol.Condition;
  AItem.VariantBranch := ASymbol.VariantBranch;
  AItem.Scope := ScopeOf(ACollector, ASymbol, mUnitName);
  AItem.UnitName := mUnitName;
  AItem.Hides := ASymbol.Hides;
  if AItem.Scope = 6 then
  begin
    AItem.WithOrigin := ASymbol.WithOrigin;
    AItem.WithShadows := ASymbol.WithShadows;
  end;
  for mParams in ASymbol.VariantParams do
  begin
    if mParams <> '' then
    begin
      AItem.HasParameters := True;
    end;
  end;
  for mRange in ASymbol.Overloads do
  begin
    AItem.Overloads := AItem.Overloads + [mRange.StartPos];
  end;
end;

function TCompletionCollector.Add(const AName, ADetail: string; AKind: Integer;
  const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := Add(AName, ADetail, AKind, 0, ASymbol, nil);
end;

function TCompletionCollector.Add(const AName, ADetail: string; AKind, APenalty: Integer;
  const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := Add(AName, ADetail, AKind, APenalty, ASymbol, nil);
end;

function TCompletionCollector.Add(const AName, ADetail: string; AKind, APenalty: Integer;
  const ASymbol: TResolvedSymbol; const AEdits: TArray<TTextEdit>): Boolean;
var
  mScored, mConverted: TScoredItem;
  mType: TResolvedSymbol;
begin
  // Jeder Eintrag frisch: Nichts bleibt vom vorigen stehen, z. B. HasTextEdit und TextEdit
  // (im Plugin löschte das alles bis zum Wort).
  mScored := Default(TScoredItem);
  mScored.Score := MatchScore(AName, FContext.Prefix, FRequest.Matching);
  if mScored.Score = TFuzzyMatch.cNoMatch then
  begin
    Exit(False);
  end;
  Dec(mScored.Score, APenalty);
  mScored.Item.Name := AName;
  // Der Index führt Namen ohne Escape-&; reservierte Wörter und &-Namen brauchen es im Quelltext (#1137).
  if (ASymbol.Name <> '') and (TPascalLexer.SourceName(AName) <> AName) then
  begin
    mScored.Item.InsertText := TPascalLexer.SourceName(AName);
  end;
  mScored.Item.AdditionalEdits := AEdits;
  FillFromSymbol(Self, ASymbol, mScored.Item);
  mScored.Item.Detail := TPascalTypeTexts.SubstituteWords(ADetail, mScored.Item.Bindings);
  mScored.Item.Kind := AKind;
  // Der Editor filtert selbst nach dem getippten Wort; unscharfe Treffer bekommen es
  // als filterText, damit er sie nicht verwirft.
  if (FRequest.Matching = TCompletionMatching.Fuzzy) and not AName.StartsWith(FContext.Prefix, True) then
  begin
    mScored.Item.FilterText := FContext.Prefix;
  end;
  // Erwarteter Typ (#417): Atlas gruppiert nach Fits.
  mScored.Item.Expected := FExpected;
  // Importe (#3233) bringen ihr Indexsymbol mit; das Skelett ASymbol kennt die Typ-Art nicht.
  mType := ASymbol;
  if FImportType.Name <> '' then
  begin
    mType := FImportType;
  end;
  // Das Ziel der Zuweisung selbst (gleiche Deklaration) passt nicht: "mList := mList" ist sinnlos.
  mScored.Item.Fits := (FExpected <> '') and (ASymbol.Name <> '') and MemberFits(mType) and
    not IsAssignTarget(ASymbol) and not IsOwnFunction(ASymbol) and not IsObjectMember(ASymbol);
  if mScored.Item.Fits then
  begin
    FAnyFits := True;
    if mType.IsType then
    begin
      MarkTypeEntry(mType, mScored.Item);
    end;
  end;
  // Typkonvertierung (#490): Umwandlung direkt vor dem Original, das mit seinem Typ wählbar bleibt.
  if not mScored.Item.Fits and ConversionOf(Self, AName, ASymbol, mScored, mConverted) then
  begin
    mConverted.Order := FList.Count;
    FList.Add(mConverted);
  end;
  mScored.Order := FList.Count;
  FList.Add(mScored);
  Result := True;
end;

procedure TCompletionCollector.AddItem(const AItem: TCompletionItem; AScore: Integer);
var
  mScored: TScoredItem;
begin
  mScored := Default(TScoredItem);
  mScored.Item := AItem;
  mScored.Score := AScore;
  mScored.Order := FList.Count;
  FList.Add(mScored);
end;

procedure TCompletionCollector.MarkLastUnavailable;
var
  mScored: TScoredItem;
begin
  if FList.Count = 0 then
  begin
    Exit;
  end;
  mScored := FList[FList.Count - 1];
  mScored.Item.Unavailable := True;
  FList[FList.Count - 1] := mScored;
end;

/// <summary>Bedingungen (AConditions) und nicht geltende Deklarationen (AMissing) der obersten Ebene von AOwn,
/// je Name groß geschrieben.</summary>
procedure CollectOwnConditions(const AOwn: TUnitIndex; AConditions, AMissing: TDictionary<string, string>);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AOwn.Symbols do
  begin
    if (mSymbol.Container = '') and (mSymbol.Condition <> '') then
    begin
      AConditions.AddOrSetValue(UpperCase(mSymbol.Name), mSymbol.Condition);
    end;
  end;
  for mSymbol in AOwn.Unavailable do
  begin
    if mSymbol.Container = '' then
    begin
      AMissing.AddOrSetValue(UpperCase(mSymbol.Name), mSymbol.Condition);
    end;
  end;
end;

/// <summary>Bedingung für AScored aus AMissing (dann nicht verfügbar) bzw. AConditions; False ohne Treffer.
/// </summary>
function ApplyOwnCondition(var AScored: TScoredItem; AConditions, AMissing: TDictionary<string, string>): Boolean;
var
  mCondition: string;
begin
  Result := True;
  if AMissing.TryGetValue(UpperCase(AScored.Item.Name), mCondition) then
  begin
    AScored.Item.Condition := mCondition;
    AScored.Item.Unavailable := True;
    // Wie die übrigen nicht verfügbaren Einträge ans Ende.
    Dec(AScored.Score, cPenaltyUnavailable);
  end
  else if AConditions.TryGetValue(UpperCase(AScored.Item.Name), mCondition) then
  begin
    AScored.Item.Condition := mCondition;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Eintrag aus der Datei der Anfrage ohne Bedingung? Gleichnamige aus anderen Units bleiben unberührt.
/// </summary>
function IsOwnPlainEntry(ACollector: TCompletionCollector; const AItem: TCompletionItem): Boolean;
begin
  Result := (AItem.Condition = '') and ((AItem.SourceFile = '') or
    SameText(AItem.SourceFile, ACollector.FRequest.FileName));
end;

/// <summary>Einträge aus der eigenen Datei: Der Baum des Editors kennt keine {$IFDEF}-Zweige.
/// Bedingung und Verfügbarkeit kommen aus dem Index dieser Unit, der mit Präprozessor gelesen ist (#476).</summary>
procedure MarkOwnConditions(ACollector: TCompletionCollector);
var
  mOwn: TUnitIndex;
  mConditions, mMissing: TDictionary<string, string>;
  mIndex: Integer;
  mScored: TScoredItem;
begin
  if (ACollector.FRequest.Index = nil) or
    not ACollector.FRequest.Index.FindFile(ACollector.FRequest.FileName, mOwn) then
  begin
    Exit;
  end;
  mConditions := TDictionary<string, string>.Create;
  mMissing := TDictionary<string, string>.Create;
  try
    CollectOwnConditions(mOwn, mConditions, mMissing);
    if (mConditions.Count = 0) and (mMissing.Count = 0) then
    begin
      Exit;
    end;
    for mIndex := 0 to ACollector.FList.Count - 1 do
    begin
      mScored := ACollector.FList[mIndex];
      if IsOwnPlainEntry(ACollector, mScored.Item) and ApplyOwnCondition(mScored, mConditions, mMissing) then
      begin
        ACollector.FList[mIndex] := mScored;
      end;
    end;
  finally
    mMissing.Free;
    mConditions.Free;
  end;
end;

/// <summary>Namen der Liste und der schon gesendeten Einträge, groß geschrieben. Der Aufrufer gibt frei.
/// </summary>
function KnownNames(ACollector: TCompletionCollector): TDictionary<string, Boolean>;
var
  mExisting: TScoredItem;
  mName: string;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mExisting in ACollector.FList do
  begin
    Result.AddOrSetValue(UpperCase(mExisting.Item.Name), True);
  end;
  for mName in ACollector.FSentNames.Keys do
  begin
    Result.AddOrSetValue(mName, True);
  end;
end;

/// <summary>Passt die Symbolart AKind zum Filter der Anfrage (an Typpositionen nur Typen)?</summary>
function KindAllowed(ACollector: TCompletionCollector; AKind: TIndexSymbolKind): Boolean;
begin
  Result := (ACollector.FContext.Filter <> TCompletionFilter.Types) or (AKind in cIndexTypeKinds);
end;

/// <summary>Gehört ASymbol nicht zu AddUnavailable? Mitglieder nicht geltender Zweige zeigt AddUnavailableMembers
/// hinter "Objekt.", aus fremden Units nur das Interface.</summary>
function SkipsUnavailable(ACollector: TCompletionCollector; const ASymbol: TIndexSymbol; AOwnUnit: Boolean;
  AKnown: TDictionary<string, Boolean>): Boolean;
begin
  Result := (ASymbol.Container <> '') or not (ASymbol.InInterface or AOwnUnit) or
    AKnown.ContainsKey(UpperCase(ASymbol.Name)) or not KindAllowed(ACollector, ASymbol.Kind);
end;

/// <summary>Die nicht geltenden Deklarationen von AUnitInfo als nicht verfügbare Einträge.</summary>
procedure AddUnavailableOf(ACollector: TCompletionCollector; const AUnitInfo: TUnitIndex; AOwnUnit: Boolean;
  AKnown: TDictionary<string, Boolean>);
var
  mSymbol: TIndexSymbol;
  mMember: TResolvedSymbol;
begin
  for mSymbol in AUnitInfo.Unavailable do
  begin
    if SkipsUnavailable(ACollector, mSymbol, AOwnUnit, AKnown) then
    begin
      Continue;
    end;
    mMember := Default(TResolvedSymbol);
    mMember.Name := mSymbol.Name;
    mMember.Condition := mSymbol.Condition;
    mMember.FileName := AUnitInfo.FileName;
    mMember.SelectionRange.StartPos := mSymbol.SelectionRange.StartPos;
    if ACollector.Add(mSymbol.Name, AUnitInfo.UnitName, CompletionKindOf(mSymbol.Kind), cPenaltyUnavailable,
      mMember) then
    begin
      ACollector.MarkLastUnavailable;
      AKnown.AddOrSetValue(UpperCase(mSymbol.Name), True);
    end;
  end;
end;

procedure TCompletionCollector.AddCandidates(const ACandidates: TArray<TResolvedSymbol>);
var
  mCandidate: TResolvedSymbol;
begin
  for mCandidate in ACandidates do
  begin
    // Typposition (#31): nur Typen.
    if (FContext.Filter = TCompletionFilter.Types) and not mCandidate.IsType then
    begin
      Continue;
    end;
    if Assigned(FAdmit) and not FAdmit(mCandidate) then
    begin
      Continue;
    end;
    if mCandidate.TypeName <> '' then
    begin
      Add(mCandidate.Name, mCandidate.TypeName, CompletionKindOf(mCandidate.SymbolKind), mCandidate);
    end
    else if mCandidate.Container <> '' then
    begin
      Add(mCandidate.Name, mCandidate.Container, CompletionKindOf(mCandidate.SymbolKind), mCandidate);
    end
    else
    begin
      Add(mCandidate.Name, mCandidate.UnitName, CompletionKindOf(mCandidate.SymbolKind), mCandidate);
    end;
  end;
end;

/// <summary>Wert mit eigenem Typ, dessen Mitglieder den erwarteten Typ enthalten können (#3233).</summary>
function IsContainer(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := (ASymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_])
    and (ASymbol.TypeName <> '') and not KnownBaseType(ASymbol.TypeName);
end;

/// <summary>Feld, Eigenschaft oder Funktion ohne Pflichtparameter (#3233), public bzw. published; protected nur
/// aus der Datei AFileName selbst.</summary>
function IsContainedMember(const AMember: TResolvedSymbol; const AFileName: string): Boolean;
begin
  if (AMember.SymbolKind = TIndexSymbolKind.Method) and ((AMember.TypeName = '') or (AMember.MinArgs > 0)) then
  begin
    Exit(False);
  end;
  Result := (AMember.SymbolKind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method])
    and ((AMember.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published]) or
    ((AMember.Visibility = TIndexVisibility.Protected) and SameText(AMember.FileName, AFileName)));
end;

/// <summary>Eintrag "Objekt.Mitglied" (#3233): Quelle aus dem Mitglied, Bereich aus dem Objekt.</summary>
procedure AddContainedItem(ACollector: TCompletionCollector; const AObject, AMember: TResolvedSymbol);
var
  mScored: TScoredItem;
  mName: string;
begin
  mName := AObject.Name + '.' + AMember.Name;
  mScored := Default(TScoredItem);
  mScored.Score := MatchScore(mName, ACollector.FContext.Prefix, ACollector.FRequest.Matching);
  if mScored.Score = TFuzzyMatch.cNoMatch then
  begin
    Exit;
  end;
  FillFromSymbol(ACollector, AMember, mScored.Item);
  mScored.Item.Name := mName;
  mScored.Item.InsertText := TPascalLexer.SourceName(AObject.Name) + '.' + TPascalLexer.SourceName(AMember.Name);
  mScored.Item.Detail := AMember.TypeName;
  mScored.Item.Kind := CompletionKindOf(AMember.SymbolKind);
  mScored.Item.Scope := ScopeOf(ACollector, AObject, mScored.Item.UnitName);
  mScored.Item.Expected := ACollector.FExpected;
  mScored.Item.ContainsVia := AMember.Name;
  if (ACollector.FRequest.Matching = TCompletionMatching.Fuzzy) and
    not mName.StartsWith(ACollector.FContext.Prefix, True) then
  begin
    mScored.Item.FilterText := ACollector.FContext.Prefix;
  end;
  // Gruppe „Enthält …“ zählt wie passende Einträge: die Gruppierung bleibt.
  ACollector.FAnyFits := True;
  mScored.Order := ACollector.FList.Count;
  ACollector.FList.Add(mScored);
end;

procedure TCompletionCollector.AddContained(const ACandidates: TArray<TResolvedSymbol>);
const
  // Höchstzahl der Objekttypen, deren Mitglieder aufgelöst werden.
  cMaxContainers = 20;
var
  mObject, mMember: TResolvedSymbol;
  mFitting: TArray<TResolvedSymbol>;
  mByType: TDictionary<string, TArray<TResolvedSymbol>>;
begin
  if (FExpected = '') or (FContext.Filter <> TCompletionFilter.Any) or (FContext.Kind <> TCompletionContextKind.Scope)
    or (FRequest.Tree = nil) then
  begin
    Exit;
  end;
  // Passende Mitglieder je Typname: Memo1 und Memo2 lösen TMemo nur einmal auf.
  mByType := TDictionary<string, TArray<TResolvedSymbol>>.Create;
  try
    for mObject in ACandidates do
    begin
      if not IsContainer(mObject) or
        (MatchScore(mObject.Name, FContext.Prefix, FRequest.Matching) = TFuzzyMatch.cNoMatch) or MemberFits(mObject) then
      begin
        Continue;
      end;
      if not mByType.TryGetValue(LowerCase(mObject.TypeName), mFitting) then
      begin
        if mByType.Count >= cMaxContainers then
        begin
          Continue;
        end;
        mFitting := nil;
        for mMember in FRequest.Resolver.Candidates.MemberCandidates(FRequest.Tree, FRequest.FileName,
          [mObject.Name], FContext.Offset) do
        begin
          if IsContainedMember(mMember, FRequest.FileName) and MemberFits(mMember) then
          begin
            mFitting := mFitting + [mMember];
          end;
        end;
        mByType.Add(LowerCase(mObject.TypeName), mFitting);
      end;
      for mMember in mFitting do
      begin
        AddContainedItem(Self, mObject, mMember);
      end;
    end;
  finally
    mByType.Free;
  end;
end;

type
  /// <summary>Suche nach Symbolen nicht eingebundener Units (#180) über den Namensindex (#617).</summary>
  TImportScan = record
    Collector: TCompletionCollector;
    Names: TImportNameIndex;
    QueryMask: UInt64;
    Used: TArray<string>;
    Own: string;
    // Je Unit: 0 = noch nicht geprüft, 1 = überspringen (eigene oder schon eingebunden), 2 = vorschlagen.
    UnitState: TArray<Byte>;
    Known: TDictionary<string, Boolean>;
    // nil = alle Namen, sonst nur diese (Großbuchstaben).
    Wanted: TDictionary<string, Boolean>;
    /// <summary>Kann AEntry passen (Zeichenmaske) und gehört er zu einer Unit, die nicht eingebunden ist?
    /// </summary>
    function Candidate(const AEntry: TImportNameEntry): Boolean;
    /// <summary>Soll ASymbol aus AUnitInfo erscheinen (gewünscht, neu, Art, Treffer, zugelassen)?</summary>
    function Wants(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
  end;

/// <summary>Passt ASymbol aus AUnitInfo zum Getippten, und lässt der Filter von SetAdmit es zu?</summary>
function SymbolAdmitted(ACollector: TCompletionCollector; const AUnitInfo: TUnitIndex;
  const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (MatchScore(ASymbol.Name, ACollector.FContext.Prefix, ACollector.FRequest.Matching) <>
    TFuzzyMatch.cNoMatch) and (not Assigned(ACollector.FAdmit) or
    ACollector.FAdmit(TResolvedSymbol.FromIndex(AUnitInfo, ASymbol)));
end;

{ TImportScan }

function TImportScan.Candidate(const AEntry: TImportNameEntry): Boolean;
var
  mUnitName: string;
begin
  if not TImportNameIndex.MayMatch(AEntry.Mask, QueryMask) then
  begin
    Exit(False);
  end;
  if UnitState[AEntry.UnitPos] = 0 then
  begin
    mUnitName := Names.Units[AEntry.UnitPos].UnitName;
    UnitState[AEntry.UnitPos] := 2;
    // Units, die nicht zum Framework des Projekts passen (FMX im VCL-Projekt, #3503), wie eingebundene überspringen.
    if SameText(mUnitName, Own) or TPascalUses.IsUsed(Used, mUnitName, Collector.FRequest.Resolver.Namespaces) or
      not Collector.UnitFits(mUnitName) then
    begin
      UnitState[AEntry.UnitPos] := 1;
    end;
  end;
  Result := UnitState[AEntry.UnitPos] = 2;
end;

function TImportScan.Wants(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
var
  mName: string;
begin
  mName := UpperCase(ASymbol.Name);
  Result := ((Wanted = nil) or Wanted.ContainsKey(mName)) and not Known.ContainsKey(mName) and
    KindAllowed(Collector, ASymbol.Kind) and SymbolAdmitted(Collector, AUnitInfo, ASymbol);
end;

/// <summary>Abzug für Symbole aus AUnitInfo: eingebundenes zuerst, dann Projekt-Units, dann RTL/VCL und andere
/// Bibliotheken.</summary>
function ImportPenalty(const AUnitInfo: TUnitIndex): Integer;
begin
  Result := cPenaltyProjectImport;
  if AUnitInfo.Library_ then
  begin
    Result := cPenaltyLibraryImport;
  end;
end;

/// <summary>Eintrag für ASymbol aus AUnitInfo mit dem uses-Eintrag AEdit; False, wenn er nicht passt.</summary>
function AddImport(ACollector: TCompletionCollector; const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol;
  const AEdit: TTextEdit): Boolean;
var
  mMember: TResolvedSymbol;
begin
  // Merkmale und Quelle aus dem Indexsymbol (sonst fehlten z. B. die Klammern bei ShowMessage aus
  // Vcl.Dialogs).
  mMember := Default(TResolvedSymbol);
  mMember.Name := ASymbol.Name;
  mMember.MinArgs := ASymbol.MinArgs;
  mMember.MaxArgs := ASymbol.MaxArgs;
  mMember.FileName := AUnitInfo.FileName;
  mMember.SelectionRange.StartPos := ASymbol.SelectionRange.StartPos;
  if ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType] then
  begin
    ACollector.FImportType := TResolvedSymbol.FromIndex(AUnitInfo, ASymbol);
  end;
  try
    // Gleichnamige Symbole verschiedener Units bleiben alle wählbar.
    Result := ACollector.Add(ASymbol.Name, AUnitInfo.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
      CompletionKindOf(ASymbol.Kind),
      ImportPenalty(AUnitInfo), mMember, [AEdit]);
  finally
    ACollector.FImportType := TResolvedSymbol.Empty;
  end;
end;

/// <summary>Wie AddFromOtherUnits; AWanted = nil heißt alle Namen, sonst nur diese (Großbuchstaben).</summary>
procedure AddImports(ACollector: TCompletionCollector; AWanted: TDictionary<string, Boolean>);
var
  mScan: TImportScan;
  mEntry: TImportNameEntry;
  mUnitInfo: TUnitIndex;
  mSymbol: TIndexSymbol;
  mEdit: TTextEdit;
  mAdded: Integer;
begin
  mScan := Default(TImportScan);
  mScan.Collector := ACollector;
  mScan.Wanted := AWanted;
  mScan.Known := KnownNames(ACollector);
  try
    mScan.Used := TPascalUses.UsedUnits(ACollector.FRequest.Tree.Tokens);
    mScan.Own := TPascalUses.OwnName(ACollector.FRequest.Tree.Tokens);
    // Projekt-Units vor der Bibliothek: Sonst füllen RTL/VCL die Höchstzahl, bevor eine
    // gerade getippte Klasse aus dem eigenen Projekt drankommt (#492). Der Namensindex (#617)
    // ist schon so sortiert und enthält nur importierbare Symbole; die Zeichenmaske spart den
    // unscharfen Vergleich für fast alle Namen.
    mScan.Names := TImportNames.Current(ACollector.FRequest.Index);
    mScan.QueryMask := TImportNameIndex.MaskOf(ACollector.FContext.Prefix);
    SetLength(mScan.UnitState, Length(mScan.Names.Units));
    mAdded := 0;
    for mEntry in mScan.Names.Entries do
    begin
      if not mScan.Candidate(mEntry) then
      begin
        Continue;
      end;
      mUnitInfo := mScan.Names.Units[mEntry.UnitPos];
      mSymbol := mUnitInfo.Symbols[mEntry.SymbolPos];
      if not mScan.Wants(mUnitInfo, mSymbol) then
      begin
        Continue;
      end;
      // Fest #13#10 wie bisher (eigener Befund: uses-Eintrag in LF-Dateien, siehe CHANGELOG).
      if not TPascalUsesEdits.AddUnit(ACollector.FRequest.Tree.Tokens, ACollector.FContext.Offset, mUnitInfo.UnitName,
        #13#10, mEdit) then
      begin
        Exit;
      end;
      if AddImport(ACollector, mUnitInfo, mSymbol, mEdit) then
      begin
        Inc(mAdded);
        if mAdded >= cCompletionMaxImportItems then
        begin
          ACollector.FImportsCapped := True;
          Exit;
        end;
      end;
    end;
  finally
    mScan.Known.Free;
  end;
end;

procedure TCompletionCollector.AddUnavailableMembers(const AMembers: TArray<TResolvedSymbol>);
var
  mContainers, mKnown: TDictionary<string, Boolean>;
  mCandidate, mMember: TResolvedSymbol;
  mUnitInfo: TUnitIndex;
  mSymbol: TIndexSymbol;
  mExisting: TScoredItem;
begin
  mContainers := TDictionary<string, Boolean>.Create;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mCandidate in AMembers do
    begin
      if mCandidate.Container <> '' then
      begin
        mContainers.AddOrSetValue(UpperCase(mCandidate.Container), True);
      end;
    end;
    if mContainers.Count = 0 then
    begin
      Exit;
    end;
    for mExisting in FList do
    begin
      mKnown.AddOrSetValue(UpperCase(mExisting.Item.Name), True);
    end;
    for mUnitInfo in FRequest.Index.UnavailableUnits do
    begin
      for mSymbol in mUnitInfo.Unavailable do
      begin
        if (mSymbol.Container = '') or not mContainers.ContainsKey(UpperCase(mSymbol.Container)) or
          mKnown.ContainsKey(UpperCase(mSymbol.Name)) then
        begin
          Continue;
        end;
        mMember := Default(TResolvedSymbol);
        mMember.Name := mSymbol.Name;
        mMember.Container := mSymbol.Container;
        mMember.Condition := mSymbol.Condition;
        mMember.FileName := mUnitInfo.FileName;
        mMember.SelectionRange.StartPos := mSymbol.SelectionRange.StartPos;
        if Add(mSymbol.Name, mSymbol.Container, CompletionKindOf(mSymbol.Kind), cPenaltyUnavailable, mMember) then
        begin
          MarkLastUnavailable;
          mKnown.AddOrSetValue(UpperCase(mSymbol.Name), True);
        end;
      end;
    end;
  finally
    mKnown.Free;
    mContainers.Free;
  end;
end;

procedure TCompletionCollector.AddUnavailable;
var
  mKnown: TDictionary<string, Boolean>;
  mUsed: TArray<string>;
  mOwn: string;
  mUnitInfo: TUnitIndex;
  mOwnUnit: Boolean;
begin
  mKnown := KnownNames(Self);
  try
    mUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    mOwn := TPascalUses.OwnName(FRequest.Tree.Tokens);
    for mUnitInfo in FRequest.Index.UnavailableUnits do
    begin
      mOwnUnit := SameText(mUnitInfo.UnitName, mOwn);
      if (Length(mUnitInfo.Unavailable) > 0) and (mOwnUnit or
        TPascalUses.IsUsed(mUsed, mUnitInfo.UnitName, FRequest.Resolver.Namespaces)) then
      begin
        AddUnavailableOf(Self, mUnitInfo, mOwnUnit, mKnown);
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

/// <summary>Eintrag für den IDE-Typ AType; AUsed: seine Unit steht schon im uses. False, wenn er nicht passt.
/// </summary>
function AddIdeType(ACollector: TCompletionCollector; const AType: TIdeTypeEntry; AUsed: Boolean): Boolean;
var
  mEdit: TTextEdit;
begin
  if AUsed then
  begin
    Exit(ACollector.Add(AType.Name, AType.UnitName, cKindClass, Default(TResolvedSymbol)));
  end;
  // Fest #13#10 wie bei AddImports.
  Result := TPascalUsesEdits.AddUnit(ACollector.FRequest.Tree.Tokens, ACollector.FContext.Offset, AType.UnitName,
    #13#10, mEdit) and ACollector.Add(AType.Name, AType.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
    cKindClass, cPenaltyLibraryImport, Default(TResolvedSymbol), [mEdit]);
end;

procedure TCompletionCollector.AddFromOtherUnits;
begin
  AddImports(Self, nil);
end;

procedure TCompletionCollector.AddDescendantImports;
var
  mTarget: TResolvedSymbol;
  mWanted: TDictionary<string, Boolean>;
  mKey: string;
begin
  if (FRequest.Index = nil) or (FRequest.Tree = nil) or not ExpectedTarget(mTarget) then
  begin
    Exit;
  end;
  mWanted := TDictionary<string, Boolean>.Create;
  try
    // Nur die Namensschlüssel (ohne "UNIT|"); Add prüft die Passung je Unit.
    for mKey in DescendantKeys.Keys do
    begin
      if Pos('|', mKey) = 0 then
      begin
        mWanted.Add(mKey, True);
      end;
    end;
    if mWanted.Count > 0 then
    begin
      AddImports(Self, mWanted);
    end;
  finally
    mWanted.Free;
  end;
end;

const
  /// <summary>Platz für Varianten in der Reihenfolge hinter jedem Eintrag.</summary>
  cVariantSlots = 1000;

type
  TSameNameVariant = record
    Active: Integer;
    UnitInfo: TUnitIndex;
    Symbol: TIndexSymbol;
  end;

  /// <summary>Gleichnamige Bezeichner aus anderen Units (#475) für AddSameNameVariants.</summary>
  TSameNameScan = record
    Collector: TCompletionCollector;
    // Je Name groß geschrieben die Position der aktiven Variante in der Liste.
    Active: TDictionary<string, Integer>;
    Variants: TList<TSameNameVariant>;
    // Je Position der aktiven Variante: Units weiterer Varianten und ausgeblendete (FMX).
    Units, Hidden: TArray<TArray<string>>;
    Own: string;
    // Hinzugefügte Varianten, für ihre Reihenfolge.
    Count: Integer;
    /// <summary>Aktiv ist, was die Namensauflösung aus den uses brachte (letzte Unit gewinnt).</summary>
    procedure FindActive;
    /// <summary>Varianten der aktiven Namen aus dem Namensindex.</summary>
    procedure Collect;
    function Skips(const AVariant: TSameNameVariant): Boolean;
    procedure Take(const AVariant: TSameNameVariant);
    /// <summary>Die aktive Variante nennt alle Units, die den Namen deklarieren.</summary>
    procedure MarkActive;
    /// <summary>AVariant direkt hinter ihrer aktiven Variante.</summary>
    procedure AddVariant(const AVariant: TSameNameVariant; const AUsed: TArray<string>; const ARange: TTextRange);
    /// <summary>Die übrigen behalten ihre Reihenfolge, mit Platz für die Varianten dahinter.</summary>
    procedure Spread;
  end;

{ TSameNameScan }

procedure TSameNameScan.FindActive;
var
  mIndex: Integer;
  mItem: TCompletionItem;
begin
  for mIndex := 0 to Collector.FList.Count - 1 do
  begin
    mItem := Collector.FList[mIndex].Item;
    if (mItem.Scope = 5) and (mItem.UnitName <> '') and (mItem.Action = '') and not mItem.Unavailable and
      (mItem.Conversion = '') then
    begin
      Active.AddOrSetValue(UpperCase(mItem.Name), mIndex);
    end;
  end;
end;

procedure TSameNameScan.Collect;
var
  mNames: TImportNameIndex;
  mEntry: TImportNameEntry;
  mQueryMask: UInt64;
  mVariant: TSameNameVariant;
begin
  mNames := TImportNames.Current(Collector.FRequest.Index);
  mQueryMask := TImportNameIndex.MaskOf(Collector.FContext.Prefix);
  for mEntry in mNames.Entries do
  begin
    if not TImportNameIndex.MayMatch(mEntry.Mask, mQueryMask) then
    begin
      Continue;
    end;
    mVariant.Symbol := mNames.Units[mEntry.UnitPos].Symbols[mEntry.SymbolPos];
    if Active.TryGetValue(UpperCase(mVariant.Symbol.Name), mVariant.Active) then
    begin
      mVariant.UnitInfo := mNames.Units[mEntry.UnitPos];
      Take(mVariant);
    end;
  end;
end;

function TSameNameScan.Skips(const AVariant: TSameNameVariant): Boolean;
begin
  Result := AVariant.Symbol.Unavailable or SameText(AVariant.UnitInfo.UnitName, Own) or
    SameText(AVariant.UnitInfo.UnitName, Collector.FList[AVariant.Active].Item.UnitName) or
    MatchText(AVariant.UnitInfo.UnitName, Units[AVariant.Active]) or
    not KindAllowed(Collector, AVariant.Symbol.Kind) or
    // Units anderer Plattformen im VCL-Projekt (#3503); FMX-Varianten regelt completion.showFmxUnits.
    not (Collector.UnitFits(AVariant.UnitInfo.UnitName) or TCompletionSameNames.IsFmx(AVariant.UnitInfo.UnitName));
end;

procedure TSameNameScan.Take(const AVariant: TSameNameVariant);
var
  mText: string;
begin
  if Skips(AVariant) then
  begin
    Exit;
  end;
  if TCompletionSameNames.IsFmx(AVariant.UnitInfo.UnitName) and not Collector.FRequest.Settings.ShowFmxUnits then
  begin
    mText := AVariant.UnitInfo.UnitName + '.' + AVariant.Symbol.Name;
    if not MatchText(mText, Hidden[AVariant.Active]) then
    begin
      Hidden[AVariant.Active] := Hidden[AVariant.Active] + [mText];
    end;
    Exit;
  end;
  Units[AVariant.Active] := Units[AVariant.Active] + [AVariant.UnitInfo.UnitName];
  Variants.Add(AVariant);
end;

procedure TSameNameScan.MarkActive;
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to Collector.FList.Count - 1 do
  begin
    if (Length(Units[mIndex]) > 0) or (Length(Hidden[mIndex]) > 0) then
    begin
      mScored := Collector.FList[mIndex];
      mScored.Item.SameNameActive := True;
      mScored.Item.SameNameUnits := [mScored.Item.UnitName] + Units[mIndex];
      mScored.Item.SameNameHidden := Hidden[mIndex];
      Collector.FList[mIndex] := mScored;
    end;
  end;
end;

/// <summary>Einfügeart für AVariant (aktiv aus Unit AKey) und die Änderungen dazu: uses umstellen oder ergänzen.
/// False, wenn der uses-Eintrag nicht geht.</summary>
function VariantEdits(ACollector: TCompletionCollector; const AVariant: TSameNameVariant; const AKey: string;
  const AUsed: TArray<string>; out AMode: string; out AEdits: TArray<TTextEdit>): Boolean;
var
  mIsUsed, mMovable: Boolean;
  mMoved: TArray<TTextEdit>;
  mEdit: TTextEdit;
begin
  mIsUsed := TPascalUses.IsUsed(AUsed, AVariant.UnitInfo.UnitName, ACollector.FRequest.Resolver.Namespaces);
  mMovable := mIsUsed and TCompletionSameNames.MoveToEnd(ACollector.FRequest.Tree.Tokens,
    AVariant.UnitInfo.UnitName, AKey, ACollector.FRequest.Resolver.Namespaces, mMoved);
  AMode := TCompletionSameNames.InsertMode(ACollector.FRequest.Settings.SameNameInsert, mIsUsed, mMovable);
  AEdits := nil;
  Result := True;
  if AMode = TCompletionSameNames.cInsertMove then
  begin
    AEdits := mMoved;
  end
  else if (AMode = TCompletionSameNames.cInsertAdd) or (AMode = TCompletionSameNames.cInsertPrefixAdd) then
  begin
    Result := TPascalUsesEdits.AddUnit(ACollector.FRequest.Tree.Tokens, ACollector.FContext.Offset,
      AVariant.UnitInfo.UnitName, ACollector.FRequest.LineBreak, mEdit);
    if Result then
    begin
      AEdits := [mEdit];
    end;
  end;
end;

/// <summary>Symbol zum Eintrag von AVariant: Merkmale und Quelle aus dem Index.</summary>
function VariantSymbol(const AVariant: TSameNameVariant): TResolvedSymbol;
begin
  Result := Default(TResolvedSymbol);
  Result.Kind := TResolvedKind.Symbol;
  Result.Name := AVariant.Symbol.Name;
  Result.UnitName := AVariant.UnitInfo.UnitName;
  Result.MinArgs := AVariant.Symbol.MinArgs;
  Result.MaxArgs := AVariant.Symbol.MaxArgs;
  Result.FileName := AVariant.UnitInfo.FileName;
  Result.SelectionRange.StartPos := AVariant.Symbol.SelectionRange.StartPos;
end;

procedure TSameNameScan.AddVariant(const AVariant: TSameNameVariant; const AUsed: TArray<string>;
  const ARange: TTextRange);
var
  mActive, mScored: TScoredItem;
  mMode: string;
  mEdits: TArray<TTextEdit>;
  mPosition: Integer;
begin
  mActive := Collector.FList[AVariant.Active];
  if not VariantEdits(Collector, AVariant, mActive.Item.UnitName, AUsed, mMode, mEdits) or
    not Collector.Add(AVariant.Symbol.Name, AVariant.UnitInfo.UnitName, CompletionKindOf(AVariant.Symbol.Kind), 0,
    VariantSymbol(AVariant), mEdits) then
  begin
    Exit;
  end;
  // Direkt hinter der aktiven Variante: gleiche Punktzahl, Reihenfolge gleich dahinter (siehe Spread).
  mPosition := Collector.FList.Count - 1;
  mScored := Collector.FList[mPosition];
  mScored.Score := mActive.Score;
  Inc(Count);
  mScored.Order := mActive.Order * cVariantSlots + Count;
  mScored.Item.SameNameOf := mActive.Item.UnitName;
  mScored.Item.SameNameInsert := mMode;
  mScored.Item.SameNameUnits := mActive.Item.SameNameUnits;
  mScored.Item.SameNameHidden := mActive.Item.SameNameHidden;
  if mScored.Item.FilterText = '' then
  begin
    mScored.Item.FilterText := AVariant.Symbol.Name;
  end;
  if (mMode = TCompletionSameNames.cInsertPrefix) or (mMode = TCompletionSameNames.cInsertPrefixAdd) then
  begin
    mScored.Item.HasTextEdit := True;
    mScored.Item.TextEdit := TTextEdit.Create(ARange, AVariant.UnitInfo.UnitName + '.' + AVariant.Symbol.Name);
  end;
  // Kein uses-Eintrag im Sinne von #180: Atlas soll die Edits nicht als „+ Unit“ zeigen.
  mScored.Item.Action := 'sameName';
  Collector.FList[mPosition] := mScored;
end;

procedure TSameNameScan.Spread;
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  if Count = 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to Collector.FList.Count - 1 do
  begin
    if Collector.FList[mIndex].Item.SameNameOf = '' then
    begin
      mScored := Collector.FList[mIndex];
      mScored.Order := mScored.Order * cVariantSlots;
      Collector.FList[mIndex] := mScored;
    end;
  end;
end;

procedure TCompletionCollector.AddFromOtherUnits(const ANames: TArray<string>);
var
  mWanted: TDictionary<string, Boolean>;
  mName: string;
begin
  mWanted := TDictionary<string, Boolean>.Create;
  try
    for mName in ANames do
    begin
      mWanted.AddOrSetValue(UpperCase(mName), True);
    end;
    AddImports(Self, mWanted);
  finally
    mWanted.Free;
  end;
end;

/// <summary>Stufe des ersten Typs aus ATypes, den AHelper erweitert; -1 ohne.</summary>
function HelperDepth(const AHelper: TIndexSymbol; const ATypes: TArray<TResolvedSymbol>): Integer;
var
  mPosition: Integer;
begin
  Result := -1;
  for mPosition := 0 to High(ATypes) do
  begin
    if TResolverText.HelperTargets(AHelper.Ancestors[High(AHelper.Ancestors)], ATypes[mPosition]) then
    begin
      Exit(mPosition);
    end;
  end;
end;

/// <summary>Ist AUnitName die eigene oder schon eingebunden (System immer)?</summary>
function HelperUnitSkipped(ACollector: TCompletionCollector; const AUnitName, AOwn: string;
  const AUsed: TArray<string>): Boolean;
begin
  Result := SameText(AUnitName, AOwn) or TPascalUses.IsUsed(AUsed, AUnitName,
    ACollector.FRequest.Resolver.Namespaces) or TPascalUses.IsUsed(AUsed, AUnitName, ['System']);
end;

/// <summary>Kommt AMember als öffentliches, neues und passendes Mitglied des Helpers AHelperName in Frage?
/// </summary>
function HelperMemberWanted(ACollector: TCompletionCollector; const AMember: TIndexSymbol;
  const AHelperName: string; AKnown: TDictionary<string, Boolean>): Boolean;
begin
  Result := SameText(AMember.Container, AHelperName) and
    (AMember.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published]) and
    not AKnown.ContainsKey(UpperCase(AMember.Name)) and ((ACollector.FContext.Prefix = '') or
    (MatchScore(AMember.Name, ACollector.FContext.Prefix, ACollector.FRequest.Matching) <> TFuzzyMatch.cNoMatch));
end;

/// <summary>Mitglieder des Helpers AHelperName aus AUnitInfo mit dem uses-Eintrag AEdit, Stufe ADepth.</summary>
procedure AddHelperMembers(ACollector: TCompletionCollector; const AUnitInfo: TUnitIndex; const AHelperName: string;
  ADepth: Integer; const AEdit: TTextEdit; AKnown: TDictionary<string, Boolean>);
var
  mSymbol: TIndexSymbol;
  mMember: TResolvedSymbol;
begin
  for mSymbol in AUnitInfo.Symbols do
  begin
    if not HelperMemberWanted(ACollector, mSymbol, AHelperName, AKnown) then
    begin
      Continue;
    end;
    mMember := TResolvedSymbol.FromIndex(AUnitInfo, mSymbol);
    mMember.IsHelper := True;
    mMember.Depth := ADepth;
    if ACollector.Add(mSymbol.Name, AUnitInfo.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
      CompletionKindOf(mSymbol.Kind),
      ImportPenalty(AUnitInfo), mMember, [AEdit]) then
    begin
      AKnown.AddOrSetValue(UpperCase(mSymbol.Name), True);
    end;
  end;
end;

procedure TCompletionCollector.AddIdeTypes;
var
  mKnown: TDictionary<string, Boolean>;
  mType: TIdeTypeEntry;
  mUsed: TArray<string>;
  mOwn: string;
  mAdded: Integer;
begin
  if (Length(FRequest.IdeTypes) = 0) or Assigned(FAdmit) or not KindAllowed(Self, TIndexSymbolKind.ClassType) then
  begin
    Exit;
  end;
  mKnown := KnownNames(Self);
  try
    mUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    mOwn := TPascalUses.OwnName(FRequest.Tree.Tokens);
    mAdded := 0;
    for mType in FRequest.IdeTypes do
    begin
      if mKnown.ContainsKey(UpperCase(mType.Name)) or SameText(mType.UnitName, mOwn) or not UnitFits(mType.UnitName) or
        not AddIdeType(Self, mType, TPascalUses.IsUsed(mUsed, mType.UnitName, FRequest.Resolver.Namespaces)) then
      begin
        Continue;
      end;
      mKnown.AddOrSetValue(UpperCase(mType.Name), True);
      Inc(mAdded);
      if mAdded >= cCompletionMaxImportItems then
      begin
        FImportsCapped := True;
        Exit;
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

/// <summary>Passende zuerst (#417): nach Fits gruppiert, sonst in der sortierten Reihenfolge.</summary>
procedure OrderFitting(AList: TList<TScoredItem>);
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    // Abstrakte passende Klassentypen hinter die konkreten, dann „Enthält …“, dann die übrigen (#3233).
    // Typen für ein schon belegtes Ziel (FitsLate) ans Ende der passenden.
    if mScored.Item.Fits then
    begin
      mScored.Order := mIndex + (IfThen(mScored.Item.AbstractType, 1, 0) + IfThen(mScored.Item.FitsLate, 2, 0)) *
        AList.Count;
    end
    else
    begin
      mScored.Order := mIndex + IfThen(mScored.Item.ContainsVia <> '', 4, 5) * AList.Count;
    end;
    AList[mIndex] := mScored;
  end;
  AList.Sort(TComparer<TScoredItem>.Construct(
    function(const ALeft, ARight: TScoredItem): Integer
    begin
      Result := ALeft.Order - ARight.Order;
    end));
end;

/// <summary>Passt nichts, entfällt die Gruppierung nach dem erwarteten Typ.</summary>
procedure ClearExpected(AList: TList<TScoredItem>);
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    mScored.Item.Expected := '';
    AList[mIndex] := mScored;
  end;
end;

/// <summary>Kürzt AList auf ARoom Einträge. Nahe Einträge (lokal, Parameter, eigene Mitglieder ohne geerbte,
/// eigene Unit) nie abschneiden: Bei Formularen mit Hunderten geerbten Mitgliedern verdrängten kurze geerbte
/// Namen sonst die eigenen Methoden mit längerem Namen. Die Reihenfolge bleibt.
/// </summary>
procedure KeepRoom(AList: TList<TScoredItem>; ARoom: Integer);
var
  mNear, mOthersLeft, mKept, mIndex: Integer;
  mScored: TScoredItem;
begin
  mNear := 0;
  for mIndex := 0 to AList.Count - 1 do
  begin
    if IsNearItem(AList[mIndex].Item) then
    begin
      Inc(mNear);
    end;
  end;
  mOthersLeft := Max(0, ARoom - mNear);
  mKept := 0;
  for mIndex := 0 to AList.Count - 1 do
  begin
    mScored := AList[mIndex];
    if IsNearItem(mScored.Item) then
    begin
      if mKept >= ARoom then
      begin
        Continue;
      end;
    end
    else if mOthersLeft > 0 then
    begin
      Dec(mOthersLeft);
    end
    else
    begin
      Continue;
    end;
    AList[mKept] := mScored;
    Inc(mKept);
  end;
  AList.Count := mKept;
end;

/// <summary>Sortiert die gesammelten Einträge, kürzt auf den Rest von MaxItems und leert die Liste.
/// AStaged: Teilergebnis; dann bleibt Expected stehen, weil spätere Stufen noch passende Einträge bringen
/// können (Atlas gruppiert erst, wenn einer passt).</summary>
function TCompletionCollector.TakeStage(AStaged: Boolean): TArray<TCompletionItem>;
var
  mRoom, mIndex: Integer;
begin
  MarkOwnConditions(Self);
  FList.Sort;
  if FAnyFits then
  begin
    OrderFitting(FList);
  end
  else if not AStaged then
  begin
    ClearExpected(FList);
  end;
  mRoom := Max(0, cCompletionMaxItems - FSent);
  if FList.Count > mRoom then
  begin
    FTruncated := True;
    KeepRoom(FList, mRoom);
  end;
  Result := nil;
  SetLength(Result, FList.Count);
  for mIndex := 0 to FList.Count - 1 do
  begin
    Result[mIndex] := FList[mIndex].Item;
    FSentNames.AddOrSetValue(UpperCase(FList[mIndex].Item.Name), True);
  end;
  Inc(FSent, FList.Count);
  FList.Clear;
end;

procedure TCompletionCollector.AddSameNameVariants;
var
  mScan: TSameNameScan;
  mUsed: TArray<string>;
  mRange: TTextRange;
  mVariant: TSameNameVariant;
begin
  if not FRequest.Settings.SameNameVariants or (FContext.Kind <> TCompletionContextKind.Scope) or
    (FRequest.Tree = nil) or (FRequest.Index = nil) then
  begin
    Exit;
  end;
  mScan := Default(TSameNameScan);
  mScan.Collector := Self;
  mScan.Active := TDictionary<string, Integer>.Create;
  mScan.Variants := TList<TSameNameVariant>.Create;
  try
    mScan.FindActive;
    if mScan.Active.Count = 0 then
    begin
      Exit;
    end;
    mScan.Own := TPascalUses.OwnName(FRequest.Tree.Tokens);
    SetLength(mScan.Units, FList.Count);
    SetLength(mScan.Hidden, FList.Count);
    mScan.Collect;
    mScan.MarkActive;
    mUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    mRange := TTextRange.Create(FRequest.Position.Line, FRequest.Position.Character - Length(FContext.Prefix),
      FRequest.Position.Line, FRequest.Position.Character);
    for mVariant in mScan.Variants do
    begin
      mScan.AddVariant(mVariant, mUsed, mRange);
    end;
  finally
    mScan.Spread;
    mScan.Variants.Free;
    mScan.Active.Free;
  end;
end;

procedure TCompletionCollector.AddHelpersFromOtherUnits(const ATypes: TArray<TResolvedSymbol>);
var
  mKnown: TDictionary<string, Boolean>;
  mUsed: TArray<string>;
  mOwn: string;
  mNames: TImportNameIndex;
  mEntry: TImportNameEntry;
  mUnitInfo: TUnitIndex;
  mHelper: TIndexSymbol;
  mEdit: TTextEdit;
  mDepth: Integer;
begin
  if Length(ATypes) = 0 then
  begin
    Exit;
  end;
  mKnown := KnownNames(Self);
  try
    mUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    mOwn := TPascalUses.OwnName(FRequest.Tree.Tokens);
    mNames := TImportNames.Current(FRequest.Index);
    for mEntry in mNames.Helpers do
    begin
      mUnitInfo := mNames.Units[mEntry.UnitPos];
      if HelperUnitSkipped(Self, mUnitInfo.UnitName, mOwn, mUsed) then
      begin
        Continue;
      end;
      mHelper := mUnitInfo.Symbols[mEntry.SymbolPos];
      mDepth := HelperDepth(mHelper, ATypes);
      if mDepth < 0 then
      begin
        Continue;
      end;
      if not TPascalUsesEdits.AddUnit(FRequest.Tree.Tokens, FContext.Offset, mUnitInfo.UnitName, #13#10, mEdit) then
      begin
        Exit;
      end;
      AddHelperMembers(Self, mUnitInfo, mHelper.Name, mDepth, mEdit, mKnown);
    end;
  finally
    mKnown.Free;
  end;
end;

procedure TCompletionCollector.AddKeywords(const AWords: TArray<string>);
var
  mWord: string;
begin
  for mWord in AWords do
  begin
    Add(mWord, '', cKindKeyword, cPenaltyKeyword, Default(TResolvedSymbol));
  end;
end;

procedure TCompletionCollector.MarkUsedShadows;
var
  mNames: TDictionary<string, Integer>;
  mShadows: TArray<TResolvedSymbol>;
  mShadow: TResolvedSymbol;
  mIndex: Integer;
  mText: string;
  mScored: TScoredItem;
begin
  mNames := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to FList.Count - 1 do
    begin
      if ((FList[mIndex].Item.Scope >= 1) and (FList[mIndex].Item.Scope <= 4)) or (FList[mIndex].Item.Scope = 6) then
      begin
        mNames.AddOrSetValue(UpperCase(FList[mIndex].Item.Name), mIndex);
      end;
    end;
    if mNames.Count = 0 then
    begin
      Exit;
    end;
    FRequest.Resolver.Candidates.NameFilter :=
      function(const AName: string): Boolean
      begin
        Result := mNames.ContainsKey(UpperCase(AName));
      end;
    try
      mShadows := FRequest.Resolver.Candidates.UsedScopeShadows;
    finally
      FRequest.Resolver.Candidates.NameFilter := nil;
    end;
    for mShadow in mShadows do
    begin
      if mNames.TryGetValue(UpperCase(mShadow.Name), mIndex) then
      begin
        mScored := FList[mIndex];
        mText := mShadow.ShadowText;
        if not MatchText(mText, mScored.Item.Hides) then
        begin
          mScored.Item.Hides := mScored.Item.Hides + [mText];
          FList[mIndex] := mScored;
        end;
      end;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TCompletionCollector.SetNameFilter(AOn: Boolean);
begin
  if AOn and (FContext.Prefix <> '') then
  begin
    FRequest.Resolver.Candidates.NameFilter := PrefixFilter(FContext.Prefix, FRequest.Matching);
  end
  else
  begin
    FRequest.Resolver.Candidates.NameFilter := nil;
  end;
end;

procedure TCompletionCollector.SetAdmit(const AAdmit: TCompletionAdmitFunc);
begin
  FAdmit := AAdmit;
end;

procedure TCompletionCollector.SendStage;
var
  mItems: TArray<TCompletionItem>;
begin
  if not Assigned(FOnPartial) or (FList.Count = 0) then
  begin
    Exit;
  end;
  mItems := TakeStage(True);
  if Length(mItems) > 0 then
  begin
    FOnPartial(mItems);
  end;
end;

function TCompletionCollector.Finish(out AIncomplete: Boolean): TArray<TCompletionItem>;
begin
  Result := TakeStage(FSent > 0);
  AIncomplete := FTruncated or FImportsCapped or
    ((FContext.Kind = TCompletionContextKind.Scope) and (Length(FContext.Prefix) < cCompletionMinImportPrefix));
end;

initialization
  TAtlasTextTables.Add('Lsp.CompletionCollector', cTexts);

end.
