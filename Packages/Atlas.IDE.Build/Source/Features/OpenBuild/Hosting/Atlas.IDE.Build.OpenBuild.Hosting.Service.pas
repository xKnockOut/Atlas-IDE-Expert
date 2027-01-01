/// <summary>Bauen beim Öffnen in der IDE: Notifier für geöffnete und geschlossene Projektdateien und Zeitgeber, der den
/// Lauf startet, sobald die IDE ruhig ist.</summary>
/// <remarks>
/// Beim Öffnen eines Projekts oder einer Projektgruppe einmal bauen
/// (build.onOpen). Ein IDE-Notifier meldet geöffnete und geschlossene
/// Projektdateien an IAtlasOpenBuild; ein Timer startet den Lauf, sobald die
/// IDE ruhig ist (keine Eingabe seit build.onOpenDelayMs, kein Build, kein
/// Debugger, keine Compilerprüfung #548 und kein Auftrag des Läufers #261).
/// - Projektgruppe: alle Projekte in der Reihenfolge der Gruppe oder nur das
///   aktive (build.onOpenScope). Projekte der Gruppe, die beim Laden einzeln
///   gemeldet werden, entscheidet die Gruppe mit. Die Auswahl trifft
///   IAtlasOpenBuild (Contract) samt Ziel je Projekt;
///   diese Unit liefert ihnen, was die IDE geladen hat.
/// - Gebaut wird in einem Lauf über IOTACompileServices.CompileProjects (wie
///   „Alle erzeugen“). Ist in der IDE die Hintergrundcompilierung an, kommt der
///   Aufruf sofort zurück (crOTABackground) und die IDE bleibt bedienbar; das
///   Ende melden dann die Compile-Ereignisse (#527). Sonst läuft der Compiler
///   modal mit dem Fortschrittsdialog der IDE; schlägt der Lauf fehl, drückt
///   Atlas dort OK (nur im eigenen Lauf, nie Abbrechen, wie #548).
/// - Die Compile-Ereignisse tragen requestedBy "open": kein Build des
///   Benutzers, also keine Tests nach dem Build (#69). Der Release-Wächter
///   (#533) prüft wie bei jedem Build und kann abbrechen; das Projekt zählt
///   dann als „nicht gebaut“.
/// - Ergebnis je Projekt meldet die Benachrichtigungszentrale wie jeden Build
///   (#535, #601); bei mehr als einem Projekt oder einem Abbruch kommt eine
///   Zusammenfassung dazu (Quelle openBuild).
/// - Konfiguration und Zielplattform (#1293, build.onOpenConfig,
///   build.onOpenPlatform): Vor dem Lauf schaltet Atlas jedes Projekt auf die
///   Vorgabe um, egal was im Projekt eingestellt ist, und stellt am Ende des
///   Laufs (auch im Hintergrund erst dann) die Auswahl des Benutzers wieder
///   her, wie der Läufer für KI-Assistenten (MCP). Kennt ein Projekt die
///   Konfiguration nicht oder ist die Plattform dort nicht aktiviert, gilt
///   für diesen Teil die Einstellung des Projekts; die Zusammenfassung nennt
///   das.
/// - Beim ersten Start in der IDE-Sitzung gilt eine schon geladene
///   Projektgruppe als eben geöffnet (die IDE lädt das letzte Projekt oft vor
///   dem Plugin); späteres Einschalten baut erst beim nächsten Öffnen.</remarks>
unit Atlas.IDE.Build.OpenBuild.Hosting.Service;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  PlatformAPI,
  ToolsAPI,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.OpenBuild.Contract;

