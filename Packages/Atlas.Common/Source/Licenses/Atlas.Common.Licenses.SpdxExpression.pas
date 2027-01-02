/// <summary>Prüft SPDX-Lizenzausdrücke und bringt sie in die kanonische Schreibweise (#3614).</summary>
/// <remarks>
/// SPDX-Lizenzausdrücke (#3614): prüfen und in die kanonische Schreibweise bringen. Grammatik nach SPDX-Anhang D:
///   ausdruck  = und { "OR" und }
///   und       = mit { "AND" mit }
///   mit       = einfach [ "WITH" Ausnahme-Kennung ]
///   einfach   = Kennung [ "+" ] | "LicenseRef-" Name | "(" ausdruck ")"
/// Kennungen und Ausnahmen kommen aus der SPDX-Lizenzliste (Atlas.Common.Licenses.Internals.SpdxIds), ohne Beachtung der Groß-
/// und Kleinschreibung; die kanonische Schreibweise nimmt die der Liste. Operatoren akzeptiert die Prüfung in jeder
/// Schreibweise und schreibt sie groß. Nichts wird geraten: eine unbekannte Kennung ist ein Fehler. Rate wertet einen
/// kanonischen Ausdruck nach einer Stufe je Kennung aus (#3615): OR nimmt die kleinste, AND die größte Stufe.</remarks>
unit Atlas.Common.Licenses.SpdxExpression;

interface

uses
  System.SysUtils;

type
  /// <summary>Stufe zu einer Lizenzkennung (ohne Ausnahme, mit einem etwaigen +); je größer, desto strenger.</summary>
  TSpdxRate = reference to function(const AId: string): Integer;

  /// <summary>Stufe eines Ausdrucks und die Kennung, die sie bestimmt (#3615).</summary>
  TSpdxRating = record
    Level: Integer;
    Id: string;
  end;

  TSpdxExpression = class
  public
    /// <summary>Prüft AText. True: ACanonical ist der Ausdruck mit Kennungen der Liste, Operatoren in Großbuchstaben
    /// und einfachen Leerzeichen. False: AError nennt den Grund (Kennung oder Zeichen, Stelle).</summary>
    class function Parse(const AText: string; out ACanonical, AError: string): Boolean; static;
    /// <summary>Alle Lizenzkennungen im kanonischen Ausdruck ACanonical (ohne +, ohne Ausnahmen, ohne Doppelte,
    /// in der Reihenfolge des ersten Auftretens).</summary>
    class function Identifiers(const ACanonical: string): TArray<string>; static;
    /// <summary>Kennung (kanonisch geschrieben) aus der Lizenzliste; False, wenn AId dort nicht steht.</summary>
    class function KnownLicense(const AId: string; out ACanonical: string): Boolean; static;
    /// <summary>Eine Kennung der Lizenzliste, die AText bis auf Groß-/Kleinschreibung, Leerzeichen und Satzzeichen
    /// gleicht ("apache 2.0" → Apache-2.0, "Apache2" → Apache-2.0); '' ohne Treffer. Nur ein Vorschlag für den
    /// Menschen, eingetragen wird nie etwas Geratenes.</summary>
    class function Suggest(const AText: string): string; static;
    /// <summary>Besteht ACanonical aus einer einzigen Kennung (ohne Operator und Klammern)?</summary>
    class function IsSimple(const ACanonical: string): Boolean; static;
    /// <summary>Stufe des kanonischen Ausdrucks ACanonical, wenn ARate zu jeder Kennung eine nennt (#3615): Bei OR
    /// darf man wählen, es gilt die kleinste Stufe der Alternativen; bei AND gelten alle Teile, es gilt die
    /// größte. WITH zählt wie die Lizenz davor, eine Ausnahme hebt also nichts auf. Bei gleicher Stufe bestimmt
    /// die erste Kennung; ein leerer Ausdruck hat Stufe 0.</summary>
    class function Rate(const ACanonical: string; const ARate: TSpdxRate): TSpdxRating; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Licenses.Internals.SpdxIds;

