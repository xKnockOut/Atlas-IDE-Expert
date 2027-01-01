/// <summary>Regeln, nach denen Deklaration und Rumpf zusammenpassen, und weitere Deklarationsregeln.</summary>
/// <remarks>
/// Deklaration und Rumpf passen nicht zusammen (#124):
///   declared-not-implemented   Methode im Typ ohne Rumpf (sonst erst E2065)
///   implemented-not-declared   Rumpf TFoo.Bar ohne Deklaration im Typ
///   signature-mismatch         Rumpf und Deklaration gleichen Namens mit
///                              abweichendem Kopf (#996, wie E2037): Parameter
///                              (Anzahl, Name, Typ, const/var/out), Ergebnistyp,
///                              procedure/function, Aufrufkonvention; ebenso
///                              eine Routine im interface-Teil und ihr Rumpf
///                              (#1380, Cm.E2037), wenn der Name eindeutig ist,
///                              ohne overload und external, und der Rumpf nicht
///                              die Kurzform ohne Parameter und Ergebnis hat
///   interface-not-implemented  Klasse nennt ein Interface, dem Methoden fehlen,
///                              bzw. Zuordnung IFoo.Bar = Baz für ein nicht
///                              genanntes Interface (wie E2265). Geerbte
///                              Methoden, Zuordnungen und implements zählen;
///                              bricht die Kette der Vorfahrklassen ab, bleibt
///                              die Regel still (TNameResolver.Queries.
///                              MissingInterfaceMembers mit AComplete)
///   field-after-method         Feld nach Methode oder Property im selben
///                              Abschnitt (#986, wie E2169); Korrektur:
///                              Feld an den Anfang verschieben oder var davor
///   overload-directive-missing Gleichnamige Routinen bzw. Methoden eines
///                              Bereichs ohne overload (#987, wie E2254,
///                              E2267) oder mit gleichen Parametern (E2252,
///                              E2301); Korrektur: overload; anhängen
///   duplicate-declaration      Bezeichner im selben Bereich zweimal deklariert
///                              (#988, wie E2004): Parameter und lokale
///                              Deklarationen, Mitglieder eines Typs, die Unit
///                              über interface und implementation, uses
///                              (#1000, wie E2291)
///   variant-record-managed-field
///                              Verwalteter Typ im varianten Teil eines Records
///                              (#1071): String, dynamisches Array, Interface,
///                              Variant oder Record mit solchen Feldern (wie
///                              E2154), verwalteter Record mit class operator
///                              Initialize/Finalize (wie E2418), Typparameter
///                              ohne Einschränkung (wie E2569); ebenso hinter
///                              file of (wie E2155, E2417). Typen über Datei und
///                              Index (Rules.Internals.ManagedTypes), unbekannte bleiben
///                              still. Korrekturen: Feld in den festen Teil vor
///                              case, ShortString, record-Einschränkung
///   type-too-large             Statisches Array oder Record ab 2 GB (#1083, wie
///                              E2100), Instanz eines generischen Typs der Datei
///                              ab 2 GB (wie E2543). Die Größe ist eine untere
///                              Grenze aus den Deklarationen (Grenzen über
///                              Semantics.OrdinalConstants, Konstanten und
///                              Aufzählungen der Datei, Records aus dem Index);
///                              Unbekanntes zählt 0. Gemeldet wird nur der
///                              innerste Typ, der die Grenze überschreitet.
///                              E2419 (1 MB) gilt nur für Delphi für .NET.
///   default-parameter          Parameter mit Vorgabewert (#976, Standard aus);
///                              Korrektur: je weggelassenem Standardparameter
///                              eine Überladung, die mit dem Vorgabewert
///                              weiterreicht
///
/// Den Abgleich (auch über Überladungen) und die Korrekturen liefert Editing über
/// TCheckRefactorings.Completion (Host-Adapter Adapters.Checks.Refactorings):
/// Unmatched aus #42, Paare mit abweichendem Kopf über Pairs; ohne diesen
/// Eintrag schweigen die drei Regeln. Die
/// drei Regeln teilen sich eine Zuordnung je Datei über den Ableitungscache,
/// statt sie je Regel und je Methode neu zu bilden (#1477). signature-mismatch
/// meldet nur abweichende Köpfe, die beiden anderen Regeln finden fehlende
/// Namen. Abstrakte, externe und forward-Methoden, Interfaces und generische
/// Typen erzeugen keinen Treffer. Methoden innerhalb von {$IF…}-Blöcken werden
/// übergangen, weil der Syntaxbaum auch inaktive Zweige enthält. Bindet die
/// Datei Include-Dateien ein, können dort Rümpfe stehen: dann nur mittlere
/// Konfidenz (höchstens Warnung; Declarations.Includes). field-after-method
/// liegt in Declarations.FieldOrder.
///
/// Korrekturen: "Rumpf erzeugen" (#42) bzw. "Deklaration ergänzen" im
/// private-Abschnitt; bei signature-mismatch "Implementierung an die
/// Deklaration angleichen" und als zweite Aktion umgekehrt (#100).
/// </remarks>
unit Rules.Internals.Builtin.Declarations;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Internals.Registry,
  Atlas.Common.Semantics.TypeIdentity,
  Rules.Internals.Builtin.Declarations.Overloads,
  Rules.Internals.Builtin.Declarations.Duplicates,
  Rules.Internals.Builtin.Declarations.TypeSizes,
  Rules.Internals.Builtin.Declarations.VariantRecords,
  Rules.Internals.Builtin.Declarations.Defaults,
  Rules.Internals.Builtin.Declarations.FieldOrder,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Vergleicht den Typ ADeclType der Deklaration mit dem Typ ABodyType des Rumpfs (#1324).</summary>
  TSignatureTypeMatch = reference to function(const ADeclType, ABodyType: string): TTypeMatch;

  TDeclaredNotImplementedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TImplementedNotDeclaredRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TInterfaceNotImplementedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Interfaces, die eine Property der Klasse mit implements übernimmt (Token im Bereich ARange).</summary>
    class function Delegated(const ATokens: TArray<TPascalToken>; const ARange: TTextRange): TArray<string>; static;
  end;

  TSignatureMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Abweichungen des Rumpfs ABody von der Deklaration ADeclaration, z. B. "Betrag ohne const",
    /// "Datum TDateTime statt TDate"; leer, wenn die Köpfe gleich sind. Typen vergleicht AMatch (#1324). Nur
    /// sicher verschiedene Typen zählen als Abweichung.</summary>
    class function Differences(const ADeclaration, ABody: TSignatureShape;
      const AMatch: TSignatureTypeMatch): TArray<string>; static;
  end;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.FieldOrder.</summary>
  TFieldAfterMethodRule = Rules.Internals.Builtin.Declarations.FieldOrder.TFieldAfterMethodRule;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.Overloads.</summary>
  TOverloadDirectiveMissingRule = Rules.Internals.Builtin.Declarations.Overloads.TOverloadDirectiveMissingRule;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.Duplicates.</summary>
  TDuplicateDeclarationRule = Rules.Internals.Builtin.Declarations.Duplicates.TDuplicateDeclarationRule;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.TypeSizes.</summary>
  TTypeTooLargeRule = Rules.Internals.Builtin.Declarations.TypeSizes.TTypeTooLargeRule;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.VariantRecords.</summary>
  TVariantRecordManagedFieldRule =
    Rules.Internals.Builtin.Declarations.VariantRecords.TVariantRecordManagedFieldRule;

  /// <summary>Liegt in Rules.Internals.Builtin.Declarations.Defaults.</summary>
  TDefaultParameterRule = Rules.Internals.Builtin.Declarations.Defaults.TDefaultParameterRule;

const
  cFieldAfterMethodRuleId = Rules.Internals.Builtin.Declarations.FieldOrder.cFieldAfterMethodRuleId;
  cDuplicateDeclarationRuleId = Rules.Internals.Builtin.Declarations.Duplicates.cDuplicateDeclarationRuleId;
  cOverloadDirectiveMissingRuleId = Rules.Internals.Builtin.Declarations.Overloads.cOverloadDirectiveMissingRuleId;

/// <summary>Trägt die 10 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterDeclarationRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.ClassActions.Contract,
  Atlas.Common.Checks.Contract.Refactorings,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.MethodText,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Derived,
  Rules.Internals.Builtin.Declarations.Shared,
  Rules.Internals.Builtin.Declarations.Includes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Related,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TDeclarationsText = (NotImplementedTitle, NotImplemented, NoDeclTitle, AddDeclaration, NoDecl, InterfaceTitle,
    Differs, MissingOne, MissingMany, NotInList, MismatchTitle, WithoutModifier, WithModifier, InsteadOf,
    NoTypeInstead, InsteadOfNoType, Instead, ParamCount, ResultInstead, DiffersFrom, BodyHere);

const
  cTexts: array[TDeclarationsText] of TAtlasText = (
    (De: 'Methode ist deklariert, aber nicht implementiert'; En: 'Method is declared but not implemented'),
    (De: '"%s.%s" ist deklariert, aber nicht implementiert'; En: '"%s.%s" is declared but not implemented'),
    (De: 'Methodenrumpf ohne Deklaration im Typ'; En: 'Method body without declaration in the type'),
    (De: 'Deklaration von %s in %s ergänzen'; En: 'Add declaration of %s to %s'),
    (De: '"%s.%s" hat keine passende Deklaration in %s'; En: '"%s.%s" has no matching declaration in %s'),
    (De: 'Interface-Methode fehlt in der Klasse (wie E2291)'; En: 'Interface method missing in the class (like E2291)'),
    (De: '%s weicht von der Deklaration in %s ab (wie E2211).';
     En: '%s differs from the declaration in %s (like E2211).'),
    (De: '%s fehlt in %s (wie E2291).'; En: '%s is missing in %s (like E2291).'),
    (De: '%s fehlen in %s (wie E2291).'; En: '%s are missing in %s (like E2291).'),
    (De: '%s steht nicht in der Interface-Liste von %s (wie E2265).';
     En: '%s is not in the interface list of %s (like E2265).'),
    (De: 'Implementierung weicht von der Deklaration ab (wie E2037)';
     En: 'Implementation differs from the declaration (like E2037)'),
    (De: '%s ohne %s'; En: '%s without %s'),
    (De: '%s mit %s'; En: '%s with %s'),
    (De: '%s %s statt %s'; En: '%s %s instead of %s'),
    (De: '%s ohne Typ statt %s'; En: '%s without type instead of %s'),
    (De: '%s %s statt ohne Typ'; En: '%s %s instead of without type'),
    (De: '%s statt %s'; En: '%s instead of %s'),
    (De: '%d statt %d Parameter'; En: '%d instead of %d parameters'),
    (De: 'Ergebnis %s statt %s'; En: 'result %s instead of %s'),
    (De: '%s weicht von der Deklaration ab: %s (wie E2037).'; En: '%s differs from the declaration: %s (like E2037).'),
    (De: 'hier käme der Rumpf'; En: 'the body would go here'));

{$SCOPEDENUMS OFF}

/// <summary>Beginnt die Direktive AText (groß geschrieben) einen {$IF…}-Block?</summary>
function IsIfStart(const AText: string): Boolean;
begin
  Result := StartsStr('{$IF', AText) or StartsStr('(*$IF', AText);
end;

/// <summary>Beendet die Direktive AText (groß geschrieben) einen {$IF…}-Block?</summary>
function IsIfEnd(const AText: string): Boolean;
begin
  Result := StartsStr('{$ENDIF', AText) or StartsStr('{$IFEND', AText) or StartsStr('(*$ENDIF', AText) or
    StartsStr('(*$IFEND', AText);
end;

/// <summary>Markiert die Zeilen AFrom bis ATo.</summary>
procedure MarkLines(var ALines: TArray<Boolean>; AFrom, ATo: Integer);
var
  mLine: Integer;
begin
  for mLine := AFrom to ATo do
  begin
    ALines[mLine] := True;
  end;
end;

/// <summary>Zeilen innerhalb von {$IF…}…{$ENDIF}: Element I gilt für Zeile I.</summary>
function ConditionalLines(const AContext: TRuleContext): TArray<Boolean>;
var
  mToken: TPascalToken;
  mText: string;
  mDepth, mLastLine, mStartLine: Integer;
begin
  mLastLine := 0;
  for mToken in AContext.Tree.Tokens do
  begin
    mLastLine := mToken.EndPos.Line;
  end;
  SetLength(Result, mLastLine + 1);
  mDepth := 0;
  mStartLine := 0;
  for mToken in AContext.Tree.Tokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      Continue;
    end;
    mText := UpperCase(mToken.Text);
    if IsIfStart(mText) then
    begin
      if mDepth = 0 then
      begin
        mStartLine := mToken.StartPos.Line;
      end;
      Inc(mDepth);
    end
    else if (mDepth > 0) and IsIfEnd(mText) then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        MarkLines(Result, mStartLine, mToken.EndPos.Line);
      end;
    end;
  end;
  // Nicht geschlossener Block: bis zum Dateiende.
  if mDepth > 0 then
  begin
    MarkLines(Result, mStartLine, mLastLine);
  end;
end;

function IsConditional(const ALines: TArray<Boolean>; const AMethod: TUnmatchedMethod): Boolean;
var
  mLine: Integer;
begin
  mLine := AMethod.Symbol.Range.StartPos.Line;
  Result := (mLine >= 0) and (mLine <= High(ALines)) and ALines[mLine];
end;

/// <summary>AFix als gleichrangige Alternative markieren, wenn schon andere Korrekturen vorliegen.</summary>
function Alternative(const AFix: TRuleFix; AIsAlternative: Boolean): TRuleFix;
begin
  Result := AFix;
  Result.Alternative := AIsAlternative;
end;

function Confidence(const AContext: TRuleContext): TRuleConfidence;
begin
  if TDeclarationIncludes.HasIncludes(AContext) then
  begin
    Result := TRuleConfidence.Medium;
  end
  else
  begin
    Result := TRuleConfidence.High;
  end;
end;

type
  /// <summary>Hält die Zuordnung im Ableitungscache, der nur Objekte kennt.</summary>
  TCompletionScanHolder = class
  public
    Scan: ICheckClassCompletionScan;
  end;

/// <summary>Holder mit der Zuordnung aus Editing (TCheckRefactorings.Completion); Scan nil ohne Eintrag.</summary>
function NewScanHolder(const AContext: TRuleContext; const AUnit: TUnitIndex): TCompletionScanHolder;
begin
  Result := TCompletionScanHolder.Create;
  if AContext.Refactorings.Completion <> nil then
  begin
    Result.Scan := AContext.Refactorings.Completion.Scan(AContext.Text, TSyntaxTree.HandleOf(AContext.Tree), AUnit,
      AContext.ClassCompletion, AContext.Formatting);
  end;
end;

/// <summary>Klassenvervollständigung der Datei aus dem Ableitungscache: Die drei Regeln declared-not-implemented,
/// implemented-not-declared und signature-mismatch ordnen Deklarationen und Rümpfe nur einmal je Lauf zu (#1477).
/// ACache in einer lokalen Variablen halten, solange das Ergebnis benutzt wird.</summary>
function CompletionScan(const ACache: IRuleDerivedCache; const AContext: TRuleContext): ICheckClassCompletionScan;
var
  mContext: TRuleContext;
  mUnit: TUnitIndex;
begin
  mContext := AContext;
  mUnit := TRuleDerived.UnitIndex(ACache, AContext);
  Result := TRuleDerived.Get<TCompletionScanHolder>(ACache, 'rules.classCompletion',
    function: TCompletionScanHolder
    begin
      Result := NewScanHolder(mContext, mUnit);
    end).Scan;
end;

{ TDeclaredNotImplementedRule }

function TDeclaredNotImplementedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('declared-not-implemented', TRuleSeverity.Error,
    cTexts[TDeclarationsText.NotImplementedTitle].Text);
end;

procedure TDeclaredNotImplementedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLines: TArray<Boolean>;
  mCache: IRuleDerivedCache;
  mScan: ICheckClassCompletionScan;
  mMethod: TUnmatchedMethod;
  mAction: TCodeAction;
  mFixes: TArray<TRuleFix>;
  mPlaces: TArray<TRuleRelated>;
  mLevel: TRuleConfidence;
  mIncluded: TStringList;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLines := ConditionalLines(AContext);
  mLevel := Confidence(AContext);
  mCache := TRuleDerived.Open(AContext);
  mScan := CompletionScan(mCache, AContext);
  if mScan = nil then
  begin
    Exit;
  end;
  mIncluded := TDeclarationIncludes.Bodies(AContext);
  try
    for mMethod in mScan.Unmatched do
    begin
      if not mMethod.Declared or IsConditional(mLines, mMethod) or mScan.InPair(mMethod) or
        (mIncluded.IndexOf(TDeclarationIncludes.BodyKey(mMethod.TypeName, mMethod.Symbol.Name)) >= 0) then
      begin
        Continue;
      end;
      mFixes := nil;
      mPlaces := nil;
      if mScan.MissingBodies(mMethod.Symbol.SelectionRange.StartPos, mAction) then
      begin
        mFixes := [TRuleFix.Create(mAction.Title, mAction.Edits)];
        // Die Einfügestelle des Rumpfs ist die weitere Stelle (#2569).
        if mAction.Edits <> nil then
        begin
          mPlaces := [TRuleRelatedPlaces.Place(AContext.FileName,
            TTextRange.Create(mAction.Edits[0].Range.StartPos, mAction.Edits[0].Range.StartPos),
            cTexts[TDeclarationsText.BodyHere].Text)];
        end;
      end;
      TRuleRelatedPlaces.Add(AReport, mMethod.Symbol.SelectionRange, cTexts[TDeclarationsText.NotImplemented].Fmt(
        [mMethod.TypeName, mMethod.Symbol.Name]), mLevel, mFixes, mPlaces);
    end;
  finally
    mIncluded.Free;
  end;
end;

{ TImplementedNotDeclaredRule }

function TImplementedNotDeclaredRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('implemented-not-declared', TRuleSeverity.Error,
    cTexts[TDeclarationsText.NoDeclTitle].Text);
end;

procedure TImplementedNotDeclaredRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLines: TArray<Boolean>;
  mCache: IRuleDerivedCache;
  mScan: ICheckClassCompletionScan;
  mMethod: TUnmatchedMethod;
  mEdit: TTextEdit;
  mFixes: TArray<TRuleFix>;
  mLevel: TRuleConfidence;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLines := ConditionalLines(AContext);
  mLevel := Confidence(AContext);
  mCache := TRuleDerived.Open(AContext);
  mScan := CompletionScan(mCache, AContext);
  if mScan = nil then
  begin
    Exit;
  end;
  for mMethod in mScan.Unmatched do
  begin
    if mMethod.Declared or IsConditional(mLines, mMethod) or mScan.InPair(mMethod) then
    begin
      Continue;
    end;
    mFixes := nil;
    if mScan.AddDeclaration(mMethod, mEdit) then
    begin
      mFixes := [TRuleFix.Create(cTexts[TDeclarationsText.AddDeclaration].Fmt([mMethod.Symbol.Name,
        mMethod.TypeName]), [mEdit])];
    end;
    AReport.Add(mMethod.Symbol.SelectionRange, cTexts[TDeclarationsText.NoDecl].Fmt(
      [mMethod.TypeName, mMethod.Symbol.Name, mMethod.TypeName]), mLevel, mFixes);
  end;
end;

{ TInterfaceNotImplementedRule }

function TInterfaceNotImplementedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('interface-not-implemented', TRuleSeverity.Error,
    cTexts[TDeclarationsText.InterfaceTitle].Text);
end;

/// <summary>Steht im Token AIndex ein implements innerhalb der Zeilen von ARange?</summary>
function ImplementsAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; const ARange: TTextRange): Boolean;
begin
  Result := (ATokens[AIndex].StartPos.Line >= ARange.StartPos.Line) and
    (ATokens[AIndex].EndPos.Line <= ARange.EndPos.Line) and SameText(ATokens[AIndex].Text, 'implements') and
    (ATokens[AIndex].Kind = TPascalTokenKind.Identifier);
