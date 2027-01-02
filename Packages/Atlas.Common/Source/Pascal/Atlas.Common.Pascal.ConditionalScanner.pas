/// <summary>Sammelt die Abfragen und Definitionen bedingter Symbole einer Datei samt Include-Dateien, ohne Bedingungen
/// auszuwerten.</summary>
/// <remarks>
/// Bedingte Symbole einer Datei samt ihrer Include-Dateien (#572): Abfragen ({$IFDEF X}, {$IFNDEF X},
/// Defined(X) in {$IF} und {$ELSEIF}) und Definitionen ({$DEFINE X}, {$UNDEF X}), je mit Datei und Bereich des
/// Namens. Der Scanner liest nur die Direktiven, ohne Bedingungen auszuwerten: Ein {$DEFINE} in einem inaktiven
/// Zweig zählt als Definition, damit ein Symbol nie zu Unrecht als unbekannt gilt. Include-Dateien ({$I Name})
/// findet der Aufrufer über TIncludeResolver; jede Datei wird je Lauf einmal gelesen. Was sich nicht lesen lässt,
/// steht in Missing.
///
/// Die Zerlegung einer einzelnen Direktive (Name der Direktive, Symbole darin, ihre Stellen im Text) steht in
/// Split und dient auch dem Hover über Symbole (#102, Lsp.Internals.ConditionalSymbols).</remarks>
unit Atlas.Common.Pascal.ConditionalScanner;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Was eine Direktive mit einem Symbol tut.</summary>
  TConditionalSiteKind = (Query, Define, Undefine);
  {$SCOPEDENUMS OFF}

  /// <summary>Stelle eines Symbols in einer Direktive.</summary>
  TConditionalSite = record
    /// <summary>Symbol in Großschreibung.</summary>
    Name: string;
    /// <summary>Symbol, wie es in der Direktive steht.</summary>
    Written: string;
    Kind: TConditionalSiteKind;
    /// <summary>Datei der Direktive: die gelesene Datei (wie angegeben) oder eine ihrer Include-Dateien.</summary>
    FileName: string;
    /// <summary>Die Direktive steht in einer Include-Datei.</summary>
    Included: Boolean;
    /// <summary>Bereich des Namens in der Datei der Direktive.</summary>
    Range: TTextRange;
  end;

  TConditionalScan = record
    /// <summary>Alle Stellen in der Reihenfolge der Datei, Include-Dateien an der Stelle ihres {$I}.</summary>
    Sites: TArray<TConditionalSite>;
    /// <summary>Include-Dateien, die sich nicht lesen ließen, wie in der Direktive geschrieben. Was sie
    /// definieren, ist unbekannt.</summary>
    Missing: TArray<string>;
    /// <summary>Namen aller {$DEFINE} (Großschreibung, ohne Doppelte), auch aus inaktiven Zweigen.</summary>
    function Defined: TArray<string>;
  end;

  TConditionalScanner = class
  public const
    /// <summary>Tiefste Schachtelung von Include-Dateien.</summary>
    cMaxDepth = 16;
  public
    /// <summary>Liest die Direktiven von AText (Datei AFileName, '' ohne Namen) und ihrer Include-Dateien; AResolve
    /// nil = Include-Dateien bleiben ungelesen und stehen in Missing.</summary>
    class function Scan(const AText, AFileName: string; const AResolve: TIncludeResolver): TConditionalScan; static;
    /// <summary>Name der Direktive in Großbuchstaben und die Symbole darin: bei IFDEF, IFNDEF, DEFINE und UNDEF das
    /// eine, bei IF und ELSEIF die in Defined(…). AStarts: Stelle des Namens im Text von ADirective (ab 1).</summary>
    class procedure Split(const ADirective: string; out AName: string; out ANames: TArray<string>;
      out AStarts: TArray<Integer>); static;
    /// <summary>Stelle des Zeichens AIndex (ab 1) im Text ADirective, das bei AStart beginnt.</summary>
    class function PositionIn(const ADirective: string; AIndex: Integer; const AStart: TTextPosition): TTextPosition;
      static;
    /// <summary>Inhalt der Direktive ohne "{$" bzw. "(*$" und ohne die schließende Klammer; AOffset ist der Index
    /// des Inhalts in ADirective.</summary>
    class function Body(const ADirective: string; out AOffset: Integer): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.Chars,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Preprocessor;

const
  cOpeners: array[0..3] of string = ('IFDEF', 'IFNDEF', 'DEFINE', 'UNDEF');
  cExpressions: array[0..1] of string = ('IF', 'ELSEIF');
  cDefinedWord = 'DEFINED';

