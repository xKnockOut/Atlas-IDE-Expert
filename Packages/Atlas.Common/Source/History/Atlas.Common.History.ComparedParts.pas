/// <summary>Ein Stand einer Unit, für „Atlas (Struktur)“ (#3954) in Teile oberster Ebene zerlegt.</summary>
/// <remarks>
/// Grundlage von TStructuredDiff. Die Teile kommen aus TDeclarationParts (Typen samt Klassendeklaration, Routinen und
/// Methodenrümpfe, Konstanten, Variablen, initialization und finalization). Für den Vergleich gilt dazu:
///
/// - Schlüssel ist Art, Abschnitt (interface, implementation, Rumpf, Vorwärtsdeklaration) und Name samt
///   Parametertypen, so bleiben Überladungen getrennt und „TFoo = class;“ vertritt nicht die Klasse.
/// - Zu einem Teil gehören auch seine Attribute und der Kommentar am Zeilenende, nicht aber die Marke { TFoo } über
///   den Methoden einer Klasse (TStructuredParts.IsClassMark).
/// - OtherText ist, was danach übrig bleibt (uses, Direktiven, lose Kommentare, Name der Unit). Der Vergleich zeigt es
///   nicht, sagt aber, ob es sich geändert hat.
/// - Programme und Packages haben keine solchen Teile: NoUnit, verglichen wird dann nach Zeilen.</remarks>
unit Atlas.Common.History.ComparedParts;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclarationParts;