type
  TAtlasIdeOpenBuild = class
  private type
    TIdeNotifier = class(TNotifierObject, IOTAIDENotifier)
    private
      FOwner: TAtlasIdeOpenBuild;
    public
      /// <summary>Meldet geöffnete und zu schließende Projektdateien an den Dienst.</summary>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <summary>Nicht genutzt (IOTAIDENotifier).</summary>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
      /// <summary>Nicht genutzt (IOTAIDENotifier).</summary>
      procedure AfterCompile(Succeeded: Boolean); overload;
    end;

    /// <summary>Auswahl eines Projekts vor dem Umschalten auf die Vorgaben (#1293).</summary>
    TSwitch = record
      Project: IOTAProject;
      Configuration: string;
      Platform: string;
    end;

    TWatcher = class(TAtlasCompileParticipant)
    private
      FOwner: TAtlasIdeOpenBuild;
    public
      procedure GroupStarted(AKind: TAtlasCompileKind); override;
      procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
      procedure ProjectStarted(const AProject: TAtlasCompileProject); override;
      procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
        override;
      procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    end;
  private
    FCore: IAtlasOpenBuild;
    FHost: TAtlasOpenBuildHost;
    FEvents: TAtlasCompileEvents;
    FWatcher: IAtlasCompileParticipant;
    FNotifier: TIdeNotifier;
    FNotifierRef: IOTAIDENotifier;
    FNotifierIndex: Integer;
    FTimer: TTimer;
    FReport: TProc<string>;
    /// <summary>CompileProjects läuft gerade (modal oder bis zur Rückkehr im Hintergrund).</summary>
    FCompiling: Boolean;
    /// <summary>Der eigene Lauf geht im Hintergrund der IDE weiter (crOTABackground).</summary>
    FWaiting: Boolean;
    /// <summary>Ein Gruppenlauf des Benutzers läuft.</summary>
    FUserGroup: Boolean;
    FKind: TAtlasCompileKind;
    FStartedAt: Int64;
    /// <summary>Umgeschaltete Projekte des Laufs; Finish stellt sie zurück (#1293).</summary>
    FSwitched: TArray<TSwitch>;
    /// <summary>Projekte, die eine Vorgabe nicht kennen, für die Zusammenfassung.</summary>
    FTargetNotes: TArray<string>;
    /// <summary>Zeitgeber: wartet auf das Ende des eigenen Laufs oder startet einen fälligen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Stellt die Projekte AProjects auf Konfiguration und Plattform aus build.onOpenConfig und
    /// build.onOpenPlatform um und merkt die alte Auswahl.</summary>
    procedure ApplyTargets(const AProjects: TArray<IOTAProject>);
    /// <summary>Stellt die vor dem Lauf gewählte Konfiguration und Plattform wieder her.</summary>
    procedure RestoreTargets;
    /// <summary>Bestimmt die Projekte des fälligen Laufs und übersetzt sie.</summary>
    procedure Run;
    /// <summary>Übersetzt die Projekte AProjects (Dateien AFiles) als eigenen Lauf nach build.onOpenKind.</summary>
    procedure Compile(const AProjects: TArray<IOTAProject>; const AFiles: TArray<string>);
    /// <summary>Beendet den eigenen Lauf: Ziele zurückstellen und die Zusammenfassung zeigen.</summary>
    procedure Finish;
    /// <summary>Merkt die geöffnete Datei vor, wenn build.onOpen eingeschaltet ist.</summary>
    procedure Opened(const AFileName: string);
    /// <summary>Vergisst die Datei und bei einer Projektgruppe auch ihre Projekte.</summary>
    procedure Closing(const AFileName: string);
    /// <summary>Projekt zu einer .dproj/.dpr/.dpk; nil, solange es nicht geladen ist.</summary>
    class function FindProject(const AFileName: string): IOTAProject; static;
    /// <summary>Läuft ein Prozess im Debugger?</summary>
    class function Debugging: Boolean; static;
    /// <summary>Zeit seit der letzten Eingabe des Benutzers in Millisekunden.</summary>
    class function IdleMs: Int64; static;
    /// <summary>Jetzige Zeit in Millisekunden (GetTickCount64).</summary>
    class function NowMs: Int64; static;
  public
    /// <summary>AEvents gehört dem Aufrufer und muss länger leben; der Wächter wird dort angemeldet. ACore
    /// entscheidet, AHost reicht die Compilerprüfung von Base herein. AFirstStart: erster Start in dieser
    /// IDE-Sitzung, eine schon geladene Gruppe gilt dann als eben geöffnet.</summary>
    constructor Create(const ACore: IAtlasOpenBuild; AEvents: TAtlasCompileEvents; const AReport: TProc<string>;
      const AHost: TAtlasOpenBuildHost; AFirstStart: Boolean);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Framework.OpenBuild.Options,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings,
  Atlas.IDE.Build.OpenBuild.Hosting.Texts,
  Atlas.Plugin.Diagnostics.UserIdle;

