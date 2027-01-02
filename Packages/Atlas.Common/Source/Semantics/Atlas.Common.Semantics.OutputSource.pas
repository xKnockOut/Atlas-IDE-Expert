/// <summary>Führt eine ausgegebene Zeile auf die Stringausdrücke im Quelltext zurück, die sie erzeugt haben
/// können.</summary>
/// <remarks>
/// Ausgabe zur Stelle (#2613): Eine Zeile, wie ein Programm sie ausgegeben hat („Zeitgrenze von 600 s erreicht.“),
/// auf die Muster zurückführen, die sie erzeugt haben können.
///
/// Muster sind Stringausdrücke im Quelltext: Literale und Zeichencodes, mit + verkettet; ein Operand, der kein
/// Literal ist (Variable, Aufruf), wird eine Lücke für beliebigen Text. Platzhalter von Format (#56,
/// Pascal.FormatStrings) werden Lücken nach ihrem Typ: %d/%u ganze Zahl, %e/%f/%g/%n/%m Zahl mit Trennern beider
/// Sprachen, %x/%p hexadezimal, sonst beliebiger Text. Muster mit weniger als cMinFixed festen Zeichen bleiben
/// weg, weil sie auf fast alles passen. Bei Texttabellen (De: '…'; En: '…') kennt jedes Muster den Text der
/// anderen Sprache.
///
/// Abgleich: Das Muster darf irgendwo in der Zeile stehen (Präfixe wie Datei:Zeile oder Regel-IDs gehören zu
/// einem anderen Muster). Eine Lücke am Anfang bzw. Ende reicht bis zum Zeilenanfang bzw. -ende. Rangfolge nach
/// überdeckter Länge der Zeile, dann festen Zeichen, dann Datei und Stelle; gemessen an 167 echten Zeilen
/// (Messung zu #2613) führt die überdeckte Länge auf die Meldung statt auf ein kurzes Bruchstück wie die
/// Regel-ID. Ein Vorfilter (längstes festes Stück muss in der Zeile stehen) hält den Abgleich schnell.
///
/// Ausgabestellen für das Ereignisprotokoll (#4002, FindSites): nur Muster, die einer Ausgabe-Routine übergeben
/// werden (OutputDebugString und eigene wie TLogger.Warn, Semantics.OutputCalls), mit Aufruf und umgebender
/// Routine. Ein Muster ohne Lücke, das die ganze Zeile deckt, ist „gleich“ und steht vor allen Mustern mit Lücken;
/// sonst gilt die Rangfolge oben.</remarks>
unit Atlas.Common.Semantics.OutputSource;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Art einer Lücke im Muster.</summary>
  TOutputHole = (Text, Integer_, Number, Hex);

  TOutputPiece = record
    /// <summary>Fester Text; leer bei einer Lücke.</summary>
    Fixed: string;
    IsHole: Boolean;
    Hole: TOutputHole;
    /// <summary>Platzhalter wie %d oder {…} für einen Operanden, der kein Literal ist.</summary>
    Spec: string;
  end;

  TOutputPattern = record
    Pieces: TArray<TOutputPiece>;
    /// <summary>Anzeige: Literalwerte, Operanden als {…}.</summary>
    Text: string;
    FileName: string;
    /// <summary>Stelle des ersten Literals.</summary>
    Position: TTextPosition;
    FixedLength: Integer;
    /// <summary>Längstes festes Stück (Vorfilter).</summary>
    Key: string;
    /// <summary>Text derselben Zeile der Texttabelle in der anderen Sprache; '' ohne.</summary>
    Partner: string;
    /// <summary>Aufruf, dem das Muster übergeben wird („FLog.Warn“, durch Format und PChar hindurch); '' ohne
    /// (#4002).</summary>
    Call: string;
    /// <summary>Routine, in der der Aufruf steht („TData.Connect“); '' ohne Aufruf oder ohne Symbole.</summary>
    Routine: string;
  end;

  TOutputValue = record
    Spec: string;
    Value: string;
  end;

  TOutputMatch = record
    Pattern: TOutputPattern;
    /// <summary>Überdeckter Teil der Zeile (ab 1).</summary>
    First: Integer;
    Last: Integer;
    Values: TArray<TOutputValue>;
    /// <summary>Muster ohne Lücke deckt die ganze Zeile (#4002, nur FindSites).</summary>
    Exact: Boolean;
    /// <summary>Zahl der überdeckten Zeichen (Last - First + 1).</summary>
    function Covered: Integer;
    /// <summary>"%d = 600, %s = Meier".</summary>
    function ValuesText: string;
  end;

  TOutputPatterns = class
  public const
    cMinFixed = 6;
  public
    /// <summary>Muster in AText (Pascal-Quelltext) mit Fundstellen in AFileName.</summary>
    class function Collect(const AText, AFileName: string): TArray<TOutputPattern>; overload; static;
    /// <summary>Wie oben; ASymbols (Index der Unit) nennen die Routine der Muster mit Aufruf (#4002).</summary>
    class function Collect(const AText, AFileName: string; const ASymbols: TArray<TIndexSymbol>):
      TArray<TOutputPattern>; overload; static;
    /// <summary>Muster aus einem einzelnen Stringwert (Platzhalter von Format als Lücken).</summary>
    class function FromValue(const AValue: string): TOutputPattern; static;
    /// <summary>Steht APattern in ALine? AMatch nennt Bereich und eingesetzte Werte.</summary>
    class function Match(const APattern: TOutputPattern; const ALine: string; out AMatch: TOutputMatch): Boolean;
      static;
  end;

  /// <summary>Muster vieler Dateien; Find ordnet die Treffer einer Zeile.</summary>
  TOutputSources = class
  private
    FFiles: TDictionary<string, TArray<TOutputPattern>>;
    /// <summary>Treffer für ALine in den Dateien zu AFilter; ASites: nur Muster in Aufrufen von ARoutines
    /// (OutputDebugString immer) mit Exact.</summary>
    function Matches(const ALine, AFilter: string; ASites: Boolean; const ARoutines: TArray<string>):
      TList<TOutputMatch>;
  public
    /// <summary>Leere Sammlung ohne Muster.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Muster von AFileName aus AText (ersetzt frühere).</summary>
    procedure AddFile(const AText, AFileName: string); overload;
    /// <summary>Wie oben; ASymbols (Index der Unit) nennen die Routine der Ausgabestellen (#4002).</summary>
    procedure AddFile(const AText, AFileName: string; const ASymbols: TArray<TIndexSymbol>); overload;
    /// <summary>Vergisst die Muster von AFileName; unbekannte Dateien bleiben wirkungslos.</summary>
    procedure RemoveFile(const AFileName: string);
    /// <summary>Dateien, von denen Muster vorliegen.</summary>
    function Files: TArray<string>;
    /// <summary>Zahl der Muster über alle Dateien.</summary>
    function Count: Integer;
    /// <summary>Treffer für ALine, beste zuerst; AFilter: nur Dateien, deren Name den Text enthält ('' = alle).
    /// </summary>
    function Find(const ALine: string; const AFilter: string = ''): TArray<TOutputMatch>;
    /// <summary>Ausgabestellen für ALine (#4002): Muster, die OutputDebugString oder einer Routine aus ARoutines
    /// („TLogger.Warn“, „Log“) übergeben werden; gleiche zuerst, dann wie Find. ALine wird getrimmt; AFilter wie
    /// bei Find.</summary>
    function FindSites(const ALine: string; const ARoutines: TArray<string>; const AFilter: string = ''):
      TArray<TOutputMatch>;
  end;

  /// <summary>Muster der Projekt-Units des Symbolindex (ohne Bibliotheken), über Aufrufe hinweg gemerkt: Vor
  /// jeder Suche werden nur Units neu gelesen, deren Stand (TUnitIndex.Stamp) sich geändert hat, wie bei der
  /// Suche nach Bedeutung. Threadsicher: zwei Suchen gleichzeitig warten aufeinander.</summary>
  TOutputSourceService = class
  private
    FIndex: ISymbolIndex;
    FReadText: TDocumentReadText;
    FSources: TOutputSources;
    FStamps: TDictionary<string, Int64>;
    FUnits: Integer;
    /// <summary>Liest die Muster der Projekt-Units neu, deren Stand sich geändert hat, und vergisst Dateien, die nicht
    /// mehr im Index stehen. Ruft der Aufrufer unter der Sperre.</summary>
    procedure Refresh;
  public
    /// <summary>Dienst über AIndex; AReadText liest den Text einer Datei (geöffnete Dokumente zuerst).</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Treffer je Zeile von ALines, beste zuerst; AUnits: Zahl der durchsuchten Units, APatterns:
    /// Zahl der Muster.</summary>
    function Find(const ALines: TArray<string>; const AFilter: string; out AUnits, APatterns: Integer):
      TArray<TArray<TOutputMatch>>;
    /// <summary>Ausgabestellen je Zeile von ALines (TOutputSources.FindSites, #4002); AFilter, AUnits und
    /// APatterns wie bei Find.</summary>
    function FindSites(const ALines, ARoutines: TArray<string>; const AFilter: string; out AUnits,
      APatterns: Integer): TArray<TArray<TOutputMatch>>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Semantics.Internals.OutputCalls;

