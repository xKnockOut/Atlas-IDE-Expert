/// <summary>Bewertungen eines Korpuslaufs (#3857): CSV wie Get-RuleQuality.ps1, Stichprobe zum Bewerten,
/// Fehlalarmquote je Regel und Fehlalarm-Spitzen je Projekt.</summary>
/// <remarks>
/// Die Bewertungsdatei hat die Spalten von Tests/Referenzprojekt/bewertungen.csv (Regel-ID, Datei, Zeile, Bewertung,
/// Datum), damit Tools/Get-RuleQuality.ps1 -Path sie auswertet. Datei ist "projekt/pfad" mit "/". Bewertung ist
/// "richtig", "falsch" oder "offen" (Stichprobe, noch nicht bewertet). Sample füllt je Regel die Stichprobe bis zur
/// Größe auf, über die Treffer verteilt, und nimmt keine Stelle, die schon in der Datei steht oder schon vorkam
/// (Stelle = Regel, Datei und Zeile): Nichts wird doppelt bewertet, Bewertungen bleiben über Läufe hinweg liegen.
///
/// Die Datei ist Handarbeit des Benutzers: Diese Unit liefert deshalb nie die ganze Datei, nur den Text zum Anhängen
/// (Addition). Trenner ist Komma oder Semikolon (Excel mit deutschem Gebietsschema speichert so), erkannt an der
/// ersten Zeile; weitere Spalten sind erlaubt. Zeilen, die Parse nicht deuten kann, nennt es mit Nummer. Dann soll der
/// Aufrufer nicht schreiben: Die Stelle könnte bewertet sein und käme sonst noch einmal offen dazu. Eine unbekannte
/// Bewertung ("flasch") zählt als offen; UnknownVerdicts nennt sie mit ihrer Zeile, sonst fehlte sie still in der
/// Quote.
/// </remarks>
unit Core.Linter.Corpus.Ratings;

interface

uses
  Core.Linter.Corpus.List;

