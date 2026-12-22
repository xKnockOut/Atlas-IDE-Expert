/// <summary>Zerlegt eine Unit für den Vergleich nach Klassen und Methoden (#2055, „Atlas-Vergleich“).</summary>
/// <remarks>
/// Teile sind jede Unit einer uses-Klausel, jeder Typ mit seinen Mitgliedern, jede freie Routine, Konstanten und
/// Variablen, initialization und finalization. Anders als TDeclarationParts (Teile oberster Ebene) sind Mitglieder
/// eigene Teile, und die Deklaration einer Routine zählt mit ihrem Rumpf zusammen: ein Teil, zwei Stücke.
///
/// - Schlüssel: Art, Name mit Typ (samt Zahl der Typparameter) und Parametertypen. Der Ort (interface, implementation,
///   Sichtbarkeit) steht daneben: Wer eine Methode nur öffentlich macht, ändert sie, er ersetzt sie nicht.
/// - Zu einem Teil gehören die Kommentare direkt darüber, seine Attribute und der Kommentar am Zeilenende.
/// - Was zu keinem Teil gehört (Name der Unit, lose Kommentare, Direktiven), steht im Kopf des umgebenden Typs bzw. im
///   Teil Rest. So geht dem Vergleich keine Änderung verloren. Schlüsselwörter wie const, private oder end zählen dort
///   nicht: Sie kommen und gehen mit den Teilen.</remarks>
unit Atlas.Common.History.StructuredParts;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Teils. TypeDecl steht bei Klassen, Records und Interfaces für den Kopf ohne Mitglieder.
  /// </summary>
  TStructuredPartKind = (UsedUnit, TypeDecl, Field, Routine, PropertyDecl, Value, Section, Rest);
{$SCOPEDENUMS OFF}

  /// <summary>Zusammenhängendes Stück eines Teils.</summary>
  TStructuredPiece = record
    /// <summary>Rumpf einer Routine (sonst Deklaration, Überschrift oder loser Block).</summary>
    IsBody: Boolean;
    /// <summary>Zeilen ab 0, samt Kommentaren darüber.</summary>
    FirstLine: Integer;
    LastLine: Integer;
    /// <summary>Anfang im Quelltext ab 0, für die Reihenfolge.</summary>
    Offset: Integer;
    /// <summary>Text für den Vergleich (TStructuredParts.Normalize); in Rümpfen ohne den Typ vor dem Namen, in losen
    /// Blöcken nur die Token, die zählen.</summary>
    Text: string;
  end;

  /// <summary>Teil einer Unit.</summary>
  TStructuredPart = record
    Kind: TStructuredPartKind;
    /// <summary>Typ, zu dem ein Mitglied gehört (TFoo, TFoo&lt;T&gt;, TFoo.TInner), bei einem Typ er selbst; sonst
    /// leer.</summary>
    Owner: string;
    /// <summary>Owner als Teil des Schlüssels: klein geschrieben, Typparameter als Zahl.</summary>
    OwnerKey: string;
    /// <summary>Anzeigename ohne Owner: „Toggle(string, TItem)“, „FA, FB“; bei Typen und beim Rest leer, bei einer
    /// Vorwärtsdeklaration cForwardName.</summary>
    Name: string;
    /// <summary>Name ohne Parameter und Typparameter für die Zuordnung bei geänderter Signatur, klein geschrieben;
    /// leer, wenn es keine gibt.</summary>
    ShortName: string;
    /// <summary>Schlüssel innerhalb von Art und Owner; dort eindeutig.</summary>
    Key: string;
    /// <summary>Wo der Teil steht: interface, implementation oder die Sichtbarkeit, dazu class var, resourcestring
    /// oder threadvar; sonst leer.</summary>
    Place: string;
    /// <summary>Quelltext, an dem ein umbenannter Teil zu erkennen ist: Rumpf bzw. ganzer Typ; sonst leer.</summary>
    Content: string;
    /// <summary>Bei einem Typ mit Mitgliedern seine Zeilen von der Überschrift bis end, sonst die des ersten Stücks (ab
    /// 0).</summary>
    FirstLine: Integer;
    LastLine: Integer;
    Pieces: TArray<TStructuredPiece>;
    /// <summary>Text aller Stücke.</summary>
    function Text: string;
    /// <summary>Schlüssel in der ganzen Unit, wenn der Typ davor AOwnerKey heißt.</summary>
    function KeyIn(const AOwnerKey: string): string;
    /// <summary>Hat der Teil ein Stück der Art ABody (Rumpf bzw. Deklaration)? AIndex: das erste davon, -1
    /// ohne.</summary>
    function FindPiece(ABody: Boolean; out AIndex: Integer): Boolean;
  end;

  TStructuredParts = class
  public
    /// <summary>Teile von ATree (gelesen aus AText) in der Reihenfolge ihrer ersten Stücke, der Rest zuletzt; nil ohne
    /// Baum.</summary>
    class function Collect(ATree: TSyntaxTree; const AText: string): TArray<TStructuredPart>; static;
    /// <summary>Text ohne Leerzeichen am Zeilenende, Zeilen durch LF getrennt.</summary>
    class function Normalize(const AText: string): string; static;
    /// <summary>Typen der Parameter aus dem Text zwischen den Klammern; ohne Typ der Modifizierer (var).</summary>
    class function ParamTypes(const AParameters: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.TokenCursor;

const
  /// <summary>Token ohne Teil.</summary>
  cFree = -1;
  /// <summary>Token einer Sichtbarkeit: gehört zu keinem Teil und zählt nicht.</summary>
  cIgnored = -2;
  cLine = #10;
  /// <summary>Schlüssel und Anzeigename einer Vorwärtsdeklaration (TFoo = class;).</summary>
  cForwardName = 'forward';
  /// <summary>Schlüssel in der Unit: Art, Typ davor, Name.</summary>
  cKeyFormat = '%d|%s|%s';
  cClass = 'class';
  cEnd = 'end';
  cOperator = 'operator';
  cInterface = 'interface';
  cImplementation = 'implementation';
  /// <summary>Wort vor dem Namen einer Routine.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', cOperator);
  /// <summary>Abschnittswörter, die im Ort nicht genannt werden.</summary>
  cPlainSections: array[0..2] of string = ('type', 'const', 'var');
  /// <summary>Schlüsselwörter, die lose stehen dürfen, ohne zu zählen.</summary>
  cSilentWords: array[0..13] of string = ('unit', 'program', 'library', cInterface, cImplementation, 'uses', 'type',
    'const', 'var', 'threadvar', 'resourcestring', cClass, cEnd, 'in');
  /// <summary>Typen mit Mitgliedern.</summary>
  cContainers = [TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.RecordType, TSyntaxKind.InterfaceType,
    TSyntaxKind.HelperType];
  /// <summary>Kinder eines Typs, mit denen die Mitglieder beginnen.</summary>
  cMembers = [TSyntaxKind.Visibility, TSyntaxKind.Field, TSyntaxKind.PropertyDecl, TSyntaxKind.RoutineHeader,
    TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection, TSyntaxKind.VariantPart,
    TSyntaxKind.Attribute];

type
  /// <summary>Umgebung einer Deklaration: Typ und Ort.</summary>
  TPartScope = record
    Owner: string;
    OwnerKey: string;
    Place: string;
    /// <summary>Umgebung im Typ AName (Schlüssel AKey) dieser Umgebung.</summary>
    function Inside(const AName, AKey: string): TPartScope;
  end;

  /// <summary>Name aus dem Quelltext: Typ davor und letzter Bezeichner, je zum Anzeigen und für den Schlüssel.
  /// </summary>
  TPartName = record
    Owner: string;
    OwnerKey: string;
    Last: string;
    LastKey: string;
    /// <summary>Token des ersten und des letzten Bezeichners.</summary>
    FirstToken: Integer;
    LastToken: Integer;
  end;

  /// <summary>Verteilt die Token einer Unit auf Teile.</summary>
  TPartScanner = class
  private
    FTree: TSyntaxTree;
    FText: string;
    FTokens: TArray<TPascalToken>;
    /// <summary>Je Token sein Teil, cFree oder cIgnored.</summary>
    FPartOf: TArray<Integer>;
    /// <summary>Je Token der Typ, in dem es steht (Teil); cFree außerhalb.</summary>
    FTypeOf: TArray<Integer>;
    FParts: TList<TStructuredPart>;
    /// <summary>Teil je Schlüssel.</summary>
    FByKey: TDictionary<string, Integer>;
    /// <summary>Routine je Name mit Typ; cFree bei mehreren Überladungen.</summary>
    FByName: TDictionary<string, Integer>;
    function FirstToken(ANode: TSyntaxNode): Integer;
    function LastToken(ANode: TSyntaxNode): Integer;
    function NodeText(ANode: TSyntaxNode): string;
    /// <summary>Endet vor dem Token AToken auf derselben Zeile ein anderes?</summary>
    function FollowsOnLine(AToken: Integer): Boolean;
    /// <summary>Erstes Token eines Teils, der bei AToken beginnt: samt class und Kommentaren darüber.</summary>
    function Leading(AToken: Integer): Integer;
    /// <summary>Letztes Token eines Teils, der bei AToken endet: samt Kommentar am Zeilenende.</summary>
    function Trailing(AToken: Integer): Integer;
    function ReadTypeParams(var AToken: Integer; out AKey: string): string;
    function ReadName(AToken: Integer): TPartName;
    function NewPart(AKind: TStructuredPartKind; const AScope: TPartScope; const AName, AKey: string): Integer;
    /// <summary>Gibt die Token AFirst bis ALast dem Teil APart und hängt sie als Stück mit dem Text AText an.</summary>
    procedure Claim(APart, AFirst, ALast: Integer; ABody: Boolean; const AText: string);
    /// <summary>Wie Claim mit dem Quelltext der Token als Text.</summary>
    procedure ClaimSource(APart, AFirst, ALast: Integer);
    function SourceOf(AFirst, ALast: Integer): string;
    procedure ScanChildren(ANode: TSyntaxNode; const AScope: TPartScope);
    procedure ScanChild(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
    function SectionScope(ASection: TSyntaxNode; const AScope: TPartScope): TPartScope;
    procedure AddUses(ANode: TSyntaxNode; const AScope: TPartScope);
    procedure AddNamed(ANode: TSyntaxNode; AStart: Integer; AKind: TStructuredPartKind; const AScope: TPartScope);
    procedure AddType(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
    /// <summary>Letztes Token der Überschrift des Typs AType: das vor dem ersten Mitglied bzw. vor end.</summary>
    function HeadingEnd(ADecl, AType: TSyntaxNode): Integer;
    /// <summary>Typen der Parameter von AHeader, „(Integer, string)“; bei einem Operator (AOperator) samt
    /// Ergebnistyp.</summary>
    function TypesOf(AHeader: TSyntaxNode; AOperator: Boolean): string;
    /// <summary>Merkt den Teil AIndex unter seinem Namen ohne Parameter; ein zweiter macht den Namen
    /// mehrdeutig.</summary>
    procedure NoteName(const AByName: string; AIndex: Integer);
    procedure AddRoutine(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
    /// <summary>Teil zur Routine mit dem Schlüssel AKey bzw. ohne Parameterliste mit dem Namen AByName; cFree, wenn sie
    /// neu ist.</summary>
    function KnownRoutine(const AKey, AByName: string; ABody, AHasParameters: Boolean): Integer;
    /// <summary>Text eines Rumpfs ohne den Typ vor dem Namen.</summary>
    function BodyText(AFirst, ALast: Integer; const AName: TPartName): string;
    procedure AddSection(ANode: TSyntaxNode);
    /// <summary>Zählt das lose Token AToken im Vergleich?</summary>
    function IsSignificant(AToken: Integer): Boolean;
    procedure AddLoose;
  public
    /// <summary>Zerlegung von ATree, gelesen aus AText.</summary>
    constructor Create(ATree: TSyntaxTree; const AText: string);
    destructor Destroy; override;
    /// <summary>Teile in Reihenfolge.</summary>
    function Run: TArray<TStructuredPart>;
  end;

{ TStructuredPart }

function TStructuredPart.Text: string;
var
  mPiece: TStructuredPiece;
begin
  Result := '';
  for mPiece in Pieces do
  begin
    Result := Result + cLine + mPiece.Text;
  end;
  Result := Result.Substring(1);
end;

function TStructuredPart.KeyIn(const AOwnerKey: string): string;
begin
  Result := Format(cKeyFormat, [Ord(Kind), AOwnerKey, Key]);
end;

function TStructuredPart.FindPiece(ABody: Boolean; out AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  AIndex := -1;
  for mIndex := 0 to High(Pieces) do
  begin
    if Pieces[mIndex].IsBody = ABody then
    begin
      AIndex := mIndex;
      Break;
    end;
  end;
  Result := AIndex >= 0;
end;

{ TPartScope }

function TPartScope.Inside(const AName, AKey: string): TPartScope;
begin
  Result := Default(TPartScope);
  Result.Owner := AName;
  Result.OwnerKey := AKey;
  if Owner <> '' then
  begin
    Result.Owner := Owner + '.' + AName;
    Result.OwnerKey := OwnerKey + '.' + AKey;
  end;
end;

{ TPartScanner }

constructor TPartScanner.Create(ATree: TSyntaxTree; const AText: string);
var
  mIndex: Integer;
begin
  inherited Create;
  FTree := ATree;
  FText := AText;
  FTokens := ATree.Tokens;
  SetLength(FPartOf, Length(FTokens));
  SetLength(FTypeOf, Length(FTokens));
  for mIndex := 0 to High(FTokens) do
  begin
    FPartOf[mIndex] := cFree;
    FTypeOf[mIndex] := cFree;
  end;
  FParts := TList<TStructuredPart>.Create;
  FByKey := TDictionary<string, Integer>.Create;
  FByName := TDictionary<string, Integer>.Create;
end;

destructor TPartScanner.Destroy;
begin
  FByName.Free;
  FByKey.Free;
  FParts.Free;
  inherited;
end;

function TPartScanner.FirstToken(ANode: TSyntaxNode): Integer;
begin
  Result := FTree.FirstTokenFrom(ANode.StartOffset);
end;

function TPartScanner.LastToken(ANode: TSyntaxNode): Integer;
begin
  Result := FTree.FirstTokenFrom(ANode.EndOffset) - 1;
end;

function TPartScanner.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TPartScanner.SourceOf(AFirst, ALast: Integer): string;
begin
  Result := Copy(FText, FTokens[AFirst].Offset + 1,
    FTokens[ALast].Offset + Length(FTokens[ALast].Text) - FTokens[AFirst].Offset);
end;

function TPartScanner.FollowsOnLine(AToken: Integer): Boolean;
begin
  Result := (AToken > 0) and (FTokens[AToken - 1].EndPos.Line = FTokens[AToken].StartPos.Line);
end;

function TPartScanner.Leading(AToken: Integer): Integer;
begin
  Result := AToken;
  if (Result > 0) and FTokens[Result - 1].IsKeyword(cClass) and (FPartOf[Result - 1] = cFree) then
  begin
    Dec(Result);
  end;
  while (Result > 0) and (FTokens[Result - 1].Kind = TPascalTokenKind.Comment) and (FPartOf[Result - 1] = cFree) and
    (FTokens[Result].StartPos.Line - FTokens[Result - 1].EndPos.Line <= 2) and not FollowsOnLine(Result - 1) do
  begin
    Dec(Result);
  end;
end;

function TPartScanner.Trailing(AToken: Integer): Integer;
begin
  Result := AToken;
  while (Result < High(FTokens)) and (FTokens[Result + 1].Kind = TPascalTokenKind.Comment) and
    FollowsOnLine(Result + 1) do
  begin
    Inc(Result);
  end;
end;

function TPartScanner.ReadTypeParams(var AToken: Integer; out AKey: string): string;
var
  mDepth, mCount: Integer;
  mConstraint: Boolean;
begin
  // AToken steht auf „<“ und danach hinter dem schließenden Zeichen; nach „:“ folgen bis „;“ Einschränkungen.
  Result := '';
  mCount := 0;
  mDepth := 1;
  mConstraint := False;
  AToken := NextCode(FTokens, AToken + 1, High(FTokens));
  while (AToken < Length(FTokens)) and (mDepth > 0) do
  begin
    if FTokens[AToken].IsSymbol('<') then
    begin
      Inc(mDepth);
    end
    else if FTokens[AToken].IsSymbol('>') or FTokens[AToken].IsSymbol('>=') then
    begin
      Dec(mDepth);
    end
    else if mDepth = 1 then
    begin
      if FTokens[AToken].IsSymbol(':') or FTokens[AToken].IsSymbol(';') then
      begin
        mConstraint := FTokens[AToken].IsSymbol(':');
      end
      else if not mConstraint and (FTokens[AToken].Kind = TPascalTokenKind.Identifier) then
      begin
        Result := Result + ', ' + FTokens[AToken].Text;
        Inc(mCount);
      end;
    end;
    AToken := NextCode(FTokens, AToken + 1, High(FTokens));
  end;
  Result := '<' + Result.Substring(2) + '>';
  AKey := '`' + IntToStr(mCount);
end;

function TPartScanner.ReadName(AToken: Integer): TPartName;
var
  mToken: Integer;
  mParams, mParamsKey: string;
  mScope: TPartScope;
begin
  Result := Default(TPartName);
  Result.FirstToken := AToken;
  mScope := Default(TPartScope);
  mToken := AToken;
  repeat
    Result.LastToken := mToken;
    Result.Last := FTokens[mToken].Text;
    Result.LastKey := Result.Last.TrimLeft(['&']).ToLower;
    mToken := NextCode(FTokens, mToken + 1, High(FTokens));
    if (mToken < Length(FTokens)) and FTokens[mToken].IsSymbol('<') then
    begin
      mParams := ReadTypeParams(mToken, mParamsKey);
      Result.Last := Result.Last + mParams;
      Result.LastKey := Result.LastKey + mParamsKey;
    end;
    if (mToken >= High(FTokens)) or not FTokens[mToken].IsSymbol('.') then
    begin
      Break;
    end;
    mScope := mScope.Inside(Result.Last, Result.LastKey);
    mToken := NextCode(FTokens, mToken + 1, High(FTokens));
  until False;
  Result.Owner := mScope.Owner;
  Result.OwnerKey := mScope.OwnerKey;
end;

function TPartScanner.NewPart(AKind: TStructuredPartKind; const AScope: TPartScope; const AName, AKey: string): Integer;
var
  mPart: TStructuredPart;
  mNumber: Integer;
begin
  mPart := Default(TStructuredPart);
  mPart.Kind := AKind;
  mPart.Owner := AScope.Owner;
  mPart.OwnerKey := AScope.OwnerKey;
  mPart.Place := AScope.Place;
  mPart.Name := AName;
  mPart.Key := AKey;
  mNumber := 1;
  while FByKey.ContainsKey(mPart.KeyIn(AScope.OwnerKey)) do
  begin
    // Derselbe Schlüssel noch einmal, etwa in Zweigen von $IFDEF.
    Inc(mNumber);
    mPart.Key := AKey + '#' + IntToStr(mNumber);
  end;
  Result := FParts.Add(mPart);
  FByKey.Add(mPart.KeyIn(AScope.OwnerKey), Result);
end;

procedure TPartScanner.Claim(APart, AFirst, ALast: Integer; ABody: Boolean; const AText: string);
var
  mPart: TStructuredPart;
  mPiece: TStructuredPiece;
  mIndex: Integer;
begin
  for mIndex := AFirst to ALast do
  begin
    FPartOf[mIndex] := APart;
  end;
  mPiece := Default(TStructuredPiece);
  mPiece.IsBody := ABody;
  mPiece.FirstLine := FTokens[AFirst].StartPos.Line;
  mPiece.LastLine := FTokens[ALast].EndPos.Line;
  mPiece.Offset := FTokens[AFirst].Offset;
  mPiece.Text := AText;
  mPart := FParts[APart];
  if (mPart.Pieces = nil) and (mPart.LastLine = 0) then
  begin
    mPart.FirstLine := mPiece.FirstLine;
    mPart.LastLine := mPiece.LastLine;
  end;
  mPart.Pieces := Copy(mPart.Pieces) + [mPiece];
  FParts[APart] := mPart;
end;

procedure TPartScanner.ClaimSource(APart, AFirst, ALast: Integer);
begin
  Claim(APart, AFirst, ALast, False, TStructuredParts.Normalize(SourceOf(AFirst, ALast)));
end;

procedure TPartScanner.ScanChildren(ANode: TSyntaxNode; const AScope: TPartScope);
var
  mScope: TPartScope;
  mChild: TSyntaxNode;
  mIndex, mToken, mStart: Integer;
begin
  mScope := AScope;
  mStart := cFree;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    if mChild.Kind = TSyntaxKind.Attribute then
    begin
      // Attribute stehen als eigene Knoten vor der Deklaration, zu der sie gehören.
      if mStart = cFree then
      begin
        mStart := FirstToken(mChild);
      end;
      Continue;
    end;
    if mChild.Kind = TSyntaxKind.Visibility then
    begin
      mScope.Place := mChild.Name;
      for mToken := FirstToken(mChild) to LastToken(mChild) do
      begin
        FPartOf[mToken] := cIgnored;
      end;
    end
    else
    begin
      if mStart = cFree then
      begin
        mStart := FirstToken(mChild);
      end;
      ScanChild(mChild, mStart, mScope);
    end;
    mStart := cFree;
  end;
end;

procedure TPartScanner.ScanChild(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
var
  mScope: TPartScope;
begin
  mScope := AScope;
  case ANode.Kind of
    TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection:
      begin
        mScope.Place := cInterface;
        if ANode.Kind = TSyntaxKind.ImplementationSection then
        begin
          mScope.Place := cImplementation;
        end;
        ScanChildren(ANode, mScope);
      end;
    TSyntaxKind.UsesClause:
      AddUses(ANode, AScope);
    TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection:
      ScanChildren(ANode, SectionScope(ANode, AScope));
    TSyntaxKind.TypeDecl:
      AddType(ANode, AStart, AScope);
    TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl:
      AddNamed(ANode, AStart, TStructuredPartKind.Value, AScope);
    TSyntaxKind.Field, TSyntaxKind.VariantPart:
      AddNamed(ANode, AStart, TStructuredPartKind.Field, AScope);
    TSyntaxKind.PropertyDecl:
      AddNamed(ANode, AStart, TStructuredPartKind.PropertyDecl, AScope);
    TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl:
      AddRoutine(ANode, AStart, AScope);
    TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection, TSyntaxKind.Block, TSyntaxKind.AsmBlock:
      AddSection(ANode);
  else
    // Vorfahren, GUID, label und exports bleiben lose: Sie stehen im Kopf des Typs bzw. im Rest.
  end;
end;

function TPartScanner.SectionScope(ASection: TSyntaxNode; const AScope: TPartScope): TPartScope;
var
  mFirst: Integer;
  mWord: string;
begin
  Result := AScope;
  mFirst := FirstToken(ASection);
  mWord := FTokens[mFirst].Text.ToLower;
  if (mFirst > 0) and FTokens[mFirst - 1].IsKeyword(cClass) and (FPartOf[mFirst - 1] = cFree) then
  begin
    mWord := cClass + ' ' + mWord;
  end;
  if not MatchStr(mWord, cPlainSections) then
  begin
    Result.Place := Trim(AScope.Place + ' ' + mWord);
  end;
end;

procedure TPartScanner.AddUses(ANode: TSyntaxNode; const AScope: TPartScope);
var
  mIndex, mPart: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mPart := NewPart(TStructuredPartKind.UsedUnit, AScope, ANode[mIndex].Name, ANode[mIndex].Name.ToLower);
    ClaimSource(mPart, FirstToken(ANode[mIndex]), LastToken(ANode[mIndex]));
  end;
end;

procedure TPartScanner.AddNamed(ANode: TSyntaxNode; AStart: Integer; AKind: TStructuredPartKind;
  const AScope: TPartScope);
var
  mName: string;
begin
  mName := ANode.Name.Replace(',', ', ', [rfReplaceAll]);
  if ANode.Kind = TSyntaxKind.VariantPart then
  begin
    mName := Trim(FTokens[FirstToken(ANode)].Text + ' ' + mName);
  end;
  // Schlüssel ist der erste Name: „FA: Integer“ und „FA, FB: Integer“ sind dasselbe Feld, geändert.
  ClaimSource(NewPart(AKind, AScope, mName, mName.Split([','])[0].ToLower), Leading(AStart),
    Trailing(LastToken(ANode)));
end;

function TPartScanner.HeadingEnd(ADecl, AType: TSyntaxNode): Integer;
var
  mIndex, mFirst: Integer;
begin
  Result := cFree;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    if AType[mIndex].Kind in cMembers then
    begin
      Result := FirstToken(AType[mIndex]) - 1;
      Break;
    end;
  end;
  if Result = cFree then
  begin
    Result := LastToken(AType);
    if not FTokens[Result].IsKeyword(cEnd) then
    begin
      // Kurzform ohne Rumpf: TFehler = class(Exception);
      Exit(Trailing(LastToken(ADecl)));
    end;
    Dec(Result);
  end;
  mFirst := FirstToken(AType);
  while (Result > mFirst) and ((FTokens[Result].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) or
    FTokens[Result].IsKeyword(cClass)) do
  begin
    Dec(Result);
  end;
  Result := Trailing(Result);
end;

procedure TPartScanner.AddType(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
var
  mType: TSyntaxNode;
  mName: TPartName;
  mScope: TPartScope;
  mPart: TStructuredPart;
  mIndex, mToken, mFirst, mLast: Integer;
  mKey: string;
begin
  mType := TDeclarationParts.TypeNodeOf(ANode);
  mName := ReadName(FirstToken(ANode));
  mScope := AScope.Inside(mName.Last, mName.LastKey);
  mScope.Place := AScope.Place;
  mKey := '';
  if (mType <> nil) and (mType.Kind = TSyntaxKind.ForwardType) then
  begin
    mKey := cForwardName;
  end;
  mFirst := Leading(AStart);
  mLast := Trailing(LastToken(ANode));
  mIndex := NewPart(TStructuredPartKind.TypeDecl, mScope, mKey, mKey);
  mPart := FParts[mIndex];
  mPart.ShortName := FTokens[mName.FirstToken].Text.ToLower;
  mPart.Content := NodeText(ANode);
  mPart.FirstLine := FTokens[mFirst].StartPos.Line;
  mPart.LastLine := FTokens[mLast].EndPos.Line;
  FParts[mIndex] := mPart;
  if (mType = nil) or not (mType.Kind in cContainers) then
  begin
    ClaimSource(mIndex, mFirst, mLast);
    Exit;
  end;
  for mToken := mFirst to mLast do
  begin
    FTypeOf[mToken] := mIndex;
  end;
  ClaimSource(mIndex, mFirst, HeadingEnd(ANode, mType));
  mScope.Place := '';
  ScanChildren(mType, mScope);
end;

function TPartScanner.KnownRoutine(const AKey, AByName: string; ABody, AHasParameters: Boolean): Integer;
var
  mPart: TStructuredPart;
  mBody: Integer;
begin
  if not FByKey.TryGetValue(AKey, Result) then
  begin
    // Der Rumpf darf die Parameterliste weglassen, wenn es nur eine Deklaration gibt.
    if not ABody or AHasParameters or not FByName.TryGetValue(AByName, Result) then
    begin
      Exit(cFree);
    end;
  end;
  if Result = cFree then
  begin
    Exit;
  end;
  mPart := FParts[Result];
  if ABody and mPart.FindPiece(True, mBody) then
  begin
    Result := cFree;
  end;
end;

function TPartScanner.BodyText(AFirst, ALast: Integer; const AName: TPartName): string;
begin
  if AName.FirstToken = AName.LastToken then
  begin
    Exit(TStructuredParts.Normalize(SourceOf(AFirst, ALast)));
  end;
  Result := TStructuredParts.Normalize(Copy(FText, FTokens[AFirst].Offset + 1,
    FTokens[AName.FirstToken].Offset - FTokens[AFirst].Offset) + SourceOf(AName.LastToken, ALast));
end;

function TPartScanner.TypesOf(AHeader: TSyntaxNode; AOperator: Boolean): string;
var
  mParameters, mResult: TSyntaxNode;
begin
  Result := '';
  mParameters := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParameters <> nil then
  begin
    Result := string.Join(', ', TStructuredParts.ParamTypes(Copy(FText, mParameters.StartOffset + 2,
      mParameters.EndOffset - mParameters.StartOffset - 2)));
    if Result <> '' then
    begin
      Result := '(' + Result + ')';
    end;
  end;
  mResult := AHeader.FindChild(TSyntaxKind.TypeReference);
  if AOperator and (mResult <> nil) then
  begin
    Result := Result + ': ' + NodeText(mResult);
  end;
end;

procedure TPartScanner.NoteName(const AByName: string; AIndex: Integer);
begin
  if FByName.ContainsKey(AByName) then
  begin
    FByName[AByName] := cFree;
  end
  else
  begin
    FByName.Add(AByName, AIndex);
  end;
end;

procedure TPartScanner.AddRoutine(ANode: TSyntaxNode; AStart: Integer; const AScope: TPartScope);
var
  mHeader: TSyntaxNode;
  mName: TPartName;
  mScope: TPartScope;
  mPart: TStructuredPart;
  mToken, mIndex, mFirst, mLast: Integer;
  mShown, mByName, mTypes: string;
  mBody: Boolean;
begin
  mHeader := ANode;
  if ANode.Kind = TSyntaxKind.RoutineDecl then
  begin
    mHeader := ANode.FindChild(TSyntaxKind.RoutineHeader);
  end;
  if mHeader = nil then
  begin
    Exit;
  end;
  mBody := (ANode.FindChild(TSyntaxKind.Block) <> nil) or (ANode.FindChild(TSyntaxKind.AsmBlock) <> nil);
  mToken := FirstToken(mHeader);
  while (mToken < LastToken(mHeader)) and not MatchText(FTokens[mToken].Text, cRoutineWords) do
  begin
    Inc(mToken);
  end;
  mName := ReadName(NextCode(FTokens, mToken + 1, High(FTokens)));
  mScope := AScope;
  if (AScope.Owner = '') and (mName.Owner <> '') then
  begin
    mScope.Owner := mName.Owner;
    mScope.OwnerKey := mName.OwnerKey;
  end
  else if mName.Owner <> '' then
  begin
    // Zuordnung „procedure IFoo.Bar = MyBar;“ in einer Klasse.
    mName.Last := mName.Owner + '.' + mName.Last;
    mName.LastKey := mName.OwnerKey + '.' + mName.LastKey;
  end;
  mTypes := TypesOf(mHeader, SameText(FTokens[mToken].Text, cOperator));
  mShown := mName.Last + mTypes;
  mByName := mScope.OwnerKey + '.' + mName.LastKey;
  mTypes := mName.LastKey + mTypes.ToLower.Replace(' ', '', [rfReplaceAll]);
  mIndex := KnownRoutine(Format(cKeyFormat, [Ord(TStructuredPartKind.Routine), mScope.OwnerKey, mTypes]), mByName,
    mBody, mHeader.FindChild(TSyntaxKind.Parameters) <> nil);
  if mIndex = cFree then
  begin
    mIndex := NewPart(TStructuredPartKind.Routine, mScope, mShown, mTypes);
    NoteName(mByName, mIndex);
  end;
  mFirst := Leading(AStart);
  mLast := Trailing(LastToken(ANode));
  mPart := FParts[mIndex];
  mPart.ShortName := mName.LastKey;
  if mBody then
  begin
    mPart.Content := NodeText(ANode);
  end;
  FParts[mIndex] := mPart;
  Claim(mIndex, mFirst, mLast, mBody, BodyText(mFirst, mLast, mName));
end;

procedure TPartScanner.AddSection(ANode: TSyntaxNode);
var
  mFirst: Integer;
  mWord: string;
begin
  mFirst := FirstToken(ANode);
  mWord := FTokens[mFirst].Text.ToLower;
  ClaimSource(NewPart(TStructuredPartKind.Section, Default(TPartScope), mWord, mWord), Leading(mFirst),
    LastToken(ANode));
end;

function TPartScanner.IsSignificant(AToken: Integer): Boolean;
begin
  case FTokens[AToken].Kind of
    TPascalTokenKind.Identifier, TPascalTokenKind.Number, TPascalTokenKind.StringLiteral,
    TPascalTokenKind.CharLiteral, TPascalTokenKind.Comment, TPascalTokenKind.Directive:
      Result := True;
    TPascalTokenKind.Keyword:
      Result := not MatchText(FTokens[AToken].Text, cSilentWords);
  else
    Result := False;
  end;
end;

procedure TPartScanner.AddLoose;
var
  mRest, mIndex, mTarget, mOpen, mFirst, mLast: Integer;
  mText: string;

  procedure Close;
  begin
    if mOpen <> cFree then
    begin
      Claim(mOpen, mFirst, mLast, False, TStructuredParts.Normalize(mText.Substring(1)));
    end;
    mOpen := cFree;
  end;

begin
  mRest := NewPart(TStructuredPartKind.Rest, Default(TPartScope), '', '');
  mOpen := cFree;
  mFirst := 0;
  mLast := 0;
  mText := '';
  for mIndex := 0 to High(FTokens) do
  begin
    if (FPartOf[mIndex] <> cFree)
      or (FTokens[mIndex].Kind = TPascalTokenKind.Keyword) and not IsSignificant(mIndex) then
    begin
      Close;
    end
    else if IsSignificant(mIndex) then
    begin
      mTarget := FTypeOf[mIndex];
      if mTarget = cFree then
      begin
        mTarget := mRest;
      end;
      if mTarget <> mOpen then
      begin
        Close;
        mOpen := mTarget;
        mFirst := mIndex;
        mText := '';
      end;
      mLast := mIndex;
      mText := mText + cLine + FTokens[mIndex].Text;
    end;
  end;
  Close;
end;

function TPartScanner.Run: TArray<TStructuredPart>;
begin
  ScanChildren(FTree.Root, Default(TPartScope));
  AddLoose;
  Result := FParts.ToArray;
end;

{ TStructuredParts }

class function TStructuredParts.Collect(ATree: TSyntaxTree; const AText: string): TArray<TStructuredPart>;
var
  mScanner: TPartScanner;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mScanner := TPartScanner.Create(ATree, AText);
  try
    Result := mScanner.Run;
  finally
    mScanner.Free;
  end;
end;

class function TStructuredParts.Normalize(const AText: string): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := AText.Replace(#13#10, cLine, [rfReplaceAll]).Replace(#13, cLine, [rfReplaceAll]).Split([cLine]);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := mLines[mIndex].TrimRight;
  end;
  Result := string.Join(cLine, mLines).TrimRight;
end;

class function TStructuredParts.ParamTypes(const AParameters: string): TArray<string>;
var
  mParameters: TArray<TSignatureParameter>;
  mIndex: Integer;
begin
  mParameters := TPascalSignatures.ParseParameters(AParameters);
  Result := nil;
  SetLength(Result, Length(mParameters));
  for mIndex := 0 to High(mParameters) do
  begin
    Result[mIndex] := mParameters[mIndex].TypeName;
    if Result[mIndex] = '' then
    begin
      Result[mIndex] := mParameters[mIndex].Modifier;
    end;
  end;
end;

end.
