/// <summary>Rechte des angemeldeten Benutzers in einem GitHub-Repository.</summary>
/// <remarks>
/// Abruf für #2437: GET …/repos/&lt;owner/repo&gt; nennt unter "permissions" die Rolle
/// (admin, maintain, push, triage, pull). Labels, Zuweisen, Schließen und
/// Unteraufgaben brauchen Triage, Meilensteine Schreibrecht. Eigene Issues darf
/// jeder schließen und bearbeiten. Zu Kommentaren und Anhängen sagt die Antwort
/// nichts: In öffentlichen Repositorys darf sie jeder schreiben, außer die
/// Unterhaltung ist gesperrt. Ohne Anmeldung fehlt "permissions". Ist das
/// Repository archiviert ("archived"), schreibt dort niemand, welche Rolle auch
/// genannt ist.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubRights;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Liest die Rechte aus dem Repository.</summary>
  TAtlasGitHubRights = class
  public
    /// <summary>Siehe IAtlasTrackerRightsReader.ReadRights.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

  /// <summary>Lesen der Rechte als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasGitHubRightsPart = class(TAggregatedObject, IAtlasTrackerRightsReader)
  public
    /// <inheritdoc/>
    function RightsId(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function ReadRights(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
      out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls;

/// <summary>Rechte in AProject zur Rolle APermissions; nil = unbekannt.</summary>
function RightsOf(APermissions: TJSONObject; const AProject: string): TAtlasTrackerRights;
var
  mWrite, mTriage: Boolean;
begin
  Result := TAtlasTrackerRights.Unknown;
  if APermissions = nil then
  begin
    Exit;
  end;
  mWrite := TJsonRead.Flag(APermissions, 'push') or TJsonRead.Flag(APermissions, 'maintain') or
    TJsonRead.Flag(APermissions, 'admin');
  mTriage := mWrite or TJsonRead.Flag(APermissions, 'triage');
  Result.Reported := [TAtlasTrackerRight.UpdateProject];
  // Ein Server ohne die Rolle Triage nennt sie nicht: Dann ist ohne Schreibrecht offen, was an Issues geht.
  if mTriage or (APermissions.GetValue('triage') <> nil) then
  begin
    Result.Reported := Result.Reported + [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.UpdatePrivate,
      TAtlasTrackerRight.LinkIssue, TAtlasTrackerRight.SetTag];
  end;
  Result.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.UpdatePrivate];
  Result.Projects := TArray<string>.Create(AProject);
  Result.Grants[TAtlasTrackerRight.UpdateIssue].Everywhere := mTriage;
  Result.Grants[TAtlasTrackerRight.UpdatePrivate].Everywhere := mTriage;
  Result.Grants[TAtlasTrackerRight.LinkIssue].Everywhere := mTriage;
  Result.Grants[TAtlasTrackerRight.UpdateProject].Everywhere := mWrite;
  Result.Grants[TAtlasTrackerRight.SetTag].Everywhere := mTriage;
end;

/// <summary>Rechte in einem archivierten Repository AProject: Niemand schreibt dort, auch keine Kommentare.</summary>
function ArchivedRights(const AProject: string): TAtlasTrackerRights;
begin
  Result := TAtlasTrackerRights.Unknown;
  Result.Reported := [Low(TAtlasTrackerRight)..High(TAtlasTrackerRight)];
  Result.Projects := TArray<string>.Create(AProject);
end;

{ TAtlasGitHubRights }

class function TAtlasGitHubRights.Load(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
  out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mRoot: TJSONObject;
begin
  Result := False;
  ARights := TAtlasTrackerRights.Unknown;
  AError := TAtlasCiFetchError.NotConfigured;
  mUrl := TAtlasGitHubPulls.RepositoryUrl(ACall.Target);
  if (ACall.Transport = nil) or (mUrl = '') or
    not TAtlasGitHubApi.GetText(ACall.Transport, mUrl, ACall.TimeoutMs, mText, AError) then
  begin
    Exit;
  end;
  AError := TAtlasCiFetchError.Invalid;
  mRoot := TJsonRead.ParseObject(mText);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    if TJsonRead.Flag(mRoot, 'archived') then
    begin
      ARights := ArchivedRights(ACall.Target.Project);
    end
    else
    begin
      ARights := RightsOf(TJsonRead.Obj(mRoot, 'permissions'), ACall.Target.Project);
    end;
    AError := TAtlasCiFetchError.None;
    Result := True;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasGitHubRightsPart }

function TAtlasGitHubRightsPart.RightsId(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if TAtlasGitHubPulls.RepositoryUrl(ATarget) <> '' then
  begin
    Result := LowerCase(ATarget.Provider + '|' + ATarget.Server + '|' + ATarget.Project);
  end;
end;

function TAtlasGitHubRightsPart.ReadRights(const ACall: TAtlasTrackerCall; out ARights: TAtlasTrackerRights;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubRights.Load(ACall, ARights, AError);
end;

end.