type
  /// <summary>Eine Zeile der Bewertungsdatei.</summary>
  TCorpusRating = record
    RuleId: string;
    /// <summary>"projekt/pfad" mit "/".</summary>
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>cCorrect, cWrong oder cOpen; aus der Datei klein geschrieben, sonst wie dort.</summary>
    Verdict: string;
    /// <summary>Datum wie geschrieben (yyyy-mm-dd).</summary>
    Date: string;
    /// <summary>Zeile in der Bewertungsdatei ab 1; 0, wenn die Bewertung nicht aus der Datei kommt.</summary>
    SourceLine: Integer;
  end;

  /// <summary>Bewertungen einer Regel.</summary>
  TCorpusRuleRate = record
    RuleId: string;
    Correct: Integer;
    Wrong: Integer;
    Open: Integer;
    /// <summary>Correct + Wrong.</summary>
    function Rated: Integer;
    /// <summary>Wrong / Rated zwischen 0 und 1; 0 ohne Bewertungen.</summary>
    function FalseAlarmRate: Double;
  end;

  /// <summary>Falsche Bewertungen eines Projekts.</summary>
  TCorpusPeak = record
    Project: string;
    Wrong: Integer;
  end;

  TCorpusRatings = class
  public const
    // german-ok: Spalten und Werte wie Tests/Referenzprojekt/bewertungen.csv und Tools/Get-RuleQuality.ps1
    cHeader = 'Regel-ID,Datei,Zeile,Bewertung,Datum';
    cCorrect = 'richtig'; // german-ok: Wert der Bewertungsdatei
    cWrong = 'falsch'; // german-ok: Wert der Bewertungsdatei
    cOpen = 'offen'; // german-ok: Wert der Bewertungsdatei
    /// <summary>So viele Zeilen der Bewertungsdatei nennt eine Meldung, danach "…".</summary>
    cShownLines = 10;
  public
    /// <summary>Zeilen der Bewertungsdatei; Kopfzeile und Zeilen ohne Inhalt fallen weg. ABadLines: Nummern (ab 1) der
    /// Zeilen, die sich nicht deuten lassen (weniger als vier Felder, keine Zeilennummer, offenes Anführungszeichen).
    /// </summary>
    class function Parse(const ACsv: string; out ABadLines: TArray<Integer>): TArray<TCorpusRating>; static;
    /// <summary>Zeilen der Datei, deren Bewertung weder cCorrect noch cWrong noch cOpen ist, mit dem Wort dahinter:
    /// "2 („flasch“), 6 („ok“)", nach cShownLines mit "…". '' ohne solche; eine leere Bewertung gilt als offen und
    /// zählt nicht dazu.</summary>
    class function UnknownVerdicts(const ARatings: TArray<TCorpusRating>): string; static;
    /// <summary>Text, der ANew an die Bewertungsdatei mit dem Inhalt ACsv anhängt: mit deren Trenner, auf einer neuen
    /// Zeile und bei leerer Datei mit Kopfzeile davor. Zeilenende CRLF; '' ohne etwas zum Anhängen.</summary>
    class function Addition(const ACsv: string; const ANew: TArray<TCorpusRating>): string; static;
    /// <summary>Neue offene Zeilen: je Regel so viele Stellen aus AFindings, dass mit den vorhandenen Zeilen dieser
    /// Regel APerRule erreicht ist; schon vorhandene Stellen nie, mehrere Treffer einer Regel in einer Zeile einmal.
    /// </summary>
    class function Sample(const AFindings: TArray<TCorpusFinding>; const ARatings: TArray<TCorpusRating>;
      APerRule: Integer; const ADate: string): TArray<TCorpusRating>; static;
    /// <summary>Bewertungen je Regel, nach Regel sortiert.</summary>
    class function Rates(const ARatings: TArray<TCorpusRating>): TArray<TCorpusRuleRate>; static;
    /// <summary>Falsche Bewertungen je Projekt (erster Teil der Datei), meiste zuerst; Projekte ohne nicht.</summary>
    class function Peaks(const ARatings: TArray<TCorpusRating>): TArray<TCorpusPeak>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Csv,
  Atlas.Text.Lines;

const
  cComma = ',';
  cSemicolon = ';';
  cQuote = '"';
  /// <summary>Regel-ID, Datei, Zeile und Bewertung braucht jede Zeile; Datum und weitere Spalten sind freiwillig.
  /// </summary>
  cNeededFields = 4;

function TCorpusRuleRate.Rated: Integer;
begin
  Result := Correct + Wrong;
end;

function TCorpusRuleRate.FalseAlarmRate: Double;
begin
  Result := 0;
  if Rated > 0 then
  begin
    Result := Wrong / Rated;
  end;
end;

/// <summary>Felder einer CSV-Zeile mit dem Trenner ASeparator; Felder in Anführungszeichen dürfen ihn und doppelte
/// Anführungszeichen enthalten. AClosed: Jedes Anführungszeichen ist geschlossen.</summary>
function Fields(const ALine: string; ASeparator: Char; out AClosed: Boolean): TArray<string>;
var
  mIndex: Integer;
  mField: string;
  mQuoted: Boolean;
begin
  Result := nil;
  mField := '';
  mQuoted := False;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if mQuoted and (ALine[mIndex] = cQuote) and (mIndex < Length(ALine)) and (ALine[mIndex + 1] = cQuote) then
    begin
      mField := mField + cQuote;
      Inc(mIndex);
    end
    else if ALine[mIndex] = cQuote then
    begin
      mQuoted := not mQuoted;
    end
    else if (ALine[mIndex] = ASeparator) and not mQuoted then
    begin
      Result := Result + [Trim(mField)];
      mField := '';
    end
    else
    begin
      mField := mField + ALine[mIndex];
    end;
    Inc(mIndex);
  end;
  Result := Result + [Trim(mField)];
  AClosed := not mQuoted;
