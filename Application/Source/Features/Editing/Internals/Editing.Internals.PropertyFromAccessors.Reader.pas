/// <summary>Property aus Getter und Setter: Klassen lesen – Abschnitte, Zugriffsmethoden und daraus die fehlenden
/// Properties.</summary>
/// <remarks>
/// Property aus Getter und Setter (#682): Klassen lesen – Abschnitte, Zugriffsmethoden und daraus die fehlenden
/// Properties (#3096: aus Editing.Internals.PropertyFromAccessors gelöst).</remarks>
unit Editing.Internals.PropertyFromAccessors.Reader;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.PropertyFromAccessors.Shared;

type
  /// <summary>Abschnitt einer Klasse: Sichtbarkeitszeile (bzw. Kopfzeile) und Zeilen der Mitglieder.</summary>
  TClassSection = record
    Section: TMemberSection;
    IsStrict: Boolean;
    /// <summary>Zeile des Schlüsselworts; beim ersten Abschnitt ohne Schlüsselwort die Kopfzeile.</summary>
    HeadLine: Integer;
    /// <summary>Letzte Zeile je Mitglied.</summary>
    MemberLines: TArray<Integer>;
  end;

  TRoutineInfo = record
    Node: TSyntaxNode;
    Name: string;
    IsFunction: Boolean;
    IsClassMethod: Boolean;
    ResultType: string;
    /// <summary>Je Parameter "const A: Integer" (Gruppen einzeln) und der Typ allein.</summary>
    ParameterTexts: TArray<string>;
    ParameterTypes: TArray<string>;
    /// <summary>Alle Parameter ohne var/out und ohne Standardwert.</summary>
    PlainParameters: Boolean;
    Section: TMemberSection;
    Virtual_: Boolean;
  end;

  TClassReader = class
  private
    FText: string;
    FTree: TSyntaxTree;
    FLines: TArray<string>;
    FOptions: TPropertyFromAccessorsOptions;
    FDecl: TSyntaxNode;
    FClassNode: TSyntaxNode;
    FRoutines: TArray<TRoutineInfo>;
    FMembers: TArray<string>;
    FFields: TDictionary<string, string>;
    FUsedAccessors: TArray<string>;
    /// <summary>Anzahl der Methoden je Name (Großbuchstaben); ersetzt das Abzählen aller Methoden je Kandidat.
    /// </summary>
    FNameCounts: TDictionary<string, Integer>;
    /// <summary>Wie oft eine Routine namens AName in der Klasse deklariert ist (Überladungen); 0 ohne.</summary>
    function Count(const AName: string): Integer;
    /// <summary>True, wenn die Klasse ein Feld, eine Routine oder Property AName hat.</summary>
    function HasMember(const AName: string): Boolean;
    /// <summary>Entfernt das passende Präfix aus den Optionen von AName; Rest in ABase; False ohne passendes
    /// Präfix.</summary>
    function Strip(const AName: string; AGetter: Boolean; const AResultType: string; out ABase: string): Boolean;
    /// <summary>Zugriffsmethode aus ARoutine: Name, Abschnitt, virtual und Stelle des Namens.</summary>
    function Method(const ARoutine: TRoutineInfo): TAccessorMethod;
    /// <summary>True, wenn der Rumpf des Getters AGetter nur aus „Result := AField;“ besteht.</summary>
    function TrivialGetter(const AGetter, AField: string): Boolean;
    /// <summary>Liest ein Mitglied in den Abschnitt ASection: Zeilen, Namen und Feldtypen.</summary>
    procedure ReadMember(AChild: TSyntaxNode; var ASection: TClassSection);
    /// <summary>Merkt sich die Namen hinter read und write der Property AProperty als schon benutzt.</summary>
    procedure ReadUsedAccessors(AProperty: TSyntaxNode);
    /// <summary>Liest Kopf, Parameter und Ergebnistyp der Routine ANode im Abschnitt ASection.</summary>
    procedure ReadRoutine(ANode: TSyntaxNode; ASection: TMemberSection);
    /// <summary>Kann ARoutine Zugriffsmethode sein (keine Klassenmethode, nicht überladen, noch unbenutzt)?</summary>
    function IsCandidate(const ARoutine: TRoutineInfo): Boolean;
    /// <summary>ARoutine unter dem Namen ohne Präfix in AMap; False, wenn kein Präfix passt oder der Name schon
    /// vergeben ist (bei GetX und IsX gewinnt der Präfix, der zuerst eingestellt ist).</summary>
    function AddAccessor(AMap: TDictionary<string, TRoutineInfo>; const ARoutine: TRoutineInfo; AGetter: Boolean;
      out AKey: string): Boolean;
    /// <summary>Ordnet die Routinen als Getter oder Setter nach ihrem Grundnamen ein; AOrder hält die Reihenfolge des
    /// ersten Auftretens.</summary>
    procedure Classify(AGetters, ASetters: TDictionary<string, TRoutineInfo>; AOrder: TList<string>);
    /// <summary>Füllt Typ, Indexparameter und Getter von AItem; liefert den Grundnamen.</summary>
    function FillFromGetter(var AItem: TAccessorProperty; const AGetter: TRoutineInfo): string;
    /// <summary>Füllt Typ, Indexparameter und Setter von AItem; liefert den Grundnamen.</summary>
    function FillFromSetter(var AItem: TAccessorProperty; const ASetter: TRoutineInfo): string;
    /// <summary>Indizierte Properties in der Mehrzahl, wenn der Name frei ist.</summary>
    function PropertyName(const AItem: TAccessorProperty; const ABase: string): string;
    /// <summary>Feld FX für "read", wenn der Getter es nur liefert und es denselben Typ hat; sonst ''.</summary>
    function ReadFieldOf(const AItem: TAccessorProperty; const AGetter: TRoutineInfo; const ABase: string): string;
    /// <summary>Property zum Grundnamen AKey aus Getter und/oder Setter; False, wenn keine entsteht.</summary>
    function PropertyFor(const AKey: string; AGetters, ASetters: TDictionary<string, TRoutineInfo>;
      out AItem: TAccessorProperty): Boolean;
  public
    Sections: TArray<TClassSection>;
    /// <summary>Liest die Klasse ADecl aus ATree (gehört dem Aufrufer) mit Abschnitten, Mitgliedern und
    /// Routinen.</summary>
    constructor Create(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>; ADecl: TSyntaxNode;
      const AOptions: TPropertyFromAccessorsOptions);
    destructor Destroy; override;
    /// <summary>Fehlende Properties der Klasse in der Reihenfolge der Zugriffsmethoden; nil ohne.</summary>
    function Properties: TArray<TAccessorProperty>;
    /// <summary>Knoten des Klassentyps in der Deklaration.</summary>
    function ClassNode: TSyntaxNode;
  end;