const
  cOperand = '{…}';

function TOutputMatch.Covered: Integer;
begin
  Result := Last - First + 1;
end;

function TOutputMatch.ValuesText: string;
var
  mValue: TOutputValue;
begin
  Result := '';
  for mValue in Values do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mValue.Spec + ' = ' + mValue.Value;
  end;
end;

{ Aufbau der Muster }

function HoleOf(AType: Char): TOutputHole;
begin
  case AType of
    'd', 'u':
      Result := TOutputHole.Integer_;
    'e', 'f', 'g', 'n', 'm':
      Result := TOutputHole.Number;
    'x', 'p':
      Result := TOutputHole.Hex;
  else
    Result := TOutputHole.Text;
  end;
end;

procedure AddFixed(var APattern: TOutputPattern; const AText: string);
var
  mPiece: TOutputPiece;
  mLast: Integer;
begin
  if AText = '' then
  begin
    Exit;
  end;
  mLast := High(APattern.Pieces);
  if (mLast >= 0) and not APattern.Pieces[mLast].IsHole then
  begin
    APattern.Pieces[mLast].Fixed := APattern.Pieces[mLast].Fixed + AText;
    Exit;
  end;
  mPiece := Default(TOutputPiece);
  mPiece.Fixed := AText;
  APattern.Pieces := APattern.Pieces + [mPiece];