end;

/// <summary>Trenner der Datei: der, der die erste Zeile mit Inhalt in mehr Felder teilt; sonst das Komma.</summary>
function SeparatorOf(const ALines: TArray<string>): Char;
var
  mLine: string;
  mClosed: Boolean;
begin
  Result := cComma;
  for mLine in ALines do
  begin
    if Trim(mLine) <> '' then
    begin
      if Length(Fields(mLine, cSemicolon, mClosed)) > Length(Fields(mLine, cComma, mClosed)) then
      begin
        Result := cSemicolon;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Nur leere Felder: eine Leerzeile oder eine in Excel geleerte Zeile (";;;;").</summary>
function IsBlank(const AFields: TArray<string>): Boolean;
begin
  Result := string.Join('', AFields) = '';
end;

/// <summary>Kopfzeile mit den nötigen Spalten in der erwarteten Reihenfolge.</summary>
function IsHeader(const AFields: TArray<string>): Boolean;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := TCorpusRatings.cHeader.Split([cComma]);
  Result := Length(AFields) >= cNeededFields;
  for mIndex := 0 to cNeededFields - 1 do
  begin
    Result := Result and SameText(AFields[mIndex], mNames[mIndex]);
  end;
end;

/// <summary>Bewertung aus AFields; False, wenn die nötigen Felder fehlen oder die Zeile keine Zahl ist.</summary>
function TryRating(const AFields: TArray<string>; out ARating: TCorpusRating): Boolean;
begin
  ARating := Default(TCorpusRating);
  Result := (Length(AFields) >= cNeededFields) and TryStrToInt(AFields[2], ARating.Line);
  if not Result then
  begin
    Exit;
  end;
  ARating.RuleId := AFields[0];
  ARating.FileName := AFields[1];
  ARating.Verdict := LowerCase(AFields[3]);
  if Length(AFields) > cNeededFields then
  begin
    ARating.Date := AFields[cNeededFields];
  end;
end;

function KeyOf(const ARuleId, AFileName: string; ALine: Integer): string;
begin
  Result := Format('%s|%s|%d', [LowerCase(ARuleId), AFileName, ALine]);
end;

function FindingFile(const AFinding: TCorpusFinding): string;
begin
  Result := AFinding.Project + '/' + AFinding.FileName;
end;

/// <summary>Zeilen je Regel in ARatings und die Schlüssel aller Stellen.</summary>
procedure IndexRatings(const ARatings: TArray<TCorpusRating>; ACounts: TDictionary<string, Integer>;
  AKeys: TDictionary<string, Boolean>);
var
  mRating: TCorpusRating;
  mCount: Integer;
begin
  for mRating in ARatings do
  begin
    AKeys.AddOrSetValue(KeyOf(mRating.RuleId, mRating.FileName, mRating.Line), True);
    if not ACounts.TryGetValue(LowerCase(mRating.RuleId), mCount) then
    begin
      mCount := 0;
    end;
    ACounts.AddOrSetValue(LowerCase(mRating.RuleId), mCount + 1);
  end;
end;

/// <summary>Noch nicht bewertete Stellen je Regel (klein) in der Reihenfolge des ersten Auftretens; AKeys enthält die
/// bewerteten und danach auch diese.</summary>
function Unrated(const AFindings: TArray<TCorpusFinding>; AKeys: TDictionary<string, Boolean>;
  AByRule: TObjectDictionary<string, TList<TCorpusFinding>>): TArray<string>;
var
  mFinding: TCorpusFinding;
  mKey, mRule: string;
  mList: TList<TCorpusFinding>;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    mKey := KeyOf(mFinding.RuleId, FindingFile(mFinding), mFinding.Line);
    if AKeys.ContainsKey(mKey) then
    begin
      Continue;
    end;
    AKeys.Add(mKey, True);
    mRule := LowerCase(mFinding.RuleId);
    if not AByRule.TryGetValue(mRule, mList) then
    begin
      mList := TList<TCorpusFinding>.Create;
      AByRule.Add(mRule, mList);
      Result := Result + [mRule];
    end;
    mList.Add(mFinding);
  end;
