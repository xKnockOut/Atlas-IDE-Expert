unit Lsp.Completion.TypeFit;

// Passung zum erwarteten Typ für Typ-Einträge der Vervollständigung (#3233): erwarteter Klassen-, Interface- oder
// Metaklassentyp, Nachfahren bzw. Implementierer aus dem Index, abstrakte Klassen, Übernahme als TTyp.Create an
// Wertpositionen, das Ziel der Zuweisung und ob es schon belegt ist. Teil der Vervollständigung
// (Lsp.CompletionCollector); je Liste ein Objekt, alles einmal ermittelt und gemerkt.

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract;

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
    FTypeFits: TDictionary<string, Boolean>;
    FTypeChecks: Integer;
    FAbstractChecks: Integer;
    FValueState: Integer;
    FAncestry: TAncestry;
    // Nachfahren bzw. Implementierer des erwarteten Typs aus dem Index: "UNIT|NAME" und "NAME", einmal je Liste
    // ermittelt; nil = noch offen.
    FDescendantKeys: TDictionary<string, Boolean>;
    // Ziel der Zuweisung schon belegt (0 offen, 1 nein, 2 ja).
    FAssignedState: Integer;
    // Deklaration links vom ":=" (0 offen, 1 keine, 2 FAssignTarget).
    FAssignTargetState: Integer;
    FAssignTarget: TResolvedSymbol;
    function TargetAlreadyAssigned: Boolean;
    function AtValuePosition: Boolean;
    function IsAbstractType(const AType: TResolvedSymbol): Boolean;
    /// <summary>Klassen- oder Interfacetyp, der passen kann (bei Metaklasse nur Klassen); ATarget der erwartete.
    /// </summary>
    function IsTypeCandidate(const AType: TResolvedSymbol; out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Passung ohne Merkliste; AKnown False, wenn die Obergrenze der Prüfungen erreicht ist.</summary>
    function CheckTypeFit(const AType, ATarget: TResolvedSymbol; out AKnown: Boolean): Boolean;
  public
    /// <summary>ARequest liefert Baum, Resolver und Index; AExpected ist der erwartete Typ, '' ohne.</summary>
    constructor Create(ARequest: TCompletionRequest; const AContext: TCompletionContext; const AExpected: string);
    destructor Destroy; override;
    /// <summary>Erwarteter Klassen- oder Interfacetyp (bei einer Metaklasse die Klasse); False bei anderen,
    /// generischen, TObject und IInterface.</summary>
    function ExpectedTarget(out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Klassen- bzw. Interfacetyp AType passt zum erwarteten Typ.</summary>
    function TypeEntryFits(const AType: TResolvedSymbol): Boolean;
    /// <summary>ASymbol ist die Deklaration links vom ":=" (bei Klassen-, Interface- und Metaklassentypen).
    /// </summary>
    function IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Nachfahren bzw. Implementierer des erwarteten Typs aus dem Index ("UNIT|NAME" und "NAME").
    /// </summary>
    function DescendantKeys: TDictionary<string, Boolean>;
    /// <summary>Passender Klassentyp: abstrakt markieren; an Wertpositionen als TTyp.Create übernehmen, bei
    /// erwarteter Metaklasse nur den Namen.</summary>
    procedure MarkTypeEntry(const AType: TResolvedSymbol; var AItem: TCompletionItem);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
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

{ TCompletionTypeFit }

constructor TCompletionTypeFit.Create(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  const AExpected: string);
begin
  inherited Create;
  FRequest := ARequest;
  FContext := AContext;
  FExpected := AExpected;
  FTypeFits := TDictionary<string, Boolean>.Create;
end;

destructor TCompletionTypeFit.Destroy;
begin
  FTypeFits.Free;
  FDescendantKeys.Free;
  FAncestry.Free;
  inherited;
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
      if mSymbol.Found and (mSymbol.SymbolKind = TIndexSymbolKind.ClassType) and
        FRequest.Resolver.Queries.ClassRefTarget(mSymbol, mRef) then
      begin
        FTargetMeta := True;
        mSymbol := mRef;
      end;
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

function TCompletionTypeFit.IsAssignTarget(const ASymbol: TResolvedSymbol): Boolean;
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
    if (FRequest.Tree <> nil) and ExpectedTarget(mType) then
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

function TCompletionTypeFit.TargetAlreadyAssigned: Boolean;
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

/// <summary>Direkte Nachfahren (Klassen und Interfaces) von AName aus AIndex in AKeys ("UNIT|NAME" und "NAME");
/// neue Namen kommen an APending.</summary>
procedure AddDirectDescendants(const AIndex: ISymbolIndex; const AName: string; AKeys: TDictionary<string, Boolean>;
  APending: TList<string>);
var
  mLocation: TSymbolLocation;
  mName: string;
begin
  for mLocation in AIndex.Descendants(AName) do
  begin
    if mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType] then
    begin
      mName := UpperCase(mLocation.Symbol.Name);
      AKeys.AddOrSetValue(UpperCase(mLocation.UnitName) + '|' + mName, True);
      if not AKeys.ContainsKey(mName) then
      begin
        AKeys.Add(mName, True);
        APending.Add(mName);
      end;
    end;
  end;
end;

/// <summary>Alle Nachfahren von ATarget aus AIndex, transitiv über die direkten; die Namensliste verhindert
/// Schleifen.</summary>
procedure CollectDescendants(const AIndex: ISymbolIndex; const ATarget: string; AKeys: TDictionary<string, Boolean>);
var
  mPending: TList<string>;
  mPosition: Integer;
begin
  mPending := TList<string>.Create;
  try
    mPending.Add(UpperCase(ATarget));
    AKeys.AddOrSetValue(UpperCase(ATarget), True);
    mPosition := 0;
    while mPosition < mPending.Count do
    begin
      AddDirectDescendants(AIndex, mPending[mPosition], AKeys, mPending);
      Inc(mPosition);
    end;
  finally
    mPending.Free;
  end;
end;

function TCompletionTypeFit.DescendantKeys: TDictionary<string, Boolean>;
var
  mTarget: TResolvedSymbol;
begin
  if FDescendantKeys = nil then
  begin
    FDescendantKeys := TDictionary<string, Boolean>.Create;
    if (FRequest.Index <> nil) and ExpectedTarget(mTarget) then
    begin
      CollectDescendants(FRequest.Index, mTarget.Name, FDescendantKeys);
    end;
  end;
  Result := FDescendantKeys;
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
  // Nachfahren aus dem Index ohne Obergrenze (Handtest 2.3.1: bei leerem Präfix verbrauchten andere Typen die
  // Prüfungen, bevor TStringList drankam); die Einzelprüfung bleibt für Typen, die der Index so nicht kennt.
  Result := DescendantKeys.ContainsKey(UpperCase(AType.UnitName + '|' + AType.Name));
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
  if not FTargetMeta and (AType.TypeParams = '') and AtValuePosition then
  begin
    mName := AItem.InsertText;
    if mName = '' then
    begin
      mName := AItem.Name;
    end;
    AItem.InsertText := mName + '.Create';
    AItem.FitsLate := TargetAlreadyAssigned;
    // Zweites Create für ein belegtes Ziel wäre ein Leck: hinter die genau passenden Werte.
    AItem.FitsLoosely := AItem.FitsLoosely or AItem.FitsLate;
  end;
end;

end.