end;

procedure AddHole(var APattern: TOutputPattern; AHole: TOutputHole; const ASpec: string);
var
  mPiece: TOutputPiece;
  mLast: Integer;
begin
  mLast := High(APattern.Pieces);
  // Zwei Textlücken nacheinander sind eine.
  if (AHole = TOutputHole.Text) and (mLast >= 0) and APattern.Pieces[mLast].IsHole and
    (APattern.Pieces[mLast].Hole = TOutputHole.Text) then
  begin
    Exit;
  end;
  mPiece := Default(TOutputPiece);
  mPiece.IsHole := True;
  mPiece.Hole := AHole;
  mPiece.Spec := ASpec;
  APattern.Pieces := APattern.Pieces + [mPiece];
end;

/// <summary>Literalwert mit Platzhaltern von Format als Lücken.</summary>
procedure AddValue(var APattern: TOutputPattern; const AValue: string);
var
  mSpec: TFormatSpec;
  mPos: Integer;
begin
  mPos := 1;
  for mSpec in TFormatString.Parse(AValue).Specs do
  begin
    if mSpec.Kind <> TFormatSpecKind.Valid then
    begin
      Continue;
    end;
    AddFixed(APattern, Copy(AValue, mPos, mSpec.Offset - mPos).Replace('%%', '%'));
    AddHole(APattern, HoleOf(mSpec.TypeChar), mSpec.Text);
    mPos := mSpec.Offset + Length(mSpec.Text);
  end;
  AddFixed(APattern, Copy(AValue, mPos, MaxInt).Replace('%%', '%'));
  APattern.Text := APattern.Text + AValue;
