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
///   Methode unbekannt, die Klasse aber bekannt, zählt die Klasse. Davor darf die
///   Unit stehen („Shop.Kasse.TKasse.Buchen“, so nennt sie eine Zugriffsverletzung).
///   Die Nennung trägt den Namen so, wie ihn eine Kopfzeile ergibt
///   (Atlas.IDE.Tracker.Issues.Internals.MentionHeads): von „TOuter.TInner.Run“ „TInner.Run“.
/// - Feste Filter: Textbaustein-Units („*.Strings“) nennt fast jedes Issue aus
///   der Vorlage, ohne sie ändern zu wollen; Codeblöcke unter einer Überschrift
///   mit dem Wort aus cMockupHeading zeigen Entwürfe mit erfundenen Dateien und
///   Zeilen. Beide würden sonst an vielen Units dauerhaft Hinweise erzeugen.
/// - Je Issue wird jede Nennung nur einmal geliefert. ForUnit und IssueKeys
///   ordnen die Nennungen einer Unit zu; Marken an Klassen und Methoden bildet
///   Atlas.IDE.Tracker.Issues.Internals.MentionBook.
/// - Extract kürzt ein Issue auf die Namen darin: Nur dieser Auszug bleibt im
///   Speicher und auf der Platte, der Text des Issues nicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Mentions;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Eintrag des Symbolindex; Ambiguous, wenn mehrere Units das Symbol enthalten.</summary>
  TAtlasMentionSymbol = record
    UnitName: string;
    Symbol: string;
    /// <summary>ClassName oder Method.</summary>
    Kind: TAtlasMentionKind;
    Ambiguous: Boolean;
  end;

  /// <summary>Units und Symbole des Projekts (Groß-/Kleinschreibung egal).</summary>
  TAtlasMentionIndex = class
  strict private
    FUnits: TDictionary<string, string>;
    /// <summary>Datei je Unit in Kleinschreibung.</summary>
    FFiles: TDictionary<string, string>;
    FSymbols: TDictionary<string, TAtlasMentionSymbol>;
  public
    /// <summary>Leerer Index.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Unit AUnitName mit ihrer Datei AFileName ('' = unbekannt) in den Index aufnehmen.</summary>
    procedure AddUnit(const AUnitName, AFileName: string);
    /// <summary>Nur die Datei AFileName der Unit AUnitName merken; ihr Name zählt damit noch nicht als Nennung.
    /// </summary>
    procedure AddFile(const AUnitName, AFileName: string);
    /// <summary>ASymbol („TKlasse“, „TKlasse.Methode“ oder verschachtelt) der Unit AUnitName aufnehmen; AKind:
    /// ClassName oder Method.</summary>
    procedure AddSymbol(const AUnitName, ASymbol: string; AKind: TAtlasMentionKind);
    /// <summary>Unit mit dem Namen AName (ohne „.pas“).</summary>
    function FindUnit(const AName: string; out AUnitName: string): Boolean;
    /// <summary>Datei der Unit AUnitName; '' unbekannt.</summary>
    function FileOf(const AUnitName: string): string;
    /// <summary>Eindeutig zugeordnetes Symbol ASymbol.</summary>
    function FindSymbol(const ASymbol: string; out AEntry: TAtlasMentionSymbol): Boolean;
  end;

  TAtlasIssueMentions = class
  public
    /// <summary>Nennungen in Titel, Beschreibung und Kommentaren von AIssue, je Nennung einmal.</summary>
    class function Find(AIndex: TAtlasMentionIndex; const AIssue: TAtlasIssueText): TArray<TAtlasIssueMention>;
      static;
    /// <summary>Auszug von AIssue: Kennung, Titel und als Beschreibung nur die Namen darin, je Zeile einer. Find
    /// liefert für ihn dasselbe wie für das ganze Issue; nur er kommt auf die Platte.</summary>
    class function Extract(const AIssue: TAtlasIssueText): TAtlasIssueText; static;
    /// <summary>Namen in AIssues, die ein Index für Find kennen muss (Units, Klassen, „TKlasse.Methode“, auch
    /// verschachtelt), jeder einmal.</summary>
    class function Candidates(const AIssues: TArray<TAtlasIssueText>): TArray<string>; static;
    /// <summary>Alle Nennungen in AIssues.</summary>
    class function FindAll(AIndex: TAtlasMentionIndex; const AIssues: TArray<TAtlasIssueText>):
      TArray<TAtlasIssueMention>; static;
    /// <summary>Nennungen der Unit AUnitName.</summary>
    class function ForUnit(const AMentions: TArray<TAtlasIssueMention>; const AUnitName: string):
      TArray<TAtlasIssueMention>; static;
    /// <summary>Kennungen ohne Doppelte in der Reihenfolge des Auftretens.</summary>
    class function IssueKeys(const AMentions: TArray<TAtlasIssueMention>): TArray<string>; static;
    /// <summary>Genauigkeit einer Nennung der Art AKind; Zeilen ohne Commit gelten nur für die Unit.</summary>
    class function PrecisionOf(AKind: TAtlasMentionKind): TAtlasMentionPrecision; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Text.Chars,
  Atlas.IDE.Tracker.Issues.Internals.MentionHeads;