end;

/// <summary>Interfaces hinter implements im Token AIndex (implements IFoo, Units.IBar;); AIndex steht danach auf
/// dem Semikolon.</summary>
function DelegatedNames(const ATokens: TArray<TPascalToken>; var AIndex: Integer): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  Inc(AIndex);
  mName := '';
  while (AIndex <= High(ATokens)) and not ATokens[AIndex].IsSymbol(';') do
  begin
    if ATokens[AIndex].IsSymbol(',') then
    begin
      Result := Result + [mName];
      mName := '';
    end
    else if ATokens[AIndex].Kind <> TPascalTokenKind.Comment then
    begin
      mName := mName + ATokens[AIndex].Text;
    end;
    Inc(AIndex);
  end;
  if mName <> '' then
  begin
    Result := Result + [mName];
  end;
end;

class function TInterfaceNotImplementedRule.Delegated(const ATokens: TArray<TPascalToken>;
  const ARange: TTextRange): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  // Nur die Token in den Zeilen von ARange (binär gesucht): Je Klasse über alle Token der Datei zu laufen wuchs
  // quadratisch mit der Unit.
  mIndex := TokenFromPosition(ATokens, TTextPosition.Create(ARange.StartPos.Line, 0));
  while (mIndex <= High(ATokens)) and (ATokens[mIndex].StartPos.Line <= ARange.EndPos.Line) do
  begin
    if ImplementsAt(ATokens, mIndex, ARange) then
    begin
      Result := Result + DelegatedNames(ATokens, mIndex);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Methode AName der Klasse ATypeName (ohne Zuordnungen); Name leer, wenn es keine gibt.</summary>