type
{$SCOPEDENUMS ON}
  /// <summary>Als was ein Teil dasteht: Deklaration, Rumpf einer Routine oder Vorwärtsdeklaration eines Typs.</summary>
  TStructuredRole = (Declaration, Body, ForwardType);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Teil in einem der beiden Stände.</summary>
  TStructuredSide = record
    /// <summary>Name wie deklariert (TFoo.Bar), bei einer Vorwärtsdeklaration „TFoo.forward“.</summary>
    Name: string;
    /// <summary>Erste Zeile ab 0, samt Kommentaren über der Deklaration.</summary>
    StartLine: Integer;
    /// <summary>Letzte Zeile ab 0.</summary>
    EndLine: Integer;
    /// <summary>Quelltext des Teils.</summary>
    Text: string;
    /// <summary>Abstand in Text hinter dem Namen, bei einer Methode hinter dem Namen ohne Klasse.</summary>
    NameEnd: Integer;
    /// <summary>Text hinter dem Namen ohne Leerzeichen am Zeilenende: In verschiedenen Klassen (TKasse.Lesen,
    /// TBon.Lesen) ist er gleich, wenn Parameter und Rumpf es sind.</summary>
    function AfterName: string;
  end;

  /// <summary>Namen, die ein Teil deklariert, klein geschrieben.</summary>
  TDeclaredNames = record
    /// <summary>Alle, auch Parameter und lokale Variablen.</summary>
    Own: TArray<string>;
    /// <summary>Die, die auch andere Teile verwenden: der Teil selbst und die Mitglieder eines Typs.</summary>
    Shared: TArray<string>;
  end;

  /// <summary>Teil eines Stands mit Schlüssel und vergleichbarem Text.</summary>
  TComparedPart = record
    /// <summary>Der Teil, wie TDeclarationParts ihn liefert.</summary>
    Part: TDeclarationPart;
    /// <summary>Als was er dasteht.</summary>
    Role: TStructuredRole;
    /// <summary>Art, Abschnitt, Name und Parametertypen in Kleinschreibung; je Stand eindeutig.</summary>
    Key: string;
    /// <summary>Name, Zeilen und Text.</summary>
    Side: TStructuredSide;
    /// <summary>Text ohne Leerzeichen am Zeilenende, Zeilen durch LF getrennt.</summary>
    Normalized: string;
    /// <summary>Abschnitt des Schlüssels: Rumpf, Vorwärtsdeklaration, interface oder implementation.</summary>
    function Section: string;
  end;

  /// <summary>Ein Stand, zerlegt.</summary>
  TComparedStand = class
  private
    /// <summary>Der ganze Text.</summary>
    FText: string;
    /// <summary>Baum des Stands; nil bei leerem Text.</summary>
    FTree: TSyntaxTree;
    /// <summary>Token des Baums.</summary>
    FTokens: TArray<TPascalToken>;
    /// <summary>Je Token, ob es zu einem Teil gehört oder nicht zählt.</summary>
    FUsed: TArray<Boolean>;
    /// <summary>Anfang einer Deklaration → Anfang ihres ersten Attributs.</summary>
    FAttributes: TDictionary<Integer, Integer>;
    /// <summary>Wie oft jeder Schlüssel schon vorkam.</summary>
    FSeen: TDictionary<string, Integer>;
    /// <summary>Werte der gleichnamigen Eigenschaften.</summary>
    FParts: TArray<TComparedPart>;
    FParsed: Boolean;
    FNoUnit: Boolean;
    FOtherText: string;
    /// <summary>Liest FText; danach stehen FParsed, FNoUnit, FParts und FOtherText fest.</summary>
    procedure Read;
    /// <summary>Merkt die Attribute vor den Deklarationen unter ANode.</summary>
    procedure FindAttributes(ANode: TSyntaxNode);
    /// <summary>Endet vor dem Token AToken auf derselben Zeile ein anderes?</summary>
    function FollowsOnLine(AToken: Integer): Boolean;
    /// <summary>Erstes Token von APart: samt class, Attributen und Kommentaren darüber, ohne die Klassenmarke. Die gilt
    /// danach als verbraucht.</summary>
    function Leading(const APart: TDeclarationPart): Integer;
    /// <summary>Letztes Token von APart, samt Kommentar am Zeilenende.</summary>
    function Trailing(const APart: TDeclarationPart): Integer;
    /// <summary>Token des Namens von APart, bei einer Methode des Namens ohne Klasse.</summary>
    function NameToken(const APart: TDeclarationPart): Integer;
    /// <summary>Schlüssel von APart; kommt er noch einmal vor (Zweige von $IFDEF), mit laufender Nummer.</summary>
    function KeyOf(const APart: TComparedPart): string;
    /// <summary>Vergleichsteil zu APart.</summary>
    function Compared(const APart: TDeclarationPart): TComparedPart;
    /// <summary>Token außerhalb aller Teile, die zählen, je eine Zeile.</summary>
    function LooseText: string;
    /// <summary>Hängt die Namen, die ANode deklariert, an AOwn und, wenn andere Teile sie verwenden, an AShared.
    /// </summary>
    procedure AddDeclared(ANode: TSyntaxNode; const APart: TDeclarationPart; AOwn, AShared: TList<string>);
    /// <summary>Namen, die ANode selbst deklariert; nil bei anderen Knoten.</summary>
    function NamesOf(ANode: TSyntaxNode): TArray<string>;
  public
    /// <summary>Zerlegt AText; ein leerer Text ist ein Stand ohne Teile.</summary>
    constructor Create(const AText: string);
    destructor Destroy; override;
    /// <summary>Namen, die der Teil AIndex deklariert.</summary>
    function DeclaredBy(AIndex: Integer): TDeclaredNames;
    /// <summary>Ließ sich der Text zerlegen? Sonst gibt es keine Teile.</summary>
    property Parsed: Boolean read FParsed;
    /// <summary>Ohne Parsed: Der Text ist fehlerfrei, aber keine Unit (Programm, Bibliothek, Package).</summary>
    property NoUnit: Boolean read FNoUnit;
    /// <summary>Gibt es den Stand nicht (leerer Text)?</summary>
    function IsBlank: Boolean;
    /// <summary>Teile in der Reihenfolge des Texts.</summary>
    property Parts: TArray<TComparedPart> read FParts;
    /// <summary>Was zu keinem Teil gehört, vergleichbar gemacht.</summary>
    property OtherText: string read FOtherText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Names;

const
  /// <summary>Abschnitte im Schlüssel eines Teils.</summary>
  cSectionBody = 'body';
  cSectionInterface = 'interface';
  cSectionImplementation = 'implementation';
  /// <summary>Abschnitt und Namenszusatz einer Vorwärtsdeklaration.</summary>
  cSectionForward = 'forward';
  /// <summary>Wort vor einer Klassenmethode.</summary>
  cClass = 'class';
  /// <summary>Wörter vor dem Namen einer Routine.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');

{ TStructuredSide }

function TStructuredSide.AfterName: string;
begin
  Result := TStructuredParts.Normalize(Text.Substring(NameEnd));