const
  /// <summary>Tätigkeit für die Hänger-Diagnose (Protokoll).</summary>
  cActivity = 'Bauen beim Öffnen';
  // Takt für Start, Fortschritt und Ende des Bauens beim Öffnen.
  cTickMs = 250;

{ TAtlasIdeOpenBuild.TIdeNotifier }

procedure TAtlasIdeOpenBuild.TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean);
var
  mOwner: TAtlasIdeOpenBuild;
  mName: string;
begin
  mOwner := FOwner;
  if (mOwner = nil) or not ((NotifyCode = ofnFileOpened) or (NotifyCode = ofnFileClosing)) or
    not mOwner.FCore.IsProjectFile(FileName) then
  begin
    Exit;
  end;
  mName := FileName;
  // Keine Exception an die IDE (#493).
  if NotifyCode = ofnFileOpened then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        mOwner.Opened(mName);
      end);
  end
  else
  begin
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        mOwner.Closing(mName);
      end);
  end;
end;

procedure TAtlasIdeOpenBuild.TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeOpenBuild.TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeOpenBuild.TWatcher }

procedure TAtlasIdeOpenBuild.TWatcher.GroupStarted(AKind: TAtlasCompileKind);
begin
  if (FOwner = nil) or FOwner.FCore.Running then
  begin
    Exit;
  end;
  FOwner.FUserGroup := True;
  FOwner.FCore.BuildStarted;
end;

procedure TAtlasIdeOpenBuild.TWatcher.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  if FOwner.FCore.Running then
  begin
    // Im Hintergrund weitergelaufen: hier endet der eigene Lauf; modal schließt Compile nach der Rückkehr ab.
    if FOwner.FWaiting and not FOwner.FCompiling then
    begin
      FOwner.Finish;
    end;
    Exit;
  end;
  FOwner.FUserGroup := False;
  FOwner.FCore.BuildFinished;
end;

procedure TAtlasIdeOpenBuild.TWatcher.ProjectStarted(const AProject: TAtlasCompileProject);
begin
  if (FOwner = nil) or AProject.Background or SameText(AProject.RequestedBy, cAtlasOpenBuildRequestedBy) then
  begin
    Exit;
  end;
  FOwner.FCore.BuildStarted;
end;

procedure TAtlasIdeOpenBuild.TWatcher.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  if SameText(AProject.RequestedBy, cAtlasOpenBuildRequestedBy) then
  begin
    FOwner.FCore.ProjectFinished(AProject.FileName, ASucceeded);
    Exit;
  end;
  // In einem Gruppenlauf des Benutzers endet der Build erst mit der Gruppe.
  if not AProject.Background and not FOwner.FUserGroup then
  begin
    FOwner.FCore.BuildFinished;
  end;
end;

procedure TAtlasIdeOpenBuild.TWatcher.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  if (FOwner <> nil) and SameText(AProject.RequestedBy, cAtlasOpenBuildRequestedBy) then
  begin
    FOwner.FCore.ProjectCancelled(AProject.FileName, AReason);
  end;
end;

{ TAtlasIdeOpenBuild }

