/// <summary>Text einer Typdeklaration als Folge von Wörtern und Zeichen, ohne Kommentare, Direktiven und
/// Strings.</summary>
/// <remarks>
/// Text einer Typdeklaration als Folge von Wörtern und Zeichen (#1759, #1767),
/// Kern ohne VCL und OTA: Kommentare, Direktiven und Strings fallen weg, der
/// Text verschachtelter Typen zählt nicht (sie haben ihre eigenen Abschnitte
/// und Blöcke). Grundlage für Sichtbarkeitsabschnitte und Unterblöcke der
/// Brotkrumenleiste.
/// - UnitTokens liefert den Text der Unit-Ebene ohne Typen und Routinen
///   (Deklarationsblöcke der Unit, #1766), RoutineTokens den Text einer Routine
///   ohne ihre lokalen Routinen und Typen (Anweisungen im Rumpf, #1769).
/// </remarks>
unit Atlas.Plugin.Outline.TypeText;

interface

uses
  Atlas.Plugin.Outline.Model;

type
  TAtlasTypeToken = record
    /// <summary>Wort klein bzw. das Zeichen.</summary>
    Text: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Wort (Bezeichner oder Schlüsselwort), sonst Zeichen.</summary>
    Word: Boolean;
    /// <summary>Mit &amp; markierter Bezeichner (&amp;private).</summary>
    Escaped: Boolean;
  end;

  TAtlasTypeTokens = TArray<TAtlasTypeToken>;

  TAtlasTypeText = class
  public
    /// <summary>Wörter und Zeichen der Deklaration des Typs AType ohne verschachtelte Typen.</summary>
    class function Tokens(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
      AType: Integer): TAtlasTypeTokens; static;
    /// <summary>Wörter und Zeichen der ganzen Unit ohne Typen und Routinen (samt Rümpfen).</summary>
    class function UnitTokens(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>): TAtlasTypeTokens;
      static;
    /// <summary>Wörter und Zeichen der Routine ARoutine ohne ihre lokalen Routinen und Typen.</summary>
    class function RoutineTokens(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
      ARoutine: Integer): TAtlasTypeTokens; static;
    /// <summary>Liegt ALine/ACharacter vor AOtherLine/AOtherCharacter?</summary>
    class function Before(ALine, ACharacter, AOtherLine, AOtherCharacter: Integer): Boolean; static;
    /// <summary>Ist AText eines der Wörter AWords?</summary>
    class function IsOneOf(const AText: string; const AWords: array of string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Text.Chars;

type
  /// <summary>Bereich eines verschachtelten Typs, dessen Text nicht zählt.</summary>
  TRange = record
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
  end;

{ TAtlasTypeText }

class function TAtlasTypeText.Before(ALine, ACharacter, AOtherLine, AOtherCharacter: Integer): Boolean;
begin
  Result := (ALine < AOtherLine) or ((ALine = AOtherLine) and (ACharacter < AOtherCharacter));
end;

function RangeOf(const ANode: TAtlasOutlineNode): TRange;
begin
  Result.StartLine := ANode.StartLine;
  Result.StartCharacter := ANode.StartCharacter;
  Result.EndLine := ANode.EndLine;
  Result.EndCharacter := ANode.EndCharacter;
end;

function IsDescendant(const ANodes: TAtlasOutlineNodes; ANode, AAncestor: Integer): Boolean;
var
  mParent: Integer;
begin
  mParent := ANodes[ANode].Parent;
  while mParent >= 0 do
  begin
    if mParent = AAncestor then
    begin
      Exit(True);
    end;
    mParent := ANodes[mParent].Parent;
  end;
  Result := False;
end;

/// <summary>Bereiche der in AOwner verschachtelten Knoten der Arten ACategories.</summary>
function NestedRanges(const ANodes: TAtlasOutlineNodes; AOwner: Integer;
  ACategories: TAtlasOutlineCategories): TArray<TRange>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANodes));
  mCount := 0;
  for mIndex := 0 to High(ANodes) do
  begin
    if (ANodes[mIndex].Category in ACategories) and IsDescendant(ANodes, mIndex, AOwner) then
    begin
      Result[mCount] := RangeOf(ANodes[mIndex]);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function NextIs(const ALine: string; APos: Integer; AChar: Char): Boolean;
begin
  Result := (APos < Length(ALine)) and (ALine[APos + 1] = AChar);
end;

