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
  Atlas.Common.Index.UnitFrameworks,
  Lsp.Completion.TypeFit,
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
    // Getter, Setter und Felder hinter read/write der Properties unter den Kandidaten: Name (Großbuchstaben) →
    // Property.
    FAccessors: TDictionary<string, string>;
    // Mitglieder eines fremden Objekts (CheckBox1., nicht Self.): geschützte stehen hinter öffentlichen.
    FForeign: Boolean;
    // Typ-Einträge zum erwarteten Typ (#3233); Indexsymbol des gerade geprüften Imports.
    FTypeFit: TCompletionTypeFit;
    FImportType: TResolvedSymbol;
    // Framework des Projekts für die Vorschläge aus anderen Units (#3503); erst beim ersten Bedarf ermittelt.
    FFramework: TUnitFramework;
    FFrameworkKnown: Boolean;
    function MemberFits(const AMember: TResolvedSymbol; out AExact: Boolean): Boolean; overload;
    function MemberFits(const AMember: TResolvedSymbol): Boolean; overload;
    procedure NoteAccessors(const ACandidates: TArray<TResolvedSymbol>);
    procedure MarkRank(const ASymbol: TResolvedSymbol; var AItem: TCompletionItem);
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
    /// Ein passender Eintrag oder einer mit ContainsVia (#3233) hält die Gruppierung.</summary>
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
    /// <summary>Passt die Unit AUnitName zum Framework des Projekts (keine FMX-Units im VCL-Projekt)?</summary>
    function UnitFits(const AUnitName: string): Boolean;
    /// <summary>Lässt der Vorfilter von SetAdmit ASymbol aus AUnitInfo zu? Ohne Vorfilter immer.</summary>
    function Admits(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Units aus den uses der Datei; beim ersten Bedarf ermittelt (#490).</summary>
    function UsedUnits: TArray<string>;
    /// <summary>Anfrage, Kontext am Cursor, erwarteter Typ ('' ohne) und Name der eigenen Unit, für die Teile des
    /// Sammlers.</summary>
    property Request: TCompletionRequest read FRequest;
    property Context: TCompletionContext read FContext;
    property Expected: string read FExpected;
    property OwnUnit: string read FOwnUnit;
    /// <summary>Bewertete Einträge der laufenden Stufe (gleichnamige Varianten, #475).</summary>
    property Items: TList<TScoredItem> read FList;
    /// <summary>Grundtyp je Typname (klein geschrieben) für die Typkonvertierung (#490).</summary>
    property BaseTypes: TDictionary<string, string> read FBaseTypes;
    /// <summary>Indexsymbol des gerade geprüften Imports (#3233); Empty außerhalb.</summary>
    property ImportType: TResolvedSymbol read FImportType write FImportType;
    /// <summary>Vorschläge aus anderen Units auf cCompletionMaxImportItems gekappt.</summary>
    property ImportsCapped: Boolean read FImportsCapped write FImportsCapped;
  end;

/// <summary>Eintrag aus dem nächsten Gültigkeitsbereich: lokal, Parameter, eigenes Mitglied (nicht geerbt)
/// oder eigene Unit; solche Einträge fallen beim Kürzen auf MaxItems nie heraus.</summary>
function IsNearItem(const AItem: TCompletionItem): Boolean;
/// <summary>Vorfilter des Resolvers (#616): nur Namen, die zu APrefix passen. GetEnumerator bleibt, weil die
/// Postfix-Vorlagen daran erkennen, ob der Typ aufzählbar ist; Add verwirft ihn ohne Treffer wieder.</summary>
function PrefixFilter(const APrefix: string; AMatching: TCompletionMatching): TCandidateNameFilter;

/// <summary>Namen der Liste und der schon gesendeten Einträge, groß geschrieben. Der Aufrufer gibt frei.
/// </summary>
function KnownNames(ACollector: TCompletionCollector): TDictionary<string, Boolean>;

/// <summary>Passt die Symbolart AKind zum Filter der Anfrage (an Typpositionen nur Typen)?</summary>
function KindAllowed(ACollector: TCompletionCollector; AKind: TIndexSymbolKind): Boolean;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Completion.FuzzyMatch,
  Atlas.Common.Pascal.TypeConversions,
  Atlas.Common.Pascal.TypeTexts,
  Atlas.Common.Pascal.PropertyAccessors,
  Atlas.Common.Completion.SymbolKinds,
  Lsp.CompletionCollector.Conversions,
  Lsp.CompletionCollector.Imports,
  Lsp.CompletionCollector.SameNames,
  Lsp.CompletionCollector.Ordering;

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
  FAccessors := TDictionary<string, string>.Create;
  FForeign := (AContext.Kind = TCompletionContextKind.Member) and
    not ((Length(AContext.Names) = 1) and SameText(AContext.Names[0], 'Self'));
  FTypeFit := TCompletionTypeFit.Create(ARequest, AContext, AExpected);
  FBaseTypes := TDictionary<string, string>.Create;
  FSentNames := TDictionary<string, Boolean>.Create;
  FList := TList<TScoredItem>.Create(TScoredItemComparer.Create);
end;

destructor TCompletionCollector.Destroy;
begin
  FList.Free;
  FSentNames.Free;
  FBaseTypes.Free;
  FAccessors.Free;
  FDescends.Free;
  FTypeFit.Free;
  inherited;
end;

function TCompletionCollector.MemberFits(const AMember: TResolvedSymbol; out AExact: Boolean): Boolean;
var
  mTypeText, mActualBase, mExpectedBase: string;
  mCheckDescent: Boolean;
begin
  AExact := False;
  // Typ des Werts: Variablen, Felder, Eigenschaften, Funktionsergebnis; Aufzählungswerte über ihren Typ.
  if AMember.SymbolKind = TIndexSymbolKind.EnumMember then
  begin
    mTypeText := AMember.Container;
  end
  else if AMember.IsType then
  begin
    // Typ-Eintrag (#3233): MarkTypeEntry stuft abstrakte Klassen als lose passend zurück.
    Result := FTypeFit.TypeEntryFits(AMember);
    AExact := Result;
    Exit;
  end
  else
  begin
    mTypeText := AMember.TypeName;
  end;
  Result := TypeFits(mTypeText, FExpected, mCheckDescent);
  // Genau der erwartete Typ; Familie (Integer zu Int64) und Nachfahren passen nur lose.
  AExact := Result and (PlainType(mTypeText) = PlainType(FExpected));
  if not Result then
  begin
    // Alias eines eingebauten Typs (TCaption = type string, Text zu string): wie der Grundtyp, genau passend, wenn
    // beide denselben Grundtyp haben. Nur bei erwartetem eingebauten Typ; Klassen löst das nicht auf.
    mExpectedBase := BaseTypeOf(Self, FExpected);
    if KnownBaseType(mExpectedBase) then
    begin
      mActualBase := BaseTypeOf(Self, mTypeText);
      Result := TypeFits(mActualBase, mExpectedBase, mCheckDescent);
      AExact := Result and (PlainType(mActualBase) = PlainType(mExpectedBase));
    end;
  end;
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

function TCompletionCollector.MemberFits(const AMember: TResolvedSymbol): Boolean;
var
  mExact: Boolean;
begin
  Result := MemberFits(AMember, mExact);
end;

/// <summary>Bereichsstufe (#488) für einen Eintrag aus AMember; 0 ohne Symbol oder nach einem Punkt.</summary>
function ScopeOf(ACollector: TCompletionCollector; const AMember: TResolvedSymbol; out AUnitName: string): Integer;
begin
  AUnitName := '';
  // Bereichsstufe nur im Gültigkeitsbereich, nicht nach einem Punkt (#488).
  Result := 0;
  if (ACollector.Context.Kind <> TCompletionContextKind.Scope) or (AMember.Name = '') then
  begin
    Exit;
  end;
  if AMember.WithOrigin <> '' then
  begin
    // Mitglied eines with-Objekts (#481), auch wenn es zur eigenen Klasse gehört (with Self do); abgeschaltet
    // ohne Angabe statt einer falschen.
    if ACollector.Request.Settings.WithOrigin then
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
  else if (ACollector.OwnUnit <> '') and SameText(AMember.UnitName, ACollector.OwnUnit) then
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
      ACollector.Request.Resolver.Queries.UnqualifyType(Copy(mBinding, Pos('=', mBinding) + 1, MaxInt),
      ACollector.OwnUnit)];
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
  mExact: Boolean;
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
  mExact := False;
  // Importe (#3233) bringen ihr Indexsymbol mit; das Skelett ASymbol kennt die Typ-Art nicht.
  mType := ASymbol;
  if FImportType.Name <> '' then
  begin
    mType := FImportType;
  end;
  // Das Ziel der Zuweisung selbst (gleiche Deklaration) passt nicht: "mList := mList" ist sinnlos.
  mScored.Item.Fits := (FExpected <> '') and (ASymbol.Name <> '') and MemberFits(mType, mExact) and
    not FTypeFit.ExcludesValue(ASymbol);
  if mScored.Item.Fits then
  begin
    FAnyFits := True;
    mScored.Item.FitsLoosely := not mExact;
    if mType.IsType then
    begin
      FTypeFit.MarkTypeEntry(mType, mScored.Item);
    end;
  end;
  // Verlauf der Routine (#3248): freigegeben, zuletzt verwendet, angelegt, Owner.
  FTypeFit.Flow.MarkValue(ASymbol, mScored.Item);
  MarkRank(ASymbol, mScored.Item);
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
  // Passende und die Gruppe „Enthält …“ (#3233) halten die Gruppierung.
  if AItem.Fits or (AItem.ContainsVia <> '') then
  begin
    FAnyFits := True;
  end;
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
    SameText(AItem.SourceFile, ACollector.Request.FileName));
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
  if (ACollector.Request.Index = nil) or
    not ACollector.Request.Index.FindFile(ACollector.Request.FileName, mOwn) then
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

