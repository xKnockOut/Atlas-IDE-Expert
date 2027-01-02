/// <summary>Suche im Verlauf der Versionsverwaltung: Anfragen an den Server und Lesen seiner Antworten.</summary>
/// <remarks>
/// Suche im Verlauf der Versionsverwaltung (#2289), ohne VCL und Open Tools API: baut die Argumente für
/// atlas.server.searchHistory und atlas.server.historyChange aus der Suche der Leiste, sammelt die Commits der
/// Zeitscheiben und formt die Zeilen der Trefferliste. Suchart nach den Schaltern der Leiste:
///
///   - „.*“: regulärer Ausdruck, mit „ab“ in Wortgrenzen gefasst; ein Ausdruck mit Rückverweis bleibt dabei, wie er ist
///     (die Klammer verschöbe seine Nummern), und findet dann auch Wortteile.
///   - „ab“ oder „Id“: ganzes Wort, bei „Id“ ohne Rücksicht auf die Schreibweise. Kommentare und Strings zählen mit:
///     Der Server sieht nur die geänderten Zeilen eines Commits.
///   - sonst, auch bei „Wert“: der Text, wie er dasteht.</remarks>
unit Atlas.IDE.Search.Find.Providers.VcsHistory;

interface

uses
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.VcsHistory;

type
  TAtlasFindVcsHistory = class(TInterfacedObject, IAtlasFindVcsHistory)
  public const
    /// <summary>Höchstzahl der Commits einer Zeitscheibe (Obergrenze des Servers).</summary>
    cLimit = 200;
  public
    /// <inheritdoc/>
    function IsHistory(AScope: TAtlasSearchScope): Boolean;
    /// <inheritdoc/>
    function Arguments(const AQuery: TAtlasSearchQuery; const AUri: string; const AState: TAtlasVcsHistoryState;
      ASliceMs: Integer): string;
    /// <inheritdoc/>
    function Take(const AState: TAtlasVcsHistoryState; const AJson: string): TAtlasVcsHistoryState;
    /// <inheritdoc/>
    function IsOver(const AState: TAtlasVcsHistoryState): Boolean;
    /// <inheritdoc/>
    function CommitLine(const ACommit: TAtlasVcsHistoryCommit; const AMoved: string; AWithFile: Boolean): string;
    /// <inheritdoc/>
    function FileLine(const AFile: TAtlasVcsHistoryFile): string;
    /// <inheritdoc/>
    function ChangeArguments(const AQuery: TAtlasSearchQuery; const AUri, ARevision, APath: string): string;
    /// <inheritdoc/>
    function ReadChange(const AJson: string): TAtlasVcsHistoryChange;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Text.Timestamps,
  Atlas.IDE.Search.Find.Internals.Scopes;

const
  /// <summary>Abstand zwischen den Angaben einer Zeile der Liste.</summary>
  cGap = '   ';
  /// <summary>Zeichen des Kürzels eines Commits.</summary>
  cShortRevision = 8;
  /// <summary>Zeichen des Tags in einem Zeitpunkt nach ISO 8601.</summary>
  cDateLength = 10;

/// <summary>Suchtext, Suchart und Groß/klein in AObject.</summary>
procedure AddQuery(AObject: TJSONObject; const AQuery: TAtlasSearchQuery);
var
  mText, mMode: string;
  mIgnoreCase: Boolean;
begin
  mText := AQuery.Text;
  mMode := 'text';
  mIgnoreCase := not AQuery.Options.CaseSensitive;
  if AQuery.Options.Regex then
  begin
    mMode := 'regex';
    if AQuery.Options.WholeWord and not TRegEx.IsMatch(mText, '\\[1-9]') then
    begin
      mText := '\b(' + mText + ')\b';
    end;
  end
  else if AQuery.Options.WholeWord or AQuery.Options.Identifier then
  begin
    mMode := 'word';
    mIgnoreCase := mIgnoreCase or AQuery.Options.Identifier;
  end;
  AObject.AddPair('text', mText);
  AObject.AddPair('mode', mMode);
  TJsonBuild.AddFlag(AObject, 'ignoreCase', mIgnoreCase);
end;

/// <summary>AObject als einziges Argument eines Serverbefehls; gibt es frei.</summary>
function ArgumentOf(AObject: TJSONObject): string;
begin
  Result := '[' + TJsonBuild.TextAndFree(AObject) + ']';
end;

