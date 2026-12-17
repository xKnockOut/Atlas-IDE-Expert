/// <summary>CI-Anbieter zum Namen aus .atlas (Jenkins, GitHub Actions, GitLab CI, TeamCity), je Aufruf neu.</summary>
/// <remarks>
/// CI-Anbieter zum Namen aus .atlas (#763, #1435): Jenkins, GitHub Actions,
/// GitLab CI und TeamCity, je Aufruf neu. Rolle Shell, weil nur sie die
/// Anbieter (Rolle Providers) kennen darf; nur die Komposition
/// (Atlas.IDE.Tracker.Shell.Composition) nutzt diese Unit, die Kachel kennt
/// keinen Anbieter.</remarks>
unit Atlas.IDE.Tracker.Shell.CiProviders;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  TAtlasCiProviders = record
  public
    /// <summary>Neuer Anbieter zu AName ("jenkins", "github", "gitlab", "teamcity"; Groß-/Kleinschreibung egal);
    /// nil für unbekannte und leere Namen.</summary>
    class function ByName(const AName: string): IAtlasCiProvider; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Providers.Jenkins,
  Atlas.IDE.Tracker.Issues.Providers.GitHubActions,
  Atlas.IDE.Tracker.Issues.Providers.GitLab,
  Atlas.IDE.Tracker.Issues.Providers.TeamCity;

{ TAtlasCiProviders }

class function TAtlasCiProviders.ByName(const AName: string): IAtlasCiProvider;
begin
  Result := nil;
  if SameText(AName, TAtlasJenkinsProvider.cProviderName) then
  begin
    Result := TAtlasJenkinsProvider.Create;
  end
  else if SameText(AName, TAtlasGitHubActionsProvider.cProviderName) then
  begin
    Result := TAtlasGitHubActionsProvider.Create;
  end
  else if SameText(AName, TAtlasGitLabCiProvider.cProviderName) then
  begin
    Result := TAtlasGitLabCiProvider.Create;
  end
  else if SameText(AName, TAtlasTeamCityProvider.cProviderName) then
  begin
    Result := TAtlasTeamCityProvider.Create;
  end;
end;

end.
