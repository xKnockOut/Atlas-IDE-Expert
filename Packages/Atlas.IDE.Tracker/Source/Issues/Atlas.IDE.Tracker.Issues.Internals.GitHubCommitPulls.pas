/// <summary>Pull Requests zu einem Commit bei GitHub abfragen, ohne VCL.</summary>
/// <remarks>
/// Pull Requests zu einem Commit (#2588): GET
/// …/repos/&lt;owner/repo&gt;/commits/&lt;sha&gt;/pulls. GitHub nennt den Pull
/// Request, der den Commit in den Standard-Branch gebracht hat, sonst die
/// offenen mit diesem Commit. Eine Anfrage, nichts wird wiederholt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls;

type
  /// <summary>Abfrage der Pull Requests zu einem Commit.</summary>
  TAtlasGitHubCommitPulls = class
  public
    /// <summary>Adresse der Abfrage; '' ohne Server, Projekt oder gültigen Hash (auch bei lauter Nullen: noch nicht
    /// übernommen).</summary>
    class function Url(const ATarget: TAtlasTrackerTarget; const ACommit: string): string; static;
    /// <summary>Pull Requests zu ACommit; False mit AError bei einem Fehler (Invalid: GitHub kennt den Commit nicht).
    /// </summary>
    class function Fetch(const ACall: TAtlasTrackerCall; const ACommit: string; out APulls: TArray<TAtlasCommitPull>;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls;

const
  /// <summary>Länge eines ganzen Hashes (SHA-1); SHA-256 ist länger.</summary>
  cFullHash = 40;

{ TAtlasGitHubCommitPulls }

class function TAtlasGitHubCommitPulls.Url(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := TAtlasGitHubPulls.RepositoryUrl(ATarget);
  // Kürzeres kann eine Revision aus Subversion sein; lauter Nullen: blame zu einer Zeile, die noch nicht übernommen ist.
  if (Result = '') or (Length(ACommit) < cFullHash) or not TAtlasGitHubApi.SafeSha(ACommit) or
    (Trim(ACommit.Replace('0', ' ')) = '') then
  begin
    Exit('');
  end;
  Result := Result + '/commits/' + LowerCase(ACommit) + '/pulls';
end;

class function TAtlasGitHubCommitPulls.Fetch(const ACall: TAtlasTrackerCall; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mPulls: TArray<TAtlasGitHubPull>;
  mIndex: Integer;
begin
  APulls := nil;
  mUrl := Url(ACall.Target, ACommit);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  if not TAtlasGitHubApi.GetText(ACall.Transport, mUrl, ACall.TimeoutMs, mText, AError) then
  begin
    Exit(False);
  end;
  Result := TAtlasGitHubParse.ParsePulls(mText, mPulls);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  SetLength(APulls, Length(mPulls));
  for mIndex := 0 to High(mPulls) do
  begin
    APulls[mIndex].Number := mPulls[mIndex].Number;
    APulls[mIndex].Title := mPulls[mIndex].Title;
    APulls[mIndex].Body := mPulls[mIndex].Body;
    APulls[mIndex].State := TAtlasGitHubParse.PullState(mPulls[mIndex]);
  end;
end;

end.
