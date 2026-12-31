/// <summary>Lesender Zugriff auf die Token einer Unit: Token an einer Stelle, Bezeichner unter dem Cursor, Nachbarn und
/// Klammern.</summary>
/// <remarks>
/// Lesender Zugriff auf die Token einer Unit für Prüfregeln, Editierbefehle und LSP-Funktionen: Token zu einem
/// Offset oder einer Position (Zeile und Spalte), Bezeichner unter dem Cursor, nächstes und voriges Code-Token,
/// passende Klammer in Token oder im Text. Alle Indexprüfungen an den Rändern des Token-Arrays
/// stehen hier an einer Stelle; Regeln bringen keine eigenen Kopien dieser Helfer mit (Kopien-Sperre in
/// Tools/Check-PackageDependencies.ps1).
///
/// Die freien Funktionen dienen Aufrufern, die nur ein Array haben; TTokenCursor bündelt dieselben Zugriffe für
/// eine Regel, die ihren Lauf in einem Record oder einer Klasse hält. Ein Index außerhalb des Arrays ist bei
/// At und den Suchen kein Fehler: At liefert dann ein leeres Token, die Suchen ihren dokumentierten Randwert.
/// NextUncommented, CodeText und CodeClosingParen erwarten einen gültigen Index.</remarks>
unit Atlas.Common.Pascal.TokenCursor;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Menge von Token-Arten, z. B. für TokenTouching.</summary>
  TPascalTokenKinds = set of TPascalTokenKind;

  /// <summary>Lesender Blick auf die Token einer Unit; alle Indexprüfungen an einer Stelle.</summary>
  TTokenCursor = record
  private
    FTokens: TArray<TPascalToken>;
  public
    /// <summary>Cursor über ATokens; übernimmt das Array (Referenz, keine Kopie) und ändert es nicht.</summary>
    constructor Create(const ATokens: TArray<TPascalToken>);
    /// <summary>Anzahl der Token.</summary>
    function Count: Integer;
    /// <summary>Die Token selbst (ohne Kopie).</summary>
    function Tokens: TArray<TPascalToken>;
    /// <summary>Liegt AIndex im Array?</summary>
    function InRange(AIndex: Integer): Boolean;
    /// <summary>Token an AIndex; außerhalb ein leeres Token (Kind Unknown, Text '', Offset -1), nie ein
    /// Fehler.</summary>
    function At(AIndex: Integer): TPascalToken;
    /// <summary>Ist das Token an AIndex das Schlüsselwort, der Bezeichner (ohne Groß-/Kleinschreibung) oder das
    /// Symbol AText? Außerhalb, bei Kommentaren, Direktiven und Literalen False.</summary>
    function Is_(AIndex: Integer; const AText: string): Boolean;
    /// <summary>Index des ersten Tokens, das bei AOffset oder dahinter beginnt; Count, wenn keines folgt.</summary>
    function From(AOffset: Integer): Integer;
    /// <summary>Index des Tokens, das genau bei AOffset beginnt; -1 ohne.</summary>
    function Exactly(AOffset: Integer): Integer;
    /// <summary>Erstes Code-Token ab AIndex (AIndex eingeschlossen), Kommentare und Direktiven übersprungen;
    /// Count ohne.</summary>
    function NextCode(AIndex: Integer): Integer;
    /// <summary>Erstes Code-Token hinter AIndex (AIndex ausgeschlossen); Count ohne.</summary>
    function NextCodeAfter(AIndex: Integer): Integer;
    /// <summary>Gegenstück zu PreviousCode: erstes Code-Token hinter AIndex (AIndex ausgeschlossen); -1 ohne.
    /// </summary>
    function FollowingCode(AIndex: Integer): Integer;
    /// <summary>Letztes Code-Token vor AIndex (AIndex ausgeschlossen); -1 ohne.</summary>
    function PreviousCode(AIndex: Integer): Integer;
    /// <summary>Index der schließenden runden oder eckigen Klammer zur öffnenden an AOpenIndex; -1 ohne
    /// Gegenstück oder wenn an AOpenIndex keine öffnende Klammer steht.</summary>
    function MatchingParen(AOpenIndex: Integer): Integer;
  end;