constructor TAtlasIdeOpenBuild.Create(const ACore: IAtlasOpenBuild; AEvents: TAtlasCompileEvents;
  const AReport: TProc<string>; const AHost: TAtlasOpenBuildHost; AFirstStart: Boolean);
var
  mServices: IOTAServices;
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mWatcher: TWatcher;
begin
  inherited Create;
  FEvents := AEvents;
  FReport := AReport;
  FCore := ACore;
  FHost := AHost;
  mWatcher := TWatcher.Create;
  FWatcher := mWatcher;
  mWatcher.FOwner := Self;
  // Der Dienst übernimmt den Wächter; Destroy meldet ihn ab (danach erreicht ihn kein Ereignis mehr, #1455).
  FEvents.Add(FWatcher);
  FNotifierIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FNotifier := TIdeNotifier.Create;
    FNotifier.FOwner := Self;
    FNotifierRef := FNotifier;
    FNotifierIndex := mServices.AddNotifier(FNotifierRef);
  end;
  // Erster Start in dieser IDE-Sitzung: Eine schon geladene Gruppe gilt als eben geöffnet.
  if AFirstStart and Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mGroup := mModules.MainProjectGroup;
    if (mGroup <> nil) and (mGroup.ProjectCount > 0) then
    begin
      FCore.Opened(mGroup.FileName, NowMs);
    end;
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeOpenBuild.Destroy;
var
  mServices: IOTAServices;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.Free;
  end;
  // Erst abmelden, dann freigeben (#493).
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierRef := nil;
  (FWatcher as TWatcher).FOwner := nil;
  FEvents.Remove(FWatcher);
  FWatcher := nil;
  RestoreTargets;
  if FCore.Running and SameText(FEvents.RequestedBy, cAtlasOpenBuildRequestedBy) then
  begin
    FEvents.RequestedBy := '';
  end;
  FCore := nil;
  inherited;
end;

procedure TAtlasIdeOpenBuild.Tick(Sender: TObject);
var
  mSettings: TAtlasBuildOnOpenValues;
begin
  try
    // Läuft auch in der modalen Schleife des Compilers weiter.
    if FCompiling then
    begin
      if not FWaiting then
      begin
        FHost.PressProgressOk();
      end;
      Exit;
    end;
    if FWaiting then
    begin
      // Im Hintergrund: Ende über die Compile-Ereignisse; ohne Gruppenende spätestens nach MaxRunMs.
      if FCore.RunComplete or FCore.RunOverdue(NowMs) then
      begin
        Finish;
      end;
      Exit;
    end;
    mSettings := TAtlasBuildOnOpenSettings.Current;
    if not mSettings.BuildOnOpen then
    begin
      Exit;
    end;
    // Compilerprüfung (#548) oder ein Auftrag des Läufers (#261, #69) läuft gerade; im Fortschrittsdialog eines
    // Builds oder einem modalen Dialog nie den Compiler starten.
    if FEvents.Background or (FEvents.RequestedBy <> '') or FHost.CompilerBusy() then
    begin
      Exit;
    end;
    if FCore.Due(NowMs, mSettings.BuildOnOpenDelayMs, IdleMs, Debugging) then
    begin
      Run;
    end;
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasIdeOpenBuild.RestoreTargets;
var
  mSwitch: TSwitch;
begin
  for mSwitch in FSwitched do
    try
      if not SameText(mSwitch.Project.CurrentConfiguration, mSwitch.Configuration) then
      begin
        mSwitch.Project.CurrentConfiguration := mSwitch.Configuration;
      end;
      if not SameText(mSwitch.Project.CurrentPlatform, mSwitch.Platform) then
      begin
        mSwitch.Project.CurrentPlatform := mSwitch.Platform;
      end;
    except
      // Ein inzwischen geschlossenes Projekt hält die anderen nicht auf (#493).
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Build, E);
    end;
  FSwitched := nil;
end;

