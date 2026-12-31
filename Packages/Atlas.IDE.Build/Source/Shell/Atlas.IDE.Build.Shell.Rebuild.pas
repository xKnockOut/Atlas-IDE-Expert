/// <summary>Sauberer Neubau in der IDE: setzt den Dienst zusammen, dazu Teilnehmer an den Compile-Ereignissen und
/// Zeitgeber.</summary>
/// <remarks>
/// Sauberer Neubau, wenn der Make nicht reicht (#569) in der IDE: setzt den Dienst (Atlas.IDE.Build.Rebuild.Hosting.
/// Service) mit allem zusammen, was nur die IDE kann: die Einstellung build.autoRebuild, den Server, die .dcu-Dateien
/// und das Löschen (Dienste der Hilfe bei internen Compilerfehlern), den Neubau über die Builds der Pipeline, die
/// Rückfrage und die Meldungsansicht. Der Teilnehmer an den Compile-Ereignissen fragt vor jedem Build des Benutzers den
/// bekannten Befund, nach jedem erfolgreichen Build speichert der Server den Stand; ein Zeitgeber fragt zwischendurch
/// nach dem Stand des aktiven Projekts, damit der Befund da ist, wenn gebaut wird. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Rebuild;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellRebuild = class
  public
    /// <summary>Dienst, Teilnehmer und Zeitgeber anmelden.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Alles abmelden.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Teilnehmer angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Compilerversion der IDE (für Fingerabdrücke und „Betroffene bauen“).</summary>
    class function CompilerVersion: string; static;
    /// <summary>Der Teil der Feature-Tabelle: mit den Compile-Ereignissen; build.autoRebuild = never schaltet ab.
    /// </summary>
    class function Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Exchange,
  Atlas.ToolsApi.Files.Service,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Build.Rebuild.Contract,
  Atlas.IDE.Build.Rebuild.Hosting.Service,
  Atlas.IDE.Build.InternalErrors.Contract,
  Atlas.IDE.Build.Shell.BuildJobs,
  Atlas.IDE.Build.Shell.DcuFiles,
  Atlas.IDE.Build.Shell.Settings;

type
  /// <summary>Fragt vor dem Compile den Befund, bricht bei Bedarf ab und speichert den Stand nach dem Build.</summary>
  TRebuildParticipant = class(TAtlasCompileParticipant)
  public
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

  TRebuildTimer = class(TTimer)
  public
    procedure Tick(ASender: TObject);
  end;

const
  cCommand = 'atlas.server.buildFingerprint';
  cTimeoutMs = 30000;
  /// <summary>Wie oft das aktive Projekt gefragt wird.</summary>
  cPollMs = 5000;

var
  GParticipant: TRebuildParticipant;
  GService: TAtlasRebuildService;
  GScope: IAtlasModuleScope;
  GTimer: TRebuildTimer;

{ Dienste der IDE }

function ModeOf(const AText: string): TAtlasRebuildMode;
var
  mIndex: Integer;
begin
  Result := TAtlasRebuildMode.Ask;
  for mIndex := 0 to High(cAutoRebuildNames) do
  begin
    if SameText(AText, cAutoRebuildNames[mIndex]) then
    begin
      Result := TAtlasRebuildMode(mIndex);
    end;
  end;
end;

function Mode: TAtlasRebuildMode;
begin
  Result := ModeOf(TAtlasBuildShellSettings.Current.BuildAutoRebuild);
end;

function ServerRun(const AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := (GScope <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand,
    AArguments, cTimeoutMs, ADone);
end;

function ListDcus(const AProject: TAtlasCompileProject): TArray<string>;
begin
  Result := TAtlasBuildShellDcuFiles.ListDcus(AProject, '');
end;

function StartMake(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  Result := TAtlasBuildShellJobs.Rebuild(AProject, False, cAtlasInternalFixRequestedBy, AReason);
end;

function Confirm(AQuestion: string): Boolean;
begin
  Result := TAtlasDialog.Confirmed(nil, AQuestion);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function Services: TAtlasRebuildServices;
begin
  Result := Default(TAtlasRebuildServices);
  Result.Mode := Mode;
  Result.Compiler := TAtlasBuildShellRebuild.CompilerVersion;
  Result.Run := ServerRun;
  Result.ListDcus := ListDcus;
  Result.DeleteFile := TAtlasBuildShellDcuFiles.RemoveFile;
  Result.Start := StartMake;
  Result.Confirm := Confirm;
  Result.Message := HostMessage;
  Result.Defer :=
    procedure(AAction: TProc)
    begin
      TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
        procedure
        begin
          AAction();
        end);
    end;
end;

/// <summary>AProject mit Konfiguration und Plattform der IDE, wo das Ereignis sie nicht nennt: Der Schlüssel des
/// Befunds muss für den Zeitgeber und den Compile derselbe sein.</summary>
function Resolved(const AProject: TAtlasCompileProject): TAtlasCompileProject;
var
  mProject: IOTAProject;
begin
  Result := AProject;
  if (Result.Configuration <> '') and (Result.Platform <> '') then
  begin
    Exit;
  end;
  mProject := TAtlasIdeFiles.GroupProject(Result.FileName);
  if mProject <> nil then
  begin
    if Result.Configuration = '' then
    begin
      Result.Configuration := mProject.CurrentConfiguration;
    end;
    if Result.Platform = '' then
    begin
      Result.Platform := mProject.CurrentPlatform;
    end;
  end;
end;

{ TRebuildParticipant }

function TRebuildParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := '';
  Result := (GService <> nil) and GService.CancelCompile(Resolved(AProject), AReason);
end;

procedure TRebuildParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  if GService <> nil then
  begin
    GService.CompileCancelled(Resolved(AProject));
  end;
end;

procedure TRebuildParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if GService <> nil then
  begin
    GService.Finished(Resolved(AProject), ASucceeded);
  end;
end;

{ TRebuildTimer }

procedure TRebuildTimer.Tick(ASender: TObject);
var
  mProject: TAtlasCompileProject;
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (GService = nil) or (mEvents = nil) or mEvents.Compiling then
  begin
    Exit;
  end;
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := TAtlasIdeFiles.ActiveProjectFile;
  if mProject.FileName = '' then
  begin
    Exit;
  end;
  mProject.Kind := TAtlasCompileKind.Make;
  GService.Poll(Resolved(mProject));
end;

{ TAtlasBuildShellRebuild }

class procedure TAtlasBuildShellRebuild.Start(const AScope: IAtlasModuleScope);
var
  mEvents: TAtlasCompileEvents;
begin
  GScope := AScope;
  GService := TAtlasRebuildService.Create(Services);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TRebuildParticipant.Create;
    mEvents.Add(GParticipant);
  end;
  GTimer := TRebuildTimer.Create(nil);
  GTimer.Interval := cPollMs;
  GTimer.OnTimer := GTimer.Tick;
  GTimer.Enabled := True;
end;

class procedure TAtlasBuildShellRebuild.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  FreeAndNil(GTimer);
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  FreeAndNil(GService);
  GScope := nil;
end;

class function TAtlasBuildShellRebuild.CompilerVersion: string;
begin
  Result := TAtlasIdeErrorSource.IdeVersion;
end;

class function TAtlasBuildShellRebuild.Started: Boolean;
begin
  Result := GParticipant <> nil;
end;

class function TAtlasBuildShellRebuild.Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('Rebuild',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel = TAtlasSafeLevel.Normal) and (TAtlasIdeHost.CompileEvents <> nil) and
        (Mode <> TAtlasRebuildMode.Never);
    end, Started,
    procedure
    begin
      Start(AScope);
    end, Stop);
end;

end.