end;

function OpenRating(const AFinding: TCorpusFinding; const ADate: string): TCorpusRating;
begin
  Result.RuleId := AFinding.RuleId;
  Result.FileName := FindingFile(AFinding);
  Result.Line := AFinding.Line;
  Result.Verdict := TCorpusRatings.cOpen;
  Result.Date := ADate;
  Result.SourceLine := 0;
end;

/// <summary>ANeed Befunde aus ACandidates, gleichmäßig verteilt.</summary>
function Spread(ACandidates: TList<TCorpusFinding>; ANeed: Integer; const ADate: string): TArray<TCorpusRating>;
var
  mIndex: Integer;
begin
  Result := nil;
  if ANeed > ACandidates.Count then
  begin
    ANeed := ACandidates.Count;
  end;
  for mIndex := 0 to ANeed - 1 do
  begin
    Result := Result + [OpenRating(ACandidates[mIndex * ACandidates.Count div ANeed], ADate)];
  end;
end;

function RateIndex(var ARates: TArray<TCorpusRuleRate>; const ARuleId: string): Integer;
begin
  for Result := 0 to High(ARates) do
  begin
    if SameText(ARates[Result].RuleId, ARuleId) then
    begin
      Exit;
    end;
  end;
  Result := Length(ARates);
  SetLength(ARates, Result + 1);
  ARates[Result] := Default(TCorpusRuleRate);
  ARates[Result].RuleId := ARuleId;
end;

function ProjectOf(const AFileName: string): string;
var
  mSlash: Integer;
begin
  mSlash := Pos('/', AFileName);
  Result := AFileName;
  if mSlash > 0 then
  begin
    Result := Copy(AFileName, 1, mSlash - 1);
  end;
end;

{ TCorpusRatings }

class function TCorpusRatings.Parse(const ACsv: string; out ABadLines: TArray<Integer>): TArray<TCorpusRating>;
var
  mLines, mFields: TArray<string>;
  mIndex: Integer;
  mSeparator: Char;
  mClosed: Boolean;
  mRating: TCorpusRating;
begin
  Result := nil;
  ABadLines := nil;
  mLines := TTextLines.SplitLines(ACsv);
  mSeparator := SeparatorOf(mLines);
  for mIndex := 0 to High(mLines) do
  begin
    mFields := Fields(mLines[mIndex], mSeparator, mClosed);
    if mClosed and (IsBlank(mFields) or IsHeader(mFields)) then
    begin
      Continue;
    end;
    if mClosed and TryRating(mFields, mRating) then
    begin
      mRating.SourceLine := mIndex + 1;
      Result := Result + [mRating];
    end
    else
    begin
      ABadLines := ABadLines + [mIndex + 1];
    end;
  end;
end;

class function TCorpusRatings.UnknownVerdicts(const ARatings: TArray<TCorpusRating>): string;
var
  mRating: TCorpusRating;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mRating in ARatings do
  begin
    if (mRating.Verdict = '') or (mRating.Verdict = cCorrect) or (mRating.Verdict = cWrong) or
      (mRating.Verdict = cOpen) then
    begin
      Continue;
    end;
    if Length(mParts) = cShownLines then
    begin
      mParts := mParts + ['…'];
      Break;
    end;
    mParts := mParts + [Format('%d („%s“)', [mRating.SourceLine, mRating.Verdict])];
  end;
  Result := string.Join(', ', mParts);
end;

class function TCorpusRatings.Addition(const ACsv: string; const ANew: TArray<TCorpusRating>): string;
var
  mBuilder: TStringBuilder;
  mRating: TCorpusRating;
  mSeparator: Char;
