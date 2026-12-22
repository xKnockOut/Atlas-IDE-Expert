/// <summary>Lesen bei GitHub rund ums Schreiben: Issue, eigener Login und die Werte des Repositorys.</summary>
/// <remarks>
/// Für das Ändern von Issues (Atlas.IDE.Tracker.Issues.Providers.GitHub) und
/// den Befehl auf mehrere Issues (#3804). Ein Fehler kommt mit HTTP-Status und
/// Text zurück, damit der Aufrufer Abfragelimit und fehlende Rechte erkennt.
/// Labels, mögliche Zuständige und offene Meilensteine liest Atlas seitenweise,
/// höchstens cMaxPages Seiten; alle Seiten zusammen in ACall.TimeoutMs.</remarks>
unit Atlas.IDE.Tracker.Issues.GitHubReads;

interface

uses
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>GET-Anfragen an GitHub mit Status und Fehlertext.</summary>
  TAtlasGitHubReads = class
  public const
    /// <summary>Höchstens so viele Seiten zu 100 Einträgen je Liste.</summary>
    cMaxPages = 10;
  public
    /// <summary>GET auf AUrl: Fehler ohne Antwort oder mit anderem Status als 200, sonst Ok mit AText.</summary>
    class function Text(const ACall: TAtlasTrackerCall; const AUrl: string; out AText: string;
      out AStatus: Integer): TAtlasTrackerWriteResult; static;
    /// <summary>Eigener Anmeldename über /user; ohne ihn Invalid.</summary>
    class function Me(const ACall: TAtlasTrackerCall; out AMe: string): TAtlasTrackerWriteResult; static;
    /// <summary>Namen aller Labels des Repositorys.</summary>
    class function Labels(const ACall: TAtlasTrackerCall; out ANames: TArray<string>): TAtlasTrackerWriteResult;
      static;
    /// <summary>Anmeldenamen aller, denen Issues des Repositorys zugewiesen werden können.</summary>
    class function Assignees(const ACall: TAtlasTrackerCall; out ANames: TArray<string>): TAtlasTrackerWriteResult;
      static;
    /// <summary>Alle offenen Meilensteine des Repositorys.</summary>
    class function Milestones(const ACall: TAtlasTrackerCall; out AMilestones: TArray<TAtlasGitHubMilestone>):
      TAtlasTrackerWriteResult; static;
    /// <summary>ACall mit der Zeit, die davon übrig ist, seit AWatch läuft.</summary>
    class function InTime(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch): TAtlasTrackerCall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.NewIssue,
  Atlas.IDE.Tracker.Issues.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.Notify;

type
  /// <summary>Nimmt eine Seite einer Liste auf und liefert die Zahl ihrer Einträge; -1, wenn sie nicht lesbar ist.
  /// </summary>
  TPageReader = reference to function(const AText: string): Integer;

/// <summary>Liest die Seiten der Liste AUrl (schon mit Parametern) in AReader, bis eine nicht mehr voll ist.
/// </summary>
function ReadPages(const ACall: TAtlasTrackerCall; const AUrl: string; const AReader: TPageReader):
  TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mText, mUrl: string;
  mPage, mStatus, mCount: Integer;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  if AUrl = '' then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  mUrl := AUrl;
  for mPage := 1 to TAtlasGitHubReads.cMaxPages do
  begin
    Result := TAtlasGitHubReads.Text(TAtlasGitHubReads.InTime(ACall, mWatch), mUrl, mText, mStatus);
    if not Result.Succeeded then
    begin
      Exit;
    end;
    mCount := AReader(mText);
    if mCount < 0 then
    begin
      Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, '');
    end;
    if mCount < TAtlasGitHubApi.cMaxPageSize then
    begin
      Exit;
    end;
    mUrl := AUrl + '&page=' + IntToStr(mPage + 1);
  end;
end;

/// <summary>Liest das Feld AField aller Einträge der Liste AUrl.</summary>
function ReadNames(const ACall: TAtlasTrackerCall; const AUrl, AField: string; out ANames: TArray<string>):
  TAtlasTrackerWriteResult;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  Result := ReadPages(ACall, AUrl,
    function(const AText: string): Integer
    var
      mPage: TArray<string>;
    begin
      Result := -1;
      if TAtlasGitHubParse.ParseNames(AText, AField, mPage) then
      begin
        mNames := mNames + mPage;
        Result := Length(mPage);
      end;
    end);
  ANames := mNames;
end;

{ TAtlasGitHubReads }

class function TAtlasGitHubReads.InTime(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch): TAtlasTrackerCall;
begin
  Result := ACall;
  Result.TimeoutMs := TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs);
end;

class function TAtlasGitHubReads.Text(const ACall: TAtlasTrackerCall; const AUrl: string; out AText: string;
  out AStatus: Integer): TAtlasTrackerWriteResult;
var
  mError: TAtlasCiFetchError;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  AStatus := 0;
  AText := '';
  if ACall.TimeoutMs <= 0 then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  end
  else if not ACall.Transport.Get(AUrl, ACall.TimeoutMs, AStatus, AText, mError) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(mError, 0, '');
  end
  else if AStatus <> TAtlasHttpStatus.cOk then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasGitHubApi.ErrorOfStatus(AStatus), AStatus,
      TAtlasGitHubApi.ErrorMessage(AText));
  end;
end;

class function TAtlasGitHubReads.Me(const ACall: TAtlasTrackerCall; out AMe: string): TAtlasTrackerWriteResult;
var
  mText: string;
  mStatus: Integer;
begin
  AMe := '';
  Result := Text(ACall, TAtlasGitHubApi.Base(ACall.Target) + '/user', mText, mStatus);
  if Result.Succeeded then
  begin
    AMe := TAtlasTrackerNotify.LoginOf(mText);
    if AMe = '' then
    begin
      Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, '');
    end;
  end;
end;

class function TAtlasGitHubReads.Labels(const ACall: TAtlasTrackerCall; out ANames: TArray<string>):
  TAtlasTrackerWriteResult;
begin
  Result := ReadNames(ACall, TAtlasNewIssues.GitHubLabelsUrl(ACall.Target), 'name', ANames);
end;

class function TAtlasGitHubReads.Assignees(const ACall: TAtlasTrackerCall; out ANames: TArray<string>):
  TAtlasTrackerWriteResult;
begin
  Result := ReadNames(ACall, TAtlasNewIssues.GitHubAssigneesUrl(ACall.Target), 'login', ANames);
end;

class function TAtlasGitHubReads.Milestones(const ACall: TAtlasTrackerCall;
  out AMilestones: TArray<TAtlasGitHubMilestone>): TAtlasTrackerWriteResult;
var
  mMilestones: TArray<TAtlasGitHubMilestone>;
begin
  mMilestones := nil;
  Result := ReadPages(ACall, TAtlasGitHubNewIssue.MilestonesUrl(ACall.Target),
    function(const AText: string): Integer
    var
      mPage: TArray<TAtlasGitHubMilestone>;
    begin
      Result := -1;
      if TAtlasGitHubNewIssue.ParseMilestones(AText, mPage) then
      begin
        mMilestones := mMilestones + mPage;
        Result := Length(mPage);
      end;
    end);
  AMilestones := mMilestones;
end;

end.
