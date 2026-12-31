/// <summary>Fehlschläge nach Ursache gruppieren: Ausnahmeklasse und oberste eigene Stapelzeile, ohne VCL.</summary>
/// <remarks>
/// Fehlschläge nach Ursache gruppieren (#2402), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Schlüssel einer Ursache: Ausnahmeklasse (aus dem Anfang der Meldung) und oberste eigene Stapelzeile, also die
///   erste Zeile des Stacktraces in einer Unit des Testprojekts (TAtlasTestExplorer.StackLines). Erwartet/erhalten
///   fließen nicht ein: Assert-Fehlschläge an verschiedenen Zeilen bleiben getrennt, an derselben Zeile (gemeinsame
///   Hilfsroutine) gehören sie zusammen.
/// - Ohne eigene Stapelzeile gilt die bereinigte Meldung (Zahlen, Adressen, Pfade und Namen in Anführungszeichen
///   fallen weg), damit „Erwartet 3, erhalten 4“ und „Erwartet 5, erhalten 6“ eine Ursache sind.
/// - Group liefert die Ursachen, die meisten Tests zuerst; je Ursache die vollen Namen ihrer Tests (Unit.Fixture.
///   Methode), jeder Test einmal, auch bei mehreren Fällen.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Causes;

interface

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  /// <summary>Eine Ursache und ihre Tests.</summary>
  TAtlasTestCause = record
    /// <summary>Schlüssel (klein): Klasse und Stelle bzw. bereinigte Meldung.</summary>
    Key: string;
    /// <summary>„EAccessViolation in TSymbolIndex.Lookup“ bzw. die bereinigte Meldung.</summary>
    Title: string;
    /// <summary>Datei der obersten eigenen Stapelzeile; '' ohne.</summary>
    FileName: string;
    /// <summary>Zeile (0-basiert) dazu; -1 ohne.</summary>
    Line: Integer;
    /// <summary>Volle Namen der Tests (Unit.Fixture.Methode), jeder einmal.</summary>
    Tests: TArray<string>;
  end;

  TAtlasTestCauses = class
  public
    /// <summary>Ausnahmeklasse am Anfang von AMessage („EAccessViolation: …“, „[EInvalidOp] …“); '' ohne.</summary>
    class function ClassOf(const AMessage: string): string; static;
    /// <summary>Erste Zeile von AMessage ohne Zahlen (#), Adressen, Pfade und Namen in Anführungszeichen (?),
    /// höchstens 80 Zeichen (mit „…“ gekürzt).</summary>
    class function Clean(const AMessage: string): string; static;
    /// <summary>Ursachen der Fehlschläge in AResults (andere werden übergangen); ARefs sind die Units des
    /// Testprojekts für die Stapelzeilen.</summary>
    class function Group(const AResults: TArray<TTestCaseResult>; const ARefs: TArray<TAtlasTestUnitRef>):
      TArray<TAtlasTestCause>; static;
  end;

implementation

uses
  Atlas.Text.Chars,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

const
  cMaxLength = 80;
  cHexMin = 6;
  /// <summary>Kürzester Klassenname („EOF“ wäre drei, hat aber keinen Kleinbuchstaben).</summary>
  cClassMinLength = 3;
  /// <summary>Erste Stelle nach „0x“.</summary>
  cAfterHexPrefix = 3;
  cQuoteLow = #$201E;
  cQuoteOpen = #$201C;
  cQuoteClose = #$201D;
  cSingleOpen = #$2018;
  cSingleClose = #$2019;

class function TAtlasTestCauses.ClassOf(const AMessage: string): string;
var
  mText: string;
  mEnd: Integer;
  mLower: Boolean;
begin
  Result := '';
  mText := Trim(AMessage);
  if (mText <> '') and (mText[1] = '[') then
  begin
    mText := Copy(mText, 2, MaxInt);
  end;
  mEnd := 0;
  mLower := False;
  while (mEnd < Length(mText)) and TTextChars.IsIdentChar(mText[mEnd + 1]) do
  begin
    Inc(mEnd);
    mLower := mLower or CharInSet(mText[mEnd], ['a'..'z']);
  end;
  // E + Großbuchstabe + Kleinbuchstaben: EListError ja, EOF und „Expected“ nein.
  if (mEnd >= cClassMinLength) and mLower and (mText[1] = 'E') and CharInSet(mText[2], ['A'..'Z']) then
  begin
    Result := Copy(mText, 1, mEnd);
  end;
end;

/// <summary>Schließendes Zeichen zum öffnenden AOpen eines Namens in Anführungszeichen; #0, wenn AOpen keins öffnet.
/// </summary>
function ClosingOf(AOpen: Char): Char;
begin
  case AOpen of
    '''':
      Result := '''';
    '"':
      Result := '"';
    cQuoteLow, cQuoteOpen:
      Result := cQuoteClose;
    cSingleOpen:
      Result := cSingleClose;
  else
    Result := #0;
  end;
end;