function OwnMethod(const AUnit: TUnitIndex; const ATypeName, AName: string): TIndexSymbol;
var
  mSymbol: TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  for mSymbol in AUnit.Symbols do
  begin
    if SameText(mSymbol.Container, ATypeName) and SameText(mSymbol.Name, AName) and
      (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) then
    begin
      Exit(mSymbol);
    end;
  end;
end;

/// <summary>Köpfe aller Methodenzuordnungen (procedure IFoo.Bar = Baz) in Typrümpfen der Datei; Anweisungen
/// werden nicht durchlaufen.</summary>
function ResolutionHeaders(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mFound: TList<TSyntaxNode>;
begin
  mFound := TList<TSyntaxNode>.Create;
  try
    ATree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        if (ANode.Kind = TSyntaxKind.RoutineHeader) and ANode.IsMethodResolution then
        begin
          mFound.Add(ANode);
        end;
        Result := not (ANode.Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock]);
      end);
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

type
  /// <summary>interface-not-implemented für eine Datei: fehlende Interface-Methoden je Klasse und Zuordnungen
  /// (procedure IFoo.Bar = Baz) für Interfaces, die die Klasse nicht nennt.</summary>
  TInterfaceCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FLines: TArray<Boolean>;
    FLevel: TRuleConfidence;
    FResolver: TNameResolver;
    FOwnUnit: TUnitIndex;
    FHeaders: TArray<TSyntaxNode>;
    FActions: TClassEditRequest;
    function IsCandidate(const AType: TIndexSymbol): Boolean;
    function MissingNames(const AMissing: TArray<TResolvedSymbol>; const ATypeName: string;
      out ADiffers: Boolean): TArray<string>;
    function InterfaceFixes(const AType: TIndexSymbol): TArray<TRuleFix>;
    procedure CheckMissing(const AType: TIndexSymbol; const ATypeName: string);
    function Listed(const AType: TIndexSymbol; const APrefix: string): Boolean;
    procedure CheckResolutions(const AType: TIndexSymbol; const ATypeName: string);
    procedure CheckType(const AType: TIndexSymbol);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; AResolver: TNameResolver;
      const AIndex: ISymbolIndex);
    /// <summary>Prüft alle Klassen der Datei.</summary>
    procedure Run;
  end;