/// <summary>„+1 / −0“; ein echtes Minus, damit beide Zahlen gleich weit stehen. AUncounted: „+1? / −0?“.</summary>
function CountsText(AAdded, ARemoved: Integer; AUncounted: Boolean): string;
begin
  if AUncounted then
  begin
    Exit(Format('+%d? / '#$2212'%d?', [AAdded, ARemoved]));
  end;
  Result := Format('+%d / '#$2212'%d', [AAdded, ARemoved]);
end;

function FilesOf(ACommit: TJSONObject): TArray<TAtlasVcsHistoryFile>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(ACommit, 'files');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].Path := TJsonRead.Text(mItems[mIndex], 'path');
    Result[mIndex].Added := TJsonRead.Int(mItems[mIndex], 'added');
    Result[mIndex].Removed := TJsonRead.Int(mItems[mIndex], 'removed');
  end;
end;

/// <summary>Tag des Zeitpunkts AText (ISO 8601, vom Server in UTC) in Ortszeit, wie in den übrigen Listen; Unlesbares
/// bleibt Text.</summary>
function LocalDay(const AText: string): string;
var
  mStamp: TDateTime;
begin
  Result := Copy(AText, 1, cDateLength);
  if (Length(AText) > cDateLength) and TTextTimestamp.TryParseIso(AText, False, mStamp) then
  begin
    Result := FormatDateTime('yyyy"-"mm"-"dd', mStamp);
  end;
end;

function CommitsOf(AAnswer: TJSONObject): TArray<TAtlasVcsHistoryCommit>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AAnswer, 'commits');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].Revision := TJsonRead.Text(mItems[mIndex], 'revision');
    Result[mIndex].Date := LocalDay(TJsonRead.Text(mItems[mIndex], 'date'));
    Result[mIndex].Author := TJsonRead.Text(mItems[mIndex], 'author');
    Result[mIndex].Summary := TJsonRead.Text(mItems[mIndex], 'summary');
    Result[mIndex].Added := TJsonRead.Int(mItems[mIndex], 'added');
    Result[mIndex].Removed := TJsonRead.Int(mItems[mIndex], 'removed');
    Result[mIndex].Moved := TJsonRead.Flag(mItems[mIndex], 'moved');
    Result[mIndex].Uncounted := TJsonRead.Flag(mItems[mIndex], 'uncounted');
    Result[mIndex].Files := FilesOf(mItems[mIndex]);
  end;
end;

/// <summary>Bringt nach der Antwort AAfter auf den Stand ABefore eine weitere Zeitscheibe etwas? Entweder ist die Suche
/// weiter als vorher, oder der Server schlägt ein kleineres Stück vor als das, an dem git nicht fertig wurde.
/// </summary>
function CanContinue(const ABefore, AAfter: TAtlasVcsHistoryState): Boolean;
begin
  Result := (AAfter.Checked > ABefore.Checked) or
    ((AAfter.PartSize > 0) and ((ABefore.PartSize = 0) or (AAfter.PartSize < ABefore.PartSize)));
end;

/// <summary>Hinweis der Zeitscheibe AAnswer in AState, das deren Commits schon hat. Was in ANSI-Units fehlen kann, gilt
/// für die ganze Suche (#4352); jeder andere Hinweis nur, solange keine Zeitscheibe Treffer hat.</summary>
procedure TakeHint(var AState: TAtlasVcsHistoryState; AAnswer: TJSONObject);
var
  mMissed: Boolean;
begin
  mMissed := TJsonRead.Flag(AAnswer, 'ansiMissed');
  if mMissed or not AState.AnsiMissed then
  begin
    AState.Hint := '';
    if mMissed or (AState.Commits = nil) then
    begin
      AState.Hint := TJsonRead.Text(AAnswer, 'hint');
    end;
  end;
  AState.AnsiMissed := AState.AnsiMissed or mMissed;
end;

/// <summary>AState um die Antwort AAnswer einer gelungenen Zeitscheibe erweitern.</summary>
procedure Extend(var AState: TAtlasVcsHistoryState; AAnswer: TJSONObject);
var
  mBefore: TAtlasVcsHistoryState;
begin
  // Nicht fertig und keine Commits: Schon ihre Liste hat das Zeitlimit überschritten, das nächste Mal wieder.
  if not TJsonRead.Flag(AAnswer, 'complete') and (TJsonRead.Int(AAnswer, 'total') = 0) then
  begin
    AState.Status := TAtlasVcsHistoryStatus.Failed;
    Exit;
  end;
  mBefore := AState;
  AState.Commits := AState.Commits + CommitsOf(AAnswer);
  TakeHint(AState, AAnswer);
  AState.Start := TJsonRead.Text(AAnswer, 'start');
  AState.Checked := TJsonRead.Int(AAnswer, 'checked');
  AState.Total := TJsonRead.Int(AAnswer, 'total');
  AState.PartSize := TJsonRead.Int(AAnswer, 'part');
  AState.Shallow := TJsonRead.Flag(AAnswer, 'shallow');
  AState.Message := '';
  AState.Status := TAtlasVcsHistoryStatus.Open;
  if TJsonRead.Flag(AAnswer, 'complete') then
  begin
    AState.Status := TAtlasVcsHistoryStatus.Finished;
  end
  else if not CanContinue(mBefore, AState) then
  begin
    AState.Status := TAtlasVcsHistoryStatus.Failed;
  end;