/// <summary>Typdeklarationen mit Klasse (auch geschachtelt), in Reihenfolge.</summary>
function ClassDecls(ATree: TSyntaxTree): TArray<TSyntaxNode>;

/// <summary>Klassendeklarationen, die ALine enthalten; steigt nur in Knoten ab, die die Zeile abdecken
/// (große Units: nicht jede Klasse je Cursorbewegung lesen).</summary>
function ClassDeclsAt(ATree: TSyntaxTree; ALine: Integer): TArray<TSyntaxNode>;

/// <summary>Property-Kandidaten der Klassen ADecls.</summary>
function PropertiesOf(ATree: TSyntaxTree; const AText: string; const ADecls: TArray<TSyntaxNode>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TAccessorProperty>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  Atlas.Common.Pascal.Contract,
  Atlas.Text.Lines,
  Atlas.Text.Arrays;

const
  cVirtualDirectives: array[0..5] of string = ('virtual', 'dynamic', 'override', 'abstract', 'reintroduce', 'message');

{ Text }

function NodeText(const AText: string; ANode: TSyntaxNode): string;
begin
  Result := Copy(AText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function SectionOf(const AName: string; out AIsStrict: Boolean): TMemberSection;
begin
  AIsStrict := ContainsText(AName, 'strict');
  if EndsText('private', AName) then
  begin
    Result := TMemberSection.Private_;
  end
  else if EndsText('protected', AName) then
  begin
    Result := TMemberSection.Protected_;
  end
  else if EndsText('published', AName) then
  begin
    Result := TMemberSection.Published_;
  end
  else
  begin
    Result := TMemberSection.Public_;
  end;
end;

/// <summary>Neuer Abschnitt ab der Sichtbarkeit AVisibility.</summary>
function SectionAt(AVisibility: TSyntaxNode): TClassSection;
var
  mIsStrict: Boolean;
begin
  Result := Default(TClassSection);
  Result.Section := SectionOf(AVisibility.Name, mIsStrict);
  Result.IsStrict := mIsStrict;
  Result.HeadLine := AVisibility.StartPos.Line;
end;

/// <summary>Ergebnistyp und Direktiven aus den Kindern des Kopfs ANode.</summary>
procedure ReadHeadChildren(const AText: string; ANode: TSyntaxNode; var AInfo: TRoutineInfo);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    if mChild.Kind = TSyntaxKind.TypeReference then
    begin
      AInfo.ResultType := TTextLines.CollapseSpace(NodeText(AText, mChild));
    end
    else if (mChild.Kind = TSyntaxKind.Directive) and (IndexText(mChild.Name, cVirtualDirectives) >= 0) then
    begin
      AInfo.Virtual_ := True;
    end;
  end;
end;

/// <summary>Parameter(gruppe) AParameter; ohne Typ (untypisiert), mit Standardwert, var oder out: keine
/// Zugriffsmethode.</summary>
procedure ReadParameter(const AText: string; AParameter: TSyntaxNode; var AInfo: TRoutineInfo);
var
  mTypeRef: TSyntaxNode;
  mModifier, mTypeName, mName: string;
begin
  mTypeRef := AParameter.FindChild(TSyntaxKind.TypeReference);
  if (mTypeRef = nil) or (AParameter.ChildCount > 1) or
    not (AParameter.Modifier in [TParameterModifier.None, TParameterModifier.ConstParam]) then
  begin
    AInfo.PlainParameters := False;
    Exit;
  end;
  mTypeName := TTextLines.CollapseSpace(NodeText(AText, mTypeRef));
  mModifier := '';
  if AParameter.Modifier = TParameterModifier.ConstParam then
  begin
    mModifier := 'const ';
  end;
  for mName in AParameter.Name.Split([',']) do
  begin
    AInfo.ParameterTexts := AInfo.ParameterTexts + [mModifier + Trim(mName) + ': ' + mTypeName];
    AInfo.ParameterTypes := AInfo.ParameterTypes + [mTypeName];
  end;
end;

/// <summary>Passt der Präfix APrefix zum Namen AName einer Zugriffsmethode? Is und Has nur für Boolean-Getter,
/// Set nur für Setter, Get nur für Getter.</summary>
function PrefixFits(const APrefix, AName: string; AGetter: Boolean; const AResultType: string): Boolean;
begin
  Result := (APrefix <> '') and (Length(AName) > Length(APrefix)) and StartsText(APrefix, AName) and
    CharInSet(AName[Length(APrefix) + 1], ['A'..'Z', '_']);
  if not Result then
  begin
    Exit;
  end;
  if AGetter then
  begin
    Result := not SameText(APrefix, 'Set') and
      not (MatchText(APrefix, ['Is', 'Has']) and not SameText(AResultType, 'Boolean'));
  end
  else
  begin
    Result := not MatchText(APrefix, ['Get', 'Is', 'Has']);
  end;
end;

{ TClassReader }

constructor TClassReader.Create(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  ADecl: TSyntaxNode; const AOptions: TPropertyFromAccessorsOptions);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mCurrent: TClassSection;
begin
  inherited Create;
  FTree := ATree;
  FText := AText;
  FLines := ALines;
  FDecl := ADecl;
  FOptions := AOptions;
  FClassNode := ADecl.FindChild(TSyntaxKind.ClassType);
  FFields := TDictionary<string, string>.Create;
  FNameCounts := TDictionary<string, Integer>.Create;
  mCurrent := Default(TClassSection);
  mCurrent.Section := TMemberSection.Public_;
  mCurrent.HeadLine := ADecl.StartPos.Line;
  for mIndex := 0 to FClassNode.ChildCount - 1 do
  begin
    mChild := FClassNode[mIndex];
    if mChild.Kind = TSyntaxKind.Visibility then
    begin
      Sections := Sections + [mCurrent];
      mCurrent := SectionAt(mChild);
    end
    else
    begin
      ReadMember(mChild, mCurrent);
    end;
  end;
  Sections := Sections + [mCurrent];
end;

destructor TClassReader.Destroy;
begin
  FNameCounts.Free;
  FFields.Free;
  inherited;
end;

function TClassReader.Count(const AName: string): Integer;
begin
  if not FNameCounts.TryGetValue(UpperCase(AName), Result) then
  begin
    Result := 0;
  end;
end;

function TClassReader.HasMember(const AName: string): Boolean;
begin
  Result := IndexText(AName, FMembers) >= 0;
end;

function TClassReader.Strip(const AName: string; AGetter: Boolean; const AResultType: string;
  out ABase: string): Boolean;
var
  mPrefix: string;
begin
  for mPrefix in FOptions.Prefixes do
  begin
    if PrefixFits(mPrefix, AName, AGetter, AResultType) then
    begin
      ABase := Copy(AName, Length(mPrefix) + 1, MaxInt);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassReader.Method(const ARoutine: TRoutineInfo): TAccessorMethod;
var
  mToken: Integer;
  mTokens: TArray<TPascalToken>;
begin
  Result := Default(TAccessorMethod);
  Result.Name := ARoutine.Name;
  Result.Section := ARoutine.Section;
  Result.Virtual_ := ARoutine.Virtual_;
  Result.NamePos := ARoutine.Node.StartPos;
  mTokens := FTree.Tokens;
  for mToken := TSyntaxTree.FirstTokenOf(mTokens, ARoutine.Node.StartOffset) to High(mTokens) do
  begin
    if (mTokens[mToken].Offset >= ARoutine.Node.StartOffset) and
      (mTokens[mToken].Kind = TPascalTokenKind.Identifier) and
      SameText(mTokens[mToken].Text, ARoutine.Name) then
    begin
      Result.NamePos := mTokens[mToken].StartPos;
      Break;
    end;
  end;
  Result.FirstLine := ARoutine.Node.StartPos.Line;
  while (Result.FirstLine > 0) and StartsText('///', Trim(FLines[Result.FirstLine - 1])) do
  begin
    Dec(Result.FirstLine);
  end;
  Result.LastLine := ARoutine.Node.EndPos.Line;
end;

function TClassReader.TrivialGetter(const AGetter, AField: string): Boolean;
var
  mQualified: string;
  mFound: TSyntaxNode;
begin
  mQualified := FDecl.Name + '.' + AGetter;
  mFound := nil;
  FTree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (mFound = nil) and (ANode.Kind = TSyntaxKind.RoutineDecl) and SameText(ANode.Name, mQualified) then
      begin
        mFound := ANode;
      end;
      Result := mFound = nil;
    end);
  Result := False;
  // Nur Kopf und Rumpf, im Rumpf genau "Result := FX;".
  if (mFound = nil) or (mFound.ChildCount <> 2) or (mFound[1].Kind <> TSyntaxKind.Block) or
    (mFound[1].ChildCount <> 1) then
  begin
    Exit;
  end;
  mFound := mFound[1][0];
  Result := (mFound.Kind = TSyntaxKind.AssignStatement) and SameText(mFound.Name, 'Result') and
    (mFound.ChildCount = 2) and (mFound[1].Kind = TSyntaxKind.Identifier) and SameText(mFound[1].Name, AField);
end;

procedure TClassReader.ReadMember(AChild: TSyntaxNode; var ASection: TClassSection);
var
  mTypeRef: TSyntaxNode;
begin
  if AChild.Kind <> TSyntaxKind.TypeReference then
  begin
    ASection.MemberLines := ASection.MemberLines + [AChild.EndPos.Line];
  end;
  if AChild.Kind in [TSyntaxKind.Field, TSyntaxKind.RoutineHeader, TSyntaxKind.PropertyDecl] then
  begin
    FMembers := FMembers + [AChild.Name];
  end;
  if AChild.Kind = TSyntaxKind.Field then
  begin
    mTypeRef := AChild.FindChild(TSyntaxKind.TypeReference);
    if mTypeRef <> nil then
    begin
      FFields.AddOrSetValue(UpperCase(AChild.Name), TTextLines.CollapseSpace(NodeText(FText, mTypeRef)));
    end;
  end
  else if AChild.Kind = TSyntaxKind.RoutineHeader then
  begin
    ReadRoutine(AChild, ASection.Section);
  end
  else if AChild.Kind = TSyntaxKind.PropertyDecl then
  begin
    ReadUsedAccessors(AChild);
  end;
end;

procedure TClassReader.ReadUsedAccessors(AProperty: TSyntaxNode);
var
  mMatch: TMatch;
begin
  mMatch := TRegEx.Match(NodeText(FText, AProperty), '\b(?:read|write)\s+(\w+)', [roIgnoreCase]);
  while mMatch.Success do
  begin
    FUsedAccessors := FUsedAccessors + [mMatch.Groups[1].Value];
    mMatch := mMatch.NextMatch;
  end;
end;

procedure TClassReader.ReadRoutine(ANode: TSyntaxNode; ASection: TMemberSection);
var
  mInfo: TRoutineInfo;
  mIndex: Integer;
  mParameters: TSyntaxNode;
  mHead: string;
begin
  mInfo := Default(TRoutineInfo);
  mInfo.Node := ANode;
  mInfo.Name := ANode.Name;
  mInfo.Section := ASection;
  mHead := Copy(FText, ANode.StartOffset + 1, 20);
  mInfo.IsClassMethod := TRegEx.IsMatch(mHead, '^class\s', [roIgnoreCase]);
  if mInfo.IsClassMethod then
  begin
    mHead := TrimLeft(Copy(mHead, 6, MaxInt));
  end;
  mInfo.IsFunction := StartsText('function', mHead);
  // Generische Methoden kann eine Property nicht benutzen.
  mInfo.PlainParameters := ANode.FindChild(TSyntaxKind.GenericParams) = nil;
  ReadHeadChildren(FText, ANode, mInfo);
  mParameters := ANode.FindChild(TSyntaxKind.Parameters);
  if mParameters <> nil then
  begin
    for mIndex := 0 to mParameters.ChildCount - 1 do
    begin
      ReadParameter(FText, mParameters[mIndex], mInfo);
    end;
  end;
  FRoutines := FRoutines + [mInfo];
  FNameCounts.AddOrSetValue(UpperCase(mInfo.Name), Count(mInfo.Name) + 1);
end;

function TClassReader.IsCandidate(const ARoutine: TRoutineInfo): Boolean;
begin
  Result := not ARoutine.IsClassMethod and ARoutine.PlainParameters and (Count(ARoutine.Name) = 1) and
    (IndexText(ARoutine.Name, FUsedAccessors) < 0);
end;

/// <summary>Passen Getter und Setter zusammen (Typ und Indexparameter)?</summary>
function AccessorsMatch(const AGetter, ASetter: TRoutineInfo): Boolean;
var
  mIndexTypes: TArray<string>;
begin
  mIndexTypes := Copy(ASetter.ParameterTypes, 0, Length(ASetter.ParameterTypes) - 1);
  Result := SameText(AGetter.ResultType, ASetter.ParameterTypes[High(ASetter.ParameterTypes)]) and
    TTextArrays.SameTexts(AGetter.ParameterTypes, mIndexTypes);
end;

function TClassReader.AddAccessor(AMap: TDictionary<string, TRoutineInfo>; const ARoutine: TRoutineInfo;
  AGetter: Boolean; out AKey: string): Boolean;
var
  mBase: string;
begin
  AKey := '';
  Result := Strip(ARoutine.Name, AGetter, ARoutine.ResultType, mBase);
  if not Result then
  begin
    Exit;
  end;
  AKey := UpperCase(mBase);
  Result := not AMap.ContainsKey(AKey);
  if Result then
  begin
    AMap.Add(AKey, ARoutine);
  end;
end;

procedure TClassReader.Classify(AGetters, ASetters: TDictionary<string, TRoutineInfo>; AOrder: TList<string>);
var
  mRoutine: TRoutineInfo;
  mKey: string;
  mAdded: Boolean;
begin
  for mRoutine in FRoutines do
  begin
    if not IsCandidate(mRoutine) then
    begin
      Continue;
    end;
    if mRoutine.IsFunction and (mRoutine.ResultType <> '') then
    begin
      mAdded := AddAccessor(AGetters, mRoutine, True, mKey);
    end
    else if not mRoutine.IsFunction and (Length(mRoutine.ParameterTypes) > 0) then
    begin
      mAdded := AddAccessor(ASetters, mRoutine, False, mKey);
    end
    else
    begin
      mAdded := False;
    end;
    if mAdded and (AOrder.IndexOf(mKey) < 0) then
    begin
      AOrder.Add(mKey);
    end;
  end;
end;

function TClassReader.FillFromGetter(var AItem: TAccessorProperty; const AGetter: TRoutineInfo): string;
begin
  Strip(AGetter.Name, True, AGetter.ResultType, Result);
  AItem.TypeName := AGetter.ResultType;
  AItem.IndexParameters := string.Join('; ', AGetter.ParameterTexts);
  AItem.IndexCount := Length(AGetter.ParameterTexts);
  AItem.Getter := Method(AGetter);
end;

function TClassReader.FillFromSetter(var AItem: TAccessorProperty; const ASetter: TRoutineInfo): string;
begin
  Strip(ASetter.Name, False, '', Result);
  AItem.TypeName := ASetter.ParameterTypes[High(ASetter.ParameterTypes)];
  AItem.IndexParameters := string.Join('; ', Copy(ASetter.ParameterTexts, 0, Length(ASetter.ParameterTexts) - 1));
  AItem.IndexCount := Length(ASetter.ParameterTexts) - 1;
end;

function TClassReader.PropertyName(const AItem: TAccessorProperty; const ABase: string): string;
begin
  Result := ABase;
  if AItem.IsIndexed and not HasMember(Plural(ABase)) then
  begin
    Result := Plural(ABase);
  end;
end;

function TClassReader.ReadFieldOf(const AItem: TAccessorProperty; const AGetter: TRoutineInfo;
  const ABase: string): string;
var
  mFieldType: string;
begin
  Result := '';
  if AItem.IsIndexed or not FFields.TryGetValue(UpperCase('F' + ABase), mFieldType) then
  begin
    Exit;
  end;
  if SameText(mFieldType, AItem.TypeName) and TrivialGetter(AGetter.Name, 'F' + ABase) then
  begin
    Result := 'F' + ABase;
  end;
end;

function TClassReader.PropertyFor(const AKey: string; AGetters, ASetters: TDictionary<string, TRoutineInfo>;
  out AItem: TAccessorProperty): Boolean;
var
  mGetter, mSetter: TRoutineInfo;
  mHasGetter, mHasSetter: Boolean;
  mBase: string;
begin
  mHasGetter := AGetters.TryGetValue(AKey, mGetter);
  mHasSetter := ASetters.TryGetValue(AKey, mSetter);
  AItem := Default(TAccessorProperty);
  AItem.ClassName := FDecl.Name;
  AItem.ClassLine := FDecl.StartPos.Line;
  AItem.Getter.NamePos := TTextPosition.Create(-1, -1);
  AItem.Setter.NamePos := TTextPosition.Create(-1, -1);
  // Nicht zusammenpassende Paare: die Property entsteht nur aus dem Getter.
  if mHasGetter and mHasSetter and not AccessorsMatch(mGetter, mSetter) then
  begin
    mHasSetter := False;
  end;
  if mHasGetter then
  begin
    mBase := FillFromGetter(AItem, mGetter);
  end
  else
  begin
    mBase := FillFromSetter(AItem, mSetter);
  end;
  if mHasSetter then
  begin
    AItem.Setter := Method(mSetter);
  end;
  AItem.Name := PropertyName(AItem, mBase);
  Result := not HasMember(AItem.Name);
  if Result and mHasGetter then
  begin
    AItem.ReadField := ReadFieldOf(AItem, mGetter, mBase);
  end;
end;

function TClassReader.Properties: TArray<TAccessorProperty>;
var
  mOrder: TList<string>;
  mGetters, mSetters: TDictionary<string, TRoutineInfo>;
  mKey: string;
  mItem: TAccessorProperty;
begin
  Result := nil;
  mOrder := TList<string>.Create;
  mGetters := TDictionary<string, TRoutineInfo>.Create;
  mSetters := TDictionary<string, TRoutineInfo>.Create;
  try
    Classify(mGetters, mSetters, mOrder);
    for mKey in mOrder do
    begin
      if PropertyFor(mKey, mGetters, mSetters, mItem) then
      begin
        Result := Result + [mItem];
      end;
    end;
  finally
    mSetters.Free;
    mGetters.Free;
    mOrder.Free;
  end;
end;

function TClassReader.ClassNode: TSyntaxNode;
begin
  Result := FClassNode;
end;

/// <summary>Mehrzeilige Klassendeklaration?</summary>
function IsClassDecl(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.TypeDecl) and (ANode.FindChild(TSyntaxKind.ClassType) <> nil) and
    (ANode.FindChild(TSyntaxKind.ClassType).EndPos.Line > ANode.StartPos.Line);
end;

/// <summary>Typdeklarationen mit Klasse (auch geschachtelt), in Reihenfolge.</summary>
function ClassDecls(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    ATree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        if IsClassDecl(ANode) then
        begin
          mFound := mFound + [ANode];
        end;
        Result := True;
      end);
  end;
  Result := mFound;
end;

/// <summary>Klassendeklarationen, die ALine enthalten; steigt nur in Knoten ab, die die Zeile abdecken
/// (große Units: nicht jede Klasse je Cursorbewegung lesen).</summary>
function ClassDeclsAt(ATree: TSyntaxTree; ALine: Integer): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    ATree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        Result := (ANode = ATree.Root) or ((ANode.StartPos.Line <= ALine) and (ANode.EndPos.Line >= ALine));
        if Result and IsClassDecl(ANode) then
        begin
          mFound := mFound + [ANode];
        end;
      end);
  end;
  Result := mFound;
end;

/// <summary>Property-Kandidaten der Klassen ADecls.</summary>
function PropertiesOf(ATree: TSyntaxTree; const AText: string; const ADecls: TArray<TSyntaxNode>;
  const AOptions: TPropertyFromAccessorsOptions): TArray<TAccessorProperty>;
var
  mDecl: TSyntaxNode;
  mReader: TClassReader;
  mLines: TArray<string>;
begin
  Result := nil;
  if ADecls = nil then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(AText);
  for mDecl in ADecls do
  begin
    mReader := TClassReader.Create(ATree, AText, mLines, mDecl, AOptions);
    try
      Result := Result + mReader.Properties;
    finally
      mReader.Free;
    end;
  end;
end;

end.