end;

{ TComparedPart }

function TComparedPart.Section: string;
begin
  Result := cSectionImplementation;
  if Role = TStructuredRole.Body then
  begin
    Result := cSectionBody;
  end
  else if Role = TStructuredRole.ForwardType then
  begin
    Result := cSectionForward;
  end
  else if Part.InInterface then
  begin
    Result := cSectionInterface;
  end;
end;

/// <summary>Typen der Parameter im Routinenkopf AHeader, klein und ohne Leerzeichen.</summary>
function ParamTypes(const AHeader: string): string;
var
  mOpen, mIndex, mDepth: Integer;
begin
  Result := '';
  mOpen := Pos('(', AHeader);
  if mOpen = 0 then
  begin
    Exit;
  end;
  mDepth := 0;
  mIndex := mOpen;
  while mIndex <= Length(AHeader) do
  begin
    case AHeader[mIndex] of
      '(': Inc(mDepth);
      ')': Dec(mDepth);
    end;
    if mDepth = 0 then
    begin
      Break;
    end;
    Inc(mIndex);
  end;
  Result := string.Join(',', TStructuredParts.ParamTypes(Copy(AHeader, mOpen + 1, mIndex - mOpen - 1)))
    .ToLower.Replace(' ', '', [rfReplaceAll]);
end;

/// <summary>Klasse, zu der der Rumpf APart gehört (TFoo.TInner bei TFoo.TInner.Run); '' bei allem anderen.</summary>
function ClassOf(const APart: TDeclarationPart): string;
begin
  Result := '';
  if (APart.Kind = TDeclarationPartKind.Routine) and APart.IsBody then
  begin
    Result := APart.Name.Substring(0, APart.Name.LastIndexOf('.'));
  end;
end;

{ TComparedStand }

constructor TComparedStand.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FAttributes := TDictionary<Integer, Integer>.Create;
  FSeen := TDictionary<string, Integer>.Create;
  FParsed := IsBlank;
  if not FParsed then
  begin
    FTree := TSyntaxTreeCache.Parse(FText);
    Read;
  end;
end;

destructor TComparedStand.Destroy;
begin
  FSeen.Free;
  FAttributes.Free;
  FTree.Free;
  inherited Destroy;
end;

function TComparedStand.IsBlank: Boolean;
begin
  Result := FText.Trim = '';
end;

procedure TComparedStand.Read;
var
  mParts: TArray<TDeclarationPart>;
  mIndex: Integer;
begin
  if Length(FTree.Diagnostics) > 0 then
  begin
    Exit;
  end;
  FNoUnit := (FTree.Root.FindChild(TSyntaxKind.InterfaceSection) = nil) and
    (FTree.Root.FindChild(TSyntaxKind.ImplementationSection) = nil);
  FParsed := not FNoUnit;
  if FNoUnit then
  begin
    Exit;
  end;
  FTokens := FTree.Tokens;
  SetLength(FUsed, Length(FTokens));
  FindAttributes(FTree.Root);
  mParts := TDeclarationParts.Collect(FTree);
  SetLength(FParts, Length(mParts));
  for mIndex := 0 to High(mParts) do
  begin
    FParts[mIndex] := Compared(mParts[mIndex]);
  end;
  FOtherText := LooseText;
end;

procedure TComparedStand.FindAttributes(ANode: TSyntaxNode);
var
  mIndex, mStart: Integer;
begin
  // Attribute stehen als eigene Knoten vor der Deklaration, zu der sie gehören.
  mStart := -1;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if ANode[mIndex].Kind = TSyntaxKind.Attribute then
    begin
      if mStart < 0 then
      begin
        mStart := ANode[mIndex].StartOffset;
      end;
      Continue;
    end;
    if mStart >= 0 then
    begin
      FAttributes.AddOrSetValue(ANode[mIndex].StartOffset, mStart);
    end;
    mStart := -1;
    if ANode[mIndex].Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
      TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection] then
    begin
      FindAttributes(ANode[mIndex]);
    end;
  end;
end;

function TComparedStand.FollowsOnLine(AToken: Integer): Boolean;
begin
  Result := (AToken > 0) and (FTokens[AToken - 1].EndPos.Line = FTokens[AToken].StartPos.Line);
end;