{$SCOPEDENUMS ON}

type
  TExpressionText = (Empty, UnknownLicense, UnknownException, UnexpectedEnd, UnexpectedToken, MissingBracket,
    WithNeedsException, BadLicenseRef);

const
  cTexts: array[TExpressionText] of TAtlasText = (
    (De: 'Der Ausdruck ist leer'; En: 'The expression is empty'),
    (De: '"%s" steht nicht in der SPDX-Lizenzliste'; En: '"%s" is not in the SPDX license list'),
    (De: '"%s" steht nicht in der SPDX-Liste der Lizenzausnahmen'; En: '"%s" is not in the SPDX list of license exceptions'),
    (De: 'Der Ausdruck endet zu früh (nach "%s")'; En: 'The expression ends too early (after "%s")'),
    (De: 'Unerwartet: "%s"'; En: 'Unexpected: "%s"'),
    (De: 'Eine schließende Klammer fehlt'; En: 'A closing bracket is missing'),
    (De: 'Nach WITH folgt die Kennung einer Lizenzausnahme'; En: 'WITH is followed by the id of a license exception'),
    (De: '"%s" ist keine gültige LicenseRef-Kennung (LicenseRef-Name mit Buchstaben, Ziffern, . und -)';
    En: '"%s" is not a valid LicenseRef id (LicenseRef-name with letters, digits, . and -)'));

  cLicenseRef = 'LicenseRef-';

type
  /// <summary>Ein Lauf über den Text: zerlegt in Wörter und Klammern und baut die kanonische Schreibweise.</summary>
  TExpressionParser = class
  private
    FTokens: TArray<string>;
    FPosition: Integer;
    FCanonical: string;
    FError: string;
    procedure Tokenize(const AText: string);
    function Current: string;
    function Last: string;
    procedure Fail(const AMessage: string);
    procedure Emit(const AText: string);
    function IsOperator(const AToken: string): Boolean;
    function IsBracket(const AToken: string): Boolean;
    procedure ParseSimple;
    procedure ParseWith;
    procedure ParseAnd;
    procedure ParseOr;
    procedure ParseBracket;
  public
    function Run(const AText: string; out ACanonical, AError: string): Boolean;
  end;

type
  /// <summary>Ein Lauf über einen kanonischen Ausdruck, der ihn nach Stufen auswertet (Rate).</summary>
  TExpressionRater = class
  private
    FTokens: TArray<string>;
    FPosition: Integer;
    FRate: TSpdxRate;
    function Current: string;
    function RateSimple: TSpdxRating;
    function RateWith: TSpdxRating;
    function RateAnd: TSpdxRating;
    function RateOr: TSpdxRating;
  public
    function Run(const ACanonical: string; const ARate: TSpdxRate): TSpdxRating;
  end;

function IsRefChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '.', '-']);
end;

/// <summary>Ist AToken die Vorsilbe APrefix mit einem Namen aus gültigen Zeichen?</summary>
function IsPrefixedName(const AToken, APrefix: string): Boolean;
var
  mIndex: Integer;
begin
  Result := StartsText(APrefix, AToken) and (Length(AToken) > Length(APrefix));
  for mIndex := 1 to Length(AToken) do
  begin
    Result := Result and IsRefChar(AToken[mIndex]);
  end;
end;

/// <summary>LicenseRef-Name bzw. DocumentRef-Name:LicenseRef-Name mit gültigen Zeichen?</summary>
function IsLicenseRef(const AToken: string): Boolean;
var
  mColon: Integer;
begin
  mColon := Pos(':', AToken);
  Result := IsPrefixedName(Copy(AToken, mColon + 1, MaxInt), cLicenseRef) and
    ((mColon = 0) or IsPrefixedName(Copy(AToken, 1, mColon - 1), 'DocumentRef-'));
end;

/// <summary>Sucht AId (klein geschrieben) in der sortierten Liste AList; Treffer in ACanonical.</summary>
function FindId(const AList: array of string; const AId: string; out ACanonical: string): Boolean;
var
  mLow, mHigh, mMid, mCompare: Integer;
