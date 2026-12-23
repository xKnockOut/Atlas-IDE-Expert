/// <summary>Suche im Verlauf (#2289): Commits, in denen ein Text dazukam oder verschwand, über git log -S bzw. -G, mit
/// Vorkommen je Commit und Datei.</summary>
/// <remarks>
/// Suche im Verlauf (#2289): Commits, in denen ein Text dazukam oder verschwand (git „pickaxe“).
///
///   git rev-list (--no-merges | --first-parent) (HEAD | &lt;Commit&gt;)
///   git -c log.showroot=true log --follow -M --name-status --format=%x1e%H (--no-merges | --first-parent -m)
///       (HEAD | &lt;Commit&gt;) -- &lt;Pfad&gt;
///   git -c core.quotepath=false -c log.follow=false -c log.showroot=true log --no-walk=unsorted
///       [--first-parent -m] --format=&lt;TSymbolCommits.cLineLogFormat&gt; -M (-p --unified=0 | --name-status)
///       &lt;TSymbolCommits.PatchOptions&gt;
///       (-S&lt;Text&gt; | --pickaxe-regex -S\b&lt;Text&gt;\b | -G&lt;Muster&gt;) [--regexp-ignore-case]
///       &lt;Commits eines Stücks&gt; [-- &lt;Pfad&gt; …]
///
/// Zuerst die Liste der Commits, dann ihr Unterschied in Stücken (TTextHistoryScan): So steht fest, wie viele
/// Commits geprüft sind, und eine Zeitgrenze lässt das bisherige Ergebnis stehen. Merges haben ohne --first-parent
/// keinen Unterschied, sie fallen deshalb weg; mit --first-parent zählt der Unterschied zur ersten Elternlinie (-m).
/// Zu einer Datei folgt die Liste ihren Umbenennungen; jedes Stück sucht unter allen Namen, die sie darin hatte. So
/// sieht git die Umbenennung selbst und zeigt sie nicht als neue Datei. OfFile lässt danach nur die Datei stehen, die
/// im jeweiligen Commit so hieß: Den alten Namen kann später eine andere Unit tragen. Feste Einstellungen (-c) gehen
/// der .gitconfig des Benutzers vor.
///
/// Suchtext und Pfad sind je ein Argument: der Text hängt an -S bzw. -G, der Pfad steht hinter "--"; beide liest
/// git nie als Option. Gezählt wird im Unterschied jedes Commits je Datei: Vorkommen in "+"-Zeilen sind
/// hinzugefügt, in "-"-Zeilen entfernt. Kopfzeilen ("--- a/…", "+++ b/…") gelten nur bis zum ersten "@@" einer
/// Datei, damit eine entfernte Zeile "-- x" (im Unterschied "--- x") mitzählt.
///
/// Ganzes Wort: kein Bezeichnerzeichen neben dem Treffer, wie in der Suchleiste. git bekommt dafür POSIX-ERE mit \b
/// bzw. neben einem Satzzeichen \B (GNU-Erweiterungen, die auch das git für Windows kennt). Regex: TRegEx beim Zählen,
/// übersetzt für git (TGitRegex); was git nicht kennt, nennt Rejection.
///
/// Umlaute im Suchtext: git vergleicht Bytes und bekommt ihn als UTF-8, in einer ANSI-Unit steht je Umlaut aber ein
/// einzelnes Byte. Zu solchen Texten läuft deshalb über dieselben Commits ein zweiter Aufruf (BytesArguments):
///
///   git … log --no-walk=unsorted … -p --unified=0 … -G&lt;Muster aus TGitRegex, je Umlaut beliebige Bytes&gt; …
///
/// mit LC_ALL=C, damit git einzelne Bytes vergleicht. Er nennt zu viele Commits; EvaluateBytes zählt im dekodierten
/// Unterschied genau und lässt die ohne Treffer weg, AddMissing ergänzt damit das Ergebnis des ersten Aufrufs. -G statt
/// -S, weil das lose Muster auch auf „Grüße“ passt: Aus „Größe“ geworden, bliebe die Zahl der Vorkommen für -S gleich.
/// Der erste Aufruf bleibt: Nur -S findet den Text in Binärdateien, und was er findet, hängt nicht vom zweiten
/// ab.</remarks>
unit Atlas.Common.History.TextSearch;

interface

uses
  System.SysUtils,
  Atlas.Common.History.Contract;