end;

procedure Finish(var APattern: TOutputPattern);
var
  mPiece: TOutputPiece;
begin
  APattern.FixedLength := 0;
  APattern.Key := '';
  for mPiece in APattern.Pieces do
  begin
    if not mPiece.IsHole then
    begin
      Inc(APattern.FixedLength, Length(mPiece.Fixed.Trim));
      if Length(mPiece.Fixed) > Length(APattern.Key) then
      begin
        APattern.Key := mPiece.Fixed;
      end;
    end;
  end;
end;

class function TOutputPatterns.FromValue(const AValue: string): TOutputPattern;
begin
  Result := Default(TOutputPattern);
  AddValue(Result, AValue);
  Finish(Result);
end;

type
  /// <summary>Liest Stringausdrücke aus den Token einer Datei.</summary>
  TPatternReader = record
    Tokens: TArray<TPascalToken>;
    Index: Integer;
    FileName: string;
    /// <summary>Gehört Collect.</summary>
    Calls: TOutputCalls;
    Found: TList<TOutputPattern>;
    /// <summary>Index des letzten De-Musters in Found; -1 ohne.</summary>
    LastDe: Integer;
    function Token(APosition: Integer): TPascalToken;
    function IsLiteral(APosition: Integer): Boolean;
    function FieldBefore(APosition: Integer; const AName: string): Boolean;
    function ReadLiteral(var APattern: TOutputPattern): Boolean;
    function ReadOperand(var APattern: TOutputPattern): Boolean;
    procedure ReadExpression;
    procedure Run;
  end;

function TPatternReader.Token(APosition: Integer): TPascalToken;
begin
  if (APosition >= 0) and (APosition < Length(Tokens)) then
  begin
    Result := Tokens[APosition];
  end
  else
  begin
    Result := Default(TPascalToken);
    Result.Kind := TPascalTokenKind.Symbol;
  end;
end;

function TPatternReader.IsLiteral(APosition: Integer): Boolean;
begin
  Result := (APosition < Length(Tokens)) and (Tokens[APosition].Kind in [TPascalTokenKind.StringLiteral,
    TPascalTokenKind.CharLiteral]);
end;

function TPatternReader.FieldBefore(APosition: Integer; const AName: string): Boolean;
begin
  Result := Token(APosition - 1).IsSymbol(':') and (Token(APosition - 2).Kind = TPascalTokenKind.Identifier) and
    SameText(Token(APosition - 2).Text, AName);
end;

function TPatternReader.ReadLiteral(var APattern: TOutputPattern): Boolean;
var
  mText, mValue: string;
begin
  mText := '';
  while IsLiteral(Index) do
  begin
    mText := mText + Tokens[Index].Text;
    Inc(Index);
  end;
  Result := (mText <> '') and TFormatString.LiteralValue(mText, mValue);
  if Result then
  begin
    AddValue(APattern, mValue);
  end;
end;

function TPatternReader.ReadOperand(var APattern: TOutputPattern): Boolean;
var
  mDepth: Integer;