begin
  mSeparator := SeparatorOf(TTextLines.SplitLines(ACsv));
  mBuilder := TStringBuilder.Create;
  try
    if Trim(ACsv) = '' then
    begin
      mBuilder.Append(cHeader).Append(#13#10);
    end
    else if (ANew <> nil) and not CharInSet(ACsv[Length(ACsv)], [#13, #10]) then
    begin
      mBuilder.Append(#13#10);
    end;
    for mRating in ANew do
    begin
      mBuilder.Append(TTextCsv.Row([mRating.RuleId, mRating.FileName, IntToStr(mRating.Line), mRating.Verdict,
        mRating.Date], mSeparator)).Append(#13#10);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TCorpusRatings.Sample(const AFindings: TArray<TCorpusFinding>; const ARatings: TArray<TCorpusRating>;
  APerRule: Integer; const ADate: string): TArray<TCorpusRating>;
var
  mCounts: TDictionary<string, Integer>;
  mKeys: TDictionary<string, Boolean>;
  mByRule: TObjectDictionary<string, TList<TCorpusFinding>>;
  mRule: string;
  mHave: Integer;
begin
  Result := nil;
  mCounts := TDictionary<string, Integer>.Create;
  mKeys := TDictionary<string, Boolean>.Create;
  mByRule := TObjectDictionary<string, TList<TCorpusFinding>>.Create([doOwnsValues]);
  try
    IndexRatings(ARatings, mCounts, mKeys);
    for mRule in Unrated(AFindings, mKeys, mByRule) do
    begin
      if not mCounts.TryGetValue(mRule, mHave) then
      begin
        mHave := 0;
      end;
      if mHave < APerRule then
      begin
        Result := Result + Spread(mByRule[mRule], APerRule - mHave, ADate);
      end;
    end;
  finally
    mByRule.Free;
    mKeys.Free;
    mCounts.Free;
  end;
end;

class function TCorpusRatings.Rates(const ARatings: TArray<TCorpusRating>): TArray<TCorpusRuleRate>;
var
  mRating: TCorpusRating;
  mIndex: Integer;
begin
  Result := nil;
  for mRating in ARatings do
  begin
    mIndex := RateIndex(Result, mRating.RuleId);
    if mRating.Verdict = cCorrect then
    begin
      Inc(Result[mIndex].Correct);
    end
    else if mRating.Verdict = cWrong then
    begin
      Inc(Result[mIndex].Wrong);
    end
    else
    begin
      Inc(Result[mIndex].Open);
    end;
  end;
  TArray.Sort<TCorpusRuleRate>(Result, TComparer<TCorpusRuleRate>.Construct(
    function(const ALeft, ARight: TCorpusRuleRate): Integer
    begin
      Result := CompareText(ALeft.RuleId, ARight.RuleId);
    end));
end;

class function TCorpusRatings.Peaks(const ARatings: TArray<TCorpusRating>): TArray<TCorpusPeak>;
var
  mCounts: TDictionary<string, Integer>;
  mRating: TCorpusRating;
  mCount: Integer;
  mProject: string;
  mPeak: TCorpusPeak;
begin
  Result := nil;
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mRating in ARatings do
    begin
      if mRating.Verdict <> cWrong then
      begin
        Continue;
      end;
      if not mCounts.TryGetValue(ProjectOf(mRating.FileName), mCount) then
      begin
        mCount := 0;
      end;
      mCounts.AddOrSetValue(ProjectOf(mRating.FileName), mCount + 1);
    end;
    for mProject in mCounts.Keys do
    begin
      mPeak.Project := mProject;
      mPeak.Wrong := mCounts[mProject];
      Result := Result + [mPeak];
    end;
  finally
    mCounts.Free;
  end;
  TArray.Sort<TCorpusPeak>(Result, TComparer<TCorpusPeak>.Construct(
    function(const ALeft, ARight: TCorpusPeak): Integer
    begin
      Result := ARight.Wrong - ALeft.Wrong;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Project, ARight.Project);
      end;
    end));
end;

end.