{ TInterfaceCheck }

constructor TInterfaceCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  AResolver: TNameResolver; const AIndex: ISymbolIndex);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FResolver := AResolver;
  FLines := ConditionalLines(AContext);
  FLevel := Confidence(AContext);
  FOwnUnit := AResolver.ExtractedUnit(AContext.Tree, AContext.RelativePath);
  FHeaders := ResolutionHeaders(AContext.Tree);
  FActions := TClassEditRequest.Create(AContext.Text, 0);
  FActions.Index := AIndex;
  FActions.Namespaces := AContext.Namespaces;
  FActions.DelphiVersion := AContext.DelphiVersion;
  FActions.Style := AContext.Formatting;
  FActions.SourceOf := AContext.SourceOf;
end;

// Klasse mit Vorfahren außerhalb von {$IF…}-Blöcken?
function TInterfaceCheck.IsCandidate(const AType: TIndexSymbol): Boolean;
var
  mLine: Integer;
begin
  mLine := AType.SelectionRange.StartPos.Line;
  Result := (AType.Kind = TIndexSymbolKind.ClassType) and (Length(AType.Ancestors) > 0);
  Result := Result and not ((mLine <= High(FLines)) and FLines[mLine]);
end;

// Namen der fehlenden Methoden (Interface.Methode, sortiert). Gleichnamige Methode der Klasse mit anderer
// Signatur: E2211 an der Methode statt "fehlt", ADiffers.
function TInterfaceCheck.MissingNames(const AMissing: TArray<TResolvedSymbol>; const ATypeName: string;
  out ADiffers: Boolean): TArray<string>;