begin
  Result := False;
  if Token(Index).Kind <> TPascalTokenKind.Identifier then
  begin
    Exit;
  end;
  // Name, auch mit Punkten, Indizes und Aufrufklammern: eine Lücke.
  Inc(Index);
  while Token(Index).IsSymbol('.') and (Token(Index + 1).Kind = TPascalTokenKind.Identifier) do
  begin
    Inc(Index, 2);
  end;
  while Token(Index).IsSymbol('(') or Token(Index).IsSymbol('[') do
  begin
    mDepth := 0;
    repeat
      if Token(Index).IsSymbol('(') or Token(Index).IsSymbol('[') then
      begin
        Inc(mDepth);
      end
      else if Token(Index).IsSymbol(')') or Token(Index).IsSymbol(']') then
      begin
        Dec(mDepth);
      end;
      Inc(Index);
    until (mDepth = 0) or (Index >= Length(Tokens));
  end;
  AddHole(APattern, TOutputHole.Text, cOperand);
  APattern.Text := APattern.Text + cOperand;
  Result := True;
end;

procedure TPatternReader.ReadExpression;
var
  mPattern, mDe: TOutputPattern;
  mStart: Integer;
  mLiterals: Boolean;
begin
  mStart := Index;
  mPattern := Default(TOutputPattern);
  mPattern.FileName := FileName;
  mPattern.Position := Tokens[Index].StartPos;
  mLiterals := False;
  repeat
    if IsLiteral(Index) then
    begin
      mLiterals := ReadLiteral(mPattern) or mLiterals;
    end
    else if not ReadOperand(mPattern) then
    begin
      Break;
    end;
    if not Token(Index).IsSymbol('+') then
    begin
      Break;
    end;
    Inc(Index);
  until Index >= Length(Tokens);
  Finish(mPattern);
  if not mLiterals or (mPattern.FixedLength < TOutputPatterns.cMinFixed) then
  begin
    Exit;
  end;
  mPattern.Call := Calls.CallOf(mStart);
  if mPattern.Call <> '' then
  begin
    mPattern.Routine := Calls.RoutineAt(mPattern.Position);
  end;
  if FieldBefore(mStart, 'En') and (LastDe >= 0) then
  begin
    mDe := Found[LastDe];
    mDe.Partner := mPattern.Text;
    Found[LastDe] := mDe;
    mPattern.Partner := mDe.Text;
    LastDe := -1;
  end;
  Found.Add(mPattern);
  if FieldBefore(mStart, 'De') then
  begin
    LastDe := Found.Count - 1;
  end;
end;

procedure TPatternReader.Run;
var
  mBefore: Integer;
begin
  Index := 0;
  LastDe := -1;
  while Index < Length(Tokens) do
  begin
    if IsLiteral(Index) then
    begin
      mBefore := Index;
      ReadExpression;
      if Index = mBefore then
      begin
        Inc(Index);
      end;
    end
    else
    begin
      Inc(Index);
    end;
  end;
end;

class function TOutputPatterns.Collect(const AText, AFileName: string): TArray<TOutputPattern>;
begin
  Result := Collect(AText, AFileName, nil);
end;

class function TOutputPatterns.Collect(const AText, AFileName: string; const ASymbols: TArray<TIndexSymbol>):
  TArray<TOutputPattern>;
var
  mReader: TPatternReader;
  mToken: TPascalToken;
  mTokens: TList<TPascalToken>;
begin
  mReader := Default(TPatternReader);
  mTokens := TList<TPascalToken>.Create;
  mReader.Found := TList<TOutputPattern>.Create;
  try
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
      begin
        mTokens.Add(mToken);
      end;
    end;
    mReader.Tokens := mTokens.ToArray;
    mReader.FileName := AFileName;
    mReader.Calls := TOutputCalls.Create(mReader.Tokens, ASymbols);
    mReader.Run;
    Result := mReader.Found.ToArray;
  finally
    mReader.Calls.Free;
    mReader.Found.Free;
    mTokens.Free;
  end;
end;

{ Abgleich }

type
  /// <summary>Rückverfolgender Abgleich der Stücke eines Musters ab einer Stelle der Zeile.</summary>
  TPieceMatcher = record
    Pieces: TArray<TOutputPiece>;
    Line: string;
    Starts: TArray<Integer>;
    Ends: TArray<Integer>;
    function Fits(AHole: TOutputHole; AChar: Char): Boolean;
    /// <summary>Ende (hinter dem letzten Zeichen) bei Erfolg, sonst 0.</summary>
    function From(APiece, APos: Integer): Integer;
  end;

