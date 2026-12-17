/// <summary>Nennungen von Units und Symbolen in Issue-Texten, ohne VCL und Netz.</summary>
/// <remarks>
/// Nennungen von Units und Symbolen in Issue-Texten (#2139), ohne VCL, Open
/// Tools API und Netz. Umgekehrter Weg zu den Codeverweisen (#1265): hier
/// Issue-Text → Code.
/// - Erkannt werden Unit-Namen (gegen den Index der Projekt-Units, ganzes Wort,
///   mit und ohne „.pas“; Namen ohne Punkt wie „Kasse“ nur mit „.pas“, damit
///   Wörter in Prosa nicht treffen), „Datei.pas:Zeile“ und „Datei.pas#L10-L20“,
///   GitHub-Blob-Permalinks („/blob/&lt;commit&gt;/…/Datei.pas#L10“, Commit bleibt
///   erhalten, denn nur damit lassen sich Zeilen später auf heute umrechnen)
///   sowie „TKlasse.Methode“ und „TKlasse“ über den Symbolindex.
/// - Symbole zählen nur, wenn der Index sie eindeutig einer Unit zuordnet;
///   RTL-Klassen und Beispiele stehen nicht im Index und bleiben stumm. Ist die
///   Methode unbekannt, die Klasse aber bekannt, zählt die Klasse.
/// - Feste Filter: Textbaustein-Units („*.Strings“) nennt fast jedes Issue aus
///   der Vorlage, ohne sie ändern zu wollen; Codeblöcke unter einer Überschrift
///   mit dem Wort aus cMockupHeading zeigen Entwürfe mit erfundenen Dateien und
///   Zeilen. Beide würden sonst an vielen Units dauerhaft Hinweise erzeugen.
/// - Je Issue wird jede Nennung nur einmal geliefert. ForUnit, IssueKeys und
///   Marks ordnen die Nennungen einer Unit bzw. ihren Zeilen zu.</remarks>
unit Atlas.IDE.Tracker.Issues.Mentions;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Nennung.</summary>
  TAtlasMentionKind = (UnitName, ClassName, Method, FileLine, Permalink);
  /// <summary>Genauigkeit einer Nennung (issues.mentions.minimumKind: unit, symbol, line).</summary>
  TAtlasMentionPrecision = (UnitName, Symbol, Line);
{$SCOPEDENUMS OFF}

  /// <summary>Text eines offenen Issues.</summary>
  TAtlasIssueText = record
    Key: string;
    Title: string;
    Body: string;
    /// <summary>Issue-Text mit Kennung, Titel und Beschreibung.</summary>
    class function Create(const AKey, ATitle, ABody: string): TAtlasIssueText; static;
  end;

  /// <summary>Eine Nennung: Issue, Art, Unit (Schreibweise aus dem Index), Symbol, Zeilen (0 ohne) und Commit
  /// (nur Permalinks).</summary>
  TAtlasIssueMention = record
    IssueKey: string;
    Kind: TAtlasMentionKind;
    UnitName: string;
    Symbol: string;
    Line: Integer;
    LineTo: Integer;
    Commit: string;
  end;

  /// <summary>Issues, die eine Zeile einer Unit nennen (Marke hinter der Kopfzeile).</summary>
  TAtlasMentionMark = record
    Line: Integer;
    Keys: TArray<string>;
  end;

  /// <summary>Eintrag des Symbolindex; Ambiguous, wenn mehrere Units das Symbol enthalten.</summary>
  TAtlasMentionSymbol = record
    UnitName: string;
    Symbol: string;
    Line: Integer;
    Ambiguous: Boolean;
  end;

  /// <summary>Units und Symbole des Projekts (Groß-/Kleinschreibung egal).</summary>
  TAtlasMentionIndex = class
  strict private
    FUnits: TDictionary<string, string>;
    FSymbols: TDictionary<string, TAtlasMentionSymbol>;
  public
    /// <summary>Leerer Index.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Unit AUnitName in den Index aufnehmen.</summary>
    procedure AddUnit(const AUnitName: string);
    /// <summary>ASymbol ist „TKlasse“ oder „TKlasse.Methode“, ALine die Zeile der Deklaration bzw. des
    /// Implementierungskopfs.</summary>
    procedure AddSymbol(const AUnitName, ASymbol: string; ALine: Integer);
    /// <summary>Unit mit dem Namen AName (ohne „.pas“).</summary>
    function FindUnit(const AName: string; out AUnitName: string): Boolean;
    /// <summary>Eindeutig zugeordnetes Symbol ASymbol.</summary>
    function FindSymbol(const ASymbol: string; out AEntry: TAtlasMentionSymbol): Boolean;
  end;

  TAtlasIssueMentions = class
  public
    /// <summary>Nennungen in Titel und Beschreibung von AIssue, je Nennung einmal.</summary>
    class function Find(AIndex: TAtlasMentionIndex; const AIssue: TAtlasIssueText): TArray<TAtlasIssueMention>;
      static;
    /// <summary>Alle Nennungen in AIssues ab der Genauigkeit AMinimum.</summary>
    class function FindAll(AIndex: TAtlasMentionIndex; const AIssues: TArray<TAtlasIssueText>):
      TArray<TAtlasIssueMention>; static;
    /// <summary>Nennungen der Unit AUnitName.</summary>
    class function ForUnit(const AMentions: TArray<TAtlasIssueMention>; const AUnitName: string):
      TArray<TAtlasIssueMention>; static;
    /// <summary>Kennungen ohne Doppelte in der Reihenfolge des Auftretens.</summary>
    class function IssueKeys(const AMentions: TArray<TAtlasIssueMention>): TArray<string>; static;
    /// <summary>Marken je Zeile von AUnitName aus Nennungen mit Zeile und mindestens AMinimum, nach Zeile.
    /// </summary>
    class function Marks(const AMentions: TArray<TAtlasIssueMention>; const AUnitName: string;
      AMinimum: TAtlasMentionPrecision): TArray<TAtlasMentionMark>; static;
    /// <summary>Genauigkeit einer Nennung der Art AKind.</summary>
    class function PrecisionOf(AKind: TAtlasMentionKind): TAtlasMentionPrecision; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Text.Chars;

