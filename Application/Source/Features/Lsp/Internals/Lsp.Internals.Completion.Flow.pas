/// <summary>Verlauf der Routine für die Vervollständigung (#3248): was die aktuelle Routine vor dem Cursor mit Werten
/// getan hat (angelegt, zugewiesen, freigegeben, verwendet).</summary>
/// <remarks>
/// Verlauf der Routine für die Vervollständigung (#3248): was die aktuelle Routine vor dem Cursor mit Werten getan
/// hat (angelegt, zugewiesen, freigegeben, verwendet; TRoutineFlow), je Deklaration statt je Name. Daraus folgen
/// „schon belegt“ für das Ziel der Zuweisung (#3249, #3251, #3255), „freigegeben“, die angelegte lokale Variable
/// bei "Result := " (#3250) und der Rang der letzten Verwendung (#3253). Teil der Vervollständigung
/// (Lsp.Internals.Completion.TypeFit); je Liste ein Objekt, alles einmal ermittelt.</remarks>
unit Lsp.Internals.Completion.Flow;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Stand eines Werts am Cursor: nicht belegt, sicher belegt, sicher angelegt, sicher freigegeben,
  /// unklar (zuletzt in einem Zweig geändert, der vorher endet).</summary>
  TFlowState = (None, Assigned, Created, Released, Unknown);

  TFlowInfo = record
    State: TFlowState;
    /// <summary>Nummer des letzten Ereignisses (ab 1) in der Routine.</summary>
    LastUse: Integer;
    /// <summary>Rang nach LastUse: 1 = zuletzt.</summary>
    Rank: Integer;
  end;

  TCompletionFlow = class
  private
    // Nicht besessen.
    FRequest: TCompletionRequest;
    FContext: TCompletionContext;
    FExpected: string;
    // Ziel der Zuweisung (0 offen, 1 keins, 2 FTarget), Name ganz links und Offset der Kette.
    FTargetState: Integer;
    FTarget: TResolvedSymbol;
    FTargetChain: TArray<string>;
    FTargetOffset: Integer;
    // Stand je Deklaration (DeclarationKey); nil = noch nicht ermittelt.
    FInfos: TDictionary<string, TFlowInfo>;
    // Deklaration je Name (Großschreibung), am Cursor aufgelöst.
    FKeys: TDictionary<string, string>;
    /// <summary>Schlüssel der Deklaration zum Namen AName am Ziel (zwischengespeichert, Groß-/Kleinschreibung egal); ''
    /// wenn der Name nicht auflöst.</summary>
    function KeyOfName(const AName: string): string;
    /// <summary>Rechnet beim ersten Aufruf den Verlauf der Routine bis zum Cursor und merkt je Deklaration das
    /// Ergebnis; spätere Aufrufe tun nichts.</summary>
    procedure Build;
    /// <summary>Verlauf zu ASymbol; False, wenn die Routine nichts mit ihm getan hat.</summary>
    function InfoOf(const ASymbol: TResolvedSymbol; out AInfo: TFlowInfo): Boolean;
    /// <summary>True, wenn das Feld mit dem Schlüssel AKey im Konstruktor der Klasse angelegt wird.</summary>
    function CreatedInConstructor(const AKey: string): Boolean;
    /// <summary>True, wenn der Cursor in einem Zweig steht, der das Symbol mit dem Schlüssel AKey auf nil prüft (if X =
    /// nil bzw. not Assigned(X)).</summary>
    function NilGuarded(const AKey: string): Boolean;
  public
    /// <summary>AExpected ist der erwartete Typ am Cursor, '' ohne.</summary>
    constructor Create(ARequest: TCompletionRequest; const AContext: TCompletionContext; const AExpected: string);
    destructor Destroy; override;
    /// <summary>Deklaration links vom ":=" am Cursor ("Self.FList := |" → das Feld FList); False ohne.</summary>
    function AssignTarget(out ATarget: TResolvedSymbol): Boolean;
    /// <summary>Ziel der Zuweisung ist schon belegt: in der Routine sicher zugewiesen bzw. angelegt (ohne Freigabe
    /// danach) oder als Feld im Konstruktor der Klasse angelegt (#3251, nicht im Konstruktor oder Destruktor
    /// selbst); nie im Zweig "if X = nil then X := |" (#3255).</summary>
    function TargetAlreadyAssigned: Boolean;
    /// <summary>Merkmale des Werts ASymbol im Gültigkeitsbereich aus dem Verlauf: Released (#3249, passend dann nur
    /// lose), RecentUse (#3253), CreatedHere bei "Result := " (#3250) und PreferredOwner für Self (#3252).
    /// </summary>
    procedure MarkValue(const ASymbol: TResolvedSymbol; var AItem: TCompletionItem);
    /// <summary>Schlüssel der Deklaration (Datei und Stelle), '' ohne Datei.</summary>
    class function DeclarationKey(const ASymbol: TResolvedSymbol): string; static;
    /// <summary>Kette links vom ":=" vor APosition ("Self.FList := |" → Self, FList); nil ohne Zuweisung. AOffset
    /// ist der Anfang der Kette.</summary>
    class function AssignTargetChain(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
      out AOffset: Integer): TArray<string>; static;
    /// <summary>Erstes Argument eines Konstruktors, der eine TComponent erwartet ("TButton.Create(|", #3252):
    /// AExpected ist der erwartete Typ am Cursor.</summary>
    class function OwnerArgument(ARequest: TCompletionRequest; const AExpected: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.RoutineFlow;

{ TCompletionFlow }

constructor TCompletionFlow.Create(ARequest: TCompletionRequest; const AContext: TCompletionContext;
  const AExpected: string);
begin
  inherited Create;
  FRequest := ARequest;
  FContext := AContext;
  FExpected := AExpected;
end;

destructor TCompletionFlow.Destroy;
begin
  FInfos.Free;
  FKeys.Free;
  inherited;
end;

class function TCompletionFlow.DeclarationKey(const ASymbol: TResolvedSymbol): string;
begin
  Result := '';
  if ASymbol.Found and (ASymbol.FileName <> '') then
  begin
    Result := TPathKeys.KeyOf(ASymbol.FileName) + '|' + IntToStr(ASymbol.SelectionRange.StartPos.Line) + ':' +
      IntToStr(ASymbol.SelectionRange.StartPos.Character);
  end;
end;

class function TCompletionFlow.AssignTargetChain(const ATokens: TArray<TPascalToken>;
  const APosition: TTextPosition; out AOffset: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  AOffset := 0;
  mIndex := PreviousCode(ATokens, TokenBeforePosition(ATokens, APosition) + 1);
  // Das angefangene Wort am Cursor überspringen.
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

class function TCompletionFlow.OwnerArgument(ARequest: TCompletionRequest; const AExpected: string): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := False;
  if (ARequest.Tree = nil) or not SameText(AExpected, 'TComponent') then
  begin
    Exit;
  end;
  mTokens := ARequest.Tree.Tokens;
  mIndex := PreviousCode(mTokens, TokenBeforePosition(mTokens, ARequest.Position) + 1);
  // Das angefangene Wort am Cursor überspringen.
  if (mIndex >= 0) and (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) and
    (TTextPosition.Compare(ARequest.Position, mTokens[mIndex].EndPos) <= 0) then
  begin
    mIndex := PreviousCode(mTokens, mIndex);
  end;
  if (mIndex < 0) or not mTokens[mIndex].IsSymbol('(') then
  begin
    Exit;
  end;
  mIndex := PreviousCode(mTokens, mIndex);
  Result := (mIndex >= 0) and SameText(mTokens[mIndex].Text, 'Create');
end;

function TCompletionFlow.AssignTarget(out ATarget: TResolvedSymbol): Boolean;
begin
  if FTargetState = 0 then
  begin
    FTargetState := 1;
    if FRequest.Tree <> nil then
    begin
      FTargetChain := AssignTargetChain(FRequest.Tree.Tokens, FRequest.Position, FTargetOffset);
    end;
    if FTargetChain <> nil then
    begin
      FTarget := FRequest.Resolver.ResolveChain(FRequest.Tree, FRequest.FileName, FTargetChain, FTargetOffset);
      if DeclarationKey(FTarget) <> '' then
      begin
        FTargetState := 2;
      end;
    end;
  end;
  ATarget := FTarget;
  Result := FTargetState = 2;
end;

function TCompletionFlow.KeyOfName(const AName: string): string;
begin
  if not FKeys.TryGetValue(UpperCase(AName), Result) then
  begin
    Result := DeclarationKey(FRequest.Resolver.ResolveChain(FRequest.Tree, FRequest.FileName, [AName],
      FContext.Offset));
    FKeys.Add(UpperCase(AName), Result);
  end;
end;

/// <summary>Stand nach AEvent: Verwendungen ändern ihn nicht, Änderungen in einem früher endenden Zweig machen
/// ihn unklar.</summary>
function StateAfter(AState: TFlowState; const AEvent: TFlowEvent): TFlowState;
const
  cStates: array[TFlowKind] of TFlowState = (TFlowState.None, TFlowState.Assigned, TFlowState.Created,
    TFlowState.Released);
begin
  Result := AState;
  if AEvent.Kind = TFlowKind.Use then
  begin
    Exit;
  end;
  Result := TFlowState.Unknown;
  if AEvent.Definite then
  begin
    Result := cStates[AEvent.Kind];
  end;
end;

type
  TFlowPair = TPair<string, TFlowInfo>;

/// <summary>Rang je Eintrag nach LastUse, der zuletzt verwendete zuerst; LastUse ist je Eintrag verschieden.
/// </summary>
procedure RankInfos(AInfos: TDictionary<string, TFlowInfo>);
var
  mPairs: TArray<TFlowPair>;
  mIndex: Integer;
  mInfo: TFlowInfo;
begin
  mPairs := AInfos.ToArray;
  TArray.Sort<TFlowPair>(mPairs, TComparer<TFlowPair>.Construct(
    function(const ALeft, ARight: TFlowPair): Integer
    begin
      Result := ARight.Value.LastUse - ALeft.Value.LastUse;
    end));
  for mIndex := 0 to High(mPairs) do
  begin
    mInfo := mPairs[mIndex].Value;
    mInfo.Rank := mIndex + 1;
    AInfos.AddOrSetValue(mPairs[mIndex].Key, mInfo);
  end;
end;

procedure TCompletionFlow.Build;
var
  mTarget: TResolvedSymbol;
  mUntil, mIndex: Integer;
  mEvents: TArray<TFlowEvent>;
  mKey: string;
  mInfo: TFlowInfo;
begin
  if FInfos <> nil then
  begin
    Exit;
  end;
  FInfos := TDictionary<string, TFlowInfo>.Create;
  FKeys := TDictionary<string, string>.Create;
  if (FRequest.Tree = nil) or (FRequest.Resolver = nil) then
  begin
    Exit;
  end;
  // Bis vor das Ziel der Zuweisung: Das Ziel am Cursor ist keine frühere Zuweisung.
  mUntil := FContext.Offset;
  if AssignTarget(mTarget) and (FTargetOffset < mUntil) then
  begin
    mUntil := FTargetOffset;
  end;
  mEvents := TRoutineFlow.Events(FRequest.Tree, TRoutineFlow.BodyAt(FRequest.Tree, FContext.Offset), mUntil);
  for mIndex := 0 to High(mEvents) do
  begin
    mKey := KeyOfName(mEvents[mIndex].Name);
    if mKey = '' then
    begin
      Continue;
    end;
    if not FInfos.TryGetValue(mKey, mInfo) then
    begin
      mInfo := Default(TFlowInfo);
    end;
    mInfo.State := StateAfter(mInfo.State, mEvents[mIndex]);
    mInfo.LastUse := mIndex + 1;
    FInfos.AddOrSetValue(mKey, mInfo);
  end;
  RankInfos(FInfos);
end;

function TCompletionFlow.InfoOf(const ASymbol: TResolvedSymbol; out AInfo: TFlowInfo): Boolean;
var
  mKey: string;
begin
  AInfo := Default(TFlowInfo);
  Build;
  mKey := DeclarationKey(ASymbol);
  Result := (mKey <> '') and FInfos.TryGetValue(mKey, AInfo);
end;

function TCompletionFlow.CreatedInConstructor(const AKey: string): Boolean;
var
  mMethod, mBody: TSyntaxNode;
  mWord: string;
  mEvent: TFlowEvent;
begin
  Result := False;
  mMethod := TRoutineFlow.MethodAt(FRequest.Tree, FTargetOffset);
  if (mMethod = nil) or (FTarget.SymbolKind <> TIndexSymbolKind.Field) then
  begin
    Exit;
  end;
  // Im Konstruktor selbst gilt der Verlauf, im Destruktor ist ein neues Anlegen nach der Freigabe gewollt.
  mWord := TRoutineFlow.RoutineWord(FRequest.Tree, mMethod);
  if (mWord = 'constructor') or (mWord = 'destructor') then
  begin
    Exit;
  end;
  for mBody in TRoutineFlow.ConstructorBodies(FRequest.Tree, TRoutineFlow.ClassOf(mMethod)) do
  begin
    for mEvent in TRoutineFlow.Events(FRequest.Tree, mBody, MaxInt) do
    begin
      if (mEvent.Kind = TFlowKind.Create) and (DeclarationKey(FRequest.Resolver.ResolveChain(FRequest.Tree,
        FRequest.FileName, [mEvent.Name], mEvent.Offset)) = AKey) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function TCompletionFlow.NilGuarded(const AKey: string): Boolean;
var
  mName: string;
  mOffset: Integer;
begin
  Result := TRoutineFlow.NilGuardAt(FRequest.Tree, FRequest.Position, mName, mOffset) and
    (DeclarationKey(FRequest.Resolver.ResolveChain(FRequest.Tree, FRequest.FileName, [mName], mOffset)) = AKey);
end;

function TCompletionFlow.TargetAlreadyAssigned: Boolean;
var
  mTarget: TResolvedSymbol;
  mInfo: TFlowInfo;
  mKey: string;
begin
  if not AssignTarget(mTarget) then
  begin
    Exit(False);
  end;
  mKey := DeclarationKey(mTarget);
  if NilGuarded(mKey) then
  begin
    Exit(False);
  end;
  if InfoOf(mTarget, mInfo) and (mInfo.State <> TFlowState.None) then
  begin
    Exit(mInfo.State in [TFlowState.Assigned, TFlowState.Created]);
  end;
  Result := CreatedInConstructor(mKey);
end;

procedure TCompletionFlow.MarkValue(const ASymbol: TResolvedSymbol; var AItem: TCompletionItem);
var
  mInfo: TFlowInfo;
  mTarget: TResolvedSymbol;
begin
  if (ASymbol.Name = '') or (FContext.Kind <> TCompletionContextKind.Scope) then
  begin
    Exit;
  end;
  // Owner einer neuen Komponente: Self vorn.
  AItem.PreferredOwner := AItem.Fits and SameText(ASymbol.Name, 'Self') and OwnerArgument(FRequest, FExpected);
  if ASymbol.IsType or not InfoOf(ASymbol, mInfo) then
  begin
    Exit;
  end;
  AItem.RecentUse := mInfo.Rank;
  AItem.Released := mInfo.State = TFlowState.Released;
  // Freigegebene Werte hinter die übrigen passenden.
  AItem.FitsLoosely := AItem.FitsLoosely or (AItem.Fits and AItem.Released);
  AItem.CreatedHere := AItem.Fits and (mInfo.State = TFlowState.Created) and (ASymbol.Kind = TResolvedKind.Local) and
    not ASymbol.IsParameter and AssignTarget(mTarget) and (Length(FTargetChain) = 1) and
    SameText(FTargetChain[0], 'Result');
end;

end.