function TComparedStand.Leading(const APart: TDeclarationPart): Integer;
var
  mStart: Integer;
  mClass: string;
begin
  mClass := ClassOf(APart);
  if not FAttributes.TryGetValue(APart.DeclOffset, mStart) then
  begin
    mStart := APart.DeclOffset;
  end;
  Result := FTree.FirstTokenFrom(mStart);
  if (Result > 0) and FTokens[Result - 1].IsKeyword(cClass) and not FUsed[Result - 1] then
  begin
    Dec(Result);
  end;
  while (Result > 0) and (FTokens[Result - 1].Kind = TPascalTokenKind.Comment) and not FUsed[Result - 1] and
    (FTokens[Result].StartPos.Line - FTokens[Result - 1].EndPos.Line <= 2) and not FollowsOnLine(Result - 1) and
    not TStructuredParts.IsClassMark(FTokens[Result - 1].Text, mClass) do
  begin
    Dec(Result);
  end;
  if (Result > 0) and (FTokens[Result - 1].Kind = TPascalTokenKind.Comment) and
    TStructuredParts.IsClassMark(FTokens[Result - 1].Text, mClass) then
  begin
    FUsed[Result - 1] := True;
  end;
end;

function TComparedStand.Trailing(const APart: TDeclarationPart): Integer;
begin
  Result := FTree.FirstTokenFrom(APart.EndOffset) - 1;
  while (Result < High(FTokens)) and (FTokens[Result + 1].Kind = TPascalTokenKind.Comment) and
    FollowsOnLine(Result + 1) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Leitet AToken den Namen einer Routine ein?</summary>
function IsRoutineWord(const AToken: TPascalToken): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in cRoutineWords do
  begin
    Result := Result or SameText(mWord, AToken.Text);
  end;
end;

function TComparedStand.NameToken(const APart: TDeclarationPart): Integer;
var
  mIndex, mDepth: Integer;
begin
  Result := FTree.FirstTokenFrom(APart.DeclOffset);
  if APart.Kind <> TDeclarationPartKind.Routine then
  begin
    Exit;
  end;
  while (Result < High(FTokens)) and not IsRoutineWord(FTokens[Result]) do
  begin
    Inc(Result);
  end;
  // TFoo<T>.Bar(…): der letzte Name außerhalb der Typparameter.
  mDepth := 0;
  mIndex := NextCodeAfter(FTokens, Result);
  while (mIndex <= High(FTokens)) and ((mDepth > 0) or (FTokens[mIndex].Kind <> TPascalTokenKind.Symbol) or
    FTokens[mIndex].IsSymbol('.') or FTokens[mIndex].IsSymbol('<')) do
  begin
    if FTokens[mIndex].IsSymbol('<') then
    begin
      Inc(mDepth);
    end
    else if FTokens[mIndex].IsSymbol('>') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and (FTokens[mIndex].Kind <> TPascalTokenKind.Symbol) then
    begin
      Result := mIndex;
    end;
    mIndex := NextCodeAfter(FTokens, mIndex);
  end;
end;

function TComparedStand.KeyOf(const APart: TComparedPart): string;
var
  mParams: string;
  mCount: Integer;
begin
  mParams := '';
  if APart.Part.Kind = TDeclarationPartKind.Routine then
  begin
    mParams := '(' + ParamTypes(Copy(FText, APart.Part.DeclOffset + 1,
      APart.Part.HeaderEndOffset - APart.Part.DeclOffset)) + ')';
  end;
  Result := Format('%d|%s|%s%s', [Ord(APart.Part.Kind), APart.Section, APart.Side.Name.ToLower, mParams]);
  if not FSeen.TryGetValue(Result, mCount) then
  begin
    mCount := 0;
  end;
  FSeen.AddOrSetValue(Result, mCount + 1);
  if mCount > 0 then
  begin
    Result := Result + '#' + IntToStr(mCount + 1);
  end;
end;

function TComparedStand.Compared(const APart: TDeclarationPart): TComparedPart;
var
  mFirst, mLast, mName, mToken, mStart: Integer;
