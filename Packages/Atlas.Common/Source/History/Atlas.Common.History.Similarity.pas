/// <summary>Ähnlichkeit zweier Routinen für die Symbolgeschichte (#2641): gleiche Anweisungsfolge bis auf Namen heißt
/// Vorgänger.</summary>
/// <remarks>
/// Ähnlichkeit zweier Routinen für die Symbolgeschichte (#2641): Gleiche Anweisungsfolge bis auf Namen heißt
/// Vorgänger. Verglichen wird der Rumpf ohne Kopf (der Name gehört zum Kopf): Bezeichner werden zu "I",
/// Zeichenketten zu "S", Zahlen zu "N", Schlüsselwörter und Satzzeichen bleiben, Kommentare und Direktiven fallen
/// weg. Maß ist der Dice-Koeffizient über Folgen von drei Token (Trigramme mit Häufigkeit). Rümpfe unter
/// cMinTokens Token sind zu kurz für eine Aussage und haben die Ähnlichkeit 0.
/// Wer viele Rümpfe gegeneinander hält (TPartMatching), bereitet jeden einmal mit TSymbolPrints vor: Die Trigramme
/// stehen dann als sortierte Zahlen da, ein Vergleich läuft einmal über beide Listen.</remarks>
unit Atlas.Common.History.Similarity;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TSymbolSimilarity = class
  public const
    /// <summary>Kürzere Rümpfe vergleichen nicht (Ähnlichkeit 0).</summary>
    cMinTokens = 12;
  public
    /// <summary>Token des Rumpfs von ARoutineText (Kopf bis zum ersten ";" außerhalb von Klammern
    /// übersprungen) in vergleichbarer Form.</summary>
    class function Shape(const ARoutineText: string): TArray<string>; static;
    /// <summary>Dice-Koeffizient der Trigramme von ALeft und ARight (0–1).</summary>
    class function Compare(const ALeft, ARight: TArray<string>): Double; static;
  end;

  /// <summary>Rumpf einer Routine, vorbereitet für viele Vergleiche; ohne Grams ist er zu kurz dafür.</summary>
  TSymbolPrint = record
    /// <summary>Token des Rumpfs, wie sie dastehen (Bezeichner klein), ohne Kommentare und Direktiven.</summary>
    Code: string;
    /// <summary>Wie Code, Bezeichner, Zahlen und Zeichenketten ersetzt (TSymbolSimilarity.Shape).</summary>
    Shape: string;
    /// <summary>Trigramme von Shape als Zahlen, aufsteigend.</summary>
    Grams: TArray<Int64>;
    /// <summary>Lang genug für einen Vergleich?</summary>
    function Comparable: Boolean;
  end;

  /// <summary>Bereitet Rümpfe vor. Vergleichbar sind nur Rümpfe derselben Instanz: Sie nummeriert die Token.</summary>
  TSymbolPrints = class
  private
    /// <summary>Nummer je Tokenform.</summary>
    FNumbers: TDictionary<string, Integer>;
    /// <summary>Nummer von AShape; eine neue Form bekommt die nächste.</summary>
    function NumberOf(const AShape: string): Int64;
  public
    /// <summary>Noch ohne Token.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Rumpf von ARoutineText; leer, wenn er weniger als TSymbolSimilarity.cMinTokens Token hat.</summary>
    function PrintOf(const ARoutineText: string): TSymbolPrint;
    /// <summary>Ähnlichkeit wie TSymbolSimilarity.Compare; 0, wenn sie schon nach der Länge unter AMinimum
    /// liegt.</summary>
    class function Compare(const ALeft, ARight: TSymbolPrint; AMinimum: Double): Double; static;
  end;

implementation

uses
  System.Math,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

/// <summary>Index hinter dem Kopf: hinter dem ersten ";" außerhalb von Klammern; 0, wenn keins kommt.</summary>
function BodyStart(const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Kind <> TPascalTokenKind.Symbol then
    begin
      Continue;
    end;
    if ATokens[mIndex].IsSymbol('(') or ATokens[mIndex].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsSymbol(')') or ATokens[mIndex].IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth <= 0) and ATokens[mIndex].IsSymbol(';') then
    begin
      Exit(mIndex + 1);
    end;
  end;
  Result := 0;
end;

/// <summary>Vergleichbare Form eines Tokens; '' = fällt weg.</summary>
function TokenShape(const AToken: TPascalToken): string;
begin
  case AToken.Kind of
    TPascalTokenKind.Identifier:
      Result := 'I';
    TPascalTokenKind.Keyword:
      Result := LowerCase(AToken.Text);
    TPascalTokenKind.Number:
      Result := 'N';
    TPascalTokenKind.StringLiteral, TPascalTokenKind.CharLiteral:
      Result := 'S';
    TPascalTokenKind.Symbol, TPascalTokenKind.Unknown:
      Result := AToken.Text;
  else
    Result := '';
  end;
end;

/// <summary>Token des Rumpfs von ARoutineText: AShapes in vergleichbarer Form, ACode wie geschrieben, Bezeichner
/// klein.</summary>
procedure BodyTokens(const ARoutineText: string; out AShapes, ACode: TArray<string>);
var
  mTokens: TArray<TPascalToken>;
  mIndex, mCount: Integer;
  mShape: string;
