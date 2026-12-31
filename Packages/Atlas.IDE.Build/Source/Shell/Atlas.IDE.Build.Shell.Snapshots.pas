/// <summary>„Was hat den Build kaputt gemacht?“ in der IDE: setzt den Ablauf zusammen und meldet den Hörer auf beendete
/// Compilerläufe an.</summary>
/// <remarks>
/// „Was hat den Build kaputt gemacht?“ (#555) in der IDE: setzt den Ablauf
/// (Atlas.IDE.Build.Snapshots.Providers.Service) mit allem zusammen, was nur die IDE kann: Ziel des aktiven Projekts
/// (Konfiguration und Plattform aus der IDE), den Serverbefehl im Hintergrund, die Auswahl im Dialog, den jetzigen
/// Text aus dem Editorpuffer und die Anzeige des Unterschieds. Dazu meldet der Teil einen Hörer auf beendete
/// Compilerläufe über den Scope des Moduls an; mit dem Teil wird er wieder gelöst (Regel 4). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Shell.Snapshots;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellSnapshots = class
  public
    /// <summary>Legt den Ablauf mit dem Bereich AScope an und meldet den Hörer auf beendete Compilerläufe an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Löst den Hörer, gibt den Ablauf frei und vergisst den Bereich.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Ablauf angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Der Teil der Feature-Tabelle; build.snapshots = 0 schaltet das Merken aus, der Befehl bleibt.
    /// </summary>
    class function Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>Befehl „Was hat den Build kaputt gemacht?“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Files.TextDiff,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Build.Shell.SlowBuild,
  Atlas.IDE.Build.Snapshots.Hosting.Dialog,
  Atlas.IDE.Build.Snapshots.Contract,
  Atlas.IDE.Build.Snapshots.Providers.Service,
  Atlas.IDE.Build.Snapshots.Hosting.Texts;

const
  cCommand = 'atlas.server.buildSnapshots';
  cTimeoutMs = 30000;

var
  GService: IAtlasSnapshots;
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;

{ Dienste der IDE }

function ServerRun(const AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := (GScope <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand,
    AArguments, cTimeoutMs, ADone);
end;

function ActiveTarget: TAtlasSnapshotTarget;
var
  mFile: string;
  mProject: IOTAProject;
begin
  Result := Default(TAtlasSnapshotTarget);
  mFile := TAtlasIdeFiles.ActiveProjectFile;
  if mFile = '' then
  begin
    Exit;
  end;
  mProject := TAtlasIdeFiles.GroupProject(mFile);
  if mProject <> nil then
  begin
    Result.Project := mProject.FileName;
    Result.Configuration := mProject.CurrentConfiguration;
    Result.Platform := mProject.CurrentPlatform;
  end;
end;

function CurrentText(AFile: string): string;
begin
  if not TAtlasIdeFiles.SourceText(AFile, Result) then
  begin
    Result := '';
  end;
end;

procedure ShowDiff(const AFileName, AOld, ACurrent: string);
begin
  TAtlasUndoDiffView.Execute(TAtlasSnapshotTexts.Fmt(TAtlasSnapshotTextId.DiffTitle, [ExtractFileName(AFileName)]),
    TAtlasTextDiff.Lines(AOld, ACurrent));
end;

function Services: TAtlasSnapshotServices;
begin
  Result := Default(TAtlasSnapshotServices);
  Result.Keep :=
    function: Integer
    begin
      Result := TAtlasSettings.Current.BuildSnapshots;
    end;
  Result.Active := ActiveTarget;
  Result.Run := ServerRun;
  Result.Choose := TAtlasSnapshotsDialog.Choose;
  Result.ShowDiff := ShowDiff;
  Result.Stored := TAtlasBuildShellSlowBuild.Stored;
  Result.CurrentText := CurrentText;
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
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

function FinishedSink: TAtlasCompileFinishedSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      // Nach Stop (Dienst weg) kommt nichts mehr an.
      if GService = nil then
      begin
        Exit;
      end;
      GService.CompileFinished(AMessages, AProject, ASucceeded);
    end;
end;

{ TAtlasBuildShellSnapshots }

class procedure TAtlasBuildShellSnapshots.Start(const AScope: IAtlasModuleScope);
var
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  GScope := AScope;
  GService := TAtlasSnapshotService.Create(Services);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := FinishedSink();
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellSnapshots.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  GService := nil;
  GScope := nil;
end;

class function TAtlasBuildShellSnapshots.Started: Boolean;
begin
  Result := GService <> nil;
end;

class function TAtlasBuildShellSnapshots.Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('Snapshots',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := ALevel = TAtlasSafeLevel.Normal;
    end, Started,
    procedure
    begin
      Start(AScope);
    end, Stop);
end;

class procedure TAtlasBuildShellSnapshots.Show;
begin
  if GService <> nil then
  begin
    GService.Show;
  end;
end;

end.