procedure TAtlasIdeOpenBuild.Compile(const AProjects: TArray<IOTAProject>; const AFiles: TArray<string>);
const
  cModes: array[TAtlasCompileKind] of TOTACompileMode = (cmOTAMake, cmOTABuild, cmOTACheck, cmOTAMakeUnit,
    cmOTAClean, cmOTALink);
var
  mCompileServices: IOTACompileServices;
  mOutcome: TOTACompileResult;
  mActivity: IInterface;
begin
  if not Supports(BorlandIDEServices, IOTACompileServices, mCompileServices) then
  begin
    Exit;
  end;
  FCore.RunStarted(AFiles, NowMs);
  FStartedAt := NowMs;
  FWaiting := False;
  // Bis zum Ende des Laufs (auch im Hintergrund) tragen die Compile-Ereignisse den Auftraggeber "open".
  FEvents.RequestedBy := cAtlasOpenBuildRequestedBy;
  mActivity := TAtlasActivity.Scope(cActivity);
  FCompiling := True;
  try
    try
      ApplyTargets(AProjects);
      mOutcome := mCompileServices.CompileProjects(AProjects, cModes[FKind], False, True);
    finally
      FCompiling := False;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
      Finish;
      Exit;
    end;
  end;
  if (mOutcome = crOTABackground) and FCore.Running and not FCore.RunComplete then
  begin
    FWaiting := True;
  end
  else
  begin
    Finish;
  end;
end;

procedure TAtlasIdeOpenBuild.Opened(const AFileName: string);
begin
  if TAtlasBuildOnOpenSettings.Current.BuildOnOpen then
  begin
    FCore.Opened(AFileName, NowMs);
  end;
end;

procedure TAtlasIdeOpenBuild.Closing(const AFileName: string);
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  // Eine Gruppe gibt beim Schließen auch ihre Projekte frei (falls die IDE sie nicht einzeln meldet).
  if FCore.IsGroupFile(AFileName) and Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mGroup := mModules.MainProjectGroup;
    if (mGroup <> nil) and TPathKeys.Same(mGroup.FileName, AFileName) then
    begin
      for mIndex := 0 to mGroup.ProjectCount - 1 do
      begin
        FCore.Closed(mGroup.Projects[mIndex].FileName);
      end;
    end;
  end;
  FCore.Closed(AFileName);
end;

/// <summary>Mitglieder und aktives Projekt der geladenen Projektgruppe AFileName; False, wenn sie nicht die
/// geladene ist.</summary>
function GroupOf(const AFileName: string; out AMembers: TArray<string>; out AActive: string): Boolean;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  AMembers := nil;
  AActive := '';
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mGroup := mModules.MainProjectGroup;
  if (mGroup = nil) or not TPathKeys.Same(mGroup.FileName, AFileName) then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    AMembers := AMembers + [mGroup.Projects[mIndex].FileName];
  end;
  if mGroup.ActiveProject <> nil then
  begin
    AActive := mGroup.ActiveProject.FileName;
  end;
  Result := True;
end;

class function TAtlasIdeOpenBuild.FindProject(const AFileName: string): IOTAProject;
var
  mModules: IOTAModuleServices;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  // Die IDE kennt das Projekt meist unter der .dproj, die .dpr/.dpk nur als Quelltext.
  if not Supports(mModules.FindModule(AFileName), IOTAProject, Result) then
  begin
    if not Supports(mModules.FindModule(ChangeFileExt(AFileName, '.dproj')), IOTAProject, Result) then
    begin
      Result := nil;
    end;
  end;
end;

class function TAtlasIdeOpenBuild.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

/// <summary>Datei des geladenen Projekts zu AFileName; False, wenn es nicht geladen ist.</summary>
function ProjectOf(const AFileName: string; out AProject: string): Boolean;
var
  mProject: IOTAProject;