type
  /// <summary>Ein Lauf über eine Datei und ihre Include-Dateien.</summary>
  TScanRun = class
  private
    FResolve: TIncludeResolver;
    FSeen: TDictionary<string, Boolean>;
    FSites: TList<TConditionalSite>;
    FMissing: TList<string>;
    procedure Add(const AName: string; AKind: TConditionalSiteKind; const AFileName: string; ADepth: Integer;
      const ARange: TTextRange);
    procedure FollowInclude(const ADirective, AFileName: string; ADepth: Integer);
    procedure Directive(const AToken: TPascalToken; const AFileName: string; ADepth: Integer);
    procedure ScanText(const AText, AFileName: string; ADepth: Integer);
  public
    constructor Create(const AResolve: TIncludeResolver);
    destructor Destroy; override;
    function Run(const AText, AFileName: string): TConditionalScan;
  end;

const
  /// <summary>Zwischenraum in einer Direktive; sie darf über mehrere Zeilen gehen.</summary>
  cBlanks = [' ', #9, #10, #13];

/// <summary>Name in "Defined(Name)" zum Wort Defined bei AKeyword: Anfang AStart, Ende AEnd (dahinter). AEnd bleibt
/// AKeyword, wenn keine Klammer folgt; False ohne Namen.</summary>
function DefinedArgument(const AText: string; AKeyword: Integer; out AStart, AEnd: Integer): Boolean;
var
  mOpen: Integer;
begin
  AStart := 0;
  AEnd := AKeyword;
  mOpen := TTextChars.RunEnd(AText, AKeyword + Length(cDefinedWord), cBlanks);
  if (mOpen > Length(AText)) or (AText[mOpen] <> '(') or
    ((AKeyword > 1) and TTextChars.IsIdentChar(AText[AKeyword - 1])) then
  begin
    Exit(False);
  end;
  AStart := TTextChars.RunEnd(AText, mOpen + 1, cBlanks);
  AEnd := AStart;
  while (AEnd <= Length(AText)) and TTextChars.IsIdentChar(AText[AEnd]) do
  begin
    Inc(AEnd);
  end;
  Result := AEnd > AStart;
end;

/// <summary>Namen in Defined(…) im Ausdruck AText: Anfang (ab 1) und Name.</summary>
function DefinedNames(const AText: string): TArray<TPair<Integer, string>>;
var
  mUpper: string;
  mIndex, mStart, mEnd: Integer;
begin
  Result := nil;
  mUpper := UpperCase(AText);
  mIndex := Pos(cDefinedWord, mUpper);
  while mIndex > 0 do
  begin
    if DefinedArgument(AText, mIndex, mStart, mEnd) then
    begin
      Result := Result + [TPair<Integer, string>.Create(mStart, Copy(AText, mStart, mEnd - mStart))];
    end;
    mIndex := PosEx(cDefinedWord, mUpper, mEnd + 1);
  end;
end;

{ TConditionalScan }

function TConditionalScan.Defined: TArray<string>;
var
  mSite: TConditionalSite;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSite in Sites do
    begin
      if (mSite.Kind = TConditionalSiteKind.Define) and not mSeen.ContainsKey(mSite.Name) then
      begin
        mSeen.Add(mSite.Name, True);
        Result := Result + [mSite.Name];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TConditionalScanner }

class function TConditionalScanner.Body(const ADirective: string; out AOffset: Integer): string;
begin
  AOffset := 3;
  if StartsStr('(*$', ADirective) then
  begin
    AOffset := 4;
  end;
  Result := Copy(ADirective, AOffset, MaxInt);
  if EndsStr('*)', Result) then
  begin
    SetLength(Result, Length(Result) - 2);
  end
  else if EndsStr('}', Result) then
  begin
    SetLength(Result, Length(Result) - 1);
  end;
end;

class procedure TConditionalScanner.Split(const ADirective: string; out AName: string; out ANames: TArray<string>;
  out AStarts: TArray<Integer>);
var
  mBody: string;
  mOffset, mIndex, mStart: Integer;
  mFound: TPair<Integer, string>;
begin
  ANames := nil;
  AStarts := nil;
  mBody := Body(ADirective, mOffset);
  mIndex := 1;
  while (mIndex <= Length(mBody)) and TTextChars.IsIdentChar(mBody[mIndex]) do
  begin
    Inc(mIndex);
  end;
  AName := UpperCase(Copy(mBody, 1, mIndex - 1));
  if MatchStr(AName, cOpeners) then
  begin
    mIndex := TTextChars.RunEnd(mBody, mIndex, cBlanks);
    mStart := mIndex;
    while (mIndex <= Length(mBody)) and TTextChars.IsIdentChar(mBody[mIndex]) do
    begin
      Inc(mIndex);
    end;
    if mIndex > mStart then
    begin
      ANames := [Copy(mBody, mStart, mIndex - mStart)];
      AStarts := [mStart + mOffset - 1];
    end;
  end
  else if MatchStr(AName, cExpressions) then
  begin
    for mFound in DefinedNames(Copy(mBody, mIndex, MaxInt)) do
    begin
      ANames := ANames + [mFound.Value];
      AStarts := AStarts + [mFound.Key + mIndex - 1 + mOffset - 1];
    end;
  end;
