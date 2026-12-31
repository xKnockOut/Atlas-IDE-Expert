/// <summary>Versionsverwaltung für die Steuerung des Trackers über die Dienste der Shell.</summary>
/// <remarks>
/// Versionsverwaltung für die Steuerung des Trackers (#1891) über die Dienste, die die Shell einsetzt
/// (TAtlasTrackerViews.Services). Ohne Dienst: leere Arbeitskopie, kein Hintergrundlauf, keine Dialoge.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Vcs;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  TAtlasTrackerVcs = class
  public const
    /// <summary>Zeitlimit ohne Dienst.</summary>
    cDefaultTimeoutMs = 30000;
  public
    /// <summary>Dienst des Moduls; nil ohne.</summary>
    class function Service: IAtlasVcsService; static;
    /// <summary>Dialoge des Moduls; nil ohne.</summary>
    class function Dialogs: IAtlasVcsDialogs; static;
    /// <summary>Zeitlimit für Abfragen der Versionsverwaltung in Millisekunden.</summary>
    class function TimeoutMs: Cardinal; static;
    /// <summary>Arbeitskopie zu AFolder; ohne Dienst eine leere (nie nil).</summary>
    class function ForFolder(const AFolder: string): IAtlasVersionControl; overload; static;
    /// <summary>Versionsverwaltung für AFolder mit Zeitlimit ATimeoutMs; 0 nimmt das des Dienstes.</summary>
    class function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl; overload; static;
    /// <summary>Arbeitskopie zu AFolder mit dem Zeitlimit der Einstellung, mindestens AMinimumMs.</summary>
    class function ForFolderAtLeast(const AFolder: string; AMinimumMs: Cardinal): IAtlasVersionControl; static;
    /// <summary>Hauptbranch der Arbeitskopie von AProjectFile bzw. AGroupFile; '' ohne.</summary>
    class function MainBranchOf(const AProjectFile, AGroupFile: string): string; static;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
    class function Run(const AWork, ADone: TProc): Boolean; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Internals.Views;

class function TAtlasTrackerVcs.Service: IAtlasVcsService;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := TAtlasTrackerViews.Services;
  if Assigned(mServices.Vcs) then
  begin
    Result := mServices.Vcs();
  end;
end;

class function TAtlasTrackerVcs.Dialogs: IAtlasVcsDialogs;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := TAtlasTrackerViews.Services;
  if Assigned(mServices.VcsDialogs) then
  begin
    Result := mServices.VcsDialogs();
  end;
end;

class function TAtlasTrackerVcs.TimeoutMs: Cardinal;
var
  mService: IAtlasVcsService;
begin
  Result := cDefaultTimeoutMs;
  mService := Service;
  if mService <> nil then
  begin
    Result := mService.TimeoutMs;
  end;
end;

class function TAtlasTrackerVcs.ForFolder(const AFolder: string): IAtlasVersionControl;
begin
  // 0: Zeitlimit des Dienstes.
  Result := ForFolder(AFolder, 0);
end;

class function TAtlasTrackerVcs.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
var
  mService: IAtlasVcsService;
begin
  Result := nil;
  mService := Service;
  if mService <> nil then
  begin
    Result := mService.ForFolder(AFolder, ATimeoutMs);
  end;
  if Result = nil then
  begin
    Result := TAtlasNullVersionControl.Create;
  end;
end;

class function TAtlasTrackerVcs.ForFolderAtLeast(const AFolder: string; AMinimumMs: Cardinal): IAtlasVersionControl;
var
  mTimeoutMs: Cardinal;
begin
  mTimeoutMs := TimeoutMs;
  if mTimeoutMs < AMinimumMs then
  begin
    mTimeoutMs := AMinimumMs;
  end;
  Result := ForFolder(AFolder, mTimeoutMs);
end;

class function TAtlasTrackerVcs.MainBranchOf(const AProjectFile, AGroupFile: string): string;
var
  mService: IAtlasVcsService;
begin
  Result := '';
  mService := Service;
  if mService <> nil then
  begin
    Result := mService.MainBranchOf(AProjectFile, AGroupFile);
  end;
end;

class function TAtlasTrackerVcs.Run(const AWork, ADone: TProc): Boolean;
var
  mService: IAtlasVcsService;
begin
  Result := False;
  mService := Service;
  if mService <> nil then
  begin
    Result := mService.Run(AWork, ADone);
  end;
end;

end.
