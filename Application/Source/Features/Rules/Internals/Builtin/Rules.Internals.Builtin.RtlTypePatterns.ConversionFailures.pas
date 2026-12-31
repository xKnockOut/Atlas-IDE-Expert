/// <summary>Regel conversion-always-fails: Umwandlung mit festem Argument scheitert immer.</summary>
/// <remarks>
/// Regel conversion-always-fails (#3400): Umwandlungen, deren feste Argumente sicher EConvertError auslösen.
///   StrToInt, StrToInt64, StrToUInt, StrToUInt64 mit Text, der keine Zahl ist oder den Bereich sprengt
///   EncodeDate, EncodeTime, EncodeDateTime mit Werten außerhalb des Kalenders (Schaltjahre beachtet, auch wenn nur
///   ein Teil der Argumente feststeht: Monat 13, Tag 31 im April, 30. Februar)
///   StrToBool mit Text außer True, False und Zahlen, StringToGUID mit ungültigem Format
/// Die Argumente sind Literale, Konstanten der Unit und + (TConstantStrings, TConstantValues). Still bleibt die Regel
/// im try-Teil eines try/except, in einer anonymen Methode, die an WillRaise und Verwandten geht, in einem Test mit
/// [WillRaise] und bei einer eigenen Routine gleichen Namens. Die landesabhängigen Texte (StrToFloat('1.5')) meldet
/// format-without-settings.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.ConversionFailures;

interface

uses
  Rules.Contract;

const
  cConversionAlwaysFailsRuleId = 'conversion-always-fails';