end;

class function TConditionalScanner.PositionIn(const ADirective: string; AIndex: Integer;
  const AStart: TTextPosition): TTextPosition;
var
  mIndex: Integer;
begin
  Result := AStart;
  for mIndex := 1 to AIndex - 1 do
  begin
    if ADirective[mIndex] = #10 then
    begin
      Inc(Result.Line);
      Result.Character := 0;
    end
    else if ADirective[mIndex] <> #13 then
    begin
      Inc(Result.Character);
    end;
  end;
end;

class function TConditionalScanner.Scan(const AText, AFileName: string;
  const AResolve: TIncludeResolver): TConditionalScan;
var
  mRun: TScanRun;
begin
  mRun := TScanRun.Create(AResolve);
  try
    Result := mRun.Run(AText, AFileName);
  finally
    mRun.Free;
  end;
end;

{ TScanRun }

constructor TScanRun.Create(const AResolve: TIncludeResolver);
begin
  inherited Create;
  FResolve := AResolve;
  FSeen := TDictionary<string, Boolean>.Create;
  FSites := TList<TConditionalSite>.Create;
  FMissing := TList<string>.Create;
end;

destructor TScanRun.Destroy;
begin
  FMissing.Free;
  FSites.Free;
  FSeen.Free;
  inherited Destroy;
end;

procedure TScanRun.Add(const AName: string; AKind: TConditionalSiteKind; const AFileName: string; ADepth: Integer;
  const ARange: TTextRange);
var
  mSite: TConditionalSite;
begin
  mSite.Name := UpperCase(AName);
  mSite.Written := AName;
  mSite.Kind := AKind;
  mSite.FileName := AFileName;
  mSite.Included := ADepth > 0;
  mSite.Range := ARange;
  FSites.Add(mSite);
end;

procedure TScanRun.FollowInclude(const ADirective, AFileName: string; ADepth: Integer);
var
  mName, mFound, mText: string;
begin
  if not TPascalPreprocessor.IncludeFileOf(ADirective, mName) then
  begin
    Exit;
  end;
  mName := mName.DeQuotedString('''');
  if mName.StartsWith('%') then
  begin
    Exit;
  end;
  if not Assigned(FResolve) or (ADepth >= TConditionalScanner.cMaxDepth) or
    not FResolve(mName, AFileName, mFound, mText) then
  begin
    FMissing.Add(mName);
    Exit;
  end;
  if not FSeen.ContainsKey(TPathKeys.KeyOf(mFound)) then
  begin
    FSeen.Add(TPathKeys.KeyOf(mFound), True);
    ScanText(mText, mFound, ADepth + 1);
  end;
end;

procedure TScanRun.Directive(const AToken: TPascalToken; const AFileName: string; ADepth: Integer);
const
  cKinds: array[0..3] of TConditionalSiteKind = (TConditionalSiteKind.Query, TConditionalSiteKind.Query,
    TConditionalSiteKind.Define, TConditionalSiteKind.Undefine);
var
  mDirective: string;
  mNames: TArray<string>;
  mStarts: TArray<Integer>;
  mKind: TConditionalSiteKind;
  mIndex: Integer;
  mStart: TTextPosition;
begin
  TConditionalScanner.Split(AToken.Text, mDirective, mNames, mStarts);
  mKind := TConditionalSiteKind.Query;
  if MatchStr(mDirective, cOpeners) then
  begin
    mKind := cKinds[IndexStr(mDirective, cOpeners)];
  end;
  for mIndex := 0 to High(mNames) do
  begin
    mStart := TConditionalScanner.PositionIn(AToken.Text, mStarts[mIndex], AToken.StartPos);
    Add(mNames[mIndex], mKind, AFileName, ADepth, TTextRange.Create(mStart, TTextPosition.Create(mStart.Line,
      mStart.Character + Length(mNames[mIndex]))));
  end;
  if MatchStr(mDirective, ['I', 'INCLUDE']) then
  begin
    FollowInclude(AToken.Text, AFileName, ADepth);
  end;
end;

procedure TScanRun.ScanText(const AText, AFileName: string; ADepth: Integer);
var
  mToken: TPascalToken;
begin
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      Directive(mToken, AFileName, ADepth);
    end;
  end;
end;

function TScanRun.Run(const AText, AFileName: string): TConditionalScan;
begin
  if AFileName <> '' then
  begin
    FSeen.Add(TPathKeys.KeyOf(AFileName), True);
  end;
  ScanText(AText, AFileName, 0);
  Result.Sites := FSites.ToArray;
  Result.Missing := FMissing.ToArray;
end;

end.