function TPieceMatcher.Fits(AHole: TOutputHole; AChar: Char): Boolean;
begin
  case AHole of
    TOutputHole.Integer_:
      Result := CharInSet(AChar, ['0'..'9', '-']);
    TOutputHole.Number:
      Result := CharInSet(AChar, ['0'..'9', '-', '.', ',']);
    TOutputHole.Hex:
      Result := CharInSet(AChar, ['0'..'9', 'a'..'f', 'A'..'F']);
  else
    Result := True;
  end;
end;

function TPieceMatcher.From(APiece, APos: Integer): Integer;
var
  mPiece: TOutputPiece;
  mEnd, mMax: Integer;
begin
  if APiece > High(Pieces) then
  begin
    Exit(APos);
  end;
  mPiece := Pieces[APiece];
  Starts[APiece] := APos;
  if not mPiece.IsHole then
  begin
    Result := 0;
    if Copy(Line, APos, Length(mPiece.Fixed)) = mPiece.Fixed then
    begin
      Ends[APiece] := APos + Length(mPiece.Fixed);
      Result := From(APiece + 1, Ends[APiece]);
    end;
    Exit;
  end;
  if (mPiece.Hole = TOutputHole.Text) and (APiece = High(Pieces)) then
  begin
    // Lücke am Ende: bis zum Zeilenende.
    Ends[APiece] := Length(Line) + 1;
    Exit(Ends[APiece]);
  end;
  mMax := APos;
  while (mMax <= Length(Line)) and Fits(mPiece.Hole, Line[mMax]) do
  begin
    Inc(mMax);
  end;
  if mPiece.Hole = TOutputHole.Text then
  begin
    // Beliebiger Text: kürzester Treffer zuerst.
    for mEnd := APos to mMax do
    begin
      Ends[APiece] := mEnd;
      Result := From(APiece + 1, mEnd);
      if Result > 0 then
      begin
        Exit;
      end;
    end;
  end
  else
  begin
    // Zahlen: längster Treffer zuerst, mindestens ein Zeichen.
    for mEnd := mMax downto APos + 1 do
    begin
      Ends[APiece] := mEnd;
      Result := From(APiece + 1, mEnd);
      if Result > 0 then
      begin
        Exit;
      end;
    end;
  end;
  Result := 0;
end;

/// <summary>Mögliche Anfänge des Treffers in ALine: bei festem Anfang jedes Vorkommen, bei Textlücke der
/// Zeilenanfang, bei Zahlenlücke jede Stelle.</summary>
function Candidates(const APattern: TOutputPattern; const ALine: string): TArray<Integer>;
var
  mFirst: TOutputPiece;
  mPos: Integer;
begin
  Result := nil;
  mFirst := APattern.Pieces[0];
  if not mFirst.IsHole then
  begin
    mPos := Pos(mFirst.Fixed, ALine);
    while mPos > 0 do
    begin
      Result := Result + [mPos];
      mPos := PosEx(mFirst.Fixed, ALine, mPos + 1);
    end;
  end
  else if mFirst.Hole = TOutputHole.Text then
  begin
    Result := [1];
  end
  else
  begin
    for mPos := 1 to Length(ALine) do
    begin
      Result := Result + [mPos];
    end;
  end;
end;

class function TOutputPatterns.Match(const APattern: TOutputPattern; const ALine: string;
  out AMatch: TOutputMatch): Boolean;
var
  mMatcher: TPieceMatcher;
  mStart, mEnd, mIndex: Integer;
  mValue: TOutputValue;
