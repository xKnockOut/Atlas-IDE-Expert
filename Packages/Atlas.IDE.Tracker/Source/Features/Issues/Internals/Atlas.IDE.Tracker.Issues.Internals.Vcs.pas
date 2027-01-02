/// <summary>Versionsverwaltung für die Steuerung des Trackers über die Dienste der Shell.</summary>
/// <remarks>
/// Versionsverwaltung für die Steuerung des Trackers (#1891) über die Dienste, die die Shell einsetzt
/// (IAtlasTrackerViews.Services). Ein Wert, den auch Hintergrundläufe halten dürfen: Er fragt den Dienst erst beim
/// Gebrauch. Ohne Dienst: leere Arbeitskopie, kein Hintergrundlauf, keine Dialoge.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Vcs;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Services;

type
  TAtlasTrackerVcs = record
  private
    /// <summary>Fenster und Dienste; nil = ohne Dienste.</summary>
    FViews: IAtlasTrackerViews;
  public const
    /// <summary>Zeitlimit ohne Dienst.</summary>
    cDefaultTimeoutMs = 30000;
  public
    /// <summary>Zugang über die Dienste von AViews.</summary>
    constructor Create(const AViews: IAtlasTrackerViews);
    /// <summary>Dienste der Shell; leer ohne.</summary>
    function Services: TAtlasTrackerServices;
    /// <summary>Dienst des Moduls; nil ohne.</summary>
    function Service: IAtlasVcsService;
    /// <summary>Dialoge des Moduls; nil ohne.</summary>
    function Dialogs: IAtlasVcsDialogs;
    /// <summary>Zeitlimit für Abfragen der Versionsverwaltung in Millisekunden.</summary>
    function TimeoutMs: Cardinal;
    /// <summary>Arbeitskopie zu AFolder; ohne Dienst eine leere (nie nil).</summary>
    function ForFolder(const AFolder: string): IAtlasVersionControl; overload;
    /// <summary>Versionsverwaltung für AFolder mit Zeitlimit ATimeoutMs; 0 nimmt das des Dienstes.</summary>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl; overload;
    /// <summary>Arbeitskopie zu AFolder mit dem Zeitlimit der Einstellung, mindestens AMinimumMs.</summary>
    function ForFolderAtLeast(const AFolder: string; AMinimumMs: Cardinal): IAtlasVersionControl;
    /// <summary>Hauptbranch der Arbeitskopie von AProjectFile bzw. AGroupFile; '' ohne.</summary>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <summary>Hat der Editor ungespeicherte Dateien in der Arbeitskopie mit der Wurzel ARoot? Nur im
    /// Hauptthread; False ohne Dienst.</summary>
    function HasUnsaved(const ARoot: string): Boolean;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
  end;

implementation

uses
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Null;

{ TAtlasTrackerVcs }

constructor TAtlasTrackerVcs.Create(const AViews: IAtlasTrackerViews);
begin
  FViews := AViews;
end;

function TAtlasTrackerVcs.Services: TAtlasTrackerServices;
begin
  Result := Default(TAtlasTrackerServices);
  if FViews <> nil then
  begin
    Result := FViews.Services;
  end;
end;

function TAtlasTrackerVcs.Service: IAtlasVcsService;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := Services;
  if Assigned(mServices.Vcs) then
  begin
    Result := mServices.Vcs();
  end;
end;

function TAtlasTrackerVcs.Dialogs: IAtlasVcsDialogs;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := Services;
  if Assigned(mServices.VcsDialogs) then
  begin
    Result := mServices.VcsDialogs();
  end;
end;

function TAtlasTrackerVcs.TimeoutMs: Cardinal;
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

function TAtlasTrackerVcs.ForFolder(const AFolder: string): IAtlasVersionControl;
begin
  // 0: Zeitlimit des Dienstes.
  Result := ForFolder(AFolder, 0);
end;

function TAtlasTrackerVcs.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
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

function TAtlasTrackerVcs.ForFolderAtLeast(const AFolder: string; AMinimumMs: Cardinal): IAtlasVersionControl;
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

function TAtlasTrackerVcs.MainBranchOf(const AProjectFile, AGroupFile: string): string;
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

function TAtlasTrackerVcs.HasUnsaved(const ARoot: string): Boolean;
var
  mServices: TAtlasTrackerServices;
begin
  mServices := Services;
  Result := Assigned(mServices.UnsavedFiles) and (ARoot <> '') and
    TAtlasVcsBranchPlan.AnyInFolder(mServices.UnsavedFiles(), ARoot);
end;

function TAtlasTrackerVcs.Run(const AWork, ADone: TProc): Boolean;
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