function KindAllowed(ACollector: TCompletionCollector; AKind: TIndexSymbolKind): Boolean;
begin
  Result := (ACollector.Context.Filter <> TCompletionFilter.Types) or (AKind in cIndexTypeKinds);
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

procedure TCompletionCollector.NoteAccessors(const ACandidates: TArray<TResolvedSymbol>);
var
  mCandidate: TResolvedSymbol;
  mName: string;
begin
  for mCandidate in ACandidates do
  begin
    if mCandidate.SymbolKind = TIndexSymbolKind.Property_ then
    begin
      for mName in TPropertyAccessors.Names(mCandidate.Signature) do
      begin
        // Ein Getter für zwei Properties (Items/Default): die erste genügt für die Reihenfolge.
        FAccessors.TryAdd(UpperCase(mName), mCandidate.Name);
      end;
    end;
  end;
end;

procedure TCompletionCollector.MarkRank(const ASymbol: TResolvedSymbol; var AItem: TCompletionItem);
var
  mProperty: string;
begin
  if ASymbol.Name = '' then
  begin
    Exit;
  end;
  if (ASymbol.SymbolKind <> TIndexSymbolKind.Property_) and FAccessors.TryGetValue(UpperCase(ASymbol.Name),
    mProperty) and not SameText(mProperty, ASymbol.Name) then
  begin
    AItem.AccessorOf := mProperty;
  end;
  AItem.Restricted := FForeign and (ASymbol.Visibility in [TIndexVisibility.Protected,
    TIndexVisibility.StrictProtected, TIndexVisibility.Private, TIndexVisibility.StrictPrivate]);
  AItem.Deprecated := MatchText('deprecated', ASymbol.Directives);
