/// <summary>Entscheidungen der Abfrage beim Build-Server für die Kachel „Testergebnisse“, ohne IDE prüfbar.</summary>
/// <remarks>
/// Zu #763 und #1967. Zusammenfassungen und .atlas liest Atlas.IDE.Tracker.Issues.Internals.TestResultsData,
/// Hintergrundarbeiter und Kachel ruft Atlas.IDE.Tracker.Issues.Providers.TestResults. Hier steht:
/// - Ob überhaupt gefragt wird (welcomePage.tests und welcomePage.tests.ci, Zugang vorhanden).
/// - Job eines Projekts aus dem Abschnitt ci von .atlas (ohne Anbieter die Vorgabe der Einstellungen), bei GitHub und
///   GitLab ergänzt um das Repository der Arbeitskopie (#1435).
/// - Welche Projekte gefragt werden (eingerichtet, nicht schon in Abfrage, nur ein Projekt bzw. ein Server) und dass
///   derselbe Job nur einmal gefragt wird.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TestFetch;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Issues.Internals.TestResults;

type
  /// <summary>Ein Job und die Projekte, deren Zusammenfassung sein Ergebnis bekommt.</summary>
  TAtlasTestResultsFetch = record
    Job: TAtlasCiJob;
    Projects: TArray<string>;
    /// <summary>Bekannter Stand des Jobs; Empty ohne.</summary>
    Known: TAtlasCiBuild;
  end;

  TAtlasTestFetchPlan = class
  public
    /// <summary>Wird beim Build-Server gefragt? Nur mit Kachel (ATests), welcomePage.tests.ci (ACi) und Zugang.
    /// </summary>
    class function Fetches(AStarted, ATests, ACi, AHasAccess: Boolean): Boolean; static;
    /// <summary>Job aus dem Abschnitt ci von .atlas für ABranch; ohne Anbieter ADefaultProvider. Bei GitHub und
    /// GitLab ergänzt AOriginUrl (origin der Arbeitskopie) Adresse und Repository (#1435); ohne Adresse kein Job.
    /// </summary>
    class function JobOf(const ACi: TAtlasTeamCi; const ADefaultProvider, ABranch, AOriginUrl: string): TAtlasCiJob;
      static;
    /// <summary>Wie JobOf mit „origin“ der Git-Arbeitskopie, in der das Projekt AProject liegt; .git/config wird nur
    /// gelesen, wenn ACi etwas fehlt.</summary>
    class function JobOfProject(const ACi: TAtlasTeamCi; const ADefaultProvider, ABranch, AProject: string):
      TAtlasCiJob; static;
    /// <summary>Job ohne Server.</summary>
    class function NoJob: TAtlasCiJob; static;
    /// <summary>AItem fragen? Eingerichtet und nicht schon in Abfrage; AOnly: nur dieses Projekt, AServer: nur Jobs
    /// dieses Servers ('' = alle).</summary>
    class function Wanted(const AItem: TAtlasTestProject; const AOnly, AServer: string): Boolean; static;
    /// <summary>AItem an AList anhängen; derselbe Job (Projektgruppe und ihr Testprojekt) wird einmal gefragt und bei
    /// beiden eingetragen.</summary>
    class procedure AddFetch(var AList: TArray<TAtlasTestResultsFetch>; const AItem: TAtlasTestProject); static;
    /// <summary>Gilt ein gelesener Wert von ATick (ms) bei ANow noch (jünger als AMaxAgeMs)?</summary>
    class function Fresh(ATick, ANow: UInt64; AMaxAgeMs: Cardinal): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.CiRepository,
  Atlas.IDE.Tracker.Issues.Internals.PathSuggestions;

class function TAtlasTestFetchPlan.Fetches(AStarted, ATests, ACi, AHasAccess: Boolean): Boolean;
begin
  Result := AStarted and ATests and ACi and AHasAccess;
end;

class function TAtlasTestFetchPlan.JobOf(const ACi: TAtlasTeamCi; const ADefaultProvider, ABranch,
  AOriginUrl: string): TAtlasCiJob;
var
  mCi: TAtlasTeamCi;
begin
  Result := NoJob;
  mCi := TAtlasCiRepository.Completed(ACi, ADefaultProvider, AOriginUrl);
  if mCi.Url <> '' then
  begin
    Result := TAtlasCiJob.Create(mCi.Provider, mCi.Url, mCi.Job, mCi.Multibranch, ABranch);
  end;
end;

class function TAtlasTestFetchPlan.JobOfProject(const ACi: TAtlasTeamCi; const ADefaultProvider, ABranch,
  AProject: string): TAtlasCiJob;
var
  mOrigin: string;
begin
  mOrigin := '';
  if TAtlasCiRepository.NeedsOrigin(ACi, ADefaultProvider) then
  begin
    mOrigin := TAtlasTrackerPathSuggestions.OriginOfFolder(ExtractFileDir(AProject));
  end;
  Result := JobOf(ACi, ADefaultProvider, ABranch, mOrigin);
end;

class function TAtlasTestFetchPlan.NoJob: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('', '', '', False, '');
end;

class function TAtlasTestFetchPlan.Wanted(const AItem: TAtlasTestProject; const AOnly, AServer: string): Boolean;
begin
  Result := AItem.Job.Configured and not AItem.Querying;
  if Result and (AOnly <> '') then
  begin
    Result := SameText(AItem.Project, AOnly);
  end;
  if Result and (AServer <> '') then
  begin
    Result := AItem.Job.Server = AServer;
  end;
end;

class procedure TAtlasTestFetchPlan.AddFetch(var AList: TArray<TAtlasTestResultsFetch>;
  const AItem: TAtlasTestProject);
var
  mIndex: Integer;
  mNext: TAtlasTestResultsFetch;
  mKnown: TAtlasCiBuild;
begin
  mKnown := TAtlasTestResults.CiFor(AItem.Summary, AItem.Job).Build;
  for mIndex := 0 to High(AList) do
  begin
    if AList[mIndex].Job.Key = AItem.Job.Key then
    begin
      AList[mIndex].Projects := AList[mIndex].Projects + [AItem.Project];
      if mKnown.TestsKnown and not AList[mIndex].Known.TestsKnown then
      begin
        AList[mIndex].Known := mKnown;
      end;
      Exit;
    end;
  end;
  mNext.Job := AItem.Job;
  mNext.Projects := [AItem.Project];
  mNext.Known := mKnown;
  AList := AList + [mNext];
end;

class function TAtlasTestFetchPlan.Fresh(ATick, ANow: UInt64; AMaxAgeMs: Cardinal): Boolean;
begin
  Result := ANow - ATick < AMaxAgeMs;
end;

end.