const
  cPasExtension = '.pas';
  cTemplateUnitSuffix = '.Strings';
  cMockupHeading = 'mockup';
  cBlobPath = '/blob/';
  /// <summary>Größere Zeilenangaben werden nicht weiter gelesen (kein Überlauf).</summary>
  cMaxLineNumber = 100000000;

type
  /// <summary>Durchsucht die Texte eines Issues; Seen verhindert Doppelte.</summary>
  TMentionScanner = class
  strict private
    FIndex: TAtlasMentionIndex;
    FIssueKey: string;
    FFound: TList<TAtlasIssueMention>;
    FSeen: TDictionary<string, Boolean>;
    FInFence: Boolean;
    FInMockup: Boolean;
    procedure Add(AKind: TAtlasMentionKind; const AUnitName, ASymbol: string; ALine, ALineTo: Integer;
      const ACommit: string);
    function SkipsLine(const ALine: string): Boolean;
    procedure ScanLine(const ALine: string);
    procedure Evaluate(const ALine: string; AStart, AStop: Integer);
    procedure EvaluateFile(const ALine, AName: string; AStart, AStop: Integer);
    procedure EvaluateSymbol(const AToken: string);
  public
    constructor Create(AIndex: TAtlasMentionIndex; const AIssueKey: string; AFound: TList<TAtlasIssueMention>);
    destructor Destroy; override;
    procedure ScanText(const AText: string);
  end;

