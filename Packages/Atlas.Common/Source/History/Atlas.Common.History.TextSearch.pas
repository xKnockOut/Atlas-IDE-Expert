/// <summary>Suche im Verlauf (#2289): Commits, in denen ein Text dazukam oder verschwand, über git log -S bzw. -G, mit
/// Vorkommen je Commit und Datei.</summary>
/// <remarks>
/// Suche im Verlauf (#2289): Commits, in denen ein Text dazukam oder verschwand (git „pickaxe“).
///
///   git rev-list (--no-merges | --first-parent) (HEAD | &lt;Commit&gt;) [-- &lt;Pfad&gt;]
///   git -c core.quotepath=false log --no-walk=unsorted [--first-parent -m]
///       --format=&lt;TSymbolCommits.cLineLogFormat&gt; -p --unified=0 --no-ext-diff --no-color
///       (-S&lt;Text&gt; | --pickaxe-regex -S\b&lt;Text&gt;\b | -G&lt;Muster&gt;) [--regexp-ignore-case]
///       &lt;Commits eines Stücks&gt; [-- &lt;Pfad&gt;]
///
/// Zuerst die Liste der Commits, dann ihr Unterschied in Stücken (TTextHistoryScan): So steht fest, wie viele
/// Commits geprüft sind, und eine Zeitgrenze lässt das bisherige Ergebnis stehen. Merges haben ohne --first-parent
/// keinen Unterschied, sie fallen deshalb weg; mit --first-parent zählt der Unterschied zur ersten Elternlinie (-m).
///
/// Suchtext und Pfad sind je ein Argument: der Text hängt an -S bzw. -G, der Pfad steht hinter "--"; beide liest
/// git nie als Option. Gezählt wird im Unterschied jedes Commits je Datei: Vorkommen in "+"-Zeilen sind
/// hinzugefügt, in "-"-Zeilen entfernt. Kopfzeilen ("--- a/…", "+++ b/…") gelten nur bis zum ersten "@@" einer
/// Datei, damit eine entfernte Zeile "-- x" (im Unterschied "--- x") mitzählt. Ganzes Wort und Regex nutzen bei
/// git POSIX-ERE (\b ist eine GNU-Erweiterung, die auch das git für Windows kennt), beim Zählen TRegEx.</remarks>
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
    /// <summary>Argumente für git rev-list (ohne Programm): die zu prüfenden Commits, neueste zuerst; leer bei
    /// ungültiger Anfrage.</summary>
    class function RevisionArguments(const AQuery: TTextHistoryQuery): TArray<string>; static;
    /// <summary>Argumente für git log (ohne Programm) über die Commits ARevisions wie im Kopf der Unit; leer bei
    /// ungültiger Anfrage.</summary>
    class function LogArguments(const AQuery: TTextHistoryQuery;
      const ARevisions: TArray<string>): TArray<string>; static;
    /// <summary>Auswahl der Commits für AText als ganzes Wort: --pickaxe-regex und -S mit Wortgrenzen.</summary>
    class function WordArguments(const AText: string): TArray<string>; static;
    /// <summary>Auswahl der Commits, die eine Zeile mit AText als ganzem Wort ändern (-G mit Wortgrenzen), auch
    /// wenn die Zahl der Vorkommen gleich bleibt.</summary>
    class function ChangedLineArguments(const AText: string): TArray<string>; static;
    /// <summary>Vorkommen des Suchtexts in ALine nach Modus und Groß/klein.</summary>
    class function Count(const ALine: string; const AQuery: TTextHistoryQuery): Integer; static;
    /// <summary>Vorkommen je Commit und Datei aus den Unterschieden von git log -p.</summary>
    class function Evaluate(const ACommits: TArray<TSymbolLineCommit>;
      const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>; static;
    /// <summary>Index des jüngsten Commits mit mehr entfernten als hinzugefügten Vorkommen; -1 ohne.</summary>
    class function LastRemoved(const ACommits: TArray<TTextHistoryCommit>): Integer; static;
    /// <summary>APath (relativ zu ABase oder absolut; '' = ganzes Repository) relativ zu AVcsRoot mit "/".
    /// False außerhalb von AVcsRoot.</summary>
    class function RepositoryPath(const AVcsRoot, ABase, APath: string; out ARelative: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.History.Commits;

const
  /// <summary>Zeichen, die in POSIX-ERE eine Bedeutung haben.</summary>
  cPosixSpecial = '.[]{}()\*+?^$|';
  /// <summary>Option für die erste Elternlinie, in rev-list wie in log.</summary>
  cFirstParent = '--first-parent';

/// <summary>AText als wörtliches Muster in POSIX-ERE.</summary>
function PosixEscape(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mChar: Char;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mChar in AText do
    begin
      if Pos(mChar, cPosixSpecial) > 0 then
      begin
        mBuilder.Append('\');
      end;
      mBuilder.Append(mChar);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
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
      Result := ['-G' + AQuery.Text];
  end;
  if AQuery.IgnoreCase then
  begin
    Result := Result + ['--regexp-ignore-case'];
  end;
end;

/// <summary>Einschränkung auf den Pfad der Anfrage, '--' davor, damit er nie als Option gilt; leer ohne Pfad.
/// </summary>
function PathArguments(const AQuery: TTextHistoryQuery): TArray<string>;
begin
  Result := nil;
  if AQuery.Path <> '' then
  begin
    Result := TArray<string>.Create('--', AQuery.Path);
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

/// <summary>Muster für TRegEx zu AQuery.</summary>
function CountPattern(const AQuery: TTextHistoryQuery): string;
begin
  Result := '';
  case AQuery.Mode of
    TTextHistoryMode.Text:
      Result := TRegEx.Escape(AQuery.Text);
    TTextHistoryMode.Word:
      Result := '\b' + TRegEx.Escape(AQuery.Text) + '\b';
    TTextHistoryMode.Regex:
      Result := AQuery.Text;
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

type
  /// <summary>Zählt die Vorkommen im Unterschied eines Commits je Datei.</summary>
  TPatchCounter = class
  private
    FCounter: TRegEx;
    FFiles: TList<TTextHistoryFile>;
    FIndex: TDictionary<string, Integer>;
    FPath: string;
    FInHeader: Boolean;
    procedure HeaderLine(const ALine: string);
    procedure Add(AAdded, ARemoved: Integer);
  public
    constructor Create(const AQuery: TTextHistoryQuery);
    destructor Destroy; override;
    /// <summary>Zählt APatch; Ergebnis in ACommit (Dateien und Summen).</summary>
    procedure Run(const APatch: TArray<string>; var ACommit: TTextHistoryCommit);
  end;

constructor TPatchCounter.Create(const AQuery: TTextHistoryQuery);
begin
  inherited Create;
  FCounter := NewCounter(AQuery);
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
  if not FIndex.TryGetValue(FPath, mIndex) then
  begin
    mFile := Default(TTextHistoryFile);
    mFile.Path := FPath;
    mIndex := FFiles.Add(mFile);
    FIndex.Add(FPath, mIndex);
  end;
  mFile := FFiles[mIndex];
  Inc(mFile.Added, AAdded);
  Inc(mFile.Removed, ARemoved);
  FFiles[mIndex] := mFile;
end;

procedure TPatchCounter.Run(const APatch: TArray<string>; var ACommit: TTextHistoryCommit);
var
  mLine: string;
  mFile: TTextHistoryFile;
begin
  for mLine in APatch do
  begin
    if StartsStr('diff --git ', mLine) then
    begin
      FInHeader := True;
      FPath := '';
    end
    else if FInHeader then
    begin
      HeaderLine(mLine);
    end
    else if StartsStr('+', mLine) then
    begin
      Add(FCounter.Matches(Copy(mLine, 2, MaxInt)).Count, 0);
    end
    else if StartsStr('-', mLine) then
    begin
      Add(0, FCounter.Matches(Copy(mLine, 2, MaxInt)).Count);
    end;
  end;
  ACommit.Files := FFiles.ToArray;
  for mFile in ACommit.Files do
  begin
    Inc(ACommit.Added, mFile.Added);
    Inc(ACommit.Removed, mFile.Removed);
  end;
end;

{ TTextHistory }

class function TTextHistory.Valid(const AQuery: TTextHistoryQuery): Boolean;
begin
  Result := (AQuery.Text <> '') and (Pos(#10, AQuery.Text) = 0) and (Pos(#13, AQuery.Text) = 0) and
    (Pos(#0, AQuery.Text) = 0) and (AQuery.Limit >= 1) and (AQuery.Limit <= cMaxLimit) and (AQuery.Skip >= 0) and
    IsCommitIdOrEmpty(AQuery.Start);
end;

class function TTextHistory.RevisionArguments(const AQuery: TTextHistoryQuery): TArray<string>;
begin
  Result := nil;
  if not Valid(AQuery) then
  begin
    Exit;
  end;
  Result := TArray<string>.Create('rev-list', IfThen(AQuery.FirstParent, cFirstParent, '--no-merges'),
    IfThen(AQuery.Start = '', 'HEAD', AQuery.Start));
  Result := Result + PathArguments(AQuery);
end;

class function TTextHistory.LogArguments(const AQuery: TTextHistoryQuery;
  const ARevisions: TArray<string>): TArray<string>;
begin
  Result := nil;
  if not Valid(AQuery) then
  begin
    Exit;
  end;
  Result := TArray<string>.Create('-c', 'core.quotepath=false', 'log', '--no-walk=unsorted');
  if AQuery.FirstParent then
  begin
    Result := Result + TArray<string>.Create(cFirstParent, '-m');
  end;
  Result := Result + TArray<string>.Create('--format=' + TSymbolCommits.cLineLogFormat, '-p', '--unified=0',
    '--no-ext-diff', '--no-color') + PickaxeArguments(AQuery) + ARevisions + PathArguments(AQuery);
end;

class function TTextHistory.WordArguments(const AText: string): TArray<string>;
begin
  Result := ['--pickaxe-regex', '-S\b' + PosixEscape(AText) + '\b'];
end;

class function TTextHistory.ChangedLineArguments(const AText: string): TArray<string>;
begin
  Result := ['-G\b' + PosixEscape(AText) + '\b'];
end;

class function TTextHistory.Count(const ALine: string; const AQuery: TTextHistoryQuery): Integer;
begin
  Result := NewCounter(AQuery).Matches(ALine).Count;
end;

class function TTextHistory.Evaluate(const ACommits: TArray<TSymbolLineCommit>;
  const AQuery: TTextHistoryQuery): TArray<TTextHistoryCommit>;
var
  mIndex: Integer;
  mCounter: TPatchCounter;
begin
  Result := nil;
  SetLength(Result, Length(ACommits));
  for mIndex := 0 to High(ACommits) do
  begin
    Result[mIndex] := Default(TTextHistoryCommit);
    Result[mIndex].Revision := ACommits[mIndex].Revision;
    Result[mIndex].Author := ACommits[mIndex].Author;
    Result[mIndex].Date := ACommits[mIndex].Date;
    Result[mIndex].Summary := TSymbolCommits.Summary(ACommits[mIndex].Message);
    mCounter := TPatchCounter.Create(AQuery);
    try
      mCounter.Run(ACommits[mIndex].Patch, Result[mIndex]);
    finally
      mCounter.Free;
    end;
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

end.