var
  mMember: TResolvedSymbol;
  mOwn: TIndexSymbol;
  mNames: TList<string>;
  mSeen: TDictionary<string, Boolean>;
  mName: string;
begin
  ADiffers := False;
  mNames := TList<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMember in AMissing do
    begin
      mOwn := OwnMethod(FOwnUnit, ATypeName, mMember.Name);
      mName := BareName(mMember.Container) + '.' + mMember.Name;
      if mOwn.Name <> '' then
      begin
        ADiffers := True;
        FReport.Add(mOwn.SelectionRange, cTexts[TDeclarationsText.Differs].Fmt(
          [mOwn.Name, BareName(mMember.Container)]), FLevel);
      end
      else if mSeen.TryAdd(mName, True) then
      begin
        mNames.Add(mName);
      end;
    end;
    mNames.Sort;
    Result := mNames.ToArray;
  finally
    mSeen.Free;
    mNames.Free;
  end;
end;

// "Interface implementieren" je Vorfahr, ab dem zweiten als Alternative.
function TInterfaceCheck.InterfaceFixes(const AType: TIndexSymbol): TArray<TRuleFix>;
var
  mAncestor: string;
  mAction: TCodeAction;
begin
  Result := nil;
  for mAncestor in AType.Ancestors do
  begin
    if (FContext.Refactorings.Classes <> nil) and
      FContext.Refactorings.Classes.ImplementInterface(FActions.At(AType.Range.StartPos.Line), mAncestor, mAction) then
    begin
      Result := Result + [Alternative(TRuleFix.Create(mAction.Title, mAction.Edits), Length(Result) > 0)];
    end;
  end;
end;

procedure TInterfaceCheck.CheckMissing(const AType: TIndexSymbol; const ATypeName: string);
var
  mMissing: TArray<TResolvedSymbol>;
  mNames: TArray<string>;
  mComplete, mDiffers: Boolean;
  mFixes: TArray<TRuleFix>;
begin
  mMissing := FResolver.Queries.MissingInterfaceMembers(FOwnUnit, ATypeName, nil,
    TInterfaceNotImplementedRule.Delegated(FContext.Tree.Tokens, AType.Range), mComplete);
  if not mComplete or (Length(mMissing) = 0) then
  begin
    Exit;
  end;
  mNames := MissingNames(mMissing, ATypeName, mDiffers);
  // Bei abweichenden Köpfen fügte die Korrektur eine zweite gleichnamige Methode ein; dann keine.
  mFixes := nil;
  if not mDiffers then
  begin
    mFixes := InterfaceFixes(AType);
  end;
  if Length(mNames) = 1 then
  begin
    FReport.Add(AType.SelectionRange, cTexts[TDeclarationsText.MissingOne].Fmt([mNames[0], AType.Name]), FLevel,
      mFixes);
  end
  else if Length(mNames) > 1 then
  begin
    FReport.Add(AType.SelectionRange, cTexts[TDeclarationsText.MissingMany].Fmt([JoinedList(mNames), AType.Name]),
      FLevel, mFixes);
  end;
end;

// Nennt die Klasse AType das Interface APrefix?
function TInterfaceCheck.Listed(const AType: TIndexSymbol; const APrefix: string): Boolean;
var
  mAncestor: string;
begin
  Result := False;
  for mAncestor in AType.Ancestors do
  begin
    Result := Result or SameText(BareName(mAncestor), APrefix);
  end;
end;

// Zuordnung "procedure IFoo.Bar = Baz" für ein Interface, das die Klasse nicht nennt; die Zuordnungen sind keine
// Mitglieder (#849), ihre Stelle steht nur im Baum.
procedure TInterfaceCheck.CheckResolutions(const AType: TIndexSymbol; const ATypeName: string);
var
  mHeader: TSyntaxNode;
  mPrefix: string;
begin
  for mHeader in FHeaders do
  begin
    if not SameText(mHeader.EnclosingTypeName, ATypeName) then
    begin
      Continue;
    end;
    mPrefix := BareName(Copy(mHeader.Name, 1, LastDelimiter('.', mHeader.Name) - 1));
    if not Listed(AType, mPrefix) then
    begin
      FReport.Add(TTextRange.Create(mHeader.StartPos, mHeader.EndPos),
        cTexts[TDeclarationsText.NotInList].Fmt([mPrefix, AType.Name]), FLevel);
    end;
  end;
end;

procedure TInterfaceCheck.CheckType(const AType: TIndexSymbol);
var
  mTypeName: string;
begin
  if not IsCandidate(AType) then
  begin
    Exit;
  end;
  mTypeName := AType.Name;
  if AType.Container <> '' then
  begin
    mTypeName := AType.Container + '.' + mTypeName;
  end;
  CheckMissing(AType, mTypeName);
  CheckResolutions(AType, mTypeName);
end;

procedure TInterfaceCheck.Run;
var
  mTypeSymbol: TIndexSymbol;
begin
  for mTypeSymbol in FOwnUnit.Symbols do
  begin
    CheckType(mTypeSymbol);
  end;
end;

procedure TInterfaceNotImplementedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mChecker: TInterfaceCheck;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  // Ohne Projektindex prüft die Regel nur, was die Datei selbst kennt; unbekannte Vorfahren halten sie still.
  mIndex := AContext.Index;
  if mIndex = nil then
  begin
    mIndex := TSymbolIndex.Create;
  end;
  mResolver := TNameResolver.Create(mIndex, AContext.EnsureUnit, AContext.TreeUnits);
  try
    mResolver.Namespaces := AContext.Namespaces;
    mResolver.PinTree(AContext.Tree, AContext.RelativePath);
    try
      mChecker := TInterfaceCheck.Create(AContext, AReport, mResolver, mIndex);
      try
        mChecker.Run;
      finally
        mChecker.Free;
      end;
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
end;