begin
  mProject := TAtlasIdeOpenBuild.FindProject(AFileName);
  Result := mProject <> nil;
  AProject := '';
  if Result then
  begin
    AProject := mProject.FileName;
  end;
end;

/// <summary>Geladene Projekte mit Builder; ABuilt sind ihre Dateien.</summary>
function BuildableProjects(const ASelected: TArray<string>; out ABuilt: TArray<string>): TArray<IOTAProject>;
var
  mFileName: string;
  mProject: IOTAProject;
begin
  Result := nil;
  ABuilt := nil;
  for mFileName in ASelected do
  begin
    mProject := TAtlasIdeOpenBuild.FindProject(mFileName);
    if (mProject <> nil) and (mProject.ProjectBuilder <> nil) then
    begin
      Result := Result + [mProject];
      ABuilt := ABuilt + [mProject.FileName];
    end;
  end;
end;

procedure TAtlasIdeOpenBuild.Run;
var
  mSettings: TAtlasBuildOnOpenValues;
  mBuilt: TArray<string>;
  mProjects: TArray<IOTAProject>;
begin
  mSettings := TAtlasBuildOnOpenSettings.Current;
  mProjects := BuildableProjects(FCore.Plan(mSettings.BuildOnOpenScope, mSettings.BuildOnOpenExclude, GroupOf,
    ProjectOf, NowMs), mBuilt);
  if Length(mProjects) = 0 then
  begin
    Exit;
  end;
  FKind := TAtlasOpenBuildSettings.KindOf(mSettings.BuildOnOpenKind);
  Compile(mProjects, mBuilt);
end;

function TargetNote(const AProject: IOTAProject; const AWanted: string): string;
begin
  Result := TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.TargetMissing,
    [TAtlasOpenBuildSettings.NameOf(AProject.FileName), AWanted]);
end;

/// <summary>Namen der Konfigurationen von AProject.</summary>
function ConfigurationNames(const AProject: IOTAProject): TArray<string>;
var
  mConfigurations: IOTAProjectOptionsConfigurations;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations) then
  begin
    for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
    begin
      Result := Result + [mConfigurations.Configurations[mIndex].Name];
    end;
  end;
end;

/// <summary>Aktivierte Plattformen von AProject.</summary>
function PlatformNames(const AProject: IOTAProject): TArray<string>;
var
  mPlatforms: IOTAProjectPlatforms;
begin
  Result := nil;
  if Supports(AProject, IOTAProjectPlatforms, mPlatforms) then
  begin
    Result := mPlatforms.EnabledPlatforms;
  end;
end;

procedure TAtlasIdeOpenBuild.ApplyTargets(const AProjects: TArray<IOTAProject>);
var
  mSettings: TAtlasBuildOnOpenValues;
  mProject: IOTAProject;
  mTarget: TAtlasOpenBuildTarget;
  mSwitch: TSwitch;
begin
  FSwitched := nil;
  FTargetNotes := nil;
  mSettings := TAtlasBuildOnOpenSettings.Current;
  if (mSettings.BuildOnOpenConfig = '') and (mSettings.BuildOnOpenPlatform = '') then
  begin
    Exit;
  end;
  for mProject in AProjects do
  begin
    mSwitch.Project := mProject;
    mSwitch.Configuration := mProject.CurrentConfiguration;
    mSwitch.Platform := mProject.CurrentPlatform;
    mTarget := FCore.ChooseTarget(mSettings.BuildOnOpenConfig, mSettings.BuildOnOpenPlatform,
      ConfigurationNames(mProject), PlatformNames(mProject));
    if mTarget.MissingConfiguration then
    begin
      FTargetNotes := FTargetNotes + [TargetNote(mProject, mSettings.BuildOnOpenConfig)];
    end;
    if mTarget.MissingPlatform then
    begin
      FTargetNotes := FTargetNotes + [TargetNote(mProject, mSettings.BuildOnOpenPlatform)];
    end;
    // Nur für diesen Lauf; über IOTAProject, denn die Hilfsschnittstellen lesen nur (wie der Läufer).
    if FCore.Switches(mTarget, mSwitch.Configuration, mSwitch.Platform) then
    begin
      FSwitched := FSwitched + [mSwitch];
      if FCore.Differs(mTarget.Configuration, mSwitch.Configuration) then
      begin
        mProject.CurrentConfiguration := mTarget.Configuration;
      end;
      if FCore.Differs(mTarget.Platform, mSwitch.Platform) then
      begin
        mProject.CurrentPlatform := mTarget.Platform;
      end;
    end;
  end;