/// <summary>ASCII-Zeichen, mit dem ein Bezeichner beginnen kann (A–Z, a–z, _); Namen in Issue-Texten
/// zählen nur in ASCII.</summary>
function IsAsciiIdentStart(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentStart(AChar) and TTextChars.IsAsciiIdentChar(AChar);
end;

function IsDigit(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['0'..'9']);
end;

/// <summary>Zahl ab APos (1-basiert) in ALine; APos steht danach hinter der Zahl, 0 ohne Ziffer.</summary>
function ReadNumber(const ALine: string; var APos: Integer): Integer;
begin
  Result := 0;
  while (APos <= Length(ALine)) and IsDigit(ALine[APos]) and (Result < cMaxLineNumber) do
  begin
    Result := Result * 10 + Ord(ALine[APos]) - Ord('0');
    Inc(APos);
  end;
end;

/// <summary>Zeilenangabe hinter einem Dateinamen: „:12“, „#L12“, „#L12-L20“ oder „#L12-20“.</summary>
procedure ReadLineSuffix(const ALine: string; AStop: Integer; out AFrom, ATo: Integer);
var
  mPos: Integer;
begin
  AFrom := 0;
  mPos := AStop;
  if (mPos < Length(ALine)) and (ALine[mPos] = ':') then
  begin
    Inc(mPos);
    AFrom := ReadNumber(ALine, mPos);
  end
  else if (mPos + 1 < Length(ALine)) and (ALine[mPos] = '#') and CharInSet(ALine[mPos + 1], ['L', 'l']) then
  begin
    Inc(mPos, 2);
    AFrom := ReadNumber(ALine, mPos);
    if (AFrom > 0) and (mPos < Length(ALine)) and (ALine[mPos] = '-') then
    begin
      Inc(mPos);
      if CharInSet(ALine[mPos], ['L', 'l']) then
      begin
        Inc(mPos);
      end;
      ATo := ReadNumber(ALine, mPos);
      if ATo >= AFrom then
      begin
        Exit;
      end;
    end;
  end;
  ATo := AFrom;
end;

/// <summary>Commit eines Blob-Permalinks, in dem der Dateiname ab AStart steht; '' ohne Permalink.</summary>
function PermalinkCommit(const ALine: string; AStart: Integer): string;
var
  mBegin, mBlob, mStop: Integer;
  mUrl: string;
begin
  Result := '';
  if (AStart < 2) or (ALine[AStart - 1] <> '/') then
  begin
    Exit;
  end;
  mBegin := AStart - 1;
  while (mBegin > 1) and not CharInSet(ALine[mBegin - 1], [' ', #9, '(', '<', '[', '"', '''', '`']) do
  begin
    Dec(mBegin);
  end;
  mUrl := Copy(ALine, mBegin, AStart - mBegin);
  mBlob := Pos(cBlobPath, mUrl);
  if mBlob = 0 then
  begin
    Exit;
  end;
  mStop := PosEx('/', mUrl, mBlob + Length(cBlobPath));
  if mStop > 0 then
  begin
    Result := Copy(mUrl, mBlob + Length(cBlobPath), mStop - mBlob - Length(cBlobPath));
  end;
end;

function IsTemplateUnit(const AUnitName: string): Boolean;
begin
  Result := EndsText(cTemplateUnitSuffix, AUnitName);
end;

{ TAtlasIssueText }

class function TAtlasIssueText.Create(const AKey, ATitle, ABody: string): TAtlasIssueText;
begin
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.Body := ABody;
end;

{ TAtlasMentionIndex }

constructor TAtlasMentionIndex.Create;
begin
  inherited Create;
  FUnits := TDictionary<string, string>.Create;
  FSymbols := TDictionary<string, TAtlasMentionSymbol>.Create;
end;

destructor TAtlasMentionIndex.Destroy;
begin
  FSymbols.Free;
  FUnits.Free;
  inherited Destroy;
end;

procedure TAtlasMentionIndex.AddUnit(const AUnitName: string);
begin
  FUnits.AddOrSetValue(AnsiLowerCase(AUnitName), AUnitName);
end;

procedure TAtlasMentionIndex.AddSymbol(const AUnitName, ASymbol: string; ALine: Integer);
var
  mKey: string;
  mEntry: TAtlasMentionSymbol;
begin
  mKey := AnsiLowerCase(ASymbol);
  if FSymbols.TryGetValue(mKey, mEntry) then
  begin
    mEntry.Ambiguous := mEntry.Ambiguous or not SameText(mEntry.UnitName, AUnitName);
  end
  else
  begin
    mEntry.UnitName := AUnitName;
    mEntry.Symbol := ASymbol;
    mEntry.Line := ALine;
    mEntry.Ambiguous := False;
  end;
  FSymbols.AddOrSetValue(mKey, mEntry);
end;

function TAtlasMentionIndex.FindUnit(const AName: string; out AUnitName: string): Boolean;
begin
  Result := FUnits.TryGetValue(AnsiLowerCase(AName), AUnitName);
end;

function TAtlasMentionIndex.FindSymbol(const ASymbol: string; out AEntry: TAtlasMentionSymbol): Boolean;
begin
  Result := FSymbols.TryGetValue(AnsiLowerCase(ASymbol), AEntry) and not AEntry.Ambiguous;
end;

{ TMentionScanner }

constructor TMentionScanner.Create(AIndex: TAtlasMentionIndex; const AIssueKey: string;
  AFound: TList<TAtlasIssueMention>);
begin
  inherited Create;
  FIndex := AIndex;
  FIssueKey := AIssueKey;
  FFound := AFound;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TMentionScanner.Destroy;
begin
  FSeen.Free;
  inherited Destroy;
end;

procedure TMentionScanner.Add(AKind: TAtlasMentionKind; const AUnitName, ASymbol: string; ALine, ALineTo: Integer;
  const ACommit: string);
var
  mMention: TAtlasIssueMention;
  mKey: string;
begin
  if IsTemplateUnit(AUnitName) then
  begin
    Exit;
  end;
  mKey := Format('%d|%s|%s|%d|%d|%s', [Ord(AKind), AnsiLowerCase(AUnitName), AnsiLowerCase(ASymbol), ALine, ALineTo,
    ACommit]);
  if not FSeen.TryAdd(mKey, True) then
  begin
    Exit;
  end;
  mMention.IssueKey := FIssueKey;
  mMention.Kind := AKind;
  mMention.UnitName := AUnitName;
  mMention.Symbol := ASymbol;
  mMention.Line := ALine;
  mMention.LineTo := ALineTo;
  mMention.Commit := ACommit;
  FFound.Add(mMention);
end;

procedure TMentionScanner.ScanText(const AText: string);
var
  mStart, mStop: Integer;
  mLine: string;
begin
  FInFence := False;
  FInMockup := False;
  mStart := 1;
  while mStart <= Length(AText) do
  begin
    mStop := PosEx(#10, AText, mStart);
    if mStop = 0 then
    begin
      mStop := Length(AText) + 1;
    end;
    mLine := Copy(AText, mStart, mStop - mStart);
    if not SkipsLine(mLine) then
    begin
      ScanLine(mLine);
    end;
    mStart := mStop + 1;
  end;
end;

function TMentionScanner.SkipsLine(const ALine: string): Boolean;
var
  mTrimmed: string;
begin
  mTrimmed := Trim(ALine);
  if StartsStr('```', mTrimmed) or StartsStr('~~~', mTrimmed) then
  begin
    FInFence := not FInFence;
    Exit(True);
  end;
  if not FInFence and StartsStr('#', mTrimmed) then
  begin
    FInMockup := ContainsText(mTrimmed, cMockupHeading);
  end;
  Result := FInFence and FInMockup;
end;

procedure TMentionScanner.ScanLine(const ALine: string);
var
  mPos, mStart: Integer;
begin
  mPos := 1;
  while mPos <= Length(ALine) do
  begin
    if not TTextChars.IsAsciiIdentChar(ALine[mPos]) then
    begin
      Inc(mPos);
      Continue;
    end;
    mStart := mPos;
    while (mPos <= Length(ALine)) and (TTextChars.IsAsciiIdentChar(ALine[mPos])
      or ((ALine[mPos] = '.') and (mPos < Length(ALine)) and IsAsciiIdentStart(ALine[mPos + 1]))) do
    begin
      Inc(mPos);
    end;
    if IsAsciiIdentStart(ALine[mStart]) then
    begin
      Evaluate(ALine, mStart, mPos);
    end;
  end;
end;

procedure TMentionScanner.Evaluate(const ALine: string; AStart, AStop: Integer);
var
  mToken, mUnitName: string;
begin
  mToken := Copy(ALine, AStart, AStop - AStart);
  if EndsText(cPasExtension, mToken) then
  begin
    EvaluateFile(ALine, Copy(mToken, 1, Length(mToken) - Length(cPasExtension)), AStart, AStop);
  end
  else if (Pos('.', mToken) > 0) and FIndex.FindUnit(mToken, mUnitName) then
  begin
    Add(TAtlasMentionKind.UnitName, mUnitName, '', 0, 0, '');
  end
  else
  begin
    EvaluateSymbol(mToken);
  end;
end;

procedure TMentionScanner.EvaluateFile(const ALine, AName: string; AStart, AStop: Integer);
var
  mUnitName, mCommit: string;
  mFrom, mTo: Integer;
begin
  if not FIndex.FindUnit(AName, mUnitName) then
  begin
    Exit;
  end;
  ReadLineSuffix(ALine, AStop, mFrom, mTo);
  if mFrom = 0 then
  begin
    Add(TAtlasMentionKind.UnitName, mUnitName, '', 0, 0, '');
    Exit;
  end;
  mCommit := PermalinkCommit(ALine, AStart);
  if mCommit <> '' then
  begin
    Add(TAtlasMentionKind.Permalink, mUnitName, '', mFrom, mTo, mCommit);
  end
  else
  begin
    Add(TAtlasMentionKind.FileLine, mUnitName, '', mFrom, mTo, '');
  end;
end;

procedure TMentionScanner.EvaluateSymbol(const AToken: string);
var
  mParts: TArray<string>;
  mEntry: TAtlasMentionSymbol;
begin
  mParts := AToken.Split(['.']);
  if (Length(mParts) >= 2) and FIndex.FindSymbol(mParts[0] + '.' + mParts[1], mEntry) then
  begin
    Add(TAtlasMentionKind.Method, mEntry.UnitName, mEntry.Symbol, mEntry.Line, mEntry.Line, '');
  end
  else if FIndex.FindSymbol(mParts[0], mEntry) then
  begin
    Add(TAtlasMentionKind.ClassName, mEntry.UnitName, mEntry.Symbol, mEntry.Line, mEntry.Line, '');
  end;
end;

{ TAtlasIssueMentions }

class function TAtlasIssueMentions.Find(AIndex: TAtlasMentionIndex; const AIssue: TAtlasIssueText):
  TArray<TAtlasIssueMention>;
begin
  Result := FindAll(AIndex, [AIssue]);
end;

class function TAtlasIssueMentions.FindAll(AIndex: TAtlasMentionIndex; const AIssues: TArray<TAtlasIssueText>):
  TArray<TAtlasIssueMention>;
var
  mFound: TList<TAtlasIssueMention>;
  mScanner: TMentionScanner;
  mIssue: TAtlasIssueText;
begin
  mFound := TList<TAtlasIssueMention>.Create;
  try
    for mIssue in AIssues do
    begin
      mScanner := TMentionScanner.Create(AIndex, mIssue.Key, mFound);
      try
        mScanner.ScanText(mIssue.Title);
        mScanner.ScanText(mIssue.Body);
      finally
        mScanner.Free;
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TAtlasIssueMentions.ForUnit(const AMentions: TArray<TAtlasIssueMention>; const AUnitName: string):
  TArray<TAtlasIssueMention>;
var
  mMention: TAtlasIssueMention;
  mCount: Integer;
begin
  SetLength(Result, Length(AMentions));
  mCount := 0;
  for mMention in AMentions do
  begin
    if SameText(mMention.UnitName, AUnitName) then
    begin
      Result[mCount] := mMention;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasIssueMentions.IssueKeys(const AMentions: TArray<TAtlasIssueMention>): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mKeys: TList<string>;
  mMention: TAtlasIssueMention;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  mKeys := TList<string>.Create;
  try
    for mMention in AMentions do
    begin
      if mSeen.TryAdd(AnsiLowerCase(mMention.IssueKey), True) then
      begin
        mKeys.Add(mMention.IssueKey);
      end;
    end;
    Result := mKeys.ToArray;
  finally
    mKeys.Free;
    mSeen.Free;
  end;
end;

class function TAtlasIssueMentions.Marks(const AMentions: TArray<TAtlasIssueMention>; const AUnitName: string;
  AMinimum: TAtlasMentionPrecision): TArray<TAtlasMentionMark>;
var
  mSlots: TDictionary<Integer, Integer>;
  mSeen: TDictionary<string, Boolean>;
  mMention: TAtlasIssueMention;
  mSlot, mCount: Integer;
begin
  Result := nil;
  mSlots := TDictionary<Integer, Integer>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMention in ForUnit(AMentions, AUnitName) do
    begin
      if (mMention.Line <= 0) or (PrecisionOf(mMention.Kind) < AMinimum)
        or not mSeen.TryAdd(IntToStr(mMention.Line) + '|' + AnsiLowerCase(mMention.IssueKey), True) then
      begin
        Continue;
      end;
      if not mSlots.TryGetValue(mMention.Line, mSlot) then
      begin
        mSlot := Length(Result);
        SetLength(Result, mSlot + 1);
        Result[mSlot].Line := mMention.Line;
        mSlots.Add(mMention.Line, mSlot);
      end;
      mCount := Length(Result[mSlot].Keys);
      SetLength(Result[mSlot].Keys, mCount + 1);
      Result[mSlot].Keys[mCount] := mMention.IssueKey;
    end;
  finally
    mSeen.Free;
    mSlots.Free;
  end;
  TArray.Sort<TAtlasMentionMark>(Result, TComparer<TAtlasMentionMark>.Construct(
    function(const ALeft, ARight: TAtlasMentionMark): Integer
    begin
      Result := ALeft.Line - ARight.Line;
    end));
end;

class function TAtlasIssueMentions.PrecisionOf(AKind: TAtlasMentionKind): TAtlasMentionPrecision;
begin
  Result := TAtlasMentionPrecision.UnitName;
  case AKind of
    TAtlasMentionKind.UnitName:
      Result := TAtlasMentionPrecision.UnitName;
    TAtlasMentionKind.ClassName, TAtlasMentionKind.Method:
      Result := TAtlasMentionPrecision.Symbol;
    TAtlasMentionKind.FileLine, TAtlasMentionKind.Permalink:
      Result := TAtlasMentionPrecision.Line;
  end;
end;

end.