type
  TTextHistory = class
  public const
    /// <summary>Vorgabe für TTextHistoryQuery.Limit.</summary>
    cDefaultLimit = 50;
    /// <summary>Höchster Wert für TTextHistoryQuery.Limit.</summary>
    cMaxLimit = 200;
  public
    /// <summary>Taugt AQuery für git: Text ohne Zeilenumbruch, Limit 1 bis cMaxLimit, Start leer oder eine
    /// Commit-Kennung, Skip ab 0.</summary>
    class function Valid(const AQuery: TTextHistoryQuery): Boolean; static;
    /// <summary>Warum sich der reguläre Ausdruck von AQuery nicht suchen lässt: ungültig oder für git nicht
    /// übersetzbar; '' ohne Hindernis.</summary>
    class function Rejection(const AQuery: TTextHistoryQuery): string; static;
    /// <summary>Argumente für git (ohne Programm): die zu prüfenden Commits, neueste zuerst; leer bei ungültiger
    /// Anfrage.</summary>
    class function RevisionArguments(const AQuery: TTextHistoryQuery): TArray<string>; static;
    /// <summary>Commits aus der Ausgabe AText zu RevisionArguments, bei einem Pfad mit dem Namen der Datei in jedem
    /// Commit.</summary>
    class function ParseRevisions(const AQuery: TTextHistoryQuery;
      const AText: string): TArray<TTextHistoryRevision>; static;
    /// <summary>Argumente für git log (ohne Programm) über die Commits ARevisions wie im Kopf der Unit; leer bei
    /// ungültiger Anfrage. ANamesOnly: statt des Unterschieds nur die Dateien.</summary>
    class function LogArguments(const AQuery: TTextHistoryQuery; const ARevisions: TArray<TTextHistoryRevision>;
      ANamesOnly: Boolean): TArray<string>; static;
    /// <summary>Wie LogArguments, aber mit einem losen Muster, das den Suchtext auch in ANSI-Units trifft; für git mit
    /// LC_ALL=C und EvaluateBytes. Leer, wenn der Suchtext nur ASCII enthält oder sich kein Muster bilden
    /// lässt.</summary>
    class function BytesArguments(const AQuery: TTextHistoryQuery;
      const ARevisions: TArray<TTextHistoryRevision>): TArray<string>; static;
    /// <summary>Hängt es von der Kodierung einer Unit ab, ob git den Suchtext findet (Umlaute)?</summary>
    class function DependsOnEncoding(const AQuery: TTextHistoryQuery): Boolean; static;
    /// <summary>Auswahl der Commits für AText als ganzes Wort: --pickaxe-regex und -S mit Wortgrenzen.</summary>
    class function WordArguments(const AText: string): TArray<string>; static;
    /// <summary>Auswahl der Commits, die eine Zeile mit AText als ganzem Wort ändern (-G mit Wortgrenzen), auch
    /// wenn die Zahl der Vorkommen gleich bleibt.</summary>
    class function ChangedLineArguments(const AText: string): TArray<string>; static;
    /// <summary>Vorkommen des Suchtexts in ALine nach Modus und Groß/klein; 0 bei einem ungültigen oder zu
    /// aufwendigen Muster.</summary>
    class function Count(const ALine: string; const AQuery: TTextHistoryQuery): Integer; static;
    /// <summary>Vorkommen je Commit und Datei aus den Unterschieden von git log -p. Bei einem regulären Ausdruck
    /// fehlen Commits ohne gezähltes Vorkommen: git wählt mit dem übersetzten Muster etwas großzügiger aus.</summary>
    class function Evaluate(const ACommits: TArray<TSymbolLineCommit>;
      const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>; static;
    /// <summary>Wie Evaluate zur Ausgabe von BytesArguments: nur Dateien, in denen sich die Zahl der Vorkommen geändert
    /// hat, bei einem regulären Ausdruck die mit Vorkommen; Commits ohne eine solche fehlen.</summary>
    class function EvaluateBytes(const ACommits: TArray<TSymbolLineCommit>;
      const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>; static;
    /// <summary>ACommits, ergänzt um die Commits und Dateien aus AFurther, die dort fehlen, in der Reihenfolge von
    /// ARevisions. Beide Listen stehen schon in dieser Reihenfolge.</summary>
    class function AddMissing(const ACommits, AFurther: TArray<TTextHistoryCommit>;
      const ARevisions: TArray<TTextHistoryRevision>): TArray<TTextHistoryCommit>; static;
    /// <summary>Commits aus git log --name-status (LogArguments mit ANamesOnly): Dateien ohne Zahlen, Uncounted.
    /// </summary>
    class function EvaluateNames(const ACommits: TArray<TSymbolLineCommit>): TArray<TTextHistoryCommit>; static;
    /// <summary>ACommits nur mit der Datei, die nach ARevisions gesucht wird; Commits, die nur eine andere Datei
    /// dieses Namens betreffen, fehlen. Ohne Pfad in ARevisions unverändert.</summary>
    class function OfFile(const ACommits: TArray<TTextHistoryCommit>;
      const ARevisions: TArray<TTextHistoryRevision>): TArray<TTextHistoryCommit>; static;
    /// <summary>Index des jüngsten Commits mit mehr entfernten als hinzugefügten Vorkommen; -1 ohne.</summary>
    class function LastRemoved(const ACommits: TArray<TTextHistoryCommit>): Integer; static;
    /// <summary>APath (relativ zu ABase oder absolut; '' = ganzes Repository) relativ zu AVcsRoot mit "/".
    /// False außerhalb von AVcsRoot.</summary>
    class function RepositoryPath(const AVcsRoot, ABase, APath: string; out ARelative: string): Boolean; static;
    /// <summary>APath in der Schreibweise des Repositorys: git unterscheidet Groß und klein, Windows nicht. AListing:
    /// Ausgabe von git ls-files zu APath ohne Rücksicht auf Groß/klein. Unverändert, wenn es ihn so gibt, gar nicht
    /// oder in mehreren Schreibweisen.</summary>
    class function PathInRepository(const APath, AListing: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.RegularExpressionsCore,
  System.Generics.Collections,
  Atlas.Text.Chars,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.History.Commits,
  Atlas.Common.History.GitRegex,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTextSearchText = (InvalidPattern, UnknownToGit);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TTextSearchText] of TAtlasText = (
    (De: 'Ungültiger regulärer Ausdruck: '; En: 'Invalid regular expression: '),
    (De: 'Der reguläre Ausdruck geht im Verlauf nicht, git kennt diese Stelle nicht: ';
     En: 'The regular expression does not work in the history, git does not know this part: '));
  /// <summary>Option für die erste Elternlinie, in rev-list wie in log.</summary>
  cFirstParent = '--first-parent';
  /// <summary>--format für die Liste zu einer Datei: Satz (#$1E) und Commit, danach die geänderten Dateien.</summary>
  cRevisionFormat = '%x1e%H';

/// <summary>AText als ganzes Wort in POSIX-ERE: \b neben einem Bezeichnerzeichen, neben einem Satzzeichen \B. Beides
/// heißt dort, dass außen kein Bezeichnerzeichen steht.</summary>
function WordPattern(const AText: string): string;
begin
  Result := IfThen(TTextChars.IsIdentChar(TTextChars.CharAt(AText, 1)), '\b', '\B') + TGitRegex.Escape(AText) +
    IfThen(TTextChars.IsIdentChar(TTextChars.CharAt(AText, Length(AText))), '\b', '\B');
end;

/// <summary>Regulärer Ausdruck APattern für git; '' wenn er sich nicht übersetzen lässt.</summary>
function GitPattern(const APattern: string): string;
var
  mRejected: string;
begin
  if not TGitRegex.TryTranslate(APattern, Result, mRejected) then
  begin
    Result := '';
  end;
end;

/// <summary>Auswahl der Commits für git: -S, -S mit Wortgrenzen oder -G.</summary>
function PickaxeArguments(const AQuery: TTextHistoryQuery): TArray<string>;
begin
  Result := nil;
  case AQuery.Mode of
    TTextHistoryMode.Text:
      Result := ['-S' + AQuery.Text];
    TTextHistoryMode.Word:
      Result := TTextHistory.WordArguments(AQuery.Text);
    TTextHistoryMode.Regex:
      Result := ['-G' + GitPattern(AQuery.Text)];
  end;
end;

/// <summary>Loses Muster zu AQuery für git mit LC_ALL=C; '' wenn sich keins bilden lässt. Ohne Wortgrenzen: Ein Umlaut
/// ist dort kein Bezeichnerzeichen.</summary>
function BytesPattern(const AQuery: TTextHistoryQuery): string;
begin
  if AQuery.Mode <> TTextHistoryMode.Regex then
  begin
    Result := TGitRegex.EscapeBytes(AQuery.Text);
  end
  else if not TGitRegex.TryTranslateBytes(AQuery.Text, Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Fügt AName an ANames an, wenn er nicht leer ist und noch fehlt.</summary>
procedure AddName(var ANames: TArray<string>; const AName: string);
begin
  if (AName <> '') and not MatchStr(AName, ANames) then
  begin
    ANames := ANames + [AName];
  end;
end;

/// <summary>Einschränkung auf alle Namen, die die Datei in ARevisions trägt, '--' davor, damit sie nie als Option
/// gelten; leer ohne Pfad.</summary>
function PathArguments(const ARevisions: TArray<TTextHistoryRevision>): TArray<string>;
var
  mRevision: TTextHistoryRevision;
begin
  Result := nil;
  for mRevision in ARevisions do
  begin
    AddName(Result, mRevision.Path);
    AddName(Result, mRevision.OldPath);
  end;
  if Length(Result) > 0 then
  begin
    Result := TArray<string>.Create('--') + Result;
  end;
end;

/// <summary>Ist AText leer oder nur aus Hexadezimalziffern? Bereiche, Namen und Optionen sind es nicht.</summary>
function IsCommitIdOrEmpty(const AText: string): Boolean;
var
  mChar: Char;
begin
  for mChar in AText do
  begin
    if not CharInSet(mChar, ['0'..'9', 'a'..'f', 'A'..'F']) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Muster für TRegEx zu AQuery; das ganze Wort prüft CountIn.</summary>
function CountPattern(const AQuery: TTextHistoryQuery): string;
begin
  Result := AQuery.Text;
  if AQuery.Mode <> TTextHistoryMode.Regex then
  begin
    Result := TRegEx.Escape(AQuery.Text);
  end;
end;

function NewCounter(const AQuery: TTextHistoryQuery): TRegEx;
begin
  if AQuery.IgnoreCase then
  begin
    Result := TRegEx.Create(CountPattern(AQuery), [roIgnoreCase]);
  end
  else
  begin
    Result := TRegEx.Create(CountPattern(AQuery));
  end;
end;

/// <summary>Treffer von ACounter in ALine; mit AWholeWord nur die ohne Bezeichnerzeichen daneben. Nicht mit \b: Das
/// kennt in TRegEx keine Umlaute und verlangt neben einem Satzzeichen das Gegenteil.</summary>
function CountIn(const ACounter: TRegEx; const ALine: string; AWholeWord: Boolean): Integer;
var
  mMatch: TMatch;
begin
  if not AWholeWord then
  begin
    Exit(ACounter.Matches(ALine).Count);
  end;
  Result := 0;
  mMatch := ACounter.Match(ALine);
  while mMatch.Success do
  begin
    if not TTextChars.IsIdentChar(TTextChars.CharAt(ALine, mMatch.Index - 1)) and
      not TTextChars.IsIdentChar(TTextChars.CharAt(ALine, mMatch.Index + mMatch.Length)) then
    begin
      Inc(Result);
    end;
    mMatch := mMatch.NextMatch;
  end;
end;

/// <summary>Pfad aus „Binary files a/Alt.dcu and b/Neu.dcu differ“, bei einer gelöschten Datei der alte; '' bei jeder
/// anderen Zeile.</summary>
function BinaryPath(const ALine: string): string;
const
  cStart = 'Binary files ';
  cEnd = ' differ';
  cNew = ' and b/';
  cDeleted = ' and /dev/null';
  /// <summary>„a/“ vor dem alten Namen.</summary>
  cPrefixLength = 2;
var
  mNames: string;
  mPos: Integer;
begin
  Result := '';
  mNames := TrimRight(ALine);
  if not StartsStr(cStart, mNames) or not EndsStr(cEnd, mNames) then
  begin
    Exit;
  end;
  mNames := mNames.Substring(Length(cStart), Length(mNames) - Length(cStart) - Length(cEnd));
  mPos := mNames.LastIndexOf(cNew);
  if mPos >= 0 then
  begin
    Result := mNames.Substring(mPos + Length(cNew));
  end
  else if EndsStr(cDeleted, mNames) then
  begin
    Result := mNames.Substring(cPrefixLength, Length(mNames) - cPrefixLength - Length(cDeleted));
  end;
end;

type
  /// <summary>Zählt die Vorkommen im Unterschied eines Commits je Datei.</summary>
  TPatchCounter = class
  private
    FCounter: TRegEx;
    FWholeWord: Boolean;
    FFiles: TList<TTextHistoryFile>;
    FIndex: TDictionary<string, Integer>;
    FPath: string;
    FInHeader: Boolean;
    FUncounted: Boolean;
    procedure HeaderLine(const ALine: string);
    /// <summary>Platz der aktuellen Datei in FFiles; legt sie an, wenn sie fehlt.</summary>
    function FileIndex: Integer;
    procedure Add(AAdded, ARemoved: Integer);
    procedure TakeLine(const ALine: string);
  public
    constructor Create(const AQuery: TTextHistoryQuery);
    destructor Destroy; override;
    /// <summary>Zählt APatch; Ergebnis in ACommit (Dateien und Summen). Uncounted bei Binärdateien und wenn das
    /// Muster an einer Zeile scheitert.</summary>
    procedure Run(const APatch: TArray<string>; var ACommit: TTextHistoryCommit);
  end;

constructor TPatchCounter.Create(const AQuery: TTextHistoryQuery);
begin
  inherited Create;
  FCounter := NewCounter(AQuery);
  FWholeWord := AQuery.Mode = TTextHistoryMode.Word;
  FFiles := TList<TTextHistoryFile>.Create;
  FIndex := TDictionary<string, Integer>.Create;
end;

destructor TPatchCounter.Destroy;
begin
  FIndex.Free;
  FFiles.Free;
  inherited;
end;

procedure TPatchCounter.HeaderLine(const ALine: string);
begin
  // Gelöschte Dateien haben "+++ /dev/null": Der Pfad aus "--- a/…" bleibt.
  if StartsStr('--- a/', ALine) or StartsStr('+++ b/', ALine) then
  begin
    FPath := TrimRight(Copy(ALine, 7, MaxInt));
  end
  else if StartsStr('@@', ALine) then
  begin
    FInHeader := False;
  end
  else if BinaryPath(ALine) <> '' then
  begin
    // Der Text steckt darin, sonst hätte git die Datei nicht genannt; wie oft, sagt der Unterschied nicht.
    FPath := BinaryPath(ALine);
    FUncounted := True;
    FileIndex;
  end;
end;

function TPatchCounter.FileIndex: Integer;
var
  mFile: TTextHistoryFile;
begin
  if not FIndex.TryGetValue(FPath, Result) then
  begin
    mFile := Default(TTextHistoryFile);
    mFile.Path := FPath;
    Result := FFiles.Add(mFile);
    FIndex.Add(FPath, Result);
  end;
end;

procedure TPatchCounter.Add(AAdded, ARemoved: Integer);
var
  mFile: TTextHistoryFile;
  mIndex: Integer;
begin
  if (AAdded = 0) and (ARemoved = 0) then
  begin
    Exit;
  end;
  mIndex := FileIndex;
  mFile := FFiles[mIndex];
  Inc(mFile.Added, AAdded);
  Inc(mFile.Removed, ARemoved);
  FFiles[mIndex] := mFile;
end;

/// <summary>Text der Zeile ALine des Unterschieds ohne ihr Vorzeichen und ein BOM: Vor dem ersten Wort einer Unit wäre
/// es sonst ein Bezeichnerzeichen.</summary>
function LineText(const ALine: string): string;
begin
  Result := Copy(ALine, 2, MaxInt).TrimLeft([#$FEFF]);
end;

procedure TPatchCounter.TakeLine(const ALine: string);
begin
  if StartsStr('diff --git ', ALine) then
  begin
    FInHeader := True;
    FPath := '';
  end
  else if FInHeader then
  begin
    HeaderLine(ALine);
  end
  else if StartsStr('+', ALine) then
  begin
    Add(CountIn(FCounter, LineText(ALine), FWholeWord), 0);
  end
  else if StartsStr('-', ALine) then
  begin
    Add(0, CountIn(FCounter, LineText(ALine), FWholeWord));
  end;
end;

/// <summary>Summen von ACommit aus seinen Dateien.</summary>
procedure SumFiles(var ACommit: TTextHistoryCommit);
var
  mFile: TTextHistoryFile;
begin
  ACommit.Added := 0;
  ACommit.Removed := 0;
  for mFile in ACommit.Files do
  begin
    Inc(ACommit.Added, mFile.Added);
    Inc(ACommit.Removed, mFile.Removed);
  end;
end;

procedure TPatchCounter.Run(const APatch: TArray<string>; var ACommit: TTextHistoryCommit);
var
  mLine: string;
begin
  try
    for mLine in APatch do
    begin
      TakeLine(mLine);
    end;
  except
    // Ein Muster mit starkem Zurückverfolgen erreicht auf einer langen Zeile die Grenze der Bibliothek. Die Datei steht
    // ohne vollständige Zahl da, die übrigen Commits bleiben.
    on ERegularExpressionError do
    begin
      FileIndex;
      FUncounted := True;
    end;
  end;
  ACommit.Files := FFiles.ToArray;
  ACommit.Uncounted := FUncounted;
  SumFiles(ACommit);
end;

/// <summary>Kopf des Commits ACommit ohne Dateien und Zahlen.</summary>
function CommitOf(const ACommit: TSymbolLineCommit): TTextHistoryCommit;
begin
  Result := Default(TTextHistoryCommit);
  Result.Revision := ACommit.Revision;
  Result.Author := ACommit.Author;
  Result.Date := ACommit.Date;
  Result.Summary := TSymbolCommits.Summary(ACommit.Message);
end;

{ TTextHistory }

class function TTextHistory.Valid(const AQuery: TTextHistoryQuery): Boolean;
begin
  Result := (AQuery.Text <> '') and (Pos(#10, AQuery.Text) = 0) and (Pos(#13, AQuery.Text) = 0) and
    (Pos(#0, AQuery.Text) = 0) and (AQuery.Limit >= 1) and (AQuery.Limit <= cMaxLimit) and (AQuery.Skip >= 0) and
    IsCommitIdOrEmpty(AQuery.Start);
end;

class function TTextHistory.Rejection(const AQuery: TTextHistoryQuery): string;
var
  mPattern, mRejected: string;
begin
  Result := '';
  if AQuery.Mode <> TTextHistoryMode.Regex then
  begin
    Exit;
  end;
  try
    NewCounter(AQuery).IsMatch('');
  except
    on E: ERegularExpressionError do
    begin
      Exit(cTexts[TTextSearchText.InvalidPattern].Text + E.Message);
    end;
  end;
  if not TGitRegex.TryTranslate(AQuery.Text, mPattern, mRejected) then
  begin
    Result := cTexts[TTextSearchText.UnknownToGit].Text + mRejected;
  end;
end;

class function TTextHistory.RevisionArguments(const AQuery: TTextHistoryQuery): TArray<string>;
var
  mStart: string;
begin
  Result := nil;
  if not Valid(AQuery) then
  begin
    Exit;
  end;
  mStart := IfThen(AQuery.Start = '', 'HEAD', AQuery.Start);
  if AQuery.Path = '' then
  begin
    Exit(TArray<string>.Create('rev-list', IfThen(AQuery.FirstParent, cFirstParent, '--no-merges'), mStart));
  end;
  Result := TArray<string>.Create('-c', 'log.showroot=true', 'log', '--follow', '-M', '--name-status',
    '--format=' + cRevisionFormat);
  if AQuery.FirstParent then
  begin
    Result := Result + TArray<string>.Create(cFirstParent, '-m');
  end
  else
  begin
    Result := Result + TArray<string>.Create('--no-merges');
  end;
  Result := Result + TArray<string>.Create(mStart, '--', AQuery.Path);
end;

/// <summary>Trägt in ARevision den Namen APath der Datei ein; hat der Commit sie laut AChanges umbenannt, auch den
/// davor, und setzt APath für die älteren Commits darauf.</summary>
procedure TakeName(var ARevision: TTextHistoryRevision; const AChanges: string; var APath: string);
var
  mChange: THotspotFileChange;
begin
  ARevision.Path := APath;
  for mChange in TSymbolCommits.ParseNameStatus(AChanges) do
  begin
    if (mChange.Path = ARevision.Path) and (mChange.OldPath <> '') then
    begin
      ARevision.OldPath := mChange.OldPath;
      APath := mChange.OldPath;
    end;
  end;
end;

class function TTextHistory.ParseRevisions(const AQuery: TTextHistoryQuery;
  const AText: string): TArray<TTextHistoryRevision>;
var
  mRecords: TArray<string>;
  mIndex: Integer;
  mPath: string;
begin
  Result := nil;
  if AQuery.Path = '' then
  begin
    mRecords := AText.Split([#13, #10], TStringSplitOptions.ExcludeEmpty);
  end
  else
  begin
    mRecords := AText.Split([#$1E], TStringSplitOptions.ExcludeEmpty);
  end;
  SetLength(Result, Length(mRecords));
  mPath := AQuery.Path;
  for mIndex := 0 to High(mRecords) do
  begin
    Result[mIndex] := Default(TTextHistoryRevision);
    Result[mIndex].Id := mRecords[mIndex].Split([#13, #10])[0];
    if mPath <> '' then
    begin
      TakeName(Result[mIndex], mRecords[mIndex], mPath);
    end;
  end;
end;

/// <summary>Kennungen der Commits ARevisions.</summary>
function IdsOf(const ARevisions: TArray<TTextHistoryRevision>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARevisions));
  for mIndex := 0 to High(ARevisions) do
  begin
    Result[mIndex] := ARevisions[mIndex].Id;
  end;
end;

/// <summary>Argumente für git log über ARevisions mit der Auswahl APickaxe; ANamesOnly: nur die Dateien.</summary>
function LogWith(const APickaxe: TArray<string>; const AQuery: TTextHistoryQuery;
  const ARevisions: TArray<TTextHistoryRevision>; ANamesOnly: Boolean): TArray<string>;
begin
  Result := TArray<string>.Create('-c', 'core.quotepath=false', '-c', 'log.follow=false', '-c', 'log.showroot=true',
    'log', '--no-walk=unsorted');
  if AQuery.FirstParent then
  begin
    Result := Result + TArray<string>.Create(cFirstParent, '-m');
  end;
  Result := Result + TArray<string>.Create('--format=' + TSymbolCommits.cLineLogFormat, '-M');
  if ANamesOnly then
  begin
    Result := Result + TArray<string>.Create('--name-status');
  end
  else
  begin
    Result := Result + TArray<string>.Create('-p', '--unified=0');
  end;
  Result := Result + TSymbolCommits.PatchOptions + APickaxe;
  if AQuery.IgnoreCase then
  begin
    Result := Result + TArray<string>.Create('--regexp-ignore-case');
  end;
  Result := Result + IdsOf(ARevisions) + PathArguments(ARevisions);
end;

class function TTextHistory.LogArguments(const AQuery: TTextHistoryQuery;
  const ARevisions: TArray<TTextHistoryRevision>; ANamesOnly: Boolean): TArray<string>;
begin
  Result := nil;
  if Valid(AQuery) and (Rejection(AQuery) = '') then
  begin
    Result := LogWith(PickaxeArguments(AQuery), AQuery, ARevisions, ANamesOnly);
  end;
end;

class function TTextHistory.DependsOnEncoding(const AQuery: TTextHistoryQuery): Boolean;
begin
  Result := TGitRegex.HasNonAscii(AQuery.Text);
end;

class function TTextHistory.BytesArguments(const AQuery: TTextHistoryQuery;
  const ARevisions: TArray<TTextHistoryRevision>): TArray<string>;
var
  mPattern: string;
begin
  Result := nil;
  if not DependsOnEncoding(AQuery) or not Valid(AQuery) or (Rejection(AQuery) <> '') then
  begin
    Exit;
  end;
  mPattern := BytesPattern(AQuery);
  if mPattern <> '' then
  begin
    Result := LogWith(TArray<string>.Create('-G' + mPattern), AQuery, ARevisions, False);
  end;
end;

class function TTextHistory.WordArguments(const AText: string): TArray<string>;
begin
  Result := ['--pickaxe-regex', '-S' + WordPattern(AText)];
end;

class function TTextHistory.ChangedLineArguments(const AText: string): TArray<string>;
begin
  Result := ['-G' + WordPattern(AText)];
end;

class function TTextHistory.Count(const ALine: string; const AQuery: TTextHistoryQuery): Integer;
begin
  try
    Result := CountIn(NewCounter(AQuery), ALine, AQuery.Mode = TTextHistoryMode.Word);
  except
    on ERegularExpressionError do
      Result := 0;
  end;
end;

class function TTextHistory.Evaluate(const ACommits: TArray<TSymbolLineCommit>;
  const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>;
var
  mIndex, mCount: Integer;
  mCounter: TPatchCounter;
begin
  Result := nil;
  SetLength(Result, Length(ACommits));
  mCount := 0;
  for mIndex := 0 to High(ACommits) do
  begin
    Result[mCount] := CommitOf(ACommits[mIndex]);
    mCounter := TPatchCounter.Create(AQuery);
    try
      mCounter.Run(ACommits[mIndex].Patch, Result[mCount]);
    finally
      mCounter.Free;
    end;
    if (AQuery.Mode <> TTextHistoryMode.Regex) or (Length(Result[mCount].Files) > 0) then
    begin
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Lässt in ACommit nur die Dateien stehen, die nach AQuery zählen: mit geänderter Zahl der Vorkommen, bei
/// einem regulären Ausdruck mit Vorkommen. False, wenn nichts übrig bleibt.</summary>
function KeepCounted(var ACommit: TTextHistoryCommit; const AQuery: TTextHistoryQuery): Boolean;
var
  mFiles: TArray<TTextHistoryFile>;
  mFile: TTextHistoryFile;
begin
  mFiles := nil;
  for mFile in ACommit.Files do
  begin
    if (mFile.Added <> mFile.Removed) or ((AQuery.Mode = TTextHistoryMode.Regex) and (mFile.Added > 0)) then
    begin
      mFiles := mFiles + [mFile];
    end;
  end;
  ACommit.Files := mFiles;
  SumFiles(ACommit);
  Result := Length(mFiles) > 0;
end;

class function TTextHistory.EvaluateBytes(const ACommits: TArray<TSymbolLineCommit>;
  const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>;
var
  mCommit, mKept: TTextHistoryCommit;
begin
  Result := nil;
  for mCommit in Evaluate(ACommits, AQuery) do
  begin
    mKept := mCommit;
    if KeepCounted(mKept, AQuery) then
    begin
      Result := Result + [mKept];
    end;
  end;
end;

/// <summary>Ergänzt ACommit um die Dateien aus AFurther, die ihm fehlen.</summary>
procedure AddMissingFiles(var ACommit: TTextHistoryCommit; const AFurther: TTextHistoryCommit);
var
  mFile, mKnown: TTextHistoryFile;
  mFiles: TArray<TTextHistoryFile>;
  mFound: Boolean;
begin
  // Eigenes Array: Das alte gehört auch dem Commit in der Liste des Aufrufers.
  mFiles := Copy(ACommit.Files);
  for mFile in AFurther.Files do
  begin
    mFound := False;
    for mKnown in ACommit.Files do
    begin
      mFound := mFound or (mKnown.Path = mFile.Path);
    end;
    if not mFound then
    begin
      mFiles := mFiles + [mFile];
    end;
  end;
  ACommit.Files := mFiles;
  SumFiles(ACommit);
end;

class function TTextHistory.AddMissing(const ACommits, AFurther: TArray<TTextHistoryCommit>;
  const ARevisions: TArray<TTextHistoryRevision>): TArray<TTextHistoryCommit>;
var
  mRevision: TTextHistoryRevision;
  mOwn, mOther: Integer;
  mIsOwn, mIsOther: Boolean;
begin
  if Length(AFurther) = 0 then
  begin
    Exit(ACommits);
  end;
  Result := nil;
  mOwn := 0;
  mOther := 0;
  for mRevision in ARevisions do
  begin
    mIsOwn := (mOwn <= High(ACommits)) and (ACommits[mOwn].Revision = mRevision.Id);
    mIsOther := (mOther <= High(AFurther)) and (AFurther[mOther].Revision = mRevision.Id);
    if mIsOwn then
    begin
      Result := Result + [ACommits[mOwn]];
      Inc(mOwn);
    end
    else if mIsOther then
    begin
      Result := Result + [AFurther[mOther]];
    end;
    if mIsOwn and mIsOther then
    begin
      AddMissingFiles(Result[High(Result)], AFurther[mOther]);
    end;
    Inc(mOther, Ord(mIsOther));
  end;
  // Was der erste Aufruf fand, geht nie verloren, auch wenn die Reihenfolge einmal nicht stimmt.
  Result := Result + Copy(ACommits, mOwn, Length(ACommits));
end;

class function TTextHistory.EvaluateNames(const ACommits: TArray<TSymbolLineCommit>): TArray<TTextHistoryCommit>;
var
  mIndex, mFile: Integer;
  mFiles: TArray<THotspotFileChange>;
begin
  Result := nil;
  SetLength(Result, Length(ACommits));
  for mIndex := 0 to High(ACommits) do
  begin
    Result[mIndex] := CommitOf(ACommits[mIndex]);
    Result[mIndex].Uncounted := True;
    mFiles := TSymbolCommits.ParseNameStatus(string.Join(#10, ACommits[mIndex].Patch));
    SetLength(Result[mIndex].Files, Length(mFiles));
    for mFile := 0 to High(mFiles) do
    begin
      Result[mIndex].Files[mFile] := Default(TTextHistoryFile);
      Result[mIndex].Files[mFile].Path := mFiles[mFile].Path;
    end;
  end;
end;

/// <summary>Lässt in ACommit nur die Datei APath stehen, bei einem Ordner alles darunter. False, wenn nichts
/// übrig bleibt.</summary>
function KeepFile(var ACommit: TTextHistoryCommit; const APath: string): Boolean;
var
  mFiles: TArray<TTextHistoryFile>;
  mFile: TTextHistoryFile;
begin
  mFiles := nil;
  for mFile in ACommit.Files do
  begin
    if (mFile.Path = APath) or StartsStr(APath.TrimRight(['/']) + '/', mFile.Path) then
    begin
      mFiles := mFiles + [mFile];
    end;
  end;
  ACommit.Files := mFiles;
  SumFiles(ACommit);
  Result := Length(mFiles) > 0;
end;

class function TTextHistory.OfFile(const ACommits: TArray<TTextHistoryCommit>;
  const ARevisions: TArray<TTextHistoryRevision>): TArray<TTextHistoryCommit>;
var
  mNames: TDictionary<string, string>;
  mRevision: TTextHistoryRevision;
  mCommit, mKept: TTextHistoryCommit;
  mPath: string;
begin
  Result := nil;
  mNames := TDictionary<string, string>.Create;
  try
    for mRevision in ARevisions do
    begin
      mNames.AddOrSetValue(mRevision.Id, mRevision.Path);
    end;
    for mCommit in ACommits do
    begin
      mKept := mCommit;
      if not mNames.TryGetValue(mCommit.Revision, mPath) or (mPath = '') or (Length(mCommit.Files) = 0) or
        KeepFile(mKept, mPath) then
      begin
        Result := Result + [mKept];
      end;
    end;
  finally
    mNames.Free;
  end;
end;

class function TTextHistory.LastRemoved(const ACommits: TArray<TTextHistoryCommit>): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ACommits) do
  begin
    if ACommits[mIndex].Removed > ACommits[mIndex].Added then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TTextHistory.RepositoryPath(const AVcsRoot, ABase, APath: string; out ARelative: string): Boolean;
var
  mFull: string;
begin
  ARelative := '';
  if APath = '' then
  begin
    Exit(True);
  end;
  mFull := APath;
  if TPath.IsRelativePath(mFull) then
  begin
    mFull := IncludeTrailingPathDelimiter(ABase) + mFull;
  end;
  mFull := ExpandFileName(mFull);
  ARelative := TMetricsCollector.RelativePath(ExcludeTrailingPathDelimiter(AVcsRoot), mFull);
  Result := (ARelative <> mFull) and (ARelative <> '');
  if not Result then
  begin
    ARelative := '';
  end;
end;

/// <summary>APath in der Schreibweise der Zeile AEntry von git ls-files (Datei oder Ordner darüber); '' wenn sie zu
/// keinem davon gehört.</summary>
function SpellingOf(const APath, AEntry: string): string;
begin
  Result := Copy(AEntry, 1, Length(APath));
  if not SameText(Result, APath) or
    ((Length(AEntry) > Length(APath)) and (AEntry[Length(APath) + 1] <> '/')) then
  begin
    Result := '';
  end;
end;

class function TTextHistory.PathInRepository(const APath, AListing: string): string;
var
  mSpellings: TArray<string>;
  mEntry: string;
begin
  mSpellings := nil;
  for mEntry in AListing.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    AddName(mSpellings, SpellingOf(APath, mEntry));
  end;
  Result := APath;
  if Length(mSpellings) = 1 then
  begin
    Result := mSpellings[0];
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.History.TextSearch', cTexts);

end.