begin
  mTokens := TPascalLexer.Tokenize(ARoutineText);
  AShapes := nil;
  SetLength(AShapes, Length(mTokens));
  ACode := nil;
  SetLength(ACode, Length(mTokens));
  mCount := 0;
  for mIndex := BodyStart(mTokens) to High(mTokens) do
  begin
    mShape := TokenShape(mTokens[mIndex]);
    if mShape <> '' then
    begin
      AShapes[mCount] := mShape;
      ACode[mCount] := mTokens[mIndex].Text;
      if mTokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword] then
      begin
        ACode[mCount] := LowerCase(ACode[mCount]);
      end;
      Inc(mCount);
    end;
  end;
  SetLength(AShapes, mCount);
  SetLength(ACode, mCount);
end;

class function TSymbolSimilarity.Shape(const ARoutineText: string): TArray<string>;
var
  mCode: TArray<string>;
begin
  BodyTokens(ARoutineText, Result, mCode);
end;

/// <summary>Trigramme von ATokens mit Häufigkeit in AGrams.</summary>
procedure CountGrams(const ATokens: TArray<string>; AGrams: TDictionary<string, Integer>);
var
  mIndex, mCount: Integer;
  mKey: string;
begin
  for mIndex := 0 to Length(ATokens) - 3 do
  begin
    mKey := ATokens[mIndex] + #1 + ATokens[mIndex + 1] + #1 + ATokens[mIndex + 2];
    if not AGrams.TryGetValue(mKey, mCount) then
    begin
      mCount := 0;
    end;
    AGrams.AddOrSetValue(mKey, mCount + 1);
  end;
end;

class function TSymbolSimilarity.Compare(const ALeft, ARight: TArray<string>): Double;
var
  mLeft, mRight: TDictionary<string, Integer>;
  mPair: TPair<string, Integer>;
  mOther, mShared: Integer;
begin
  if (Length(ALeft) < cMinTokens) or (Length(ARight) < cMinTokens) then
  begin
    Exit(0);
  end;
  mLeft := TDictionary<string, Integer>.Create;
  mRight := TDictionary<string, Integer>.Create;
  try
    CountGrams(ALeft, mLeft);
    CountGrams(ARight, mRight);
    mShared := 0;
    for mPair in mLeft do
    begin
      if mRight.TryGetValue(mPair.Key, mOther) then
      begin
        Inc(mShared, Min(mPair.Value, mOther));
      end;
    end;
    // Je Seite Länge - 2 Trigramme.
    Result := 2 * mShared / (Length(ALeft) - 2 + Length(ARight) - 2);
  finally
    mRight.Free;
    mLeft.Free;
  end;
end;

{ TSymbolPrint }

function TSymbolPrint.Comparable: Boolean;
begin
  Result := Grams <> nil;
end;

{ TSymbolPrints }

constructor TSymbolPrints.Create;
begin
  inherited Create;
  FNumbers := TDictionary<string, Integer>.Create;
end;

destructor TSymbolPrints.Destroy;
begin
  FNumbers.Free;
  inherited Destroy;
end;

function TSymbolPrints.NumberOf(const AShape: string): Int64;
var
  mNumber: Integer;
begin
  if not FNumbers.TryGetValue(AShape, mNumber) then
  begin
    mNumber := FNumbers.Count;
    FNumbers.Add(AShape, mNumber);
  end;
  Result := mNumber;
end;

function TSymbolPrints.PrintOf(const ARoutineText: string): TSymbolPrint;
const
  /// <summary>Bits je Token in einem Trigramm; Formen gibt es nur einige Hundert.</summary>
  cTokenBits = 20;
var
  mShapes, mCode: TArray<string>;
  mNumbers: TArray<Int64>;
  mIndex: Integer;
begin
  Result := Default(TSymbolPrint);
  BodyTokens(ARoutineText, mShapes, mCode);
  if Length(mShapes) < TSymbolSimilarity.cMinTokens then
  begin
    Exit;
  end;
  Result.Code := string.Join(#1, mCode);
  Result.Shape := string.Join(#1, mShapes);
  mNumbers := nil;
  SetLength(mNumbers, Length(mShapes));
  for mIndex := 0 to High(mShapes) do
  begin
    mNumbers[mIndex] := NumberOf(mShapes[mIndex]);
  end;
  SetLength(Result.Grams, Length(mNumbers) - 2);
  for mIndex := 0 to High(Result.Grams) do
  begin
    Result.Grams[mIndex] := (((mNumbers[mIndex] shl cTokenBits) or mNumbers[mIndex + 1]) shl cTokenBits) or
      mNumbers[mIndex + 2];
  end;
  TArray.Sort<Int64>(Result.Grams);
end;

class function TSymbolPrints.Compare(const ALeft, ARight: TSymbolPrint; AMinimum: Double): Double;
var
  mLeft, mRight, mShared, mTotal: Integer;
begin
  mTotal := Length(ALeft.Grams) + Length(ARight.Grams);
  // Mehr als die kürzere Seite können beide nicht gemeinsam haben.
  if not ALeft.Comparable or not ARight.Comparable or
    (2 * Min(Length(ALeft.Grams), Length(ARight.Grams)) / mTotal < AMinimum) then
  begin
    Exit(0);
  end;
  mLeft := 0;
  mRight := 0;
  mShared := 0;
  while (mLeft < Length(ALeft.Grams)) and (mRight < Length(ARight.Grams)) do
  begin
    if ALeft.Grams[mLeft] < ARight.Grams[mRight] then
    begin
      Inc(mLeft);
    end
    else if ALeft.Grams[mLeft] > ARight.Grams[mRight] then
    begin
      Inc(mRight);
    end
    else
    begin
      Inc(mShared);
      Inc(mLeft);
      Inc(mRight);
    end;
  end;
  Result := 2 * mShared / mTotal;
end;

end.