const
  cPasExtension = '.pas';
  cTemplateUnitSuffix = '.Strings';
  cMockupHeading = 'mockup';
  cBlobPath = '/blob/';
  /// <summary>Kürzeste Kennung eines Commits (Kurzform von GitHub); kürzere Wörter wie „cafe“ sind Branches.</summary>
  cMinCommit = 7;
  /// <summary>Größere Zeilenangaben werden nicht weiter gelesen (kein Überlauf).</summary>
  cMaxLineNumber = 100000000;
  /// <summary>Kürzester Typname: Vorsilbe und ein Zeichen.</summary>
  cMinTypeName = 2;

type
  /// <summary>Ein Name in einem Issue-Text, der eine Unit oder ein Symbol sein kann.</summary>
  TMentionToken = record
    /// <summary>Name, bei Dateien ohne „.pas“.</summary>
    Name: string;
    /// <summary>Als Datei genannt („Kasse.pas“).</summary>
    IsFile: Boolean;
    /// <summary>Erste genannte Zeile einer Datei; 0 ohne.</summary>
    Line: Integer;
    /// <summary>Letzte genannte Zeile; ohne Bereich gleich Line.</summary>
    LineTo: Integer;
    /// <summary>Commit eines Permalinks mit Zeile; sonst ''.</summary>
    Commit: string;
    /// <summary>Der Name mit Zeilen und Commit so, dass ein Leser denselben Eintrag daraus liest.</summary>
    function AsText: string;
  end;

  /// <summary>Zerlegt die Texte eines Issues in Namen; die Ableitung verwertet sie.</summary>
  TMentionReader = class abstract
  strict private
    /// <summary>Innerhalb eines Codeblocks.</summary>
    FInFence: Boolean;
    /// <summary>Unter einer Überschrift für Entwürfe.</summary>
    FInMockup: Boolean;
    /// <summary>Gehört ALine zu einem Entwurf oder ist sie ein Zaun? Führt den Zustand mit.</summary>
    function SkipsLine(const ALine: string): Boolean;
    /// <summary>Sucht die Namen in ALine.</summary>
    procedure ScanLine(const ALine: string);
    /// <summary>Wertet den Namen von AStart bis vor AStop aus.</summary>
    procedure Evaluate(const ALine: string; AStart, AStop: Integer);
    /// <summary>Liest einen Text; Codeblöcke und Entwürfe gelten nur in ihm.</summary>
    procedure ScanText(const AText: string);
  strict protected
    /// <summary>Verwertet einen Namen.</summary>
    procedure Take(const AToken: TMentionToken); virtual; abstract;
  public
    /// <summary>Liest Titel, Beschreibung und Kommentare von AIssue.</summary>
    procedure Scan(const AIssue: TAtlasIssueText);
  end;

  /// <summary>Sucht die Namen eines Issues im Index; je Nennung ein Eintrag.</summary>
  TMentionScanner = class(TMentionReader)
  strict private
    /// <summary>Units und Symbole des Projekts.</summary>
    FIndex: TAtlasMentionIndex;
    /// <summary>Kennung des gelesenen Issues.</summary>
    FIssueKey: string;
    /// <summary>Ziel der Nennungen.</summary>
    FFound: TList<TAtlasIssueMention>;
    /// <summary>Schon gemeldete Nennungen.</summary>
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Meldet eine Nennung, wenn sie neu ist und keine Textbaustein-Unit betrifft.</summary>
    procedure Add(AKind: TAtlasMentionKind; const AUnitName, ASymbol: string; const AToken: TMentionToken);
    /// <summary>Datei: Unit, Zeile oder Permalink.</summary>
    procedure TakeFile(const AToken: TMentionToken);
    /// <summary>Längstes bekanntes Symbol, mit dem AName beginnt.</summary>
    function FindPrefix(const AName: string; out AEntry: TAtlasMentionSymbol): Boolean;
    /// <summary>Längstes bekanntes Symbol in AName, mit oder ohne seine Unit davor.</summary>
    function FindSymbol(const AName: string; out AEntry: TAtlasMentionSymbol): Boolean;
    /// <summary>„TKlasse.Methode“ oder „TKlasse“, auch verschachtelt.</summary>
    procedure TakeSymbol(const AName: string);
  strict protected
    /// <inheritdoc/>
    procedure Take(const AToken: TMentionToken); override;
  public
    /// <summary>Leser für das Issue AIssueKey, der in AFound schreibt.</summary>
    constructor Create(AIndex: TAtlasMentionIndex; const AIssueKey: string; AFound: TList<TAtlasIssueMention>);
    /// <summary>Gibt die Merkliste frei.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Sammelt Namen in ihrer Reihenfolge, jeden einmal.</summary>
  TMentionCollector = class(TMentionReader)
  strict private
    /// <summary>Mit Zeilen und Commit (Auszug) statt der Namen, die der Index kennen muss.</summary>
    FWithLines: Boolean;
    /// <summary>Gesammelte Texte.</summary>
    FTexts: TList<string>;
    /// <summary>Schon gesammelte Texte in Kleinschreibung.</summary>
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Nimmt AText auf, wenn er neu ist.</summary>
    procedure Add(const AText: string);
    /// <summary>Nimmt AName und alle seine Anfänge bis zu einem Punkt auf, die längsten zuerst.</summary>
    procedure AddPrefixes(const AName: string);
  strict protected
    /// <inheritdoc/>
    procedure Take(const AToken: TMentionToken); override;
  public
    /// <summary>AWithLines: Auszug eines Issues; sonst Namen für den Index.</summary>
    constructor Create(AWithLines: Boolean);
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Alle gesammelten Texte.</summary>
    function Texts: TArray<string>;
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