type
{$SCOPEDENUMS ON}
  /// <summary>Wertebereich einer Ganzzahlumwandlung.</summary>
  TNumberKind = (Signed32, Signed64, Unsigned32, Unsigned64);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Argument, dessen Wert (Known) im Quelltext feststeht.</summary>
  TKnownValue = record
    Known: Boolean;
    Value: Int64;
  end;

  TConversionAlwaysFailsRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Warum eine Umwandlung mit festen Argumenten immer scheitert; '' bei einem gültigen oder nicht sicher
  /// beurteilbaren Wert.</summary>
  TConversionFailures = class
  public
    /// <summary>Grund, aus dem der Text AText keine ganze Zahl der Art AKind ist; '' wenn er passt.</summary>
    class function IntegerProblem(const AText: string; AKind: TNumberKind): string; static;
    /// <summary>Grund, aus dem das Datum aus AYear, AMonth und ADay ungültig ist; '' wenn es passt oder unbekannt
    /// ist.</summary>
    class function DateProblem(const AYear, AMonth, ADay: TKnownValue): string; static;
    /// <summary>Grund, aus dem die Uhrzeit aus AHour, AMinute, ASecond und AMilliSecond ungültig ist; '' wenn sie
    /// passt.</summary>
    class function TimeProblem(const AHour, AMinute, ASecond, AMilliSecond: TKnownValue): string; static;
    /// <summary>Grund, aus dem der Text AText kein Wahrheitswert ist; '' wenn er passen kann.</summary>
    class function BooleanProblem(const AText: string): string; static;
    /// <summary>Grund, aus dem der Text AText keine GUID ist; '' wenn er passt.</summary>
    class function GuidProblem(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Extractor.Tokens,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.Attributes,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.MemberSources,
  Rules.Internals.Builtin.ConstantStrings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConversionFailuresText = (Title, Message, Empty, NotNumber, OutOfRange, YearRange, MonthRange, DayRange,
    MonthDays, MonthDaysMax, HourRange, MinuteRange, SecondRange, MilliSecondRange, NotBoolean, NotGuid,
    January, February, March, April, May, June, July, August, September, October, November, December);

const
  cTexts: array[TConversionFailuresText] of TAtlasText = (
    (De: 'Umwandlung mit festem Argument scheitert immer'; En: 'Conversion with a fixed argument always fails'),
    (De: '%s löst immer EConvertError aus: %s.'; En: '%s always raises EConvertError: %s.'),
    (De: 'der Text ist leer'; En: 'the text is empty'),
    (De: '''%s'' ist keine Zahl'; En: '''%s'' is not a number'),
    (De: '''%s'' liegt außerhalb von %s (%s)'; En: '''%s'' is outside %s (%s)'),
    (De: 'das Jahr %d liegt außerhalb von 1..9999'; En: 'the year %d is outside 1..9999'),
    (De: 'den Monat %d gibt es nicht'; En: 'there is no month %d'),
    (De: 'den Tag %d gibt es nicht'; En: 'there is no day %d'),
    (De: '%s hat %d Tage'; En: '%s has %d days'),
    (De: '%s hat höchstens %d Tage'; En: '%s has at most %d days'),
    (De: 'die Stunde %d liegt außerhalb von 0..23'; En: 'the hour %d is outside 0..23'),
    (De: 'die Minute %d liegt außerhalb von 0..59'; En: 'the minute %d is outside 0..59'),
    (De: 'die Sekunde %d liegt außerhalb von 0..59'; En: 'the second %d is outside 0..59'),
    (De: 'die Millisekunde %d liegt außerhalb von 0..999'; En: 'the millisecond %d is outside 0..999'),
    (De: '''%s'' ist weder True noch False noch eine Zahl'; En: '''%s'' is neither True, False nor a number'),
    (De: '''%s'' ist keine GUID; erwartet wird {XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}';
     En: '''%s'' is not a GUID; expected {XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}'),
    (De: 'Januar'; En: 'January'), (De: 'Februar'; En: 'February'), (De: 'März'; En: 'March'),
    (De: 'April'; En: 'April'), (De: 'Mai'; En: 'May'), (De: 'Juni'; En: 'June'), (De: 'Juli'; En: 'July'),
    (De: 'August'; En: 'August'), (De: 'September'; En: 'September'), (De: 'Oktober'; En: 'October'),
    (De: 'November'; En: 'November'), (De: 'Dezember'; En: 'December'));

{$SCOPEDENUMS OFF}

const
  cDaysInMonth: array[1..12] of Integer = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
  cShownText = 40;
  cShownCall = 60;
  // Aufrufe, in deren Argumenten eine Ausnahme erwartet wird.
  cExpectingCalls: array[0..6] of string = ('WillRaise', 'WillRaiseAny', 'WillRaiseDescendant', 'Throws',
    'CheckException', 'ExpectException', 'StartExpectingException');
  cRaiseAttributes: array[0..1] of string = ('WillRaise', 'ExpectedException');
  cRtlUnits: array[0..3] of string = ('SysUtils', 'System.SysUtils', 'DateUtils', 'System.DateUtils');
  cConversions: array[0..8] of string = ('StrToInt', 'StrToInt64', 'StrToUInt', 'StrToUInt64', 'EncodeDate',
    'EncodeTime', 'EncodeDateTime', 'StrToBool', 'StringToGUID');
  // Grenzen als Dezimaltext: größte Beträge der Bereiche.
  cMaxSigned32 = '2147483647';
  cMaxNegativeSigned32 = '2147483648';
  cMaxSigned64 = '9223372036854775807';
  cMaxNegativeSigned64 = '9223372036854775808';
  cMaxUnsigned32 = '4294967295';
  cMaxUnsigned64 = '18446744073709551615';

/// <summary>Text für die Meldung, auf höchstens AMax Zeichen gekürzt.</summary>
function Shown(const AText: string; AMax: Integer = cShownText): string;
begin
  Result := TIndexTokenReader.Shortened(AText, AMax);
end;

/// <summary>Besteht AText nur aus Ziffern (und ist nicht leer)?</summary>
function IsDigits(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9']);
  end;
end;

/// <summary>Besteht AText nur aus Hexadezimalziffern (und ist nicht leer)?</summary>
function IsHexDigits(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9', 'a'..'f', 'A'..'F']);
  end;
end;

/// <summary>Ohne führende Nullen (mindestens eine Stelle bleibt).</summary>
function WithoutLeadingZeros(const AText: string): string;
begin
  Result := AText;
  while (Length(Result) > 1) and (Result[1] = '0') do
  begin
    Delete(Result, 1, 1);
  end;
end;

/// <summary>Ist die Dezimalzahl ADigits (ohne Vorzeichen, ohne führende Nullen) größer als AMax?</summary>
function ExceedsDecimal(const ADigits, AMax: string): Boolean;
begin
  Result := (Length(ADigits) > Length(AMax)) or ((Length(ADigits) = Length(AMax)) and (ADigits > AMax));
end;

/// <summary>Name und Bereich des Typs: Integer (-2147483648..2147483647), Int64, Cardinal, UInt64.</summary>
procedure RangeOf(AKind: TNumberKind; out AName, ARange: string);
begin
  case AKind of
    TNumberKind.Signed32:
      begin
        AName := 'Integer';
        ARange := '-' + cMaxNegativeSigned32 + '..' + cMaxSigned32;
      end;
    TNumberKind.Signed64:
      begin
        AName := 'Int64';
        ARange := '-' + cMaxNegativeSigned64 + '..' + cMaxSigned64;
      end;
    TNumberKind.Unsigned32:
      begin
        AName := 'Cardinal';
        ARange := '0..' + cMaxUnsigned32;
      end;
  else
    AName := 'UInt64';
    ARange := '0..' + cMaxUnsigned64;
  end;
end;

/// <summary>Größter Betrag (Dezimaltext) des Typs; bei einem vorzeichenbehafteten Typ je nach Vorzeichen.</summary>
function LimitOf(AKind: TNumberKind; ANegative: Boolean): string;
begin
  case AKind of
    TNumberKind.Signed32:
      Result := IfThen(ANegative, cMaxNegativeSigned32, cMaxSigned32);
    TNumberKind.Signed64:
      Result := IfThen(ANegative, cMaxNegativeSigned64, cMaxSigned64);
    TNumberKind.Unsigned32:
      Result := cMaxUnsigned32;
  else
    Result := cMaxUnsigned64;
  end;
end;

/// <summary>Gehört der Typ zu den vorzeichenlosen?</summary>
function IsUnsigned(AKind: TNumberKind): Boolean;
begin
  Result := AKind in [TNumberKind.Unsigned32, TNumberKind.Unsigned64];
end;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie ein Text für eine Ganzzahl aussieht: leer, dezimal, hexadezimal ($FF, 0xFF) oder nicht sicher
  /// beurteilbar.</summary>
  TNumberShape = (Empty, Decimal, Hexadecimal, Unsure);
{$SCOPEDENUMS OFF}

/// <summary>Zerlegt AText wie Val: führende Leerzeichen, Vorzeichen, dann die Ziffern ABody.</summary>
function SplitNumber(const AText: string; out ANegative: Boolean; out ABody: string): TNumberShape;
var
  mStart: Integer;
begin
  mStart := 1;
  while (mStart <= Length(AText)) and (AText[mStart] = ' ') do
  begin
    Inc(mStart);
  end;
  ABody := Copy(AText, mStart, MaxInt);
  ANegative := (ABody <> '') and (ABody[1] = '-');
  if (ABody <> '') and CharInSet(ABody[1], ['+', '-']) then
  begin
    Delete(ABody, 1, 1);
  end;
  Result := TNumberShape.Decimal;
  if ABody = '' then
  begin
    Result := TNumberShape.Empty;
  end
  else if ABody[1] <= ' ' then
  begin
    Result := TNumberShape.Unsure;
  end
  else if ABody[1] = '$' then
  begin
    Result := TNumberShape.Hexadecimal;
    Delete(ABody, 1, 1);
  end
  else if StartsText('0x', ABody) then
  begin
    Result := TNumberShape.Hexadecimal;
    Delete(ABody, 1, 2);
  end
  else if CharInSet(ABody[1], ['x', 'X']) then
  begin
    Result := TNumberShape.Unsure;
  end;
end;

/// <summary>Das Problem einer hexadezimalen Zahl: ungültige Ziffer oder mehr Stellen als der Typ fasst.</summary>
function HexProblem(const ADigits: string; AKind: TNumberKind; const AText: string): string;
var
  mMax: Integer;
  mName, mRange: string;
begin
  Result := '';
  mMax := 8;
  if AKind in [TNumberKind.Signed64, TNumberKind.Unsigned64] then
  begin
    mMax := 16;
  end;
  if not IsHexDigits(ADigits) then
  begin
    Result := cTexts[TConversionFailuresText.NotNumber].Fmt([Shown(AText)]);
  end
  else if Length(WithoutLeadingZeros(ADigits)) > mMax then
  begin
    RangeOf(AKind, mName, mRange);
    Result := cTexts[TConversionFailuresText.OutOfRange].Fmt([Shown(AText), mName,
      '$' + StringOfChar('F', mMax)]);
  end;
end;

/// <summary>Das Problem einer Dezimalzahl: keine Ziffern oder außerhalb des Bereichs.</summary>
function DecimalProblem(const ABody: string; ANegative: Boolean; AKind: TNumberKind; const AText: string): string;
var
  mDigits, mName, mRange: string;
begin
  Result := '';
  if not IsDigits(ABody) then
  begin
    Exit(cTexts[TConversionFailuresText.NotNumber].Fmt([Shown(AText)]));
  end;
  mDigits := WithoutLeadingZeros(ABody);
  if (ANegative and IsUnsigned(AKind) and (mDigits <> '0')) or ExceedsDecimal(mDigits, LimitOf(AKind, ANegative)) then
  begin
    RangeOf(AKind, mName, mRange);
    Result := cTexts[TConversionFailuresText.OutOfRange].Fmt([Shown(AText), mName, mRange]);
  end;
end;

{ TConversionFailures }

class function TConversionFailures.IntegerProblem(const AText: string; AKind: TNumberKind): string;
var
  mBody: string;
  mNegative: Boolean;
begin
  case SplitNumber(AText, mNegative, mBody) of
    TNumberShape.Empty:
      Result := cTexts[TConversionFailuresText.Empty].Text;
    TNumberShape.Hexadecimal:
      Result := HexProblem(mBody, AKind, AText);
    TNumberShape.Decimal:
      Result := DecimalProblem(mBody, mNegative, AKind, AText);
  else
    Result := '';
  end;
end;

/// <summary>Name des Monats AMonth (1..12) in der aktuellen Sprache.</summary>
function MonthName(AMonth: Integer): string;
begin
  Result := cTexts[TConversionFailuresText(Ord(TConversionFailuresText.January) + AMonth - 1)].Text;
end;

function IsLeapYear(AYear: Int64): Boolean;
begin
  Result := ((AYear mod 4 = 0) and (AYear mod 100 <> 0)) or (AYear mod 400 = 0);
end;

/// <summary>Das Problem eines Tages im Monat, wenn Monat und Tag feststehen: der Tag fehlt in diesem Monat.</summary>
function MonthLengthProblem(const AYear, AMonth, ADay: TKnownValue): string;
var
  mDays: Integer;
  mUnsure: Boolean;
  mShown: string;
begin
  Result := '';
  mDays := cDaysInMonth[AMonth.Value];
  mUnsure := (AMonth.Value = 2) and not AYear.Known;
  if (AMonth.Value = 2) and AYear.Known and IsLeapYear(AYear.Value) then
  begin
    mDays := 29;
  end;
  if mUnsure then
  begin
    mDays := 29;
  end;
  if ADay.Value <= mDays then
  begin
    Exit;
  end;
  mShown := MonthName(AMonth.Value);
  if AYear.Known and (AMonth.Value = 2) then
  begin
    mShown := mShown + ' ' + IntToStr(AYear.Value);
  end;
  if mUnsure then
  begin
    Result := cTexts[TConversionFailuresText.MonthDaysMax].Fmt([mShown, mDays]);
  end
  else
  begin
    Result := cTexts[TConversionFailuresText.MonthDays].Fmt([mShown, mDays]);
  end;
end;

class function TConversionFailures.DateProblem(const AYear, AMonth, ADay: TKnownValue): string;
begin
  Result := '';
  if AYear.Known and ((AYear.Value < 1) or (AYear.Value > 9999)) then
  begin
    Result := cTexts[TConversionFailuresText.YearRange].Fmt([AYear.Value]);
  end
  else if AMonth.Known and ((AMonth.Value < 1) or (AMonth.Value > 12)) then
  begin
    Result := cTexts[TConversionFailuresText.MonthRange].Fmt([AMonth.Value]);
  end
  else if ADay.Known and ((ADay.Value < 1) or (ADay.Value > 31)) then
  begin
    Result := cTexts[TConversionFailuresText.DayRange].Fmt([ADay.Value]);
  end
  else if AMonth.Known and ADay.Known then
  begin
    Result := MonthLengthProblem(AYear, AMonth, ADay);
  end;
end;

class function TConversionFailures.TimeProblem(const AHour, AMinute, ASecond, AMilliSecond: TKnownValue): string;
begin
  Result := '';
  if AHour.Known and ((AHour.Value < 0) or (AHour.Value > 23)) then
  begin
    Result := cTexts[TConversionFailuresText.HourRange].Fmt([AHour.Value]);
  end
  else if AMinute.Known and ((AMinute.Value < 0) or (AMinute.Value > 59)) then
  begin
    Result := cTexts[TConversionFailuresText.MinuteRange].Fmt([AMinute.Value]);
  end
  else if ASecond.Known and ((ASecond.Value < 0) or (ASecond.Value > 59)) then
  begin
    Result := cTexts[TConversionFailuresText.SecondRange].Fmt([ASecond.Value]);
  end
  else if AMilliSecond.Known and ((AMilliSecond.Value < 0) or (AMilliSecond.Value > 999)) then
  begin
    Result := cTexts[TConversionFailuresText.MilliSecondRange].Fmt([AMilliSecond.Value]);
  end;
end;

class function TConversionFailures.BooleanProblem(const AText: string): string;
var
  mChar: Char;
begin
  Result := '';
  // Eine Ziffer kann zu einer Zahl gehören; True, False und die Fließkommawörter NaN und Inf sind gültig.
  for mChar in AText do
  begin
    if CharInSet(mChar, ['0'..'9']) then
    begin
      Exit;
    end;
  end;
  if not MatchText(AText, ['True', 'False', 'NaN', 'Inf', 'Infinity', '+Inf', '-Inf', '+Infinity', '-Infinity',
    '+NaN', '-NaN']) then
  begin
    Result := cTexts[TConversionFailuresText.NotBoolean].Fmt([Shown(AText)]);
  end;
end;

class function TConversionFailures.GuidProblem(const AText: string): string;
var
  mIndex: Integer;
  mValid: Boolean;
begin
  mValid := (Length(AText) = 38) and (AText[1] = '{') and (AText[38] = '}');
  for mIndex := 2 to 37 do
  begin
    if not mValid then
    begin
      Break;
    end;
    if mIndex in [10, 15, 20, 25] then
    begin
      mValid := AText[mIndex] = '-';
    end
    else
    begin
      mValid := CharInSet(AText[mIndex], ['0'..'9', 'a'..'f', 'A'..'F']);
    end;
  end;
  Result := '';
  if not mValid then
  begin
    Result := cTexts[TConversionFailuresText.NotGuid].Fmt([Shown(AText)]);
  end;
end;

type
  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TConversionRun = class(TTypedScopeRun)
  private
    FStrings: TConstantStrings;
    FBoolStrings: Boolean;
    function IsLibraryCall(ACall: TSyntaxNode): Boolean;
    function ValueOf(ANode: TSyntaxNode): TKnownValue;
    function TextProblem(ACall: TSyntaxNode; const AName: string): string;
    function DateTimeProblem(ACall: TSyntaxNode; const AName: string): string;
    function ProblemOf(ACall: TSyntaxNode; const AName: string): string;
    function RaisesIntentionally(AAttribute: TSyntaxNode; ARoutine: TSyntaxNode): Boolean;
    function HasRaiseAttribute(ARoutine: TSyntaxNode): Boolean;
    function IsExpected(ACall: TSyntaxNode): Boolean;
    procedure CheckCall(ACall: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TConversionRun }

constructor TConversionRun.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FStrings := TConstantStrings.Create(FScope, AContext.Tree);
  // Ändert die Unit die Wörter für True und False (TrueBoolStrs), sind andere Texte gültig.
  FBoolStrings := ContainsText(AContext.Text, 'BoolStrs');
end;

destructor TConversionRun.Destroy;
begin
  FStrings.Free;
  inherited Destroy;
end;

/// <summary>Ist ACall der Aufruf der RTL-Routine, nicht einer eigenen gleichen Namens? Ohne Auflösung zählt ein
/// einfacher Name oder einer, den SysUtils oder DateUtils qualifiziert.</summary>
function TConversionRun.IsLibraryCall(ACall: TSyntaxNode): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mSource: TMemberSource;
begin
  mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACall[0]);
  if Length(mCandidates) = 0 then
  begin
    Exit((ACall[0].Kind = TSyntaxKind.Identifier) or ((ACall[0].Kind = TSyntaxKind.MemberAccess) and
      (ACall[0].ChildCount = 1) and MatchText(TSyntaxNodes.DottedName(ACall[0][0]), cRtlUnits)));
  end;
  mSource.TypeName := '';
  mSource.Member := ACall.Name;
  Result := TMemberSources.MatchesAny([mSource], mCandidates[0], FContext.Index);
end;

function TConversionRun.ValueOf(ANode: TSyntaxNode): TKnownValue;
begin
  Result.Value := 0;
  Result.Known := FScope.Values.EvaluateNode(ANode, Result.Value);
end;

/// <summary>Problem der Textumwandlung ACall (StrToInt …): der Text steht fest und scheitert.</summary>
function TConversionRun.TextProblem(ACall: TSyntaxNode; const AName: string): string;
var
  mText: string;
begin
  Result := '';
  if (ACall.ChildCount <> 2) or not FStrings.TextOf(ACall[1], mText) then
  begin
    Exit;
  end;
  case IndexText(AName, cConversions) of
    0:
      Result := TConversionFailures.IntegerProblem(mText, TNumberKind.Signed32);
    1:
      Result := TConversionFailures.IntegerProblem(mText, TNumberKind.Signed64);
    2:
      Result := TConversionFailures.IntegerProblem(mText, TNumberKind.Unsigned32);
    3:
      Result := TConversionFailures.IntegerProblem(mText, TNumberKind.Unsigned64);
    7:
      begin
        if not FBoolStrings then
        begin
          Result := TConversionFailures.BooleanProblem(mText);
        end;
      end;
  else
    Result := TConversionFailures.GuidProblem(mText);
  end;
end;

/// <summary>Problem von EncodeDate (3 Argumente), EncodeTime (4) und EncodeDateTime (7).</summary>
function TConversionRun.DateTimeProblem(ACall: TSyntaxNode; const AName: string): string;
var
  mArguments: TArray<TKnownValue>;
  mIndex: Integer;
begin
  Result := '';
  SetLength(mArguments, ACall.ChildCount - 1);
  for mIndex := 0 to High(mArguments) do
  begin
    mArguments[mIndex] := ValueOf(ACall[mIndex + 1]);
  end;
  if SameText(AName, 'EncodeDate') and (Length(mArguments) = 3) then
  begin
    Result := TConversionFailures.DateProblem(mArguments[0], mArguments[1], mArguments[2]);
  end
  else if SameText(AName, 'EncodeTime') and (Length(mArguments) = 4) then
  begin
    Result := TConversionFailures.TimeProblem(mArguments[0], mArguments[1], mArguments[2], mArguments[3]);
  end
  else if SameText(AName, 'EncodeDateTime') and (Length(mArguments) = 7) then
  begin
    Result := TConversionFailures.DateProblem(mArguments[0], mArguments[1], mArguments[2]);
    if Result = '' then
    begin
      Result := TConversionFailures.TimeProblem(mArguments[3], mArguments[4], mArguments[5], mArguments[6]);
    end;
  end;
end;

function TConversionRun.ProblemOf(ACall: TSyntaxNode; const AName: string): string;
begin
  if StartsText('Encode', AName) then
  begin
    Result := DateTimeProblem(ACall, AName);
  end
  else
  begin
    Result := TextProblem(ACall, AName);
  end;
end;

/// <summary>Hat AAttribute (ein Knoten Attribute) einen Namen aus cRaiseAttributes?</summary>
function IsRaiseAttribute(AAttribute: TSyntaxNode): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in TAttributes.Names(AAttribute) do
  begin
    Result := Result or MatchText(mName, cRaiseAttributes);
  end;
end;

/// <summary>Gehört AAttribute zu der Methode, die ARoutine implementiert (die Deklaration folgt den Attributen)?
/// </summary>
function TConversionRun.RaisesIntentionally(AAttribute: TSyntaxNode; ARoutine: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mParent := AAttribute.Parent;
  if (mParent = nil) or not IsRaiseAttribute(AAttribute) then
  begin
    Exit;
  end;
  mIndex := TSyntaxNodes.IndexOf(mParent, AAttribute) + 1;
  while (mIndex < mParent.ChildCount) and (mParent[mIndex].Kind = TSyntaxKind.Attribute) do
  begin
    Inc(mIndex);
  end;
  Result := (mIndex < mParent.ChildCount) and (mParent[mIndex].Kind = TSyntaxKind.RoutineHeader) and
    SameText(mParent[mIndex].Name, Copy(ARoutine.Name, LastDelimiter('.', ARoutine.Name) + 1, MaxInt));
end;

/// <summary>Hat die Methode ARoutine in ihrer Deklaration das Attribut [WillRaise] oder [ExpectedException]?</summary>
function TConversionRun.HasRaiseAttribute(ARoutine: TSyntaxNode): Boolean;
var
  mAttribute: TSyntaxNode;
begin
  Result := False;
  for mAttribute in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Attribute]) do
  begin
    Result := Result or RaisesIntentionally(mAttribute, ARoutine);
  end;
end;

/// <summary>Fängt etwas die Ausnahme ab oder erwartet sie: try-Teil eines try/except, Argument von WillRaise und
/// Verwandten, Test mit [WillRaise]?</summary>
function TConversionRun.IsExpected(ACall: TSyntaxNode): Boolean;
var
  mChild, mParent: TSyntaxNode;
begin
  mChild := ACall;
  mParent := ACall.Parent;
  while mParent <> nil do
  begin
    if mParent.Kind = TSyntaxKind.RoutineDecl then
    begin
      Exit(HasRaiseAttribute(mParent));
    end;
    if (mParent.Kind = TSyntaxKind.TryStatement) and not (mChild.Kind in [TSyntaxKind.ExceptBlock,
      TSyntaxKind.FinallyBlock]) and (mParent.FindChild(TSyntaxKind.ExceptBlock) <> nil) then
    begin
      Exit(True);
    end;
    if (mParent.Kind = TSyntaxKind.Call) and MatchText(mParent.Name, cExpectingCalls) then
    begin
      Exit(True);
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
  Result := False;
end;

procedure TConversionRun.CheckCall(ACall: TSyntaxNode);
var
  mProblem: string;
begin
  if (ACall.ChildCount < 2) or (IndexText(ACall.Name, cConversions) < 0) or not IsLibraryCall(ACall) then
  begin
    Exit;
  end;
  mProblem := ProblemOf(ACall, ACall.Name);
  if (mProblem <> '') and not IsExpected(ACall) then
  begin
    FReport.Add(TTextRange.Create(ACall.StartPos, ACall.EndPos),
      cTexts[TConversionFailuresText.Message].Fmt([Shown(FScope.Text(ACall), cShownCall), mProblem]),
      TRuleConfidence.High);
  end;
end;

procedure TConversionRun.Run;
var
  mCall: TSyntaxNode;
begin
  for mCall in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call]) do
  begin
    CheckCall(mCall);
  end;
end;

{ TConversionAlwaysFailsRule }

function TConversionAlwaysFailsRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cConversionAlwaysFailsRuleId, TRuleSeverity.Error,
    cTexts[TConversionFailuresText.Title].Text);
end;

procedure TConversionAlwaysFailsRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRun: TConversionRun;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mRun := TConversionRun.Create(AContext, AReport);
  try
    mRun.Run;
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.RtlTypePatterns.ConversionFailures', cTexts);

end.