end;

class function TAtlasIdeOpenBuild.IdleMs: Int64;
var
  mIdle: Cardinal;
begin
  // Zeit seit der letzten Eingabe in Windows; ohne Angabe gilt die IDE als ruhig.
  if not TAtlasUserIdle.IdleMs(mIdle) then
  begin
    Exit(High(Integer));
  end;
  Result := mIdle;
end;

class function TAtlasIdeOpenBuild.NowMs: Int64;
begin
  Result := GetTickCount64;
end;

/// <summary>Zeilen der Zusammenfassung; dazu die Vorgaben, die ein Projekt nicht kennt (#1293): gebaut wie im
/// Projekt eingestellt.</summary>
function FinishLines(const ALines: TArray<TAtlasOpenBuildLine>; const AOutcome: TAtlasOpenBuildResult;
  const AKind: string; const ANotes: TArray<string>): TArray<string>;
var
  mLine: TAtlasOpenBuildLine;
begin
  Result := nil;
  for mLine in ALines do
  begin
    case mLine of
      TAtlasOpenBuildLine.Failed:
        Result := Result + [TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.Failed,
          [string.Join(', ', AOutcome.FailedNames)])];
      TAtlasOpenBuildLine.NotBuilt:
        Result := Result + [TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.NotBuilt,
          [string.Join(', ', AOutcome.NotBuiltNames)])];
      TAtlasOpenBuildLine.Reason:
        Result := Result + [TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.Reason, [AOutcome.CancelReason])];
      TAtlasOpenBuildLine.Succeeded:
        Result := Result + [TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.Succeeded, [AKind])];
    end;
  end;
  Result := Result + ANotes;
end;

procedure TAtlasIdeOpenBuild.Finish;
var
  mOutcome: TAtlasOpenBuildResult;
  mKind: string;
begin
  if not FCore.Running then
  begin
    Exit;
  end;
  FWaiting := False;
  // Erst nach dem ganzen Lauf, auch im Hintergrund: Die Auswahl des Benutzers kommt zurück (#1293).
  RestoreTargets;
  if SameText(FEvents.RequestedBy, cAtlasOpenBuildRequestedBy) then
  begin
    FEvents.RequestedBy := '';
  end;
  mOutcome := FCore.RunFinished;
  mKind := TAtlasOpenBuildSettings.KindName(FKind);
  if Assigned(FReport) then
  begin
    FReport(TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.Report, [mKind, mOutcome.Total, mOutcome.Succeeded,
      mOutcome.Failed, mOutcome.NotBuilt, NowMs - FStartedAt]));
  end;
  // Ein einzelnes gebautes Projekt meldet schon „Build fertig“ (#535); die Zusammenfassung lohnt nur sonst.
  if not FCore.SummaryNeeded(mOutcome, Length(FTargetNotes)) then
  begin
    Exit;
  end;
  TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cOpenBuild,
    FCore.SummarySeverity(mOutcome, Length(FTargetNotes) > 0),
    TAtlasOpenBuildTexts.Fmt(TAtlasOpenBuildTextId.Title, [mOutcome.Succeeded, mOutcome.Total]),
    string.Join(sLineBreak, FinishLines(FCore.SummaryLines(mOutcome), mOutcome, mKind,
      FTargetNotes)));
end;

end.
