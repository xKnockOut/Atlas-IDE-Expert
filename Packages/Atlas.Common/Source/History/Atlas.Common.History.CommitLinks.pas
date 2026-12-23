/// <summary>Verweise einer Commit-Nachricht (#2588): Pull Request, Issues und mit Schlüsselwort geschlossene Issues.
/// </summary>
/// <remarks>
/// Zeilenhistorie bis zum Pull Request (#2588), ohne Netz: nur aus der Nachricht.
/// - Pull Request aus der ersten Zeile: GitHub-Merge-Commit „Merge pull request #418 from …“, Titel eines Squash-
///   oder Rebase-Merges mit „(#418)“ am Ende, Azure DevOps „Merged PR 418: …“ und Bitbucket „(pull request #12)“ am
///   Ende. Eine Nummer mitten im Titel oder aus einem fremden Repository (owner/repo#12) ist kein Pull Request.
/// - Issues: Kennungen wie TSymbolCommits.IssueKeys, ohne die Kennung des Pull Requests.
/// - Closes: Kennungen direkt nach einem Schlüsselwort von GitHub (close, closes, closed, fix, fixes, fixed,
///   resolve, resolves, resolved; Groß- und Kleinschreibung egal, „:“ erlaubt).
/// Den Pull Request über die API von GitHub (auch bei Squash ohne Nummer im Titel) und den Zustand der Issues
/// ergänzt erst die IDE (offen, Teil von #2588).</remarks>
unit Atlas.Common.History.CommitLinks;

interface

type
  /// <summary>Verweise einer Commit-Nachricht; Value-Typ.</summary>
  TCommitLinks = record
    /// <summary>Nummer des Pull Requests im eigenen Repository; 0 ohne.</summary>
    PullRequest: Integer;
    /// <summary>Issue-Kennungen ohne den Pull Request, ohne Doppelte, in Reihenfolge.</summary>
    Issues: TArray<string>;
    /// <summary>Teil von Issues, der mit einem Schlüsselwort (Closes, Fixes, Resolves …) geschlossen wird.</summary>
    Closes: TArray<string>;
    /// <summary>Verweise in AMessage.</summary>
    class function Parse(const AMessage: string): TCommitLinks; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.History.Commits;

const
  cMergePrefix = 'Merge pull request #';
  cAzurePrefix = 'Merged PR ';
  cBitbucketPrefix = 'pull request #';
  cClosingWords: array[0..8] of string = ('close', 'closes', 'closed', 'fix', 'fixes', 'fixed', 'resolve',
    'resolves', 'resolved');

/// <summary>Zahl aus den Ziffern am Anfang von AText; 0 ohne Ziffer. AEnd: Position hinter den Ziffern.</summary>
function LeadingNumber(const AText: string; out AEnd: Integer): Integer;
begin
  AEnd := 1;
  while (AEnd <= Length(AText)) and CharInSet(AText[AEnd], ['0'..'9']) do
  begin
    Inc(AEnd);
  end;
  Result := StrToIntDef(Copy(AText, 1, AEnd - 1), 0);
end;

/// <summary>Nummer nach APrefix am Anfang von ASummary, gefolgt von einem Zeichen aus AStops oder dem Ende; 0 sonst.
/// </summary>
function NumberAfter(const ASummary, APrefix: string; const AStops: TSysCharSet): Integer;
var
  mRest: string;
  mEnd: Integer;
begin
  Result := 0;
  if StartsText(APrefix, ASummary) then
  begin
    mRest := Copy(ASummary, Length(APrefix) + 1, MaxInt);
    Result := LeadingNumber(mRest, mEnd);
    if (mEnd <= Length(mRest)) and not CharInSet(mRest[mEnd], AStops) then
    begin
      Result := 0;
    end;
  end;
end;

/// <summary>Nummer aus „(#418)“ bzw. „(pull request #12)“ am Ende von ASummary; 0 sonst.</summary>
function TrailingNumber(const ASummary: string): Integer;
var
  mOpen, mEnd: Integer;
  mInner: string;
begin
  Result := 0;
  if not EndsStr(')', ASummary) then
  begin
    Exit;
  end;
  mOpen := LastDelimiter('(', ASummary);
  mInner := Copy(ASummary, mOpen + 1, Length(ASummary) - mOpen - 1);
  if StartsText(cBitbucketPrefix, mInner) then
  begin
    mInner := Copy(mInner, Length(cBitbucketPrefix), MaxInt);
  end;
  if StartsStr('#', mInner) then
  begin
    Result := LeadingNumber(Copy(mInner, 2, MaxInt), mEnd);
    if mEnd <> Length(mInner) then
    begin
      Result := 0;
    end;
  end;
end;

/// <summary>Pull Request aus der ersten Zeile ASummary; 0 ohne.</summary>
function PullRequestOf(const ASummary: string): Integer;
begin
  Result := NumberAfter(ASummary, cMergePrefix, [' ']);
  if Result = 0 then
  begin
    Result := NumberAfter(ASummary, cAzurePrefix, [':']);
  end;
  if Result = 0 then
  begin
    Result := TrailingNumber(ASummary);
  end;
end;

function IsClosingWord(const AWord: string): Boolean;
begin
  Result := MatchText(AWord, cClosingWords);
end;

/// <summary>Kennungen direkt nach einem Schlüsselwort in AMessage, die in AIssues vorkommen.</summary>
function ClosedKeys(const AMessage: string; const AIssues: TArray<string>): TArray<string>;
var
  mWords, mKeys: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mWords := AMessage.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
  for mIndex := 0 to High(mWords) - 1 do
  begin
    // Auch „(fixes #12)“ und „**Closes:** #7“.
    if IsClosingWord(mWords[mIndex].TrimLeft(['(', '[', '*', '_']).TrimRight([':', '*', '_'])) then
    begin
      mKeys := TSymbolCommits.IssueKeys(mWords[mIndex + 1]);
      if (Length(mKeys) > 0) and MatchText(mKeys[0], AIssues) and not MatchText(mKeys[0], Result) then
      begin
        Result := Result + [mKeys[0]];
      end;
    end;
  end;
end;

class function TCommitLinks.Parse(const AMessage: string): TCommitLinks;
var
  mKey, mOwn: string;
begin
  Result := Default(TCommitLinks);
  Result.PullRequest := PullRequestOf(TSymbolCommits.Summary(AMessage));
  mOwn := '';
  if Result.PullRequest > 0 then
  begin
    mOwn := '#' + IntToStr(Result.PullRequest);
  end;
  for mKey in TSymbolCommits.IssueKeys(AMessage) do
  begin
    if mKey <> mOwn then
    begin
      Result.Issues := Result.Issues + [mKey];
    end;
  end;
  Result.Closes := ClosedKeys(AMessage, Result.Issues);
end;

end.
