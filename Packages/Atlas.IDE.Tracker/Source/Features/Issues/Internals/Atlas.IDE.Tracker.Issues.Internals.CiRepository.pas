/// <summary>Repository beim CI-Anbieter aus der Versionsverwaltung: Adresse und Job für den Abschnitt ci.</summary>
/// <remarks>
/// GitHub Actions und GitLab CI (#1435) brauchen in .atlas keine Adresse und keinen Job: Beides steht in der Adresse
/// von „origin“ der Arbeitskopie. Ergänzt wird nur, wenn „origin“ auf den erwarteten Rechner zeigt: ohne ci.url auf
/// github.com bzw. gitlab.com, sonst auf den Rechner von ci.url. So fragt Atlas nie einen Rechner, den niemand als
/// Build-Server genannt hat. Ohne Netz und ohne IDE; die Adresse liest der Aufrufer (NeedsOrigin).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiRepository;

interface

uses
  Atlas.Plugin.Settings.TeamFile;

type
  /// <summary>Leitet Adresse und Job aus „origin“ ab.</summary>
  TAtlasCiRepository = class
  public
    /// <summary>Rechner (klein, ohne Port) und Pfad ("owner/repo") einer Adresse der Versionsverwaltung (https, ssh,
    /// git@rechner:pfad); False bei anderem Text.</summary>
    class function Split(const AOriginUrl: string; out AHost, APath: string): Boolean; static;
    /// <summary>Fehlt ACi etwas, das „origin“ beantwortet? ADefaultProvider gilt ohne ci.provider.</summary>
    class function NeedsOrigin(const ACi: TAtlasTeamCi; const ADefaultProvider: string): Boolean; static;
    /// <summary>ACi mit Anbieter (ohne eigenen ADefaultProvider), Adresse und Job aus AOriginUrl. Ganz ohne
    /// Abschnitt ci gilt der Branch der Arbeitskopie (Multibranch).</summary>
    class function Completed(const ACi: TAtlasTeamCi; const ADefaultProvider, AOriginUrl: string): TAtlasTeamCi;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses;

const
  // Rechner und Pfad in Gruppe 1 und 2: https://[ich@]rechner[:port]/pfad, ssh://…, git@rechner:pfad.
  cUrlPattern = '^(?:https?|ssh)://(?:[^@/]+@)?([^/:@]+)(?::\d+)?/(.+)$';
  cScpPattern = '^[^@/:\s]+@([^/:@]+):(.+)$';
  cGitSuffix = '.git';
  // Die Hersteller nehmen SSH über Port 443 unter eigenen Rechnern an.
  cSshHosts: array[0..1] of string = ('ssh.github.com', 'altssh.gitlab.com');
  cWebHosts: array[0..1] of string = ('github.com', 'gitlab.com');
  cHttps = 'https://';

/// <summary>Adresse des Anbieters im Netz, wenn .atlas keine nennt.</summary>
function PublicServer(const AProvider: string): string;
begin
  Result := cHttps + 'github.com';
  if SameText(AProvider, TAtlasCiJob.cGitLab) then
  begin
    Result := cHttps + 'gitlab.com';
  end;
end;

/// <summary>Fehlt dem Job das Repository? Bei GitHub darf er nur den Workflow nennen („ci.yml“).</summary>
function NeedsProject(const AProvider, AJob: string): Boolean;
begin
  Result := (AJob = '') or SameText(AProvider, TAtlasCiJob.cGitHub) and (Pos('/', AJob) = 0);
end;

/// <summary>Pfad des Servers AUrl hinter Rechner und Port ("gitlab/"); '' ohne.</summary>
function ServerPath(const AUrl: string): string;
var
  mHost: string;
begin
  if TAtlasCiRepository.Split(AUrl, mHost, Result) then
  begin
    Result := Result + '/';
  end;
end;

/// <summary>Projekt aus AOriginUrl, wenn die Adresse auf den Server AServer zeigt; sonst ''.</summary>
function ProjectAt(const AServer, AOriginUrl: string): string;
var
  mHost, mPrefix: string;
begin
  if not TAtlasCiRepository.Split(AOriginUrl, mHost, Result) or
    not SameText(mHost, TAtlasCiAddresses.HostOf(TAtlasCiAddresses.OriginOf(AServer))) then
  begin
    Exit('');
  end;
  mPrefix := ServerPath(AServer);
  if (mPrefix <> '') and StartsText(mPrefix, Result) then
  begin
    Delete(Result, 1, Length(mPrefix));
  end;
end;

{ TAtlasCiRepository }

class function TAtlasCiRepository.Split(const AOriginUrl: string; out AHost, APath: string): Boolean;
var
  mMatch: TMatch;
  mIndex: Integer;
begin
  AHost := '';
  APath := '';
  mMatch := TRegEx.Match(Trim(AOriginUrl), cUrlPattern, [roIgnoreCase]);
  if not mMatch.Success then
  begin
    mMatch := TRegEx.Match(Trim(AOriginUrl), cScpPattern, [roIgnoreCase]);
  end;
  Result := mMatch.Success;
  if not Result then
  begin
    Exit;
  end;
  AHost := LowerCase(mMatch.Groups[1].Value);
  mIndex := IndexStr(AHost, cSshHosts);
  if mIndex >= 0 then
  begin
    AHost := cWebHosts[mIndex];
  end;
  APath := mMatch.Groups[2].Value.Trim(['/']);
  if EndsText(cGitSuffix, APath) then
  begin
    Delete(APath, Length(APath) - Length(cGitSuffix) + 1, Length(cGitSuffix));
  end;
end;

class function TAtlasCiRepository.NeedsOrigin(const ACi: TAtlasTeamCi; const ADefaultProvider: string): Boolean;
var
  mProvider: string;
begin
  mProvider := ACi.Provider;
  if mProvider = '' then
  begin
    mProvider := ADefaultProvider;
  end;
  Result := TAtlasCiJob.KnowsRepository(mProvider) and NeedsProject(mProvider, ACi.Job);
end;

class function TAtlasCiRepository.Completed(const ACi: TAtlasTeamCi; const ADefaultProvider,
  AOriginUrl: string): TAtlasTeamCi;
var
  mServer, mProject: string;
begin
  Result := ACi;
  if Result.Provider = '' then
  begin
    Result.Provider := ADefaultProvider;
  end;
  if not TAtlasCiJob.KnowsRepository(Result.Provider) then
  begin
    Exit;
  end;
  mServer := Result.Url;
  if mServer = '' then
  begin
    mServer := PublicServer(Result.Provider);
  end;
  if NeedsProject(Result.Provider, Result.Job) then
  begin
    mProject := ProjectAt(mServer, AOriginUrl);
    if mProject = '' then
    begin
      Exit;
    end;
    // Vor dem Workflow steht das Repository.
    Result.Job := (mProject + '/' + Result.Job).Trim(['/']);
  end;
  Result.Url := mServer;
  Result.Multibranch := ACi.Multibranch or (ACi.Provider = '') and (ACi.Url = '') and (ACi.Job = '');
end;

end.