end;

{ TAtlasFindVcsHistory }

function TAtlasFindVcsHistory.IsHistory(AScope: TAtlasSearchScope): Boolean;
begin
  Result := TAtlasSearchScopes.IsHistory(AScope);
end;

function TAtlasFindVcsHistory.Arguments(const AQuery: TAtlasSearchQuery; const AUri: string;
  const AState: TAtlasVcsHistoryState; ASliceMs: Integer): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  AddQuery(mObject, AQuery);
  mObject.AddPair('uri', AUri);
  if AQuery.Scope = TAtlasSearchScope.HistoryProject then
  begin
    mObject.AddPair('scope', 'project');
  end
  else
  begin
    mObject.AddPair('scope', 'unit');
  end;
  TJsonBuild.AddNumber(mObject, 'limit', cLimit);
  TJsonBuild.AddNumber(mObject, 'timeLimitMs', ASliceMs);
  TJsonBuild.AddText(mObject, 'start', AState.Start);
  TJsonBuild.AddNumber(mObject, 'skip', AState.Checked);
  TJsonBuild.AddNumber(mObject, 'part', AState.PartSize);
  Result := ArgumentOf(mObject);
end;

function TAtlasFindVcsHistory.Take(const AState: TAtlasVcsHistoryState; const AJson: string): TAtlasVcsHistoryState;
var
  mAnswer: TJSONObject;
begin
  Result := AState;
  mAnswer := TJsonRead.ParseObject(AJson);
  try
    if (mAnswer = nil) or TJsonRead.Flag(mAnswer, 'failed') then
    begin
      Result.Status := TAtlasVcsHistoryStatus.Failed;
      Result.Message := TJsonRead.Text(mAnswer, 'error');
    end
    else if not TJsonRead.Flag(mAnswer, 'vcs') then
    begin
      Result.Status := TAtlasVcsHistoryStatus.NoVcs;
      Result.Message := TJsonRead.Text(mAnswer, 'message');
    end
    else
    begin
      Extend(Result, mAnswer);
    end;
  finally
    mAnswer.Free;
  end;
end;

function TAtlasFindVcsHistory.IsOver(const AState: TAtlasVcsHistoryState): Boolean;
begin
  Result := AState.Status in [TAtlasVcsHistoryStatus.Finished, TAtlasVcsHistoryStatus.NoVcs];
end;

function TAtlasFindVcsHistory.CommitLine(const ACommit: TAtlasVcsHistoryCommit; const AMoved: string;
  AWithFile: Boolean): string;
begin
  Result := CountsText(ACommit.Added, ACommit.Removed, ACommit.Uncounted);
  if ACommit.Moved then
  begin
    Result := Result + ' (' + AMoved + ')';
  end;
  Result := Result + cGap + Copy(ACommit.Revision, 1, cShortRevision) + cGap + ACommit.Date + cGap + ACommit.Author +
    cGap + ACommit.Summary;
  if AWithFile and (Length(ACommit.Files) = 1) then
  begin
    Result := Result + cGap + ACommit.Files[0].Path;
  end;
end;

function TAtlasFindVcsHistory.FileLine(const AFile: TAtlasVcsHistoryFile): string;
begin
  Result := CountsText(AFile.Added, AFile.Removed, False) + cGap + AFile.Path;
end;

function TAtlasFindVcsHistory.ChangeArguments(const AQuery: TAtlasSearchQuery; const AUri, ARevision,
  APath: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  AddQuery(mObject, AQuery);
  mObject.AddPair('uri', AUri);
  mObject.AddPair('revision', ARevision);
  mObject.AddPair('path', APath);
  Result := ArgumentOf(mObject);
end;

function TAtlasFindVcsHistory.ReadChange(const AJson: string): TAtlasVcsHistoryChange;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAtlasVcsHistoryChange);
  mAnswer := TJsonRead.ParseObject(AJson);
  try
    Result.Found := TJsonRead.Flag(mAnswer, 'found');
    Result.Lines := TJsonRead.Strings(mAnswer, 'lines');
    Result.Line := TJsonRead.Int(mAnswer, 'line');
  finally
    mAnswer.Free;
  end;
end;

end.
