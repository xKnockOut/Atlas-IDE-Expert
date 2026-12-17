/// <summary>Antwort der Suche im Verlauf (#2289) als Markdown: eine Zeile je Commit mit Vorkommen, Kennung, Datum und
/// Autor.</summary>
/// <remarks>
/// Antwort der Suche im Verlauf (#2289): Markdown mit einer Zeile je Commit (Vorkommen +n / −m, Kennung, Datum,
/// Autor, erste Zeile der Nachricht), bei der Suche über das ganze Repository darunter die Dateien, dazu „Zuletzt
/// entfernt“ und eine erreichte Grenze; JSON mit denselben Angaben. Ohne Treffer oder wenn git scheitert ein
/// Hinweis. Die Zeilen sind verkettet statt mit Format gebaut: Free Pascal verliert in %s-Argumenten Zeichen wie
/// "−" (wie Atlas.Common.History.Report).</remarks>
unit Atlas.Common.History.TextReport;

interface

uses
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
    /// Commit, der den Text entfernte, und ein Hinweis bei erreichter Grenze. Ohne Commits nur ein Satz.</summary>
    class function Markdown(const AQuery: TTextHistoryQuery; const ACommits: TArray<TTextHistoryCommit>): string;
      static;
    /// <summary>AFailed: git ist gescheitert (ACommits leer).</summary>
    class function Json(const AQuery: TTextHistoryQuery; const ACommits: TArray<TTextHistoryCommit>;
      AFailed: Boolean): string; static;
    /// <summary>Hinweis ohne Git; AReason sagt warum.</summary>
    class function NoVcs(const AText, AReason: string): string; static;
    /// <summary>"text", "word" oder "regex".</summary>
    class function ModeKey(AMode: TTextHistoryMode): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.History.TextSearch,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTextReportText = (Word, Regex, IgnoreCase, InPath, Repository, Commits, OneCommit, Moved, LastRemoved, Limit,
    NoCommits, Failed, NoVcs);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TTextReportText] of TAtlasText = (
    (De: 'ganzes Wort'; En: 'whole word'),
    (De: 'Regex'; En: 'regex'),
    (De: 'ohne Groß/klein'; En: 'ignoring case'),
    (De: 'in '; En: 'in '),
    (De: 'im ganzen Repository'; En: 'in the whole repository'),
    (De: ' Commits'; En: ' commits'),
    (De: '1 Commit'; En: '1 commit'),
    (De: '(verschoben)'; En: '(moved)'),
    (De: 'Zuletzt entfernt: '; En: 'Last removed: '),
    (De: 'Grenze erreicht: höchstens %d Commits (limit); ältere fehlen.';
     En: 'Limit reached: at most %d commits (limit); older ones are missing.'),
    (De: 'Kein Commit, in dem sich die Zahl der Vorkommen geändert hat: ';
     En: 'No commit changed the number of occurrences of '),
    (De: 'Suche im Verlauf gescheitert: git fehlt, ist gescheitert oder hat das Zeitlimit (vcs.timeoutSeconds) ' +
     'überschritten.';
     En: 'Search in the history failed: git is missing, failed or exceeded the time limit (vcs.timeoutSeconds).'),
    (De: 'Die Suche im Verlauf braucht ein Git-Repository.'; En: 'The search in the history needs a Git repository.'));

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
end;

function FilesLine(const ACommit: TTextHistoryCommit): string;
var
  mParts: TArray<string>;
  mFile: TTextHistoryFile;
begin
  mParts := nil;
  for mFile in ACommit.Files do
  begin
    mParts := mParts + [mFile.Path + ' ' + CountText(mFile.Added, mFile.Removed)];
  end;
  Result := '    ' + string.Join(', ', mParts);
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

class function TTextHistoryReport.NoVcs(const AText, AReason: string): string;
begin
  Result := '"' + AText + '": ' + AReason + '. ' + cTexts[TTextReportText.NoVcs].Text;
end;

class function TTextHistoryReport.Markdown(const AQuery: TTextHistoryQuery;
  const ACommits: TArray<TTextHistoryCommit>): string;
var
  mBuilder: TStringBuilder;
  mCommit: TTextHistoryCommit;
  mLast: Integer;
begin
  if Length(ACommits) = 0 then
  begin
    Exit(cTexts[TTextReportText.NoCommits].Text + '"' + AQuery.Text + '"');
  end;
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(HeaderText(AQuery, Length(ACommits)));
    for mCommit in ACommits do
    begin
      mBuilder.Append(#10).Append(CommitLine(mCommit).TrimRight);
      if AQuery.Path = '' then
      begin
        mBuilder.Append(#10).Append(FilesLine(mCommit));
      end;
    end;
    mLast := TTextHistory.LastRemoved(ACommits);
    if mLast >= 0 then
    begin
      mBuilder.Append(#10#10).Append(cTexts[TTextReportText.LastRemoved].Text +
        ShortRevision(ACommits[mLast].Revision) +
        ' (' + DateText(ACommits[mLast].Date) + ') ' + ACommits[mLast].Summary);
    end;
    if Length(ACommits) >= AQuery.Limit then
    begin
      mBuilder.Append(#10#10).Append(cTexts[TTextReportText.Limit].Fmt([AQuery.Limit]));
    end;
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

class function TTextHistoryReport.Json(const AQuery: TTextHistoryQuery; const ACommits: TArray<TTextHistoryCommit>;
  AFailed: Boolean): string;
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
    mRoot.AddPair('path', AQuery.Path);
    mRoot.AddPair('count', TJSONNumber.Create(Length(ACommits)));
    mRoot.AddPair('limit', TJSONNumber.Create(AQuery.Limit));
    mRoot.AddPair('complete', TJSONBool.Create(not AFailed and (Length(ACommits) < AQuery.Limit)));
    TJsonBuild.AddFlag(mRoot, 'failed', AFailed);
    mLast := TTextHistory.LastRemoved(ACommits);
    if mLast >= 0 then
    begin
      mRoot.AddPair('lastRemoved', ACommits[mLast].Revision);
    end;
    mCommits := TJSONArray.Create;
    mRoot.AddPair('commits', mCommits);
    for mCommit in ACommits do
    begin
      mCommits.AddElement(CommitJson(mCommit));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TTextHistoryReport.Answer(const AVcs: ITextHistoryVcs; const AQuery: TTextHistoryQuery;
  AJson: Boolean): string;
var
  mCommits: TArray<TTextHistoryCommit>;
  mFailed: Boolean;
begin
  mFailed := not AVcs.TextLog(AQuery, mCommits);
  if mFailed then
  begin
    mCommits := nil;
  end;
  if AJson then
  begin
    Result := TTextHistoryReport.Json(AQuery, mCommits, mFailed);
  end
  else if mFailed then
  begin
    Result := cTexts[TTextReportText.Failed].Text;
  end
  else
  begin
    Result := TTextHistoryReport.Markdown(AQuery, mCommits);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.History.TextReport', cTexts);

end.