/// <summary>Position des Endes des Namens, der bei AAt öffnet (die Anführungszeichen „“ gelten auch für ein
/// schließendes „); 0, wenn keiner schließt. Ein Apostroph im Wort („Can't“) öffnet nichts.</summary>
function QuotedEnd(const AText: string; AAt: Integer): Integer;
var
  mClose: Char;
  mIndex: Integer;
begin
  Result := 0;
  mClose := ClosingOf(AText[AAt]);
  if (mClose = #0) or ((AAt > 1) and TTextChars.IsIdentChar(AText[AAt - 1])) then
  begin
    Exit;
  end;
  for mIndex := AAt + 1 to Length(AText) do
  begin
    if ((AText[mIndex] = mClose) or ((mClose = cQuoteClose) and (AText[mIndex] = cQuoteOpen))) and
      ((mIndex = Length(AText)) or not TTextChars.IsIdentChar(AText[mIndex + 1])) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>AText mit „?“ statt jedes Namens in Anführungszeichen.</summary>
function WithoutQuoted(const AText: string): string;
var
  mIndex, mEnd: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mEnd := QuotedEnd(AText, mIndex);
    if mEnd > 0 then
    begin
      Result := Result + '?';
      mIndex := mEnd + 1;
    end
    else
    begin
      Result := Result + AText[mIndex];
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Besteht AText aus Hexziffern (nach „$“ oder „0x“ auch kurz; sonst ab sechs und mit einer Ziffer)?
/// </summary>
function IsAddress(const AText: string): Boolean;
var
  mDigits, mIndex, mFrom: Integer;
  mPrefixed, mAllHex, mAnyDigit: Boolean;
begin
  mPrefixed := (Length(AText) > 1) and (AText[1] = '$');
  mFrom := 1;
  if mPrefixed then
  begin
    mFrom := 2;
  end
  else if (Length(AText) > 2) and (AText[1] = '0') and CharInSet(AText[2], ['x', 'X']) then
  begin
    mPrefixed := True;
    mFrom := cAfterHexPrefix;
  end;
  mAllHex := Length(AText) >= mFrom;
  mAnyDigit := False;
  mDigits := 0;
  for mIndex := mFrom to Length(AText) do
  begin
    mAllHex := mAllHex and CharInSet(AText[mIndex], ['0'..'9', 'A'..'F', 'a'..'f']);
    mAnyDigit := mAnyDigit or CharInSet(AText[mIndex], ['0'..'9']);
    Inc(mDigits);
  end;
  Result := mAllHex and (mPrefixed or ((mDigits >= cHexMin) and mAnyDigit));
end;

function IsPath(const AText: string): Boolean;
begin
  Result := (Pos('\', AText) > 0) or ((Pos('/', AText) > 0) and ((AText[1] = '/') or (Pos('.', AText) > 0)));
end;

/// <summary>Ziffernfolgen in AText durch „#“ ersetzen.</summary>
function WithoutNumbers(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to Length(AText) do
  begin
    if CharInSet(AText[mIndex], ['0'..'9']) then
    begin
      if (mIndex = 1) or not CharInSet(AText[mIndex - 1], ['0'..'9']) then
      begin
        Result := Result + '#';
      end;
    end
    else
    begin
      Result := Result + AText[mIndex];
    end;
  end;
end;

/// <summary>Ein Wort der Meldung: Pfad und Adresse werden „?“, Zahlen „#“; Satzzeichen am Ende bleiben.</summary>
function CleanWord(const AWord: string): string;
var
  mCore, mTail: string;
  mEnd: Integer;
begin
  mEnd := Length(AWord);
  while (mEnd > 1) and CharInSet(AWord[mEnd], ['.', ',', ';', ':', '!', ')', ']']) do
  begin
    Dec(mEnd);
  end;
  mCore := Copy(AWord, 1, mEnd);
  mTail := Copy(AWord, mEnd + 1, MaxInt);
  if IsPath(mCore) or IsAddress(mCore) then
  begin
    Result := '?' + mTail;
  end
  else
  begin
    Result := WithoutNumbers(mCore) + mTail;
  end;
end;

class function TAtlasTestCauses.Clean(const AMessage: string): string;
var
  mWord: string;
  mLine: string;
begin
  mLine := Trim(AMessage.Split([#10])[0]);
  Result := '';
  for mWord in WithoutQuoted(mLine).Split([' ', #9], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + CleanWord(mWord);
  end;
  if Length(Result) > cMaxLength then
  begin
    Result := Copy(Result, 1, cMaxLength) + '…';
  end;
end;

/// <summary>Name der Routine in einer Stapelzeile: „TSymbolIndex.Lookup“ aus „[004B2C35] Atlas.Common.Index.
/// TSymbolIndex.Lookup (Line 413, …)“ bzw. dem letzten Wort einer madExcept-Zeile; '' ohne Namen.</summary>
function RoutineOf(const AStackLine: string): string;
var
  mText: string;
  mParts: TArray<string>;
  mWords: TArray<string>;
begin
  mText := Trim(AStackLine);
  if (mText <> '') and (mText[1] = '[') and (Pos(']', mText) > 0) then
  begin
    mText := Trim(Copy(mText, Pos(']', mText) + 1, MaxInt));
  end;
  if Pos(' (', mText) > 0 then
  begin
    mText := Copy(mText, 1, Pos(' (', mText) - 1);
  end;
  mWords := Trim(mText).Split([' '], TStringSplitOptions.ExcludeEmpty);
  Result := '';
  if (Length(mWords) = 0) or not CharInSet(mWords[High(mWords)][1], ['A'..'Z', 'a'..'z', '_']) then
  begin
    Exit;
  end;
  mParts := mWords[High(mWords)].Split(['.']);
  Result := mParts[High(mParts)];
  if Length(mParts) > 1 then
  begin
    Result := mParts[High(mParts) - 1] + '.' + Result;
  end;
end;

/// <summary>Ursache von AItem: nach Klasse und oberster eigener Stapelzeile, sonst nach der bereinigten Meldung.
/// </summary>
function CauseOf(const AItem: TTestCaseResult; const ARefs: TArray<TAtlasTestUnitRef>): TAtlasTestCause;
var
  mClass, mHead, mRoutine: string;
  mLine: TAtlasTestStackLine;
begin
  Result := Default(TAtlasTestCause);
  Result.Line := -1;
  mClass := TAtlasTestCauses.ClassOf(AItem.Message);
  mHead := mClass;
  if mHead = '' then
  begin
    mHead := TAtlasTestCauses.Clean(AItem.Message);
  end;
  Result.Title := TAtlasTestCauses.Clean(AItem.Message);
  Result.Key := 'm|' + LowerCase(mClass) + '|' + LowerCase(Result.Title);
  for mLine in TAtlasTestExplorer.StackLines(AItem.StackTrace, ARefs) do
  begin
    if (mLine.FileName <> '') and (mLine.Line >= 0) then
    begin
      Result.FileName := mLine.FileName;
      Result.Line := mLine.Line;
      Result.Key := 'l|' + LowerCase(mClass) + '|' + TPathKeys.KeyOf(mLine.FileName) + '|' + IntToStr(mLine.Line);
      mRoutine := RoutineOf(mLine.Text);
      Result.Title := mHead;
      if mRoutine <> '' then
      begin
        Result.Title := mHead + ' in ' + mRoutine;
      end;
      Break;
    end;
  end;
end;

/// <summary>Index der Ursache mit AKey in ACauses; -1 ohne.</summary>
function IndexOfKey(const ACauses: TArray<TAtlasTestCause>; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ACauses) do
  begin
    if ACauses[mIndex].Key = AKey then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Test ATest zu ACauses[AIndex], wenn er dort noch fehlt.</summary>
procedure AddTest(var ACauses: TArray<TAtlasTestCause>; AIndex: Integer; const ATest: string);
var
  mName: string;
begin
  for mName in ACauses[AIndex].Tests do
  begin
    if SameText(mName, ATest) then
    begin
      Exit;
    end;
  end;
  ACauses[AIndex].Tests := ACauses[AIndex].Tests + [ATest];
end;

/// <summary>Kommt ALeft vor ARight: mehr Tests zuerst, dann nach Titel und Schlüssel (eindeutig, die Sortierung der
/// RTL ist nicht stabil).</summary>
function Before(const ALeft, ARight: TAtlasTestCause): Boolean;
begin
  if Length(ALeft.Tests) <> Length(ARight.Tests) then
  begin
    Exit(Length(ALeft.Tests) > Length(ARight.Tests));
  end;
  if not SameText(ALeft.Title, ARight.Title) then
  begin
    Exit(AnsiCompareText(ALeft.Title, ARight.Title) < 0);
  end;
  Result := ALeft.Key < ARight.Key;
end;

procedure SortCauses(var ACauses: TArray<TAtlasTestCause>);
var
  mIndex, mBack: Integer;
  mItem: TAtlasTestCause;
begin
  for mIndex := 1 to High(ACauses) do
  begin
    mItem := ACauses[mIndex];
    mBack := mIndex - 1;
    while (mBack >= 0) and Before(mItem, ACauses[mBack]) do
    begin
      ACauses[mBack + 1] := ACauses[mBack];
      Dec(mBack);
    end;
    ACauses[mBack + 1] := mItem;
  end;
end;

class function TAtlasTestCauses.Group(const AResults: TArray<TTestCaseResult>;
  const ARefs: TArray<TAtlasTestUnitRef>): TArray<TAtlasTestCause>;
var
  mItem: TTestCaseResult;
  mCause: TAtlasTestCause;
  mIndex: Integer;
begin
  Result := nil;
  for mItem in AResults do
  begin
    if not mItem.IsFailure then
    begin
      Continue;
    end;
    mCause := CauseOf(mItem, ARefs);
    mIndex := IndexOfKey(Result, mCause.Key);
    if mIndex < 0 then
    begin
      Result := Result + [mCause];
      mIndex := High(Result);
    end;
    AddTest(Result, mIndex, TDUnitXCommandLine.TestName(mItem.UnitName, mItem.Fixture, mItem.Method));
  end;
  SortCauses(Result);
end;

end.