type
  /// <summary>Typvergleich für signature-mismatch (#1324): löst die Typen eines Paars dort auf, wo sie stehen, die
  /// der Deklaration im Typ, die des Rumpfs im implementation-Teil. Ohne Projektindex zählt der Text.</summary>
  TSignatureTypes = class
  private
    FContext: TRuleContext;
    FResolver: TNameResolver;
    FPinned: Boolean;
    function Resolver: TNameResolver;
    function OffsetOf(const APosition: TTextPosition): Integer;
    function ChainAt(AOffset: Integer): TTypeChainResolver;
  public
    constructor Create(const AContext: TRuleContext);
    destructor Destroy; override;
    /// <summary>Vergleich für die Typen von APair.</summary>
    function Matcher(const APair: TSignaturePair): TSignatureTypeMatch;
  end;

/// <summary>Vergleich ohne Namensauflösung: verschiedene Namen sind verschiedene Typen.</summary>
function TextTypeMatch(const ADeclType, ABodyType: string): TTypeMatch;
begin
  if TTypeIdentity.Same(ADeclType, ABodyType) then
  begin
    Result := TTypeMatch.Same;
  end
  else
  begin
    Result := TTypeMatch.Different;
  end;
end;

{ TSignatureTypes }

constructor TSignatureTypes.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
end;

destructor TSignatureTypes.Destroy;
begin
  if FPinned then
  begin
    FResolver.UnpinTree;
  end;
  FResolver.Free;
  inherited Destroy;
end;

function TSignatureTypes.Resolver: TNameResolver;
begin
  // Erst beim ersten abweichenden Typ: Die meisten Paare unterscheiden sich nicht im Typtext.
  if FResolver = nil then
  begin
    FResolver := TNameResolver.Create(FContext.Index, FContext.EnsureUnit, FContext.TreeUnits);
    FResolver.Namespaces := FContext.Namespaces;
    FResolver.PinTree(FContext.Tree, FContext.RelativePath);
    FPinned := True;
  end;
  Result := FResolver;
end;

function TSignatureTypes.OffsetOf(const APosition: TTextPosition): Integer;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := -1;
  mTokens := FContext.Tree.Tokens;
  mIndex := TMethodText.TokenStartingAt(mTokens, APosition);
  if mIndex >= 0 then
  begin
    Result := mTokens[mIndex].Offset;
  end;
end;

function TSignatureTypes.ChainAt(AOffset: Integer): TTypeChainResolver;
var
  mSelf: TSignatureTypes;
begin
  mSelf := Self;
  Result :=
    function(const ANames: TArray<string>; out AType: TResolvedSymbol): Boolean
    begin
      AType := mSelf.Resolver.ResolveChain(mSelf.FContext.Tree, mSelf.FContext.RelativePath, ANames, AOffset);
      Result := AType.Found;
    end;
end;

function TSignatureTypes.Matcher(const APair: TSignaturePair): TSignatureTypeMatch;
var
  mSelf: TSignatureTypes;
  mDeclaration, mBody: TTypeChainResolver;
begin
  if FContext.Index = nil then
  begin
    Result := TextTypeMatch;
    Exit;
  end;
  mSelf := Self;
  mDeclaration := ChainAt(OffsetOf(APair.Declaration.Symbol.SelectionRange.StartPos));
  mBody := ChainAt(OffsetOf(APair.Body.Symbol.SelectionRange.StartPos));
  Result :=
    function(const ADeclType, ABodyType: string): TTypeMatch
    begin
      Result := TTypeIdentity.Compare(ADeclType, ABodyType, mDeclaration, mBody, mSelf.Resolver);
    end;
end;

{ TSignatureMismatchRule }

type
  /// <summary>Routinen im interface-Teil mit ihrem Rumpf (#1380): dcc meldet E2037, wenn der Rumpf anders aussieht
  /// und die Deklaration kein overload hat (Cm.E2037). Nur eindeutige Namen; Rümpfe in der Kurzform ohne Parameter
  /// und Ergebnis übernehmen den Kopf. Routinen je Name und ihre Symbole stehen in Tabellen, damit Units mit
  /// Tausenden Routinen nicht quadratisch werden (#1477).</summary>
  TRoutinePairs = class
  private
    FScan: ICheckClassCompletionScan;
    /// <summary>Name (klein) → Routinen auf oberster Ebene des interface- bzw. implementation-Teils.</summary>
    FInterface: TObjectDictionary<string, TList<TSyntaxNode>>;
    FImplementation: TObjectDictionary<string, TList<TSyntaxNode>>;
    /// <summary>Name (klein) und Zeile → erstes Symbol einer Routine ohne Container.</summary>
    FSymbols: TDictionary<string, TIndexSymbol>;
    procedure AddRoutines(ASection: TSyntaxNode; ATable: TObjectDictionary<string, TList<TSyntaxNode>>);
    procedure AddSymbols(const AUnit: TUnitIndex);
    function SymbolOf(ARoutine: TSyntaxNode; out ASymbol: TIndexSymbol): Boolean;
    function IsPairCandidate(ADecl: TSyntaxNode): Boolean;
    function PairOf(ADecl, ABody: TSyntaxNode; out APair: TSignaturePair): Boolean;
  public
    constructor Create(const AScan: ICheckClassCompletionScan);
    destructor Destroy; override;
    /// <summary>Paare der Datei aus AContext; leer ohne beide Teile oder mit Include-Dateien (dort kann ein weiterer
    /// Rumpf stehen).</summary>
    class function Collect(const AContext: TRuleContext; const AScan: ICheckClassCompletionScan;
      const AUnit: TUnitIndex): TArray<TSignaturePair>; static;
  end;

{ TRoutinePairs }

constructor TRoutinePairs.Create(const AScan: ICheckClassCompletionScan);
begin
  inherited Create;
  FScan := AScan;
  FInterface := TObjectDictionary<string, TList<TSyntaxNode>>.Create([doOwnsValues]);
  FImplementation := TObjectDictionary<string, TList<TSyntaxNode>>.Create([doOwnsValues]);
  FSymbols := TDictionary<string, TIndexSymbol>.Create;
end;

destructor TRoutinePairs.Destroy;
begin
  FSymbols.Free;
  FImplementation.Free;
  FInterface.Free;
  inherited Destroy;
end;