begin
  Result := Default(TComparedPart);
  Result.Part := APart;
  Result.Side.Name := APart.Name;
  if APart.IsForward then
  begin
    Result.Role := TStructuredRole.ForwardType;
    Result.Side.Name := APart.Name + '.' + cSectionForward;
  end
  else if APart.IsBody then
  begin
    Result.Role := TStructuredRole.Body;
  end;
  mName := NameToken(APart);
  if APart.Kind = TDeclarationPartKind.Section then
  begin
    // TDeclarationParts nennt beide Abschnitte initialization.
    Result.Side.Name := FTokens[mName].Text.ToLower;
  end;
  Result.Key := KeyOf(Result);
  mFirst := Leading(APart);
  mLast := Trailing(APart);
  for mToken := mFirst to mLast do
  begin
    FUsed[mToken] := True;
  end;
  mStart := FTokens[mFirst].Offset;
  Result.Side.StartLine := FTokens[mFirst].StartPos.Line;
  Result.Side.EndLine := FTokens[mLast].EndPos.Line;
  Result.Side.Text := Copy(FText, mStart + 1, FTokens[mLast].Offset + Length(FTokens[mLast].Text) - mStart);
  Result.Side.NameEnd := FTokens[mName].Offset + Length(FTokens[mName].Text) - mStart;
  Result.Normalized := TStructuredParts.Normalize(Result.Side.Text);
end;

function TComparedStand.LooseText: string;
var
  mLines: TList<string>;
  mIndex: Integer;
begin
  mLines := TList<string>.Create;
  try
    for mIndex := 0 to High(FTokens) do
    begin
      if not FUsed[mIndex] and TStructuredParts.CountsLoose(FTokens[mIndex]) then
      begin
        mLines.Add(FTokens[mIndex].Text);
      end;
    end;
    Result := TStructuredParts.Normalize(string.Join(#10, mLines.ToArray));
  finally
    mLines.Free;
  end;
end;

function TComparedStand.NamesOf(ANode: TSyntaxNode): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  case ANode.Kind of
    TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.PropertyDecl,
    TSyntaxKind.Parameter, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst, TSyntaxKind.ExceptionHandler:
      Result := TTextNames.SplitList(TRoutineSignatures.WithoutTypeParams(ANode.Name));
    TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader:
      Result := TArray<string>.Create(TTextNames.LastPart(TRoutineSignatures.WithoutTypeParams(ANode.Name)));
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement:
      if TRoutineLocals.IsInlineFor(FTokens, ANode) then
      begin
        Result := TArray<string>.Create(ANode.Name);
      end;
    TSyntaxKind.EnumType, TSyntaxKind.GenericParams:
      begin
        SetLength(Result, ANode.ChildCount);
        for mIndex := 0 to ANode.ChildCount - 1 do
        begin
          Result[mIndex] := ANode[mIndex].Name;
        end;
      end;
  else
    ; // Alles andere deklariert nichts.
  end;
end;

procedure TComparedStand.AddDeclared(ANode: TSyntaxNode; const APart: TDeclarationPart; AOwn,
  AShared: TList<string>);
var
  mName: string;
  mShared: Boolean;
begin
  // Von einer Routine kennen die anderen nur den Namen, von einem Typ alles außer den Parametern seiner Methoden.
  mShared := (APart.Kind <> TDeclarationPartKind.Routine) and (ANode.Kind <> TSyntaxKind.Parameter) or
    (ANode.StartOffset = APart.DeclOffset) and (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader]);
  for mName in NamesOf(ANode) do
  begin
    AOwn.Add(mName.ToLower);
    if mShared then
    begin
      AShared.Add(mName.ToLower);
    end;
  end;
end;

function TComparedStand.DeclaredBy(AIndex: Integer): TDeclaredNames;
var
  mOwn, mShared: TList<string>;
  mPart: TDeclarationPart;
begin
  mPart := FParts[AIndex].Part;
  mShared := nil;
  mOwn := TList<string>.Create;
  try
    mShared := TList<string>.Create;
    FTree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        Result := (ANode.StartOffset < mPart.EndOffset) and (ANode.EndOffset > mPart.DeclOffset);
        if Result and (ANode.StartOffset >= mPart.DeclOffset) then
        begin
          AddDeclared(ANode, mPart, mOwn, mShared);
        end;
      end);
    Result.Own := mOwn.ToArray;
    Result.Shared := mShared.ToArray;
  finally
    mShared.Free;
    mOwn.Free;
  end;
end;

end.