type
  /// <summary>Zerlegt Text in Wörter und Zeichen; Kommentare, Direktiven und Strings fallen weg.</summary>
  TTokenizer = class
  private
    FTokens: TAtlasTypeTokens;
    FCount: Integer;
    /// <summary>Ausgelassene Bereiche nach Anfang sortiert; FNext ist der nächste noch nicht erreichte, FCovered
    /// das späteste Ende der erreichten (Wörter kommen in Textreihenfolge).</summary>
    FSkip: TArray<TRange>;
    FNext: Integer;
    FCovered: TRange;
    FRange: TRange;
    /// <summary>Offener Kommentar: '{', '(' für (* *), #0 = keiner.</summary>
    FComment: Char;
    FInString: Boolean;
    /// <summary>Hochkommas des offenen mehrzeiligen Strings; 0 = keiner.</summary>
    FQuotes: Integer;
    FEscaped: Boolean;
    procedure Add(const AText: string; ALine, ACharacter: Integer; AWord: Boolean);
    /// <summary>Liegt die Stelle in einem ausgelassenen Bereich? Nur mit wachsenden Stellen aufrufen.</summary>
    function Skipped(ALine, ACharacter: Integer): Boolean;
    function InComment(const AText: string; var APos: Integer): Boolean;
    function OpensComment(const AText: string; var APos: Integer): Boolean;
    function ReadWord(const AText: string; ALine: Integer; var APos: Integer): Boolean;
    procedure ScanLine(const AText: string; ALine, AFirst, ALast: Integer);
  public
    constructor Create(const ARange: TRange; const ASkip: TArray<TRange>);
    function Run(const ALines: TArray<string>): TAtlasTypeTokens;
  end;

{ TTokenizer }

constructor TTokenizer.Create(const ARange: TRange; const ASkip: TArray<TRange>);
begin
  inherited Create;
  FRange := ARange;
  FSkip := Copy(ASkip);
  TArray.Sort<TRange>(FSkip, TComparer<TRange>.Construct(
    function(const A, B: TRange): Integer
    begin
      if TAtlasTypeText.Before(A.StartLine, A.StartCharacter, B.StartLine, B.StartCharacter) then
      begin
        Result := -1;
      end
      else if TAtlasTypeText.Before(B.StartLine, B.StartCharacter, A.StartLine, A.StartCharacter) then
      begin
        Result := 1;
      end
      else
      begin
        Result := 0;
      end;
    end));
  FNext := 0;
  FCovered.EndLine := -1;
  FCovered.EndCharacter := -1;
end;

function TTokenizer.Skipped(ALine, ACharacter: Integer): Boolean;
begin
  // Statt jede Stelle gegen alle Bereiche zu prüfen (bei der ganzen Unit: alle Wörter mal alle Routinen): die
  // Bereiche, deren Anfang erreicht ist, einmal übernehmen und nur ihr spätestes Ende merken.
  while (FNext <= High(FSkip)) and
    not TAtlasTypeText.Before(ALine, ACharacter, FSkip[FNext].StartLine, FSkip[FNext].StartCharacter) do
  begin
    if TAtlasTypeText.Before(FCovered.EndLine, FCovered.EndCharacter, FSkip[FNext].EndLine,
      FSkip[FNext].EndCharacter) then
    begin
      FCovered.EndLine := FSkip[FNext].EndLine;
      FCovered.EndCharacter := FSkip[FNext].EndCharacter;
    end;
    Inc(FNext);
  end;
  Result := TAtlasTypeText.Before(ALine, ACharacter, FCovered.EndLine, FCovered.EndCharacter);
end;

procedure TTokenizer.Add(const AText: string; ALine, ACharacter: Integer; AWord: Boolean);
const
  // Erste Puffergröße; danach verdoppelt.
  cFirstCapacity = 64;
var
  mToken: TAtlasTypeToken;
begin
  if Skipped(ALine, ACharacter) then
  begin
    FEscaped := False;
    Exit;
  end;
  mToken.Text := LowerCase(AText);
  mToken.Line := ALine;
  mToken.Character := ACharacter;
  mToken.Word := AWord;
  mToken.Escaped := FEscaped and AWord;
  FEscaped := False;
  // Wachsen in Schritten: Anhängen kopierte bei jedem Wort alle vorigen.
  if FCount = Length(FTokens) then
  begin
    SetLength(FTokens, FCount * 2 + cFirstCapacity);
  end;
  FTokens[FCount] := mToken;
  Inc(FCount);
end;

/// <summary>Im Kommentar oder String: True, solange er an APos (1-basiert) noch offen ist.</summary>
function TTokenizer.InComment(const AText: string; var APos: Integer): Boolean;
begin
  Result := True;
  if FInString then
  begin
    FInString := AText[APos] <> '''';
  end
  else if (FComment = '{') and (AText[APos] = '}') then
  begin
    FComment := #0;
  end
  else if (FComment = '(') and (AText[APos] = '*') and NextIs(AText, APos, ')') then
  begin
    FComment := #0;
    Inc(APos);
  end
  else
  begin
    Result := FComment <> #0;
  end;
end;

/// <summary>Öffnet an APos ein Kommentar oder String? Bei // wird APos hinter das Zeilenende gesetzt.</summary>
function TTokenizer.OpensComment(const AText: string; var APos: Integer): Boolean;
begin
  Result := True;
  case AText[APos] of
    '''':
      begin
        FQuotes := TTextChars.MultiLineQuotes(AText, APos);
        FInString := FQuotes = 0;
        if FQuotes > 0 then
        begin
          APos := Length(AText);
        end;
      end;
    '{':
      FComment := '{';
    '/':
      if NextIs(AText, APos, '/') then
      begin
        APos := Length(AText);
      end
      else
      begin
        Result := False;
      end;
    '(':
      if NextIs(AText, APos, '*') then
      begin
        FComment := '(';
        Inc(APos);
      end
      else
      begin
        Result := False;
      end;
  else
    Result := False;
  end;