/// <summary>Ist AText die Kennung eines Commits? Branches und Tags nicht: Ihr Stand wandert, die Zeile auch.</summary>
function IsCommit(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := Length(AText) >= cMinCommit;
  for mChar in AText do
  begin
    Result := Result and CharInSet(mChar, ['0'..'9', 'a'..'f', 'A'..'F']);
  end;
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
  if not IsCommit(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Sieht AName nach einem Typnamen aus (T, I oder E, danach groß: TKasse, IStore, EFehler)? Wörter wie
/// „Titel“ und „Ein“ nicht.</summary>
function LooksLikeType(const AName: string): Boolean;
begin
  Result := (Length(AName) >= cMinTypeName) and CharInSet(AName[1], ['T', 'I', 'E'])
    and CharInSet(AName[2], ['A'..'Z', '_']);
end;

/// <summary>AName (mit Punkt) ohne seinen letzten Teil.</summary>
function WithoutLastPart(const AName: string): string;
begin
  Result := AName.Substring(0, AName.LastIndexOf('.'));
end;

/// <summary>Unit mit Textbausteinen, die fast jedes Issue aus der Vorlage nennt?</summary>
function IsTemplateUnit(const AUnitName: string): Boolean;
begin
  Result := EndsText(cTemplateUnitSuffix, AUnitName);
end;

{ TAtlasMentionIndex }

constructor TAtlasMentionIndex.Create;
begin
  inherited Create;
  FUnits := TDictionary<string, string>.Create;
  FFiles := TDictionary<string, string>.Create;
  FSymbols := TDictionary<string, TAtlasMentionSymbol>.Create;
end;

destructor TAtlasMentionIndex.Destroy;
begin
  FSymbols.Free;
  FFiles.Free;
  FUnits.Free;
  inherited Destroy;
end;

procedure TAtlasMentionIndex.AddUnit(const AUnitName, AFileName: string);
begin
  FUnits.AddOrSetValue(AnsiLowerCase(AUnitName), AUnitName);
  AddFile(AUnitName, AFileName);
end;

procedure TAtlasMentionIndex.AddFile(const AUnitName, AFileName: string);
begin
  FFiles.AddOrSetValue(AnsiLowerCase(AUnitName), AFileName);
end;

function TAtlasMentionIndex.FileOf(const AUnitName: string): string;
begin
  if not FFiles.TryGetValue(AnsiLowerCase(AUnitName), Result) then
  begin
    Result := '';
  end;
end;

procedure TAtlasMentionIndex.AddSymbol(const AUnitName, ASymbol: string; AKind: TAtlasMentionKind);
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
    mEntry.Kind := AKind;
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

{ TMentionToken }

function TMentionToken.AsText: string;
begin
  Result := Name;
  if not IsFile then
  begin
    Exit;
  end;
  Result := Result + cPasExtension;
  if Line > 0 then
  begin
    Result := Result + Format('#L%d-L%d', [Line, LineTo]);
  end;
  if Commit <> '' then
  begin
    Result := cBlobPath + Commit + '/' + Result;
  end;
end;

{ TMentionReader }

procedure TMentionReader.Scan(const AIssue: TAtlasIssueText);
var
  mComment: string;
begin
  ScanText(AIssue.Title);
  ScanText(AIssue.Body);
  for mComment in AIssue.Comments do
  begin
    ScanText(mComment);
  end;
end;

procedure TMentionReader.ScanText(const AText: string);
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

function TMentionReader.SkipsLine(const ALine: string): Boolean;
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

procedure TMentionReader.ScanLine(const ALine: string);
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

procedure TMentionReader.Evaluate(const ALine: string; AStart, AStop: Integer);
var
  mToken: TMentionToken;
begin
  mToken := Default(TMentionToken);
  mToken.Name := Copy(ALine, AStart, AStop - AStart);
  mToken.IsFile := EndsText(cPasExtension, mToken.Name);
  if mToken.IsFile then
  begin
    SetLength(mToken.Name, Length(mToken.Name) - Length(cPasExtension));
    ReadLineSuffix(ALine, AStop, mToken.Line, mToken.LineTo);
    if mToken.Line > 0 then
    begin
      mToken.Commit := PermalinkCommit(ALine, AStart);
    end;
  end;
  if mToken.IsFile or (Pos('.', mToken.Name) > 0) or LooksLikeType(mToken.Name) then
  begin
    Take(mToken);
  end;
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

procedure TMentionScanner.Add(AKind: TAtlasMentionKind; const AUnitName, ASymbol: string;
  const AToken: TMentionToken);
var
  mMention: TAtlasIssueMention;
  mKey: string;
begin
  if IsTemplateUnit(AUnitName) then
  begin
    Exit;
  end;
  mKey := Format('%d|%s|%s|%d|%d|%s', [Ord(AKind), AnsiLowerCase(AUnitName), AnsiLowerCase(ASymbol), AToken.Line,
    AToken.LineTo, AToken.Commit]);
  if not FSeen.TryAdd(mKey, True) then
  begin
    Exit;
  end;
  mMention.IssueKey := FIssueKey;
  mMention.Kind := AKind;
  mMention.UnitName := AUnitName;
  mMention.Symbol := ASymbol;
  mMention.Line := AToken.Line;
  mMention.LineTo := AToken.LineTo;
  mMention.Commit := AToken.Commit;
  FFound.Add(mMention);
end;

procedure TMentionScanner.Take(const AToken: TMentionToken);
var
  mUnitName: string;
begin
  if AToken.IsFile then
  begin
    TakeFile(AToken);
  end
  else if (Pos('.', AToken.Name) > 0) and FIndex.FindUnit(AToken.Name, mUnitName) then
  begin
    Add(TAtlasMentionKind.UnitName, mUnitName, '', AToken);
  end
  else
  begin
    TakeSymbol(AToken.Name);
  end;
end;

procedure TMentionScanner.TakeFile(const AToken: TMentionToken);
var
  mUnitName: string;
  mKind: TAtlasMentionKind;
begin
  if not FIndex.FindUnit(AToken.Name, mUnitName) then
  begin
    Exit;
  end;
  mKind := TAtlasMentionKind.UnitName;
  if AToken.Commit <> '' then
  begin
    mKind := TAtlasMentionKind.Permalink;
  end
  else if AToken.Line > 0 then
  begin
    mKind := TAtlasMentionKind.FileLine;
  end;
  Add(mKind, mUnitName, '', AToken);
end;

function TMentionScanner.FindPrefix(const AName: string; out AEntry: TAtlasMentionSymbol): Boolean;
var
  mName: string;
begin
  mName := AName;
  Result := FIndex.FindSymbol(mName, AEntry);
  while not Result and (Pos('.', mName) > 0) do
  begin
    mName := WithoutLastPart(mName);
    Result := FIndex.FindSymbol(mName, AEntry);
  end;
end;

function TMentionScanner.FindSymbol(const AName: string; out AEntry: TAtlasMentionSymbol): Boolean;
var
  mRest: string;
  mDot: Integer;
begin
  Result := FindPrefix(AName, AEntry);
  mDot := Pos('.', AName);
  while not Result and (mDot > 0) do
  begin
    mRest := AName.Substring(mDot);
    // Nur hinter der eigenen Unit: „Anderes.TKasse“ meint eine andere Klasse.
    Result := LooksLikeType(mRest) and FindPrefix(mRest, AEntry) and
      SameText(AEntry.UnitName, Copy(AName, 1, mDot - 1));
    mDot := PosEx('.', AName, mDot + 1);
  end;
end;

procedure TMentionScanner.TakeSymbol(const AName: string);
var
  mEntry: TAtlasMentionSymbol;
  mSymbol: string;
begin
  if not FindSymbol(AName, mEntry) then
  begin
    Exit;
  end;
  mSymbol := mEntry.Symbol.Substring(mEntry.Symbol.LastIndexOf('.') + 1);
  if mEntry.Kind = TAtlasMentionKind.Method then
  begin
    mSymbol := TAtlasMentionHeads.MemberOf(mEntry.Symbol);
  end;
  Add(mEntry.Kind, mEntry.UnitName, mSymbol, Default(TMentionToken));
end;

{ TMentionCollector }

constructor TMentionCollector.Create(AWithLines: Boolean);
begin
  inherited Create;
  FWithLines := AWithLines;
  FTexts := TList<string>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TMentionCollector.Destroy;
begin
  FSeen.Free;
  FTexts.Free;
  inherited Destroy;
end;

procedure TMentionCollector.Add(const AText: string);
begin
  if FSeen.TryAdd(AnsiLowerCase(AText), True) then
  begin
    FTexts.Add(AText);
  end;
end;

procedure TMentionCollector.AddPrefixes(const AName: string);
var
  mName: string;
begin
  mName := AName;
  Add(mName);
  while Pos('.', mName) > 0 do
  begin
    mName := WithoutLastPart(mName);
    Add(mName);
  end;
end;

procedure TMentionCollector.Take(const AToken: TMentionToken);
var
  mRest: string;
  mDot: Integer;
begin
  if FWithLines then
  begin
    Add(AToken.AsText);
    Exit;
  end;
  Add(AToken.Name);
  if AToken.IsFile then
  begin
    Exit;
  end;
  if LooksLikeType(AToken.Name) then
  begin
    AddPrefixes(AToken.Name);
  end;
  // Vor der Klasse kann ihre Unit stehen, auch eine wie „ERP.Kasse“; welcher Teil die Klasse ist, weiß erst der Index.
  mDot := Pos('.', AToken.Name);
  while mDot > 0 do
  begin
    mRest := AToken.Name.Substring(mDot);
    if LooksLikeType(mRest) then
    begin
      AddPrefixes(mRest);
    end;
    mDot := PosEx('.', AToken.Name, mDot + 1);
  end;
end;

function TMentionCollector.Texts: TArray<string>;
begin
  Result := FTexts.ToArray;
end;

{ TAtlasIssueMentions }

class function TAtlasIssueMentions.Find(AIndex: TAtlasMentionIndex; const AIssue: TAtlasIssueText):
  TArray<TAtlasIssueMention>;
begin
  Result := FindAll(AIndex, [AIssue]);
end;

class function TAtlasIssueMentions.Extract(const AIssue: TAtlasIssueText): TAtlasIssueText;
var
  mCollector: TMentionCollector;
begin
  mCollector := TMentionCollector.Create(True);
  try
    mCollector.Scan(AIssue);
    Result := TAtlasIssueText.Create(AIssue.Key, AIssue.Title, string.Join(#10, mCollector.Texts));
  finally
    mCollector.Free;
  end;
end;

class function TAtlasIssueMentions.Candidates(const AIssues: TArray<TAtlasIssueText>): TArray<string>;
var
  mCollector: TMentionCollector;
  mIssue: TAtlasIssueText;
begin
  mCollector := TMentionCollector.Create(False);
  try
    for mIssue in AIssues do
    begin
      mCollector.Scan(mIssue);
    end;
    Result := mCollector.Texts;
  finally
    mCollector.Free;
  end;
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
        mScanner.Scan(mIssue);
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

class function TAtlasIssueMentions.PrecisionOf(AKind: TAtlasMentionKind): TAtlasMentionPrecision;
begin
  Result := TAtlasMentionPrecision.UnitName;
  case AKind of
    TAtlasMentionKind.UnitName, TAtlasMentionKind.FileLine:
      Result := TAtlasMentionPrecision.UnitName;
    TAtlasMentionKind.ClassName, TAtlasMentionKind.Method:
      Result := TAtlasMentionPrecision.Symbol;
    TAtlasMentionKind.Permalink:
      Result := TAtlasMentionPrecision.Line;
  end;
end;

end.