/// <summary>Kommentar oder Compileranweisung?</summary>
function IsTrivia(const AToken: TPascalToken): Boolean;
/// <summary>Weder Kommentar noch Compileranweisung (not IsTrivia)?</summary>
function IsCode(const AToken: TPascalToken): Boolean;
/// <summary>Ist AToken eines der Schlüsselwörter AWords (ohne Groß-/Kleinschreibung)?</summary>
function IsKeywordIn(const AToken: TPascalToken; const AWords: array of string): Boolean;
/// <summary>Index des ersten Tokens, das bei AOffset oder dahinter beginnt (binäre Suche, die Token sind nach
/// Offset sortiert); Length(ATokens), wenn keines folgt.</summary>
function TokenFrom(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
/// <summary>Index des Tokens, das genau bei AOffset beginnt (binäre Suche); -1 ohne.</summary>
function TokenExactly(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
/// <summary>Erstes Code-Token ab AIndex (AIndex eingeschlossen, negativ zählt wie 0, über Length(ATokens) wie
/// Length(ATokens)); Length(ATokens) ohne.</summary>
function NextCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer; overload;
/// <summary>Wie oben, gesucht wird nur vor AStop (Index ausgeschlossen, höchstens Length(ATokens)); ohne
/// Treffer AStop. Liegt AIndex schon bei oder hinter AStop, bleibt es AIndex.</summary>
function NextCode(const ATokens: TArray<TPascalToken>; AIndex: Integer; AStop: Integer): Integer; overload;
/// <summary>Erstes Token ab AIndex, das kein Kommentar ist (Direktiven zählen, anders als bei NextCode);
/// Length(ATokens) ohne. Für Prüfungen, die bei {$IFDEF} lieber abbrechen.</summary>
function NextUncommented(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
/// <summary>Erstes Code-Token hinter AIndex (AIndex ausgeschlossen); Length(ATokens) ohne.</summary>
function NextCodeAfter(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
/// <summary>Letztes Token der Kette ab AFirst (Name.Name.Name), höchstens bis ALimit.</summary>
function NameChainEnd(const ATokens: TArray<TPascalToken>; AFirst, ALimit: Integer): Integer;
/// <summary>Gegenstück zu PreviousCode: erstes Code-Token hinter AIndex (AIndex ausgeschlossen); -1 ohne.
/// </summary>
function FollowingCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
/// <summary>Letztes Code-Token vor AIndex (AIndex ausgeschlossen, über Length(ATokens) zählt wie
/// Length(ATokens)); -1 ohne.</summary>
function PreviousCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
/// <summary>Steht vor dem Token an AIndex (Kommentare und Direktiven übersprungen) ein Punkt, ist es also das
/// Mitglied hinter X.?</summary>
function AfterDot(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
/// <summary>Offsets der Bezeichner AName (ohne Groß-/Kleinschreibung), außer direkt hinter function bzw.
/// procedure (dem Namen im Kopf): die Verwendungen einer Routine.</summary>
function NameUseOffsets(const ATokens: TArray<TPascalToken>; const AName: string): TArray<Integer>;
/// <summary>+1 für ( und [, -1 für ) und ], sonst 0: Tiefe der Klammern beim Lauf über die Token.</summary>
function BracketDelta(const AToken: TPascalToken): Integer;
/// <summary>Text der Code-Token von AFirst bis vor AStop ohne Zwischenraum (Kommentare und Direktiven
/// ausgelassen).</summary>
function CodeText(const ATokens: TArray<TPascalToken>; AFirst, AStop: Integer): string;
/// <summary>Offset des Schlüsselworts interface (das erste) und implementation; -1, wo es fehlt.</summary>
procedure SectionOffsets(const ATokens: TArray<TPascalToken>; out AInterface, AImplementation: Integer);
/// <summary>Index der schließenden Klammer zur öffnenden an AOpen; runde und eckige Klammern (auch (. und .))
/// zählen gemeinsam. Gesucht wird nur vor AStop (Index ausgeschlossen, höchstens Length(ATokens)). -1 ohne
/// Gegenstück oder wenn an AOpen keine öffnende Klammer steht.</summary>
function MatchingParen(const ATokens: TArray<TPascalToken>; AOpen: Integer; AStop: Integer): Integer; overload;
/// <summary>Wie oben, gesucht wird bis zum Ende des Arrays.</summary>
function MatchingParen(const ATokens: TArray<TPascalToken>; AOpen: Integer): Integer; overload;
/// <summary>Stelle (ab 1) der schließenden runden Klammer zur öffnenden an AOpen im Text AText; zählt nur ( und
/// ), Strings und Kommentare nicht beachtet (für kurze Ausschnitte wie Parameterlisten und Direktiven). 0 ohne
/// Gegenstück oder wenn an AOpen keine öffnende Klammer steht.</summary>
function MatchingParen(const AText: string; AOpen: Integer): Integer; overload;
/// <summary>Index in ACode (Indizes der Code-Tokens in ATokens, nach Offset sortiert) des ersten Code-Tokens,
/// das bei AOffset oder dahinter beginnt (binäre Suche); Length(ACode), wenn keines folgt.</summary>
function CodeIndexAt(const ATokens: TArray<TPascalToken>; const ACode: TArray<Integer>; AOffset: Integer): Integer;
/// <summary>Index in ACode der schließenden Klammer zur öffnenden an AOpen (AOpen ab 0); runde und eckige
/// Klammern zählen gemeinsam. -1 ohne Gegenstück.</summary>
function CodeClosingParen(const ATokens: TArray<TPascalToken>; const ACode: TArray<Integer>;
  AOpen: Integer): Integer;
/// <summary>Index des ersten Tokens, das bei APosition (Zeile und Spalte) oder dahinter beginnt (binäre Suche);
/// Length(ATokens), wenn keines folgt.</summary>
function TokenFromPosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
/// <summary>Index des letzten Tokens, das bei APosition oder davor beginnt (binäre Suche); -1 ohne.</summary>
function TokenUpToPosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
/// <summary>Index des letzten Tokens, das vor APosition beginnt (binäre Suche); -1 ohne.</summary>
function TokenBeforePosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
/// <summary>Offset des Tokens, das genau bei APosition beginnt; 0 ohne.</summary>
function TokenOffsetAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
/// <summary>Erstes Token einer der Arten AKinds, auf dem APosition steht oder direkt dahinter (Cursor am
/// Wortende): Es beginnt bei oder vor APosition und endet in derselben Zeile bei oder hinter ihr. Grenzen zwei
/// Token an APosition aneinander, gilt das vordere. -1 ohne.</summary>
function TokenTouching(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
  const AKinds: TPascalTokenKinds): Integer;
/// <summary>Bezeichner, auf dem APosition steht oder direkt dahinter (TokenTouching mit Identifier); -1 ohne.
/// </summary>
function IdentifierAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
/// <summary>Bezeichner vor dem Punkt des Bezeichners an APosition (FButton in FButton.OnClick, #2566, #2592);
/// -1, wenn dort kein Punkt mit einem Bezeichner davor steht.</summary>
function QualifierAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;

implementation

uses
  System.SysUtils;

function IsTrivia(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive];
end;

function IsCode(const AToken: TPascalToken): Boolean;
begin
  Result := not IsTrivia(AToken);
end;

function IsKeywordIn(const AToken: TPascalToken; const AWords: array of string): Boolean;
var
  mWord: string;
begin
  if AToken.Kind <> TPascalTokenKind.Keyword then
  begin
    Exit(False);
  end;
  for mWord in AWords do
  begin
    if SameText(AToken.Text, mWord) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TokenFrom(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
var
  mHigh, mMiddle: Integer;
begin
  Result := 0;
  mHigh := Length(ATokens);
  while Result < mHigh do
  begin
    mMiddle := (Result + mHigh) div 2;
    if ATokens[mMiddle].Offset < AOffset then
    begin
      Result := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
end;

function TokenExactly(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
begin
  Result := TokenFrom(ATokens, AOffset);
  if (Result > High(ATokens)) or (ATokens[Result].Offset <> AOffset) then
  begin
    Result := -1;
  end;
end;

function NextCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  if Result < 0 then
  begin
    Result := 0;
  end
  else if Result > Length(ATokens) then
  begin
    Result := Length(ATokens);
  end;
  while (Result <= High(ATokens)) and IsTrivia(ATokens[Result]) do
  begin
    Inc(Result);
  end;
end;

function NextCode(const ATokens: TArray<TPascalToken>; AIndex: Integer; AStop: Integer): Integer;
begin
  if AStop > Length(ATokens) then
  begin
    AStop := Length(ATokens);
  end;
  Result := AIndex;
  if Result < 0 then
  begin
    Result := 0;
  end;
  while (Result < AStop) and IsTrivia(ATokens[Result]) do
  begin
    Inc(Result);
  end;
end;

function NextCodeAfter(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  if AIndex >= Length(ATokens) then
  begin
    Exit(Length(ATokens));
  end;
  Result := NextCode(ATokens, AIndex + 1);
end;

function NameChainEnd(const ATokens: TArray<TPascalToken>; AFirst, ALimit: Integer): Integer;
var
  mDot, mName: Integer;
begin
  Result := AFirst;
  mDot := NextCodeAfter(ATokens, Result);
  mName := NextCodeAfter(ATokens, mDot);
  while (mName <= ALimit) and ATokens[mDot].IsSymbol('.') and (ATokens[mName].Kind = TPascalTokenKind.Identifier) do
  begin
    Result := mName;
    mDot := NextCodeAfter(ATokens, Result);
    mName := NextCodeAfter(ATokens, mDot);
  end;
end;

function FollowingCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := NextCodeAfter(ATokens, AIndex);
  if Result > High(ATokens) then
  begin
    Result := -1;
  end;
end;

function PreviousCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex - 1;
  if Result > High(ATokens) then
  begin
    Result := High(ATokens);
  end;
  while (Result >= 0) and IsTrivia(ATokens[Result]) do
  begin
    Dec(Result);
  end;
  if Result < -1 then
  begin
    Result := -1;
  end;
end;

function NextUncommented(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= High(ATokens)) and (ATokens[Result].Kind = TPascalTokenKind.Comment) do
  begin
    Inc(Result);
  end;
end;

function AfterDot(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := PreviousCode(ATokens, AIndex);
  Result := (mBefore >= 0) and ATokens[mBefore].IsSymbol('.');
end;

function NameUseOffsets(const ATokens: TArray<TPascalToken>; const AName: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ATokens) do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(ATokens[mIndex].Text, AName) and
      not ((mIndex > 0) and (ATokens[mIndex - 1].IsKeyword('function') or
      ATokens[mIndex - 1].IsKeyword('procedure'))) then
    begin
      Result := Result + [ATokens[mIndex].Offset];
    end;
  end;
end;

function BracketDelta(const AToken: TPascalToken): Integer;
begin
  Result := 0;
  if AToken.IsSymbol('(') or AToken.IsSymbol('[') then
  begin
    Result := 1;
  end
  else if AToken.IsSymbol(')') or AToken.IsSymbol(']') then
  begin
    Result := -1;
  end;
end;

function CodeText(const ATokens: TArray<TPascalToken>; AFirst, AStop: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AFirst to AStop - 1 do
  begin
    if IsCode(ATokens[mIndex]) then
    begin
      Result := Result + ATokens[mIndex].Text;
    end;
  end;
end;

procedure SectionOffsets(const ATokens: TArray<TPascalToken>; out AInterface, AImplementation: Integer);
var
  mIndex: Integer;
begin
  AInterface := -1;
  AImplementation := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].IsKeyword('interface') and (AInterface < 0) then
    begin
      AInterface := ATokens[mIndex].Offset;
    end
    else if ATokens[mIndex].IsKeyword('implementation') then
    begin
      AImplementation := ATokens[mIndex].Offset;
      Break;
    end;
  end;
end;

function MatchingParen(const ATokens: TArray<TPascalToken>; AOpen: Integer): Integer;
begin
  Result := MatchingParen(ATokens, AOpen, MaxInt);
end;

function MatchingParen(const ATokens: TArray<TPascalToken>; AOpen: Integer; AStop: Integer): Integer;
var
  mDepth, mLast: Integer;
begin
  mLast := High(ATokens);
  if AStop <= mLast then
  begin
    mLast := AStop - 1;
  end;
  if (AOpen < 0) or (AOpen > mLast) or not (ATokens[AOpen].IsSymbol('(') or ATokens[AOpen].IsSymbol('[')) then
  begin
    Exit(-1);
  end;
  mDepth := 0;
  for Result := AOpen to mLast do
  begin
    if ATokens[Result].IsSymbol('(') or ATokens[Result].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[Result].IsSymbol(')') or ATokens[Result].IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end;
  end;
  Result := -1;
end;

function MatchingParen(const AText: string; AOpen: Integer): Integer;
var
  mDepth: Integer;
begin
  if (AOpen < 1) or (AOpen > Length(AText)) or (AText[AOpen] <> '(') then
  begin
    Exit(0);
  end;
  mDepth := 0;
  for Result := AOpen to Length(AText) do
  begin
    if AText[Result] = '(' then
    begin
      Inc(mDepth);
    end
    else if AText[Result] = ')' then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end;
  end;
  Result := 0;
end;

function CodeIndexAt(const ATokens: TArray<TPascalToken>; const ACode: TArray<Integer>; AOffset: Integer): Integer;
var
  mHigh, mMiddle: Integer;
begin
  // Binär statt ab Dateianfang mit einer Kopie je Token: ACode steht nach Offset sortiert (#1342).
  Result := 0;
  mHigh := Length(ACode);
  while Result < mHigh do
  begin
    mMiddle := (Result + mHigh) div 2;
    if ATokens[ACode[mMiddle]].Offset < AOffset then
    begin
      Result := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
end;

function CodeClosingParen(const ATokens: TArray<TPascalToken>; const ACode: TArray<Integer>;
  AOpen: Integer): Integer;
var
  mDepth: Integer;
  mToken: TPascalToken;
begin
  mDepth := 0;
  for Result := AOpen to High(ACode) do
  begin
    mToken := ATokens[ACode[Result]];
    if mToken.IsSymbol('(') or mToken.IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if mToken.IsSymbol(')') or mToken.IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end;
  end;
  Result := -1;
end;

/// <summary>Liegt A vor B (Zeile, dann Spalte)? AOrEqual: auch bei Gleichheit.</summary>
function PositionBefore(const A, B: TTextPosition; AOrEqual: Boolean): Boolean;
begin
  if A.Line <> B.Line then
  begin
    Exit(A.Line < B.Line);
  end;
  Result := (A.Character < B.Character) or (AOrEqual and (A.Character = B.Character));
end;

/// <summary>Anzahl der Token, die vor APosition beginnen (AOrEqual: auch genau bei ihr); die Token sind nach
/// Position sortiert.</summary>
function CountStartingBefore(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
  AOrEqual: Boolean): Integer;
var
  mHigh, mMiddle: Integer;
begin
  Result := 0;
  mHigh := Length(ATokens);
  while Result < mHigh do
  begin
    mMiddle := (Result + mHigh) div 2;
    if PositionBefore(ATokens[mMiddle].StartPos, APosition, AOrEqual) then
    begin
      Result := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
end;

function TokenFromPosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
begin
  Result := CountStartingBefore(ATokens, APosition, False);
end;

function TokenUpToPosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
begin
  Result := CountStartingBefore(ATokens, APosition, True) - 1;
end;

function TokenBeforePosition(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
begin
  Result := TokenFromPosition(ATokens, APosition) - 1;
end;

function TokenOffsetAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  mIndex := TokenFromPosition(ATokens, APosition);
  if (mIndex < Length(ATokens)) and (ATokens[mIndex].StartPos.Line = APosition.Line) and
    (ATokens[mIndex].StartPos.Character = APosition.Character) then
  begin
    Result := ATokens[mIndex].Offset;
  end;
end;
function TokenTouching(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
  const AKinds: TPascalTokenKinds): Integer;
var
  mFirst, mIndex, mLast: Integer;
begin
  // In Frage kommen nur Token, die bei APosition oder davor beginnen und bei ihr oder dahinter enden. Die Token
  // überlappen nicht, also sind das die letzten bis mLast; zurück bis vor das erste, das vor APosition endet.
  mLast := TokenUpToPosition(ATokens, APosition);
  if mLast < 0 then
  begin
    Exit(-1);
  end;
  mFirst := mLast;
  while (mFirst > 0) and not PositionBefore(ATokens[mFirst - 1].EndPos, APosition, False) do
  begin
    Dec(mFirst);
  end;
  for mIndex := mFirst to mLast do
  begin
    if (ATokens[mIndex].Kind in AKinds) and (ATokens[mIndex].EndPos.Line = APosition.Line) and
      (APosition.Character <= ATokens[mIndex].EndPos.Character) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function IdentifierAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
begin
  Result := TokenTouching(ATokens, APosition, [TPascalTokenKind.Identifier]);
end;

function QualifierAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
var
  mDot: Integer;
begin
  Result := -1;
  mDot := IdentifierAt(ATokens, APosition);
  if mDot >= 0 then
  begin
    mDot := PreviousCode(ATokens, mDot);
  end;
  if (mDot >= 0) and ATokens[mDot].IsSymbol('.') then
  begin
    Result := PreviousCode(ATokens, mDot);
  end;
  if (Result >= 0) and (ATokens[Result].Kind <> TPascalTokenKind.Identifier) then
  begin
    Result := -1;
  end;
end;

{ TTokenCursor }

constructor TTokenCursor.Create(const ATokens: TArray<TPascalToken>);
begin
  FTokens := ATokens;
end;

function TTokenCursor.Count: Integer;
begin
  Result := Length(FTokens);
end;

function TTokenCursor.Tokens: TArray<TPascalToken>;
begin
  Result := FTokens;
end;

function TTokenCursor.InRange(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FTokens));
end;

function TTokenCursor.At(AIndex: Integer): TPascalToken;
begin
  if InRange(AIndex) then
  begin
    Exit(FTokens[AIndex]);
  end;
  Result := Default(TPascalToken);
  Result.Kind := TPascalTokenKind.Unknown;
  Result.Offset := -1;
end;

function TTokenCursor.Is_(AIndex: Integer; const AText: string): Boolean;
begin
  if not InRange(AIndex) then
  begin
    Exit(False);
  end;
  case FTokens[AIndex].Kind of
    TPascalTokenKind.Keyword, TPascalTokenKind.Identifier:
      Result := SameText(FTokens[AIndex].Text, AText);
    TPascalTokenKind.Symbol:
      Result := FTokens[AIndex].IsSymbol(AText);
  else
    Result := False;
  end;
end;

function TTokenCursor.From(AOffset: Integer): Integer;
begin
  Result := TokenFrom(FTokens, AOffset);
end;

function TTokenCursor.Exactly(AOffset: Integer): Integer;
begin
  Result := TokenExactly(FTokens, AOffset);
end;

function TTokenCursor.NextCode(AIndex: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.TokenCursor.NextCode(FTokens, AIndex);
end;

function TTokenCursor.NextCodeAfter(AIndex: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.TokenCursor.NextCodeAfter(FTokens, AIndex);
end;

function TTokenCursor.FollowingCode(AIndex: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.TokenCursor.FollowingCode(FTokens, AIndex);
end;

function TTokenCursor.PreviousCode(AIndex: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.TokenCursor.PreviousCode(FTokens, AIndex);
end;

function TTokenCursor.MatchingParen(AOpenIndex: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.TokenCursor.MatchingParen(FTokens, AOpenIndex);
end;

end.
