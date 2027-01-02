/// <summary>Antwort der Suche im Verlauf (#2289) als Markdown: eine Zeile je Commit mit Vorkommen, Kennung, Datum und
/// Autor.</summary>
/// <remarks>
/// Antwort der Suche im Verlauf (#2289): Markdown mit einer Zeile je Commit (Vorkommen +n / −m, Kennung, Datum,
/// Autor, erste Zeile der Nachricht), bei der Suche über das ganze Repository darunter die Dateien, dazu „Zuletzt
/// entfernt“, eine erreichte Grenze mit der Zahl der geprüften Commits, ein flacher Klon und, ohne Treffer oder nach
/// einer unvollständigen Suche, die Grenze bei Umlauten in ANSI-Units; JSON mit denselben Angaben. Ohne Treffer oder
/// wenn git scheitert ein Hinweis mit dem Grund. Die Zeilen sind verkettet statt mit Format gebaut: Free Pascal
/// verliert in %s-Argumenten Zeichen wie "−" (wie Mcp.Internals.HistoryReport).</remarks>
unit Atlas.Common.History.TextReport;

interface

uses
  System.JSON,
  Atlas.Common.History.Contract;

type
  TTextHistoryReport = class
  public const
    /// <summary>Länge der Kennung eines Commits in der Markdown-Antwort.</summary>
    cShortRevision = 8;
  public
    /// <summary>Sucht mit AVcs nach AQuery und gibt die Antwort als Markdown bzw. JSON.</summary>
    class function Answer(const AVcs: ITextHistoryVcs; const AQuery: TTextHistoryQuery; AJson: Boolean): string;
      static;
    /// <summary>Antwort als Text: je Commit eine Zeile (ohne Pfad in der Anfrage auch die Dateien), danach der letzte
    /// Commit, der den Text entfernte, und Hinweise auf ein vorzeitiges Ende und einen flachen Klon. Ohne Commits ein
    /// Satz mit diesen Hinweisen.</summary>
    class function Markdown(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult): string; static;
    /// <summary>AFailed: git ist gescheitert (AResult nennt nur den Grund). "start", "checked" und "part" setzen die
    /// Suche fort.</summary>
    class function Json(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult;
      AFailed: Boolean): string; static;
    /// <summary>Wie Json als Objekt; es gehört dem Aufrufer.</summary>
    class function JsonObject(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult;
      AFailed: Boolean): TJSONObject; static;
    /// <summary>Hinweis ohne Git; AReason sagt warum.</summary>
    class function NoVcs(const AText, AReason: string): string; static;
    /// <summary>"text", "word" oder "regex".</summary>
    class function ModeKey(AMode: TTextHistoryMode): string; static;
    /// <summary>Hinweis, dass Umlaute aus AQuery in ANSI-Units übersehen sein können: ohne Treffer in AResult immer,
    /// sonst nur, wenn sich ANSI-Units nicht alle durchsuchen ließen. '' bei reinem ASCII.</summary>
    class function EncodingHint(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult): string; static;
    /// <summary>Meldung einer gescheiterten Suche mit dem Grund aus AResult.Error.</summary>
    class function FailureText(const AResult: TTextHistoryResult): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Common.History.Keys,
  Atlas.Common.History.TextSearch,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTextReportText = (Word, Regex, IgnoreCase, FirstParent, InPath, Repository, Commits, OneCommit, Moved, LastRemoved,
    Limit, TimeLimit, Cancelled, Shallow, NoCommits, Failed, NoReason, NoVcs, Uncounted, Partial, Encoding);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TTextReportText] of TAtlasText = (
    (De: 'ganzes Wort'; En: 'whole word'),
    (De: 'Regex'; En: 'regex'),
    (De: 'ohne Groß/klein'; En: 'ignoring case'),
    (De: 'erste Elternlinie'; En: 'first parent'),
    (De: 'in '; En: 'in '),
    (De: 'im ganzen Repository'; En: 'in the whole repository'),
    (De: ' Commits'; En: ' commits'),
    (De: '1 Commit'; En: '1 commit'),
    (De: '(verschoben)'; En: '(moved)'),
    (De: 'Zuletzt entfernt: '; En: 'Last removed: '),
    (De: 'Grenze erreicht: höchstens %d Commits (limit); %d von %d Commits geprüft, ältere fehlen.';
     En: 'Limit reached: at most %d commits (limit); %d of %d commits checked, older ones are missing.'),
    (De: 'Abgebrochen nach %d s (Zeitlimit, vcs.timeoutSeconds): %d von %d Commits geprüft, ältere fehlen.';
     En: 'Stopped after %d s (time limit, vcs.timeoutSeconds): %d of %d commits checked, older ones are missing.'),
    (De: 'Abgebrochen nach %d s: %d von %d Commits geprüft, ältere fehlen.';
     En: 'Cancelled after %d s: %d of %d commits checked, older ones are missing.'),
    (De: 'Flacher Klon: Commits vor seiner Grenze fehlen (git fetch --unshallow holt sie).';
     En: 'Shallow clone: commits before its boundary are missing (git fetch --unshallow fetches them).'),
    (De: 'Kein Commit, in dem sich die Zahl der Vorkommen geändert hat: ';
     En: 'No commit changed the number of occurrences of '),
    (De: 'Suche im Verlauf gescheitert: '; En: 'Search in the history failed: '),
    (De: 'git fehlt oder ist gescheitert.'; En: 'git is missing or failed.'),
    (De: 'Die Suche im Verlauf braucht ein Git-Repository.'; En: 'The search in the history needs a Git repository.'),
    (De: '(nicht alle Vorkommen gezählt)'; En: '(not all occurrences counted)'),
    (De: '%d von %d Commits geprüft, ältere fehlen.'; En: '%d of %d commits checked, older ones are missing.'),
    (De: 'Umlaute findet git in ANSI-Units nicht immer. Zur Sicherheit nach einem Teil des Textes ohne Umlaute suchen.';
     En: 'Git does not always find umlauts in ANSI units. To be sure, search for a part of the text without umlauts.'));