procedure TRoutinePairs.AddRoutines(ASection: TSyntaxNode; ATable: TObjectDictionary<string, TList<TSyntaxNode>>);
var
  mIndex: Integer;
  mKey: string;
  mList: TList<TSyntaxNode>;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    if ASection[mIndex].Kind <> TSyntaxKind.RoutineDecl then
    begin
      Continue;
    end;
    mKey := LowerCase(ASection[mIndex].Name);
    if not ATable.TryGetValue(mKey, mList) then
    begin
      mList := TList<TSyntaxNode>.Create;
      ATable.Add(mKey, mList);
    end;
    mList.Add(ASection[mIndex]);
  end;
end;

procedure TRoutinePairs.AddSymbols(const AUnit: TUnitIndex);
var
  mSymbol: TIndexSymbol;
  mKey: string;
begin
  for mSymbol in AUnit.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Routine) and (mSymbol.Container = '') then
    begin
      mKey := LowerCase(mSymbol.Name) + ':' + IntToStr(mSymbol.Range.StartPos.Line);
      if not FSymbols.ContainsKey(mKey) then
      begin
        FSymbols.Add(mKey, mSymbol);
      end;
    end;
  end;
end;

/// <summary>Symbol der Routine ARoutine im Index der Datei.</summary>
function TRoutinePairs.SymbolOf(ARoutine: TSyntaxNode; out ASymbol: TIndexSymbol): Boolean;
begin
  Result := FSymbols.TryGetValue(LowerCase(ARoutine.Name) + ':' + IntToStr(ARoutine.StartPos.Line), ASymbol);
end;

function HasRoutineDirective(ARoutine: TSyntaxNode; const ADirective: string): Boolean;
var
  mHeader: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader <> nil then
  begin
    for mIndex := 0 to mHeader.ChildCount - 1 do
    begin
      if (mHeader[mIndex].Kind = TSyntaxKind.Directive) and SameText(mHeader[mIndex].Name, ADirective) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Kommt die Routine ADecl des interface-Teils für ein Paar in Frage: eindeutiger Name ohne Punkt, ohne
/// overload, external und forward?</summary>
function TRoutinePairs.IsPairCandidate(ADecl: TSyntaxNode): Boolean;
var
  mList: TList<TSyntaxNode>;
begin
  Result := (ADecl.Kind = TSyntaxKind.RoutineDecl) and (Pos('.', ADecl.Name) = 0) and
    FInterface.TryGetValue(LowerCase(ADecl.Name), mList) and (mList.Count = 1);
  Result := Result and not HasRoutineDirective(ADecl, 'overload') and not HasRoutineDirective(ADecl, 'external') and
    not HasRoutineDirective(ADecl, 'forward');
end;

/// <summary>Paar aus Deklaration ADecl und Rumpf ABody mit Symbolen und Köpfen; False, wenn eines fehlt oder der
/// Rumpf die Kurzform ohne Parameter und Ergebnis hat.</summary>
function TRoutinePairs.PairOf(ADecl, ABody: TSyntaxNode; out APair: TSignaturePair): Boolean;
begin
  APair := Default(TSignaturePair);
  Result := SymbolOf(ADecl, APair.Declaration.Symbol) and SymbolOf(ABody, APair.Body.Symbol);
  Result := Result and FScan.Shape(APair.Declaration.Symbol, APair.DeclarationShape) and
    FScan.Shape(APair.Body.Symbol, APair.BodyShape);
  Result := Result and ((APair.BodyShape.Parameters <> nil) or (APair.BodyShape.ResultType <> ''));
  APair.Declaration.Declared := True;
end;

class function TRoutinePairs.Collect(const AContext: TRuleContext; const AScan: ICheckClassCompletionScan;
  const AUnit: TUnitIndex): TArray<TSignaturePair>;
var
  mInterface, mImplementation, mDecl: TSyntaxNode;
  mBodies: TList<TSyntaxNode>;
  mIndex, mCount: Integer;
  mSelf: TRoutinePairs;
begin
  Result := nil;
  if (AContext.Tree.Root = nil) or TDeclarationIncludes.HasIncludes(AContext) then
  begin
    Exit;
  end;
  mInterface := AContext.Tree.Root.FindChild(TSyntaxKind.InterfaceSection);
  mImplementation := AContext.Tree.Root.FindChild(TSyntaxKind.ImplementationSection);
  if (mInterface = nil) or (mImplementation = nil) then
  begin
    Exit;
  end;
  mSelf := TRoutinePairs.Create(AScan);
  try
    mSelf.AddRoutines(mInterface, mSelf.FInterface);
    mSelf.AddRoutines(mImplementation, mSelf.FImplementation);
    mSelf.AddSymbols(AUnit);
    SetLength(Result, mInterface.ChildCount);
    mCount := 0;
    for mIndex := 0 to mInterface.ChildCount - 1 do
    begin
      mDecl := mInterface[mIndex];
      if mSelf.IsPairCandidate(mDecl) and mSelf.FImplementation.TryGetValue(LowerCase(mDecl.Name), mBodies) and
        (mBodies.Count = 1) and (mBodies[0].FindChild(TSyntaxKind.Block) <> nil) and
        mSelf.PairOf(mDecl, mBodies[0], Result[mCount]) then
      begin
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  finally
    mSelf.Free;
  end;
end;

function TSignatureMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('signature-mismatch', TRuleSeverity.Error,
    cTexts[TDeclarationsText.MismatchTitle].Text);
end;