begin
  AMatch := Default(TOutputMatch);
  Result := False;
  if (Length(APattern.Pieces) = 0) or ((APattern.Key <> '') and (Pos(APattern.Key, ALine) = 0)) then
  begin
    Exit;
  end;
  mMatcher.Pieces := APattern.Pieces;
  mMatcher.Line := ALine;
  SetLength(mMatcher.Starts, Length(APattern.Pieces));
  SetLength(mMatcher.Ends, Length(APattern.Pieces));
  for mStart in Candidates(APattern, ALine) do
  begin
    mEnd := mMatcher.From(0, mStart);
    if mEnd > 0 then
    begin
      AMatch.Pattern := APattern;
      AMatch.First := mStart;
      AMatch.Last := mEnd - 1;
      for mIndex := 0 to High(APattern.Pieces) do
      begin
        if APattern.Pieces[mIndex].IsHole then
        begin
          mValue.Spec := APattern.Pieces[mIndex].Spec;
          mValue.Value := Copy(ALine, mMatcher.Starts[mIndex], mMatcher.Ends[mIndex] - mMatcher.Starts[mIndex]);
          AMatch.Values := AMatch.Values + [mValue];
        end;
      end;
      Exit(True);
    end;
  end;
end;

{ TOutputSources }

constructor TOutputSources.Create;
begin
  inherited Create;
  FFiles := TDictionary<string, TArray<TOutputPattern>>.Create;
end;

destructor TOutputSources.Destroy;
begin
  FFiles.Free;
  inherited;
end;

procedure TOutputSources.AddFile(const AText, AFileName: string);
begin
  AddFile(AText, AFileName, nil);
end;

procedure TOutputSources.AddFile(const AText, AFileName: string; const ASymbols: TArray<TIndexSymbol>);
begin
  FFiles.AddOrSetValue(AFileName, TOutputPatterns.Collect(AText, AFileName, ASymbols));
end;

procedure TOutputSources.RemoveFile(const AFileName: string);
begin
  FFiles.Remove(AFileName);
end;

function TOutputSources.Files: TArray<string>;
begin
  Result := FFiles.Keys.ToArray;
end;

function TOutputSources.Count: Integer;
var
  mPatterns: TArray<TOutputPattern>;
begin
  Result := 0;
  for mPatterns in FFiles.Values do
  begin
    Inc(Result, Length(mPatterns));
  end;
end;

function CompareMatches(const A, B: TOutputMatch): Integer;
begin
  Result := B.Covered - A.Covered;
  if Result = 0 then
  begin
    Result := B.Pattern.FixedLength - A.Pattern.FixedLength;
  end;
  if Result = 0 then
  begin
    Result := CompareText(A.Pattern.FileName, B.Pattern.FileName);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(A.Pattern.FileName, B.Pattern.FileName);
  end;
  if Result = 0 then
  begin
    Result := A.Pattern.Position.Line - B.Pattern.Position.Line;
  end;
  if Result = 0 then
  begin
    Result := A.Pattern.Position.Character - B.Pattern.Position.Character;
  end;
end;

/// <summary>Ohne Lücke und über die ganze Zeile?</summary>
function IsExact(const AMatch: TOutputMatch; const ALine: string): Boolean;
var
  mPiece: TOutputPiece;
begin
  Result := (AMatch.First = 1) and (AMatch.Last = Length(ALine));
  for mPiece in AMatch.Pattern.Pieces do
  begin
    Result := Result and not mPiece.IsHole;
  end;
end;

function CompareSites(const A, B: TOutputMatch): Integer;
begin
  Result := Ord(B.Exact) - Ord(A.Exact);
  if Result = 0 then
  begin
    Result := CompareMatches(A, B);
  end;
end;

function TOutputSources.Matches(const ALine, AFilter: string; ASites: Boolean; const ARoutines: TArray<string>):
  TList<TOutputMatch>;
var
  mFile: TPair<string, TArray<TOutputPattern>>;
  mPattern: TOutputPattern;
  mMatch: TOutputMatch;