function ShortRevision(const ARevision: string): string;
begin
  Result := Copy(ARevision, 1, TTextHistoryReport.cShortRevision);
end;

function DateText(AValue: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd', AValue, TFormatSettings.Invariant);
end;

/// <summary>"+2", "−1", "+1 / −1" oder "±0".</summary>
function CountText(AAdded, ARemoved: Integer): string;
begin
  Result := '';
  if AAdded > 0 then
  begin
    Result := '+' + IntToStr(AAdded);
  end;
  if (AAdded > 0) and (ARemoved > 0) then
  begin
    Result := Result + ' / ';
  end;
  if ARemoved > 0 then
  begin
    Result := Result + '−' + IntToStr(ARemoved);
  end;
  if Result = '' then
  begin
    Result := '±0';
  end;
end;

/// <summary>Kopfzeile: Text, Art der Suche, Ort und Anzahl.</summary>
function HeaderText(const AQuery: TTextHistoryQuery; ACount: Integer): string;
var
  mKinds: TArray<string>;
begin
  mKinds := nil;
  case AQuery.Mode of
    TTextHistoryMode.Text:
      ;
    TTextHistoryMode.Word:
      mKinds := mKinds + [cTexts[TTextReportText.Word].Text];
    TTextHistoryMode.Regex:
      mKinds := mKinds + [cTexts[TTextReportText.Regex].Text];
  end;
  if AQuery.IgnoreCase then
  begin
    mKinds := mKinds + [cTexts[TTextReportText.IgnoreCase].Text];
  end;
  if AQuery.FirstParent then
  begin
    mKinds := mKinds + [cTexts[TTextReportText.FirstParent].Text];
  end;
  Result := '"' + AQuery.Text + '"';
  if Length(mKinds) > 0 then
  begin
    Result := Result + ' (' + string.Join(', ', mKinds) + ')';
  end;
  if AQuery.Path = '' then
  begin
    Result := Result + ' ' + cTexts[TTextReportText.Repository].Text;
  end
  else
  begin
    Result := Result + ' ' + cTexts[TTextReportText.InPath].Text + AQuery.Path;
  end;
  if ACount = 1 then
  begin
    Result := Result + ' – ' + cTexts[TTextReportText.OneCommit].Text;
  end
  else
  begin
    Result := Result + ' – ' + IntToStr(ACount) + cTexts[TTextReportText.Commits].Text;
  end;
end;

function CommitLine(const ACommit: TTextHistoryCommit): string;
begin
  Result := CountText(ACommit.Added, ACommit.Removed) + '  ' + ShortRevision(ACommit.Revision) + '  ' +
    DateText(ACommit.Date) + '  ' + ACommit.Author + '  ' + ACommit.Summary;
  if ACommit.Moved then
  begin
    Result := Result + '  ' + cTexts[TTextReportText.Moved].Text;
  end;
  if ACommit.Uncounted then
  begin
    Result := Result + '  ' + cTexts[TTextReportText.Uncounted].Text;
  end;
end;

/// <summary>Pfad von AFile mit seinen Zahlen; ohne gezählte Vorkommen nur der Pfad.</summary>
function FileText(const AFile: TTextHistoryFile): string;
begin
  Result := AFile.Path;
  if (AFile.Added > 0) or (AFile.Removed > 0) then
  begin
    Result := Result + ' ' + CountText(AFile.Added, AFile.Removed);
  end;
end;

function FilesLine(const ACommit: TTextHistoryCommit): string;
var
  mParts: TArray<string>;
  mFile: TTextHistoryFile;
begin
  mParts := nil;
  for mFile in ACommit.Files do
  begin
    mParts := mParts + [FileText(mFile)];
  end;
  Result := '    ' + string.Join(', ', mParts);
end;

/// <summary>Hinweise auf ein vorzeitiges Ende, einen flachen Klon und die Kodierung, je mit einer Leerzeile davor.
/// </summary>
function NotesText(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult): string;
const
  cBreak = #10#10;
var
  mSeconds: Integer;
begin
  Result := '';
  mSeconds := Integer(AResult.ElapsedMs div 1000);
  case AResult.Stop of
    TTextHistoryStop.None:
      ;
    TTextHistoryStop.Limit:
      Result := cBreak + cTexts[TTextReportText.Limit].Fmt([AQuery.Limit, AResult.Checked, AResult.Total]);
    TTextHistoryStop.TimeLimit:
      Result := cBreak + cTexts[TTextReportText.TimeLimit].Fmt([mSeconds, AResult.Checked, AResult.Total]);
    TTextHistoryStop.Cancelled:
      Result := cBreak + cTexts[TTextReportText.Cancelled].Fmt([mSeconds, AResult.Checked, AResult.Total]);
    TTextHistoryStop.Failed:
      Result := cBreak + TTextHistoryReport.FailureText(AResult) + ' ' +
        cTexts[TTextReportText.Partial].Fmt([AResult.Checked, AResult.Total]);
  end;
  if AResult.Shallow then
  begin
    Result := Result + cBreak + cTexts[TTextReportText.Shallow].Text;
  end;
  if TTextHistoryReport.EncodingHint(AQuery, AResult) <> '' then
  begin
    Result := Result + cBreak + TTextHistoryReport.EncodingHint(AQuery, AResult);
  end;
end;

{ TTextHistoryReport }

class function TTextHistoryReport.ModeKey(AMode: TTextHistoryMode): string;
begin
  Result := '';
  case AMode of
    TTextHistoryMode.Text:
      Result := 'text';
    TTextHistoryMode.Word:
      Result := 'word';
    TTextHistoryMode.Regex:
      Result := 'regex';
  end;
end;

class function TTextHistoryReport.EncodingHint(const AQuery: TTextHistoryQuery;
  const AResult: TTextHistoryResult): string;
begin
  Result := '';
  if AResult.AnsiMissed or (TTextHistory.DependsOnEncoding(AQuery) and (Length(AResult.Commits) = 0)) then
  begin
    Result := cTexts[TTextReportText.Encoding].Text;
  end;
end;

class function TTextHistoryReport.FailureText(const AResult: TTextHistoryResult): string;
begin
  Result := AResult.Error;
  if Result = '' then
  begin
    Result := cTexts[TTextReportText.NoReason].Text;
  end;
  Result := cTexts[TTextReportText.Failed].Text + Result;
end;

class function TTextHistoryReport.NoVcs(const AText, AReason: string): string;
begin
  Result := '"' + AText + '": ' + AReason + '. ' + cTexts[TTextReportText.NoVcs].Text;
end;

class function TTextHistoryReport.Markdown(const AQuery: TTextHistoryQuery;
  const AResult: TTextHistoryResult): string;
var
  mBuilder: TStringBuilder;
  mCommit: TTextHistoryCommit;
  mLast: Integer;
begin
  if Length(AResult.Commits) = 0 then
  begin
    Exit(cTexts[TTextReportText.NoCommits].Text + '"' + AQuery.Text + '"' + NotesText(AQuery, AResult));
  end;
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(HeaderText(AQuery, Length(AResult.Commits)));
    for mCommit in AResult.Commits do
    begin
      mBuilder.Append(#10).Append(CommitLine(mCommit).TrimRight);
      if AQuery.Path = '' then
      begin
        mBuilder.Append(#10).Append(FilesLine(mCommit));
      end;
    end;
    mLast := TTextHistory.LastRemoved(AResult.Commits);
    if mLast >= 0 then
    begin
      mCommit := AResult.Commits[mLast];
      mBuilder.Append(#10#10).Append(cTexts[TTextReportText.LastRemoved].Text + ShortRevision(mCommit.Revision) +
        ' (' + DateText(mCommit.Date) + ') ' + mCommit.Summary);
    end;
    mBuilder.Append(NotesText(AQuery, AResult));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function CommitJson(const ACommit: TTextHistoryCommit): TJSONObject;
var
  mFiles: TJSONArray;
  mFile: TTextHistoryFile;
  mEntry: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('revision', ACommit.Revision);
  Result.AddPair('date', FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss"Z"', ACommit.Date, TFormatSettings.Invariant));
  Result.AddPair('author', ACommit.Author);
  Result.AddPair('summary', ACommit.Summary);
  Result.AddPair('added', TJSONNumber.Create(ACommit.Added));
  Result.AddPair('removed', TJSONNumber.Create(ACommit.Removed));
  Result.AddPair('moved', TJSONBool.Create(ACommit.Moved));
  TJsonBuild.AddFlag(Result, 'uncounted', ACommit.Uncounted);
  mFiles := TJSONArray.Create;
  Result.AddPair('files', mFiles);
  for mFile in ACommit.Files do
  begin
    mEntry := TJSONObject.Create;
    mFiles.AddElement(mEntry);
    mEntry.AddPair('path', mFile.Path);
    mEntry.AddPair('added', TJSONNumber.Create(mFile.Added));
    mEntry.AddPair('removed', TJSONNumber.Create(mFile.Removed));
  end;
end;

class function TTextHistoryReport.Json(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult;
  AFailed: Boolean): string;
begin
  Result := TJsonBuild.TextAndFree(JsonObject(AQuery, AResult, AFailed));
end;

class function TTextHistoryReport.JsonObject(const AQuery: TTextHistoryQuery; const AResult: TTextHistoryResult;
  AFailed: Boolean): TJSONObject;
var
  mRoot: TJSONObject;
  mCommits: TJSONArray;
  mCommit: TTextHistoryCommit;
  mLast: Integer;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', 'json');
    mRoot.AddPair('text', AQuery.Text);
    mRoot.AddPair('mode', ModeKey(AQuery.Mode));
    mRoot.AddPair('ignoreCase', TJSONBool.Create(AQuery.IgnoreCase));
    TJsonBuild.AddFlag(mRoot, 'firstParent', AQuery.FirstParent);
    mRoot.AddPair('path', AQuery.Path);
    mRoot.AddPair('count', TJSONNumber.Create(Length(AResult.Commits)));
    mRoot.AddPair('limit', TJSONNumber.Create(AQuery.Limit));
    mRoot.AddPair('complete', TJSONBool.Create(not AFailed and (AResult.Stop = TTextHistoryStop.None)));
    TJsonBuild.AddText(mRoot, 'stop', TSymbolHistory.StopKey(AResult.Stop));
    TJsonBuild.AddText(mRoot, 'start', AResult.Start);
    mRoot.AddPair('checked', TJSONNumber.Create(AResult.Checked));
    mRoot.AddPair('total', TJSONNumber.Create(AResult.Total));
    TJsonBuild.AddNumber(mRoot, 'part', AResult.PartSize);
    TJsonBuild.AddNumber(mRoot, 'elapsedMs', AResult.ElapsedMs);
    TJsonBuild.AddFlag(mRoot, 'shallow', AResult.Shallow);
    TJsonBuild.AddFlag(mRoot, 'failed', AFailed);
    if AFailed or (AResult.Stop = TTextHistoryStop.Failed) then
    begin
      mRoot.AddPair('error', FailureText(AResult));
    end;
    TJsonBuild.AddText(mRoot, 'hint', EncodingHint(AQuery, AResult));
    TJsonBuild.AddFlag(mRoot, 'ansiMissed', AResult.AnsiMissed);
    mLast := TTextHistory.LastRemoved(AResult.Commits);
    if mLast >= 0 then
    begin
      mRoot.AddPair('lastRemoved', AResult.Commits[mLast].Revision);
    end;
    mCommits := TJSONArray.Create;
    mRoot.AddPair('commits', mCommits);
    for mCommit in AResult.Commits do
    begin
      mCommits.AddElement(CommitJson(mCommit));
    end;
    Result := mRoot;
    mRoot := nil;
  finally
    mRoot.Free;
  end;
end;

class function TTextHistoryReport.Answer(const AVcs: ITextHistoryVcs; const AQuery: TTextHistoryQuery;
  AJson: Boolean): string;
var
  mResult: TTextHistoryResult;
  mFailed: Boolean;
begin
  mFailed := not AVcs.TextLog(AQuery, mResult);
  if AJson then
  begin
    Result := TTextHistoryReport.Json(AQuery, mResult, mFailed);
  end
  else if mFailed then
  begin
    Result := FailureText(mResult);
  end
  else
  begin
    Result := TTextHistoryReport.Markdown(AQuery, mResult);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.History.TextReport', cTexts);

end.