end;

procedure TCompletionCollector.AddCandidates(const ACandidates: TArray<TResolvedSymbol>);
var
  mCandidate: TResolvedSymbol;
begin
  // Vor dem ersten Eintrag: Ein Getter kann vor seiner Property stehen.
  NoteAccessors(ACandidates);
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
  mItem: TCompletionItem;
  mScore: Integer;
  mName: string;
begin
  mName := AObject.Name + '.' + AMember.Name;
  mScore := MatchScore(mName, ACollector.Context.Prefix, ACollector.Request.Matching);
  if mScore = TFuzzyMatch.cNoMatch then
  begin
    Exit;
  end;
  mItem := Default(TCompletionItem);
  FillFromSymbol(ACollector, AMember, mItem);
  mItem.Name := mName;
  mItem.InsertText := TPascalLexer.SourceName(AObject.Name) + '.' + TPascalLexer.SourceName(AMember.Name);
  mItem.Detail := AMember.TypeName;
  mItem.Kind := CompletionKindOf(AMember.SymbolKind);
  mItem.Scope := ScopeOf(ACollector, AObject, mItem.UnitName);
  mItem.Expected := ACollector.Expected;
  mItem.ContainsVia := AMember.Name;
  if (ACollector.Request.Matching = TCompletionMatching.Fuzzy) and
    not mName.StartsWith(ACollector.Context.Prefix, True) then
  begin
    mItem.FilterText := ACollector.Context.Prefix;
  end;
  ACollector.AddItem(mItem, mScore);
