/// <summary>Passung zum erwarteten Typ für Typ-Einträge der Vervollständigung (#3233): erwarteter Klassen-, Interface-
/// oder Metaklassentyp, Nachfahren bzw. Implementierer aus dem Index.</summary>
/// <remarks>
/// Passung zum erwarteten Typ für Typ-Einträge der Vervollständigung (#3233): erwarteter Klassen-, Interface- oder
/// Metaklassentyp, Nachfahren bzw. Implementierer aus dem Index, abstrakte Klassen, Übernahme als TTyp.Create an
/// Wertpositionen, das Ziel der Zuweisung und ob es schon belegt ist. Teil der Vervollständigung
/// (Lsp.Internals.CompletionCollector); je Liste ein Objekt, alles einmal ermittelt und gemerkt.</remarks>
unit Lsp.Internals.Completion.TypeFit;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Lsp.Internals.Completion.Flow;

type
  TCompletionTypeFit = class
  private
    // Nicht besessen.
    FRequest: TCompletionRequest;
    FContext: TCompletionContext;
    FExpected: string;
    // Erwarteter Klassen- bzw. Interfacetyp (0 offen, 1 keiner, 2 FTarget), Metaklasse, Passung je Typ, Zahl der
    // Prüfungen, Wertposition (0 offen, 1 nein, 2 ja).
    FTargetState: Integer;
    FTarget: TResolvedSymbol;
    FTargetMeta: Boolean;
    // Erwartet wird ein Klassen- oder Interfacetyp (auch TObject und IInterface) bzw. genau TObject.
    FTargetReference: Boolean;
    FTargetObject: Boolean;
    FTypeFits: TDictionary<string, Boolean>;
    FTypeChecks: Integer;
    FAbstractChecks: Integer;
    FCreateChecks: Integer;
    FValueState: Integer;
    FAncestry: TAncestry;
    // Je Typname (groß, ohne Unit und Typargumente): Erbt eine Klasse bzw. ein Interface dieses Namens im Index vom
    // erwarteten Typ? Nur für die Vorfahren der geprüften Typen gefüllt, nie für alle Nachfahren (#4103).
    FDescendingNames: TDictionary<string, Boolean>;
    // Dasselbe je Vorfahr, wie er im Index steht (Unit.TFoo, TFoo<T>): Die Importsuche fragt es für jede Klasse
    // des Index, ohne Umwandlung je Eintrag (#4103).
    FDescendingAncestors: TDictionary<string, Boolean>;
    // Name des erwarteten Typs in Großbuchstaben, gesetzt mit FTarget.
    FTargetKey: string;
    // Ziel der Zuweisung schon belegt (0 offen, 1 nein, 2 ja).
    FAssignedState: Integer;
    // Funktion, deren Ergebnis zugewiesen wird (0 offen, 1 keine, 2 FOwnRoutine).
    FOwnRoutineState: Integer;
    FOwnRoutine: string;
    FFlow: TCompletionFlow;
    /// <summary>True, wenn die Routine dem Ziel der Zuweisung vor dem Cursor schon einen Wert gegeben hat; einmal je
    /// Liste über den Verlauf ermittelt.</summary>
    function TargetAlreadyAssigned: Boolean;
    /// <summary>True, wenn das getippte Wort an einer Wertposition steht (nicht im reinen Typkontext, kein "." oder "("
    /// dahinter); einmal je Liste ermittelt.</summary>
    function AtValuePosition: Boolean;
    /// <summary>True für abstrakte Typen: abstract in der Signatur oder offene abstrakte Methoden über die Vorfahren;
    /// zwischengespeichert und je Liste begrenzt.</summary>
    function IsAbstractType(const AType: TResolvedSymbol): Boolean;
    /// <summary>Klassen- oder Interfacetyp, der passen kann (bei Metaklasse nur Klassen); ATarget der erwartete.
    /// </summary>
    function IsTypeCandidate(const AType: TResolvedSymbol; out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Erbt eine Klasse bzw. ein Interface namens AName (groß, ohne Unit) im Index vom erwarteten Typ
    /// ATargetName? Gemerkt je Name; ADepth begrenzt die Tiefe.</summary>
    function NameDescends(const AName, ATargetName: string; ADepth: Integer): Boolean;
    /// <summary>Führt einer der Vorfahren AAncestors (wie TIndexSymbol.Ancestors) zum erwarteten Typ ATargetName?
    /// </summary>
    function AncestorsDescend(const AAncestors: TArray<string>; const ATargetName: string; ADepth: Integer): Boolean;
    /// <summary>Gibt es einen erwarteten Klassen- bzw. Interfacetyp (FTarget, FTargetKey)?</summary>
    function HasTarget: Boolean;
    /// <summary>Ermittelt den erwarteten Typ einmal (wie ExpectedTarget).</summary>
    procedure ResolveTarget;
    /// <summary>Passung ohne Merkliste; AKnown False, wenn die Obergrenze der Prüfungen erreicht ist.</summary>
    function CheckTypeFit(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
    /// <summary>Einziger Klassen- oder Interfacetyp AName im Index (oberste Ebene); leer, wenn keiner oder mehrere.
    /// </summary>
    function UniqueIndexType(const AName: string): TResolvedSymbol;
    /// <summary>ASymbol ist die Deklaration links vom ":=" (bei Klassen-, Interface- und Metaklassentypen, auch
    /// TObject, #3503).</summary>
    function IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>ASymbol ist die Funktion, deren Ergebnis gerade zugewiesen wird ("Result :=" bzw. "Name :=" in
    /// ihrem Rumpf): ein Aufruf ohne Argumente wäre Rekursion, kein passender Wert (#3435).</summary>
    function IsOwnFunction(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Bei erwartetem TObject ein Mitglied von TObject selbst (ClassType, NewInstance): passt nur
    /// zufällig (#3503).</summary>
    function IsObjectMember(const ASymbol: TResolvedSymbol): Boolean;
  public
    /// <summary>ARequest liefert Baum, Resolver und Index; AExpected ist der erwartete Typ, '' ohne.</summary>
    constructor Create(ARequest: TCompletionRequest; const AContext: TCompletionContext; const AExpected: string);
    destructor Destroy; override;
    /// <summary>Erwarteter Klassen- oder Interfacetyp (bei einer Metaklasse die Klasse); False bei anderen,
    /// generischen, TObject und IInterface.</summary>
    function ExpectedTarget(out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Klassen- bzw. Interfacetyp AType passt zum erwarteten Typ.</summary>
    function TypeEntryFits(const AType: TResolvedSymbol): Boolean;
    /// <summary>ASymbol passt nicht, obwohl sein Typ passt: Ziel der Zuweisung, eigene Funktion, Mitglied von
    /// TObject bei erwartetem TObject.</summary>
    function ExcludesValue(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Indexsymbol ASymbol ist der erwartete Klassen- bzw. Interfacetyp (gleicher Name) oder erbt von ihm
    /// bzw. implementiert ihn; False ohne erwarteten Typ. Folgt nur den Vorfahren von ASymbol, liest also nicht alle
    /// Nachfahren des erwarteten Typs (bei TPersistent Zehntausende, #3504, #4103).</summary>
    function SymbolDescends(const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Passender Klassentyp: abstrakt markieren; an Wertpositionen als TTyp.Create übernehmen, bei
    /// erwarteter Metaklasse nur den Namen.</summary>
    procedure MarkTypeEntry(const AType: TResolvedSymbol; var AItem: TCompletionItem);
    /// <summary>Verlauf der Routine am Cursor (#3248).</summary>
    property Flow: TCompletionFlow read FFlow;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.ExpectedTypes;

const
  /// <summary>Höchstzahl der Passungsprüfungen für Typ-Einträge je Liste (wie TypeGuards.cMaxDescentChecks).
  /// </summary>
  cMaxTypeFitChecks = 400;
  /// <summary>Höchstzahl der teuren Abstrakt-Prüfungen (Symbolsuche und offene abstrakte Methoden der
  /// Vorfahrenkette) je Liste; darüber gilt ein Typ ohne "class abstract" als konkret.</summary>
  cMaxAbstractChecks = 50;
  /// <summary>Höchstzahl der Konstruktor-Auflösungen (Klammer bei .Create) je Liste; darüber ohne Klammer. Bei
  /// breiten Typen (TPersistent) passten sonst Tausende Typen mit je einer Auflösung (#3504).</summary>
  cMaxCreateChecks = 100;
  /// <summary>Höchste Tiefe der Vererbungskette, der SymbolDescends über den Index folgt (Schutz vor Zyklen in
  /// fehlerhaftem Quelltext; gemerkte Namen gelten dabei als nicht passend).</summary>
  cMaxAncestorDepth = 64;

{ TCompletionTypeFit }

constructor TCompletionTypeFit.Create(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  const AExpected: string);
begin
  inherited Create;
  FRequest := ARequest;
  FContext := AContext;
  FExpected := AExpected;
  FTypeFits := TDictionary<string, Boolean>.Create;
  FDescendingNames := TDictionary<string, Boolean>.Create;
  FDescendingAncestors := TDictionary<string, Boolean>.Create;
  FFlow := TCompletionFlow.Create(ARequest, AContext, AExpected);
end;

destructor TCompletionTypeFit.Destroy;
begin
  FTypeFits.Free;
  FDescendingNames.Free;
  FDescendingAncestors.Free;
  FAncestry.Free;
  FFlow.Free;
  inherited;
end;

function TCompletionTypeFit.UniqueIndexType(const AName: string): TResolvedSymbol;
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

function TCompletionTypeFit.ExpectedTarget(out ATarget: TResolvedSymbol): Boolean;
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
        FTargetKey := UpperCase(mSymbol.Name);
        FTargetState := 2;
      end;
    end;
  end;
  ATarget := FTarget;
  Result := FTargetState = 2;
end;

function TCompletionTypeFit.IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
var
  mType, mTarget: TResolvedSymbol;
begin
  // Nur bei Klassen, Interfaces und Metaklassen ist die Selbstzuweisung sinnlos; "Count := Count + 1" und
  // "S := S + 'x'" behalten das Ziel unter „Passt zu“. Gleiche Deklaration (Datei und Stelle), nicht nur gleicher
  // Name: ein verdecktes globales mList bleibt passend.
  // ExpectedTarget füllt FTargetReference; passt der Typ, ist er auch ein Referenztyp.
  Result := (ExpectedTarget(mType) or FTargetReference) and FFlow.AssignTarget(mTarget) and
    (TCompletionFlow.DeclarationKey(ASymbol) = TCompletionFlow.DeclarationKey(mTarget));
end;

function TCompletionTypeFit.IsOwnFunction(const ASymbol: TResolvedSymbol): Boolean;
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
      mChain := TCompletionFlow.AssignTargetChain(FRequest.Tree.Tokens, FRequest.Position, mOffset);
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
    and SameText(ASymbol.Name, FOwnRoutine) and TPathKeys.Same(ASymbol.FileName, FRequest.FileName);
end;

function TCompletionTypeFit.IsObjectMember(const ASymbol: TResolvedSymbol): Boolean;
var
  mType: TResolvedSymbol;
begin
  // Bei TObject liefert ExpectedTarget False und füllt FTargetObject.
  Result := not ExpectedTarget(mType) and FTargetObject and SameText(ASymbol.Container, 'TObject');
end;

function TCompletionTypeFit.ExcludesValue(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := IsAssignTarget(ASymbol) or IsOwnFunction(ASymbol) or IsObjectMember(ASymbol);
end;

function TCompletionTypeFit.TargetAlreadyAssigned: Boolean;
begin
  if FAssignedState = 0 then
  begin
    FAssignedState := 1;
    if FFlow.TargetAlreadyAssigned then
    begin
      FAssignedState := 2;
    end;
  end;
  Result := FAssignedState = 2;
end;

/// <summary>Konstruktor Create von AType hat Parameter (eine Fassung genügt); False, wenn er nicht aufzulösen ist.
/// </summary>
function CreateHasParameters(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  const AType: TResolvedSymbol): Boolean;
var
  mCreate: TResolvedSymbol;
begin
  mCreate := ARequest.Resolver.ResolveChain(ARequest.Tree, ARequest.FileName, [AType.Name, 'Create'],
    AContext.Offset);
  Result := mCreate.Found and ((mCreate.MaxArgs > 0) or (Length(mCreate.Overloads) > 0));
end;

function TCompletionTypeFit.NameDescends(const AName, ATargetName: string; ADepth: Integer): Boolean;
var
  mLocation: TSymbolLocation;
begin
  if AName = ATargetName then
  begin
    Exit(True);
  end;
  if FDescendingNames.TryGetValue(AName, Result) then
  begin
    Exit;
  end;
  // Vorläufig nein: Ein Zyklus in fehlerhaftem Quelltext endet hier.
  FDescendingNames.Add(AName, False);
  Result := False;
  if ADepth < cMaxAncestorDepth then
  begin
    for mLocation in FRequest.Index.FindSymbols(AName) do
    begin
      if (mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) and
        AncestorsDescend(mLocation.Symbol.Ancestors, ATargetName, ADepth + 1) then
      begin
        Result := True;
        Break;
      end;
    end;
  end;
  FDescendingNames[AName] := Result;
end;

function TCompletionTypeFit.AncestorsDescend(const AAncestors: TArray<string>; const ATargetName: string;
  ADepth: Integer): Boolean;
var
  mAncestor: string;
begin
  for mAncestor in AAncestors do
  begin
    if not FDescendingAncestors.TryGetValue(mAncestor, Result) then
    begin
      // Wie der Index (Descendants): Unit.TFoo und TFoo<T> zählen als TFoo.
      Result := NameDescends(UpperCase(TTextNames.BareTypeName(mAncestor)), ATargetName, ADepth);
      FDescendingAncestors.AddOrSetValue(mAncestor, Result);
    end;
    if Result then
    begin
      Exit;
    end;
  end;
  Result := False;
end;

procedure TCompletionTypeFit.ResolveTarget;
var
  mTarget: TResolvedSymbol;
begin
  ExpectedTarget(mTarget);
end;

function TCompletionTypeFit.HasTarget: Boolean;
begin
  // Ohne lokales TResolvedSymbol: HasTarget läuft für jede Klasse des Index.
  if FTargetState = 0 then
  begin
    ResolveTarget;
  end;
  Result := FTargetState = 2;
end;

function TCompletionTypeFit.SymbolDescends(const ASymbol: TIndexSymbol): Boolean;
begin
  // Für jede Klasse des Index gefragt (Importsuche): nur Vergleiche und gemerkte Antworten.
  Result := (ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) and
    (FRequest.Index <> nil) and HasTarget and
    (((Length(ASymbol.Name) = Length(FTargetKey)) and SameText(ASymbol.Name, FTargetKey)) or
    AncestorsDescend(ASymbol.Ancestors, FTargetKey, 0));
end;

function TCompletionTypeFit.IsTypeCandidate(const AType: TResolvedSymbol; out ATarget: TResolvedSymbol): Boolean;
begin
  // Erwartete Metaklasse: nur Klassen.
  Result := (AType.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType]) and
    ExpectedTarget(ATarget) and not (FTargetMeta and (AType.SymbolKind <> TIndexSymbolKind.ClassType));
end;

function TCompletionTypeFit.CheckTypeFit(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
begin
  AKnown := True;
  // Nachfahren über die Vorfahren aus dem Index ohne Obergrenze (Handtest 2.3.1: bei leerem Präfix verbrauchten
  // andere Typen die Prüfungen, bevor TStringList drankam); die Einzelprüfung bleibt für Typen, die der Index so
  // nicht kennt. Gefragt wird nur die Kette von AType, nicht die Menge aller Nachfahren (#4103).
  Result := (FRequest.Index <> nil) and AncestorsDescend(AType.Ancestors, UpperCase(ATarget.Name), 0);
  if Result then
  begin
    Exit;
  end;
  // Über der Obergrenze gilt der Typ als nicht passend, bleibt aber ungemerkt.
  AKnown := FTypeChecks < cMaxTypeFitChecks;
  if AKnown then
  begin
    Inc(FTypeChecks);
    Result := FRequest.Resolver.Queries.TypeAssignable(AType, ATarget);
  end;
end;

function TCompletionTypeFit.TypeEntryFits(const AType: TResolvedSymbol): Boolean;
var
  mTarget: TResolvedSymbol;
  mKey: string;
  mKnown: Boolean;
begin
  Result := IsTypeCandidate(AType, mTarget);
  if not Result then
  begin
    Exit;
  end;
  mKey := UpperCase(AType.UnitName + '|' + AType.QualifiedName);
  if not FTypeFits.TryGetValue(mKey, Result) then
  begin
    Result := CheckTypeFit(AType, mTarget, mKnown);
    if mKnown then
    begin
      FTypeFits.Add(mKey, Result);
    end;
  end;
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

function TCompletionTypeFit.AtValuePosition: Boolean;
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

function TCompletionTypeFit.IsAbstractType(const AType: TResolvedSymbol): Boolean;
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

procedure TCompletionTypeFit.MarkTypeEntry(const AType: TResolvedSymbol; var AItem: TCompletionItem);
var
  mName: string;
begin
  if AType.SymbolKind <> TIndexSymbolKind.ClassType then
  begin
    Exit;
  end;
  AItem.AbstractType := IsAbstractType(AType);
  // Konkrete Klassen vor abstrakten (TStringList vor TStrings): abstrakte passen nur lose.
  AItem.FitsLoosely := AItem.FitsLoosely or AItem.AbstractType;
  // Abstrakte Klassen lassen sich nicht erzeugen: ohne .Create (#3503).
  if not FTargetMeta and not AItem.AbstractType and (AType.TypeParams = '') and AtValuePosition then
  begin
    mName := AItem.InsertText;
    if mName = '' then
    begin
      mName := AItem.Name;
    end;
    AItem.InsertText := mName + '.Create';
    // Klammer nur anbieten, wenn der Konstruktor Parameter hat (#3252).
    AItem.HasParameters := (FCreateChecks < cMaxCreateChecks) and CreateHasParameters(FRequest, FContext, AType);
    Inc(FCreateChecks);
    AItem.FitsLate := TargetAlreadyAssigned;
    // Zweites Create für ein belegtes Ziel wäre ein Leck: hinter die genau passenden Werte.
    AItem.FitsLoosely := AItem.FitsLoosely or AItem.FitsLate;
  end;
end;

end.