begin
  Result := False;
  ACanonical := '';
  mLow := 0;
  mHigh := High(AList);
  while mLow <= mHigh do
  begin
    mMid := (mLow + mHigh) div 2;
    mCompare := CompareStr(LowerCase(AList[mMid]), AId);
    if mCompare = 0 then
    begin
      ACanonical := AList[mMid];
      Exit(True);
    end;
    if mCompare < 0 then
    begin
      mLow := mMid + 1;
    end
    else
    begin
      mHigh := mMid - 1;
    end;
  end;
end;

{ TExpressionParser }

procedure TExpressionParser.Tokenize(const AText: string);
var
  mIndex: Integer;
  mWord: string;

  procedure Flush;
  begin
    if mWord <> '' then
    begin
      FTokens := FTokens + [mWord];
      mWord := '';
    end;
  end;

begin
  FTokens := nil;
  mWord := '';
  for mIndex := 1 to Length(AText) do
  begin
    if CharInSet(AText[mIndex], ['(', ')']) then
    begin
      Flush;
      FTokens := FTokens + [AText[mIndex]];
    end
    else if CharInSet(AText[mIndex], [' ', #9, #10, #13]) then
    begin
      Flush;
    end
    else
    begin
      mWord := mWord + AText[mIndex];
    end;
  end;
  Flush;
end;

function TExpressionParser.Current: string;
begin
  Result := '';
  if FPosition < Length(FTokens) then
  begin
    Result := FTokens[FPosition];
  end;
end;

function TExpressionParser.Last: string;
begin
  Result := '';
  if (FPosition > 0) and (FPosition <= Length(FTokens)) then
  begin
    Result := FTokens[FPosition - 1];
  end;
end;

procedure TExpressionParser.Fail(const AMessage: string);
begin
  if FError = '' then
  begin
    FError := AMessage;
  end;
end;

procedure TExpressionParser.Emit(const AText: string);
begin
  if (FCanonical <> '') and (AText <> ')') and (Copy(FCanonical, Length(FCanonical), 1) <> '(') then
  begin
    FCanonical := FCanonical + ' ';
  end;
  FCanonical := FCanonical + AText;
end;

function TExpressionParser.IsOperator(const AToken: string): Boolean;
begin
  Result := SameText(AToken, 'AND') or SameText(AToken, 'OR') or SameText(AToken, 'WITH');
end;

function TExpressionParser.IsBracket(const AToken: string): Boolean;
begin
  Result := (AToken = '(') or (AToken = ')');
end;

/// <summary>Kennung mit optionalem + aus der Lizenzliste; ACanonical in der Schreibweise der Liste.</summary>
function ResolveLicense(const AToken: string; out ACanonical: string): Boolean;
begin
  Result := FindId(cSpdxLicenseIds, LowerCase(AToken), ACanonical);
  if not Result and (Length(AToken) > 1) and (AToken[Length(AToken)] = '+') then
  begin
    Result := FindId(cSpdxLicenseIds, LowerCase(Copy(AToken, 1, Length(AToken) - 1)), ACanonical);
    ACanonical := ACanonical + '+';
  end;
end;

procedure TExpressionParser.ParseSimple;
var
  mToken, mCanonical: string;
begin
  mToken := Current;
  if (mToken = '') or IsOperator(mToken) or IsBracket(mToken) then
  begin
    if mToken = '' then
    begin
      Fail(cTexts[TExpressionText.UnexpectedEnd].Fmt([Last]));
    end
    else
    begin
      Fail(cTexts[TExpressionText.UnexpectedToken].Fmt([mToken]));
    end;
    Exit;
  end;
  Inc(FPosition);
  if StartsText(cLicenseRef, mToken) or StartsText('DocumentRef-', mToken) then
  begin
    if IsLicenseRef(mToken) then
    begin
      Emit(mToken);
    end
    else
    begin
      Fail(cTexts[TExpressionText.BadLicenseRef].Fmt([mToken]));
    end;
  end
  else if ResolveLicense(mToken, mCanonical) then
  begin
    Emit(mCanonical);
  end
  else
  begin
    Fail(cTexts[TExpressionText.UnknownLicense].Fmt([mToken]));
  end;
end;

procedure TExpressionParser.ParseBracket;
begin
  Inc(FPosition);
  Emit('(');
  ParseOr;
  if (FError = '') and (Current <> ')') then
  begin
    Fail(cTexts[TExpressionText.MissingBracket].Text);
  end;
  if FError = '' then
  begin
    Inc(FPosition);
    Emit(')');
  end;
end;

procedure TExpressionParser.ParseWith;
var
  mToken, mCanonical: string;
begin
  if Current = '(' then
  begin
    ParseBracket;
    Exit;
  end;
  ParseSimple;
  if (FError <> '') or not SameText(Current, 'WITH') then
  begin
    Exit;
  end;
  Inc(FPosition);
  Emit('WITH');
  mToken := Current;
  if (mToken = '') or IsOperator(mToken) or IsBracket(mToken) then
  begin
    Fail(cTexts[TExpressionText.WithNeedsException].Text);
    Exit;
  end;
  if not FindId(cSpdxExceptionIds, LowerCase(mToken), mCanonical) then
  begin
    Fail(cTexts[TExpressionText.UnknownException].Fmt([mToken]));
    Exit;
  end;
  Inc(FPosition);
  Emit(mCanonical);
end;

procedure TExpressionParser.ParseAnd;
begin
  ParseWith;
  while (FError = '') and SameText(Current, 'AND') do
  begin
    Inc(FPosition);
    Emit('AND');
    ParseWith;
  end;
end;

procedure TExpressionParser.ParseOr;
begin
  ParseAnd;
  while (FError = '') and SameText(Current, 'OR') do
  begin
    Inc(FPosition);
    Emit('OR');
    ParseAnd;
  end;
end;

function TExpressionParser.Run(const AText: string; out ACanonical, AError: string): Boolean;
begin
  FPosition := 0;
  FCanonical := '';
  FError := '';
  Tokenize(AText);
  if Length(FTokens) = 0 then
  begin
    Fail(cTexts[TExpressionText.Empty].Text);
  end
  else
  begin
    ParseOr;
    if (FError = '') and (FPosition < Length(FTokens)) then
    begin
      Fail(cTexts[TExpressionText.UnexpectedToken].Fmt([Current]));
    end;
  end;
  Result := FError = '';
  ACanonical := '';
  if Result then
  begin
    ACanonical := FCanonical;
  end;
  AError := FError;
end;

{ TExpressionRater }

function TExpressionRater.Current: string;
begin
  Result := '';
  if FPosition < Length(FTokens) then
  begin
    Result := FTokens[FPosition];
  end;
end;

function TExpressionRater.RateSimple: TSpdxRating;
begin
  Result.Id := Current;
  Result.Level := FRate(Result.Id);
  Inc(FPosition);
end;

function TExpressionRater.RateWith: TSpdxRating;
begin
  if Current = '(' then
  begin
    Inc(FPosition);
    Result := RateOr;
    if Current = ')' then
    begin
      Inc(FPosition);
    end;
    Exit;
  end;
  Result := RateSimple;
  if SameText(Current, 'WITH') then
  begin
    Inc(FPosition, 2);
  end;
end;

function TExpressionRater.RateAnd: TSpdxRating;
var
  mNext: TSpdxRating;
begin
  Result := RateWith;
  while SameText(Current, 'AND') do
  begin
    Inc(FPosition);
    mNext := RateWith;
    if mNext.Level > Result.Level then
    begin
      Result := mNext;
    end;
  end;
end;

function TExpressionRater.RateOr: TSpdxRating;
var
  mNext: TSpdxRating;
begin
  Result := RateAnd;
  while SameText(Current, 'OR') do
  begin
    Inc(FPosition);
    mNext := RateAnd;
    if mNext.Level < Result.Level then
    begin
      Result := mNext;
    end;
  end;
end;

function TExpressionRater.Run(const ACanonical: string; const ARate: TSpdxRate): TSpdxRating;
begin
  FRate := ARate;
  FPosition := 0;
  FTokens := ACanonical.Replace('(', ' ( ').Replace(')', ' ) ').Split([' '], TStringSplitOptions.ExcludeEmpty);
  Result := Default(TSpdxRating);
  if Length(FTokens) > 0 then
  begin
    Result := RateOr;
  end;
end;

{ TSpdxExpression }

class function TSpdxExpression.Parse(const AText: string; out ACanonical, AError: string): Boolean;
var
  mParser: TExpressionParser;
begin
  mParser := TExpressionParser.Create;
  try
    Result := mParser.Run(AText, ACanonical, AError);
  finally
    mParser.Free;
  end;
end;

class function TSpdxExpression.KnownLicense(const AId: string; out ACanonical: string): Boolean;
begin
  Result := FindId(cSpdxLicenseIds, LowerCase(Trim(AId)), ACanonical);
end;

/// <summary>Nur Buchstaben und Ziffern, klein: der Vergleichsschlüssel von Suggest.</summary>
function LettersAndDigits(const AText: string): string;
var
  mChar: Char;
begin
  Result := '';
  for mChar in LowerCase(AText) do
  begin
    if CharInSet(mChar, ['a'..'z', '0'..'9']) then
    begin
      Result := Result + mChar;
    end;
  end;
end;

/// <summary>Die Kennung aus AList, deren Schlüssel AKey ist; '' ohne.</summary>
function IdWithKey(const AList: array of string; const AKey: string): string;
var
  mId: string;
begin
  Result := '';
  for mId in AList do
  begin
    if LettersAndDigits(mId) = AKey then
    begin
      Exit(mId);
    end;
  end;
end;

class function TSpdxExpression.Suggest(const AText: string): string;
var
  mKey: string;
begin
  mKey := LettersAndDigits(AText);
  Result := '';
  if mKey = '' then
  begin
    Exit;
  end;
  Result := IdWithKey(cSpdxLicenseIds, mKey);
  // "Apache 2" meint Apache-2.0: Endet der Schlüssel auf eine einzelne Ziffer, kommt ".0" dazu.
  if (Result = '') and CharInSet(mKey[Length(mKey)], ['0'..'9']) then
  begin
    Result := IdWithKey(cSpdxLicenseIds, mKey + '0');
  end;
end;

class function TSpdxExpression.IsSimple(const ACanonical: string): Boolean;
begin
  Result := (ACanonical <> '') and (Pos(' ', ACanonical) = 0) and (Pos('(', ACanonical) = 0);
end;

class function TSpdxExpression.Identifiers(const ACanonical: string): TArray<string>;
var
  mToken, mId, mCanonical: string;
  mAfterWith: Boolean;
  mWords: TArray<string>;
begin
  Result := nil;
  mAfterWith := False;
  mWords := ACanonical.Replace('(', ' ( ').Replace(')', ' ) ').Split([' '], TStringSplitOptions.ExcludeEmpty);
  for mToken in mWords do
  begin
    if mAfterWith then
    begin
      mAfterWith := False;
    end
    else if mToken = 'WITH' then
    begin
      mAfterWith := True;
    end
    else if (mToken <> 'AND') and (mToken <> 'OR') and (mToken <> '(') and (mToken <> ')') then
    begin
      mId := mToken;
      if (Length(mId) > 1) and (mId[Length(mId)] = '+') and not FindId(cSpdxLicenseIds, LowerCase(mId), mCanonical) then
      begin
        mId := Copy(mId, 1, Length(mId) - 1);
      end;
      if not MatchStr(mId, Result) then
      begin
        Result := Result + [mId];
      end;
    end;
  end;
end;

class function TSpdxExpression.Rate(const ACanonical: string; const ARate: TSpdxRate): TSpdxRating;
var
  mRater: TExpressionRater;
begin
  mRater := TExpressionRater.Create;
  try
    Result := mRater.Run(ACanonical, ARate);
  finally
    mRater.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Licenses.SpdxExpression', cTexts);

end.