procedure TSignatureMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLines: TArray<Boolean>;
  mPair: TSignaturePair;
  mChanges: TArray<string>;
  mActions: TArray<TCodeAction>;
  mFixes: TArray<TRuleFix>;
  mIndex: Integer;
  mLevel: TRuleConfidence;
  mTypes: TSignatureTypes;
  mCache: IRuleDerivedCache;
  mScan: ICheckClassCompletionScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLines := ConditionalLines(AContext);
  mLevel := Confidence(AContext);
  mCache := TRuleDerived.Open(AContext);
  mScan := CompletionScan(mCache, AContext);
  if mScan = nil then
  begin
    Exit;
  end;
  mTypes := TSignatureTypes.Create(AContext);
  try
    for mPair in mScan.Pairs + TRoutinePairs.Collect(AContext, mScan, TRuleDerived.UnitIndex(mCache, AContext)) do
    begin
      // Bedingte Übersetzung im Kopf ({$IFDEF} in der Parameterliste): Welche Parameter gelten, ist offen (#1324).
      if IsConditional(mLines, mPair.Declaration) or IsConditional(mLines, mPair.Body) or
        mPair.DeclarationShape.Conditional or mPair.BodyShape.Conditional then
      begin
        Continue;
      end;
      mChanges := Differences(mPair.DeclarationShape, mPair.BodyShape, mTypes.Matcher(mPair));
      if mChanges = nil then
      begin
        Continue;
      end;
      mFixes := nil;
      // refactoring.syncSignatures aus (#100): die Meldung bleibt, die Angleich-Aktionen entfallen.
      if not AContext.NoSignatureSync and mScan.PairFixes(mPair, mActions) then
      begin
        for mIndex := 0 to High(mActions) do
        begin
          mFixes := mFixes + [Alternative(TRuleFix.Create(mActions[mIndex].Title, mActions[mIndex].Edits), mIndex > 0)];
        end;
      end;
      AReport.Add(mPair.Body.Symbol.SelectionRange, cTexts[TDeclarationsText.DiffersFrom].Fmt(
        [mPair.Body.Symbol.Name, string.Join(', ', mChanges)]), mLevel, mFixes);
    end;
  finally
    mTypes.Free;
  end;
end;

/// <summary>Abweichung der Modifizierer (const, var …) eines Parameters, z. B. "Betrag ohne const".</summary>
function ModifierDifference(const ADecl, ABody: TShapeParameter): string;
begin
  if ABody.Modifier = '' then
  begin
    Result := cTexts[TDeclarationsText.WithoutModifier].Fmt([ABody.Name, ADecl.Modifier]);
  end
  else if ADecl.Modifier = '' then
  begin
    Result := cTexts[TDeclarationsText.WithModifier].Fmt([ABody.Name, ABody.Modifier]);
  end
  else
  begin
    Result := cTexts[TDeclarationsText.InsteadOf].Fmt([ABody.Name, ABody.Modifier, ADecl.Modifier]);
  end;
end;

/// <summary>Abweichung des Typs eines Parameters, z. B. "Datum TDateTime statt TDate".</summary>
function TypeDifference(const ADecl, ABody: TShapeParameter): string;
begin
  if ABody.TypeName = '' then
  begin
    Result := cTexts[TDeclarationsText.NoTypeInstead].Fmt([ABody.Name, ADecl.TypeName]);
  end
  else if ADecl.TypeName = '' then
  begin
    Result := cTexts[TDeclarationsText.InsteadOfNoType].Fmt([ABody.Name, ABody.TypeName]);
  end
  else
  begin
    Result := cTexts[TDeclarationsText.InsteadOf].Fmt([ABody.Name, ABody.TypeName, ADecl.TypeName]);
  end;
end;

/// <summary>Aufrufkonvention von AShape, register ohne Angabe.</summary>
function ConventionOf(const AShape: TSignatureShape): string;
begin
  Result := AShape.Convention;
  if Result = '' then
  begin
    Result := 'register';
  end;
end;

class function TSignatureMismatchRule.Differences(const ADeclaration, ABody: TSignatureShape;
  const AMatch: TSignatureTypeMatch): TArray<string>;

  function Differs(const ADeclType, ABodyType: string): Boolean;
  begin
    if (ADeclType = '') or (ABodyType = '') then
    begin
      Result := (ADeclType <> '') or (ABodyType <> '');
    end
    else
    begin
      Result := AMatch(ADeclType, ABodyType) = TTypeMatch.Different;
    end;
  end;

  // Abweichungen gleich vieler Parameter: Name, Modifizierer, Typ.
  function ParameterDifferences: TArray<string>;
  var
    mIndex: Integer;
    mDecl, mBody: TShapeParameter;
  begin
    Result := nil;
    for mIndex := 0 to High(ABody.Parameters) do
    begin
      mDecl := ADeclaration.Parameters[mIndex];
      mBody := ABody.Parameters[mIndex];
      if not SameText(mDecl.Name, mBody.Name) then
      begin
        Result := Result + [cTexts[TDeclarationsText.Instead].Fmt([mBody.Name, mDecl.Name])];
      end;
      if mDecl.Modifier <> mBody.Modifier then
      begin
        Result := Result + [ModifierDifference(mDecl, mBody)];
      end;
      if Differs(mDecl.TypeName, mBody.TypeName) then
      begin
        Result := Result + [TypeDifference(mDecl, mBody)];
      end;
    end;
  end;

begin
  Result := nil;
  if (ADeclaration.Kind <> '') and (ABody.Kind <> '') and (ADeclaration.Kind <> ABody.Kind) then
  begin
    Result := Result + [cTexts[TDeclarationsText.Instead].Fmt([ABody.Kind, ADeclaration.Kind])];
  end;
  if Length(ADeclaration.Parameters) <> Length(ABody.Parameters) then
  begin
    Result := Result + [cTexts[TDeclarationsText.ParamCount].Fmt([Length(ABody.Parameters),
      Length(ADeclaration.Parameters)])];
  end
  else
  begin
    Result := Result + ParameterDifferences;
  end;
  if (ADeclaration.Kind = ABody.Kind) and Differs(ADeclaration.ResultType, ABody.ResultType) then
  begin
    Result := Result + [cTexts[TDeclarationsText.ResultInstead].Fmt([ABody.ResultType, ADeclaration.ResultType])];
  end;
  // Der Rumpf darf die Konvention weglassen; nur eine abweichende Angabe ist ein Fehler.
  if (ABody.Convention <> '') and (ConventionOf(ABody) <> ConventionOf(ADeclaration)) then
  begin
    Result := Result + [cTexts[TDeclarationsText.Instead].Fmt([ABody.Convention, ConventionOf(ADeclaration)])];
  end;
end;

procedure RegisterDeclarationRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TDeclaredNotImplementedRule.Create);
  ARegistry.Register(TImplementedNotDeclaredRule.Create);
  ARegistry.Register(TSignatureMismatchRule.Create);
  ARegistry.Register(TInterfaceNotImplementedRule.Create);
  ARegistry.Register(TFieldAfterMethodRule.Create);
  ARegistry.Register(TOverloadDirectiveMissingRule.Create);
  ARegistry.Register(TDuplicateDeclarationRule.Create);
  ARegistry.Register(TVariantRecordManagedFieldRule.Create);
  ARegistry.Register(TTypeTooLargeRule.Create);
  ARegistry.Register(TDefaultParameterRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Declarations', cTexts);

end.