begin
  Result := TList<TOutputMatch>.Create;
  for mFile in FFiles do
  begin
    if (AFilter <> '') and not ContainsText(ExtractFileName(mFile.Key.Replace('/', PathDelim)), AFilter) then
    begin
      Continue;
    end;
    for mPattern in mFile.Value do
    begin
      if ASites and ((mPattern.Call = '') or not TOutputCalls.IsOutputRoutine(mPattern.Call, ARoutines)) then
      begin
        Continue;
      end;
      if TOutputPatterns.Match(mPattern, ALine, mMatch) then
      begin
        mMatch.Exact := ASites and IsExact(mMatch, ALine);
        Result.Add(mMatch);
      end;
    end;
  end;
end;

function TOutputSources.Find(const ALine, AFilter: string): TArray<TOutputMatch>;
var
  mFound: TList<TOutputMatch>;
begin
  mFound := Matches(ALine, AFilter, False, nil);
  try
    mFound.Sort(TComparer<TOutputMatch>.Construct(CompareMatches));
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

function TOutputSources.FindSites(const ALine: string; const ARoutines: TArray<string>; const AFilter: string):
  TArray<TOutputMatch>;
var
  mFound: TList<TOutputMatch>;
begin
  mFound := Matches(Trim(ALine), AFilter, True, ARoutines);
  try
    mFound.Sort(TComparer<TOutputMatch>.Construct(CompareSites));
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

{ TOutputSourceService }

constructor TOutputSourceService.Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FSources := TOutputSources.Create;
  FStamps := TDictionary<string, Int64>.Create;
end;

destructor TOutputSourceService.Destroy;
begin
  FStamps.Free;
  FSources.Free;
  inherited Destroy;
end;

procedure TOutputSourceService.Refresh;
var
  mUnit: TUnitIndex;
  mSeen: TDictionary<string, Boolean>;
  mStamp: Int64;
  mFile, mText: string;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mUnit in FIndex.Units do
    begin
      if mUnit.Library_ or (mUnit.FileName = '') or mSeen.ContainsKey(mUnit.FileName) then
      begin
        Continue;
      end;
      mSeen.Add(mUnit.FileName, True);
      if FStamps.TryGetValue(mUnit.FileName, mStamp) and (mStamp = mUnit.Stamp) then
      begin
        Continue;
      end;
      if FReadText(mUnit.FileName, mText) then
      begin
        FSources.AddFile(mText, mUnit.FileName, mUnit.Symbols);
        FStamps.AddOrSetValue(mUnit.FileName, mUnit.Stamp);
      end
      else
      begin
        // Ohne gemerkten Stand liest der nächste Abgleich die Datei wieder, etwa nach einer kurzen Sperre.
        FSources.RemoveFile(mUnit.FileName);
        FStamps.Remove(mUnit.FileName);
      end;
    end;
    for mFile in FSources.Files do
    begin
      if not mSeen.ContainsKey(mFile) then
      begin
        FSources.RemoveFile(mFile);
        FStamps.Remove(mFile);
      end;
    end;
    FUnits := mSeen.Count;
  finally
    mSeen.Free;
  end;
end;

function TOutputSourceService.Find(const ALines: TArray<string>; const AFilter: string; out AUnits,
  APatterns: Integer): TArray<TArray<TOutputMatch>>;
var
  mIndex: Integer;
begin
  System.TMonitor.Enter(Self);
  try
    Refresh;
    AUnits := FUnits;
    APatterns := FSources.Count;
    SetLength(Result, Length(ALines));
    for mIndex := 0 to High(ALines) do
    begin
      Result[mIndex] := FSources.Find(ALines[mIndex], AFilter);
    end;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

function TOutputSourceService.FindSites(const ALines, ARoutines: TArray<string>; const AFilter: string; out AUnits,
  APatterns: Integer): TArray<TArray<TOutputMatch>>;
var
  mIndex: Integer;
begin
  System.TMonitor.Enter(Self);
  try
    Refresh;
    AUnits := FUnits;
    APatterns := FSources.Count;
    SetLength(Result, Length(ALines));
    for mIndex := 0 to High(ALines) do
    begin
      Result[mIndex] := FSources.FindSites(ALines[mIndex], ARoutines, AFilter);
    end;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

end.