end;

function TTokenizer.ReadWord(const AText: string; ALine: Integer; var APos: Integer): Boolean;
var
  mStart: Integer;
begin
  Result := TTextChars.IsIdentStart(AText[APos]);
  if not Result then
  begin
    Exit;
  end;
  mStart := APos;
  while (APos < Length(AText)) and TTextChars.IsIdentChar(AText[APos + 1]) do
  begin
    Inc(APos);
  end;
  Add(Copy(AText, mStart, APos - mStart + 1), ALine, mStart - 1, True);
end;

/// <summary>Zeile ALine von Zeichen AFirst bis vor ALast (0-basiert).</summary>
procedure TTokenizer.ScanLine(const AText: string; ALine, AFirst, ALast: Integer);
var
  mPos: Integer;
begin
  // Ein String endet spätestens am Zeilenende.
  FInString := False;
  mPos := AFirst + 1;
  if FQuotes > 0 then
  begin
    mPos := TTextChars.MultiLineEnd(AText, 1, FQuotes);
    if mPos = 0 then
    begin
      Exit;
    end;
    FQuotes := 0;
  end;
  while mPos <= ALast do
  begin
    if InComment(AText, mPos) or OpensComment(AText, mPos) or ReadWord(AText, ALine, mPos) then
    begin
      Inc(mPos);
      Continue;
    end;
    if AText[mPos] = '&' then
    begin
      FEscaped := True;
    end
    else if AText[mPos] > ' ' then
    begin
      Add(AText[mPos], ALine, mPos - 1, False);
    end;
    Inc(mPos);
  end;
end;

function TTokenizer.Run(const ALines: TArray<string>): TAtlasTypeTokens;
var
  mLine, mFirst, mLast: Integer;
begin
  FTokens := nil;
  FCount := 0;
  FComment := #0;
  FQuotes := 0;
  for mLine := FRange.StartLine to FRange.EndLine do
  begin
    if (mLine < 0) or (mLine > High(ALines)) then
    begin
      Continue;
    end;
    mFirst := 0;
    if mLine = FRange.StartLine then
    begin
      mFirst := FRange.StartCharacter;
    end;
    mLast := Length(ALines[mLine]);
    if (mLine = FRange.EndLine) and (FRange.EndCharacter < mLast) then
    begin
      mLast := FRange.EndCharacter;
    end;
    ScanLine(ALines[mLine], mLine, mFirst, mLast);
  end;
  SetLength(FTokens, FCount);
  Result := FTokens;
end;

class function TAtlasTypeText.Tokens(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
  AType: Integer): TAtlasTypeTokens;
var
  mTokenizer: TTokenizer;
begin
  mTokenizer := TTokenizer.Create(RangeOf(ANodes[AType]), NestedRanges(ANodes, AType,
    [TAtlasOutlineCategory.TypeDecl]));
  try
    Result := mTokenizer.Run(ALines);
  finally
    mTokenizer.Free;
  end;
end;

class function TAtlasTypeText.UnitTokens(const ANodes: TAtlasOutlineNodes;
  const ALines: TArray<string>): TAtlasTypeTokens;
var
  mTokenizer: TTokenizer;
  mWhole: TRange;
  mSkip: TArray<TRange>;
  mIndex, mCount: Integer;
begin
  mSkip := nil;
  SetLength(mSkip, Length(ANodes));
  mCount := 0;
  for mIndex := 0 to High(ANodes) do
  begin
    if ANodes[mIndex].Category in [TAtlasOutlineCategory.TypeDecl, TAtlasOutlineCategory.Method,
      TAtlasOutlineCategory.Routine] then
    begin
      mSkip[mCount] := RangeOf(ANodes[mIndex]);
      Inc(mCount);
    end;
  end;
  SetLength(mSkip, mCount);
  mWhole.StartLine := 0;
  mWhole.StartCharacter := 0;
  mWhole.EndLine := High(ALines);
  mWhole.EndCharacter := MaxInt;
  mTokenizer := TTokenizer.Create(mWhole, mSkip);
  try
    Result := mTokenizer.Run(ALines);
  finally
    mTokenizer.Free;
  end;
end;

class function TAtlasTypeText.RoutineTokens(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
  ARoutine: Integer): TAtlasTypeTokens;
var
  mTokenizer: TTokenizer;
begin
  mTokenizer := TTokenizer.Create(RangeOf(ANodes[ARoutine]), NestedRanges(ANodes, ARoutine,
    [TAtlasOutlineCategory.TypeDecl, TAtlasOutlineCategory.Method, TAtlasOutlineCategory.Routine]));
  try
    Result := mTokenizer.Run(ALines);
  finally
    mTokenizer.Free;
  end;
end;

class function TAtlasTypeText.IsOneOf(const AText: string; const AWords: array of string): Boolean;
begin
  Result := MatchStr(AText, AWords);
end;

end.