end;

/// <summary>Mitglieder von AObject, die zum erwarteten Typ passen (#3233), je Typname in AByType gemerkt: Memo1
/// und Memo2 lösen TMemo nur einmal auf. False, wenn schon cMaxContainers Typen aufgelöst sind.</summary>
function FittingMembers(ACollector: TCompletionCollector; const AObject: TResolvedSymbol;
  AByType: TDictionary<string, TArray<TResolvedSymbol>>; out AFitting: TArray<TResolvedSymbol>): Boolean;
const
  // Höchstzahl der Objekttypen, deren Mitglieder aufgelöst werden.
  cMaxContainers = 20;
var
  mMember: TResolvedSymbol;
  mFitting: TArray<TResolvedSymbol>;
begin
  AFitting := nil;
  if AByType.TryGetValue(LowerCase(AObject.TypeName), mFitting) then
  begin
    AFitting := mFitting;
    Exit(True);
  end;
  if AByType.Count >= cMaxContainers then
  begin
    Exit(False);
  end;
  for mMember in ACollector.Request.Resolver.Candidates.MemberCandidates(ACollector.Request.Tree,
    ACollector.Request.FileName, [AObject.Name], ACollector.Context.Offset) do
  begin
    if IsContainedMember(mMember, ACollector.Request.FileName) and ACollector.MemberFits(mMember) then
    begin
      AFitting := AFitting + [mMember];
    end;
  end;
  AByType.Add(LowerCase(AObject.TypeName), AFitting);
  Result := True;
end;

procedure TCompletionCollector.AddContained(const ACandidates: TArray<TResolvedSymbol>);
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
  mByType := TDictionary<string, TArray<TResolvedSymbol>>.Create;
  try
    for mObject in ACandidates do
    begin
      if not IsContainer(mObject) or
        (MatchScore(mObject.Name, FContext.Prefix, FRequest.Matching) = TFuzzyMatch.cNoMatch) or MemberFits(mObject) or
        not FittingMembers(Self, mObject, mByType, mFitting) then
      begin
        Continue;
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
  if (FRequest.Index = nil) or (FRequest.Tree = nil) or not FTypeFit.ExpectedTarget(mTarget) then
  begin
    Exit;
  end;
  mWanted := TDictionary<string, Boolean>.Create;
  try
    // Nur die Namensschlüssel (ohne "UNIT|"); Add prüft die Passung je Unit.
    for mKey in FTypeFit.DescendantKeys.Keys do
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

function TCompletionCollector.Admits(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
begin
  Result := not Assigned(FAdmit) or FAdmit(TResolvedSymbol.FromIndex(AUnitInfo, ASymbol));
end;

function TCompletionCollector.UsedUnits: TArray<string>;
begin
  if not FUsedReady then
  begin
    FUsed := TPascalUses.UsedUnits(FRequest.Tree.Tokens);
    FUsedReady := True;
  end;
  Result := FUsed;
end;

function TCompletionCollector.Finish(out AIncomplete: Boolean): TArray<TCompletionItem>;
begin
  Result := TakeStage(FSent > 0);
  AIncomplete := FTruncated or FImportsCapped or
    ((FContext.Kind = TCompletionContextKind.Scope) and (Length(FContext.Prefix) < cCompletionMinImportPrefix));
end;

end.
