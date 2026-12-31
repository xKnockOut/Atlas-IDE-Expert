/// <summary>„Alle Kombinationen bauen“ in der IDE: setzt den Ablauf aus Projekt, Zielen, Builds auf Auftrag, Statusfeld
/// und Dialog zusammen.</summary>
/// <remarks>
/// „Alle Kombinationen bauen“ (#553) in der IDE: setzt den Ablauf (Atlas.IDE.Build.Matrix.Providers.Run) mit allem
/// zusammen, was nur die IDE kann: das aktive Projekt, seine Konfigurationen und Plattformen (Open Tools API), Builds
/// auf Auftrag (IAtlasBuildRequests aus dem Modul Build-Pipeline), das Statusfeld, die Meldungsansicht und den Dialog
/// mit dem Ergebnis. Der Befehl baut nur auf Abruf; es gibt keinen Teil, der dauernd läuft. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Shell.Matrix;

interface

type
  TAtlasBuildShellMatrix = class
  public
    /// <summary>Befehl „Alle Kombinationen bauen“: startet den Lauf; läuft schon einer, bricht er nach dem laufenden
    /// Build ab.</summary>
    class procedure Run; static;
    /// <summary>Befehl „Alle Kombinationen der Projektgruppe bauen“ (#553): jedes Projekt der Gruppe mit allen
    /// Kombinationen; läuft schon ein Lauf, bricht er ihn ab.</summary>
    class procedure RunGroup; static;
    /// <summary>Befehl freigeben (Teil der Feature-Tabelle).</summary>
    class procedure Start; static;
    /// <summary>Beim Abmelden des Moduls: Lauf und Statusfeld weg.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Ablauf angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Läuft in der eigenen IDE gerade ein Build (oder Auftrag)? Auch für andere Hintergrundläufe.</summary>
    class function OwnBuildRunning: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Types,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Build.Matrix.Contract,
  Atlas.IDE.Build.Matrix.Hosting.Dialog,
  Atlas.IDE.Build.Matrix.Providers.Run,
  Atlas.IDE.Build.Matrix.Hosting.Texts,
  Atlas.IDE.Build.Shell.Settings;

const
  cStatusId = 'atlas.buildMatrix';
  /// <summary>Auftraggeber der Builds: Hörer auf beendete Läufe zeigen dafür keine eigenen Dialoge.</summary>
  cRequestedBy = 'matrix';

var
  GRun: IAtlasMatrixRun;
  GStarted: Boolean;

{ Dienste der IDE }

function Available(const AProject: string): TArray<TAtlasMatrixCombo>;
var
  mSite: TAtlasIdeOptionSite;
  mCombo: TAtlasMatrixCombo;
begin
  Result := nil;
  for mSite in TAtlasIdeOptionLevels.Sites(AProject) do
  begin
    if (not mSite.IsBase) and (mSite.Config <> '') and (mSite.Platform <> '') then
    begin
      mCombo := Default(TAtlasMatrixCombo);
      mCombo.Config := mSite.Config;
      mCombo.Platform := mSite.Platform;
      Result := Result + [mCombo];
    end;
  end;
end;

function GroupProjects: TArray<string>;
begin
  Result := TAtlasIdeFiles.GroupProjectFiles;
end;

function Selection: string;
begin
  Result := TAtlasBuildShellSettings.Current.BuildMatrix;
end;

function Busy: Boolean;
var
  mJobs: IAtlasBuildJobs;
  mRequests: IAtlasBuildRequests;
begin
  Result := (TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, mJobs) and mJobs.Busy) or
    (TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildRequests, mRequests) and mRequests.Busy);
end;

function Build(const AProject: string; const ACombo: TAtlasMatrixCombo; const ADone: TAtlasBuildDoneProc;
  out AReason: string): Boolean;
var
  mRequests: IAtlasBuildRequests;
  mRequest: TAtlasBuildRequest;
begin
  AReason := '';
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildRequests, mRequests) then
  begin
    AReason := TAtlasMatrixStrings.Text(TAtlasMatrixTextId.MsgNoBuildRunner);
    Result := False;
    Exit;
  end;
  mRequest := Default(TAtlasBuildRequest);
  mRequest.Id := cRequestedBy + ':' + TAtlasBuildMatrix.Caption(ACombo);
  mRequest.Project := AProject;
  mRequest.Kind := TAtlasCompileKind.Make;
  mRequest.Configuration := ACombo.Config;
  mRequest.Platform := ACombo.Platform;
  Result := mRequests.Start(mRequest, cRequestedBy, ADone, AReason);
end;

procedure Progress(ADone, ATotal: Integer; const AName: string);
begin
  if ATotal = 0 then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId,
    TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.StatusProgress, [ADone, ATotal, AName]),
    TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.StatusTooltip, [ADone, ATotal, AName]),
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellMatrix.Run;
    end);
end;

procedure Finished(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean);
var
  mDialog: TAtlasMatrixDialog;
  mTarget: TAtlasCompilerMessage;
  mJump: Boolean;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, ARows);
  try
    mDialog.ShowModal;
    mJump := mDialog.HasJump;
    if mJump then
    begin
      mTarget := mDialog.JumpTarget;
    end;
  finally
    mDialog.Free;
  end;
  if mJump then
  begin
    TAtlasIdeNavigation.GoToLocation(mTarget.FileName, Max(0, mTarget.Line - 1), Max(0, mTarget.Column - 1));
  end;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function Services: TAtlasMatrixServices;
begin
  Result := Default(TAtlasMatrixServices);
  Result.ActiveProject := TAtlasIdeFiles.ActiveProjectFile;
  Result.Available := Available;
  Result.GroupProjects := GroupProjects;
  Result.GroupFile := TAtlasIdeFiles.GroupFile;
  Result.Selection := Selection;
  Result.Busy := Busy;
  Result.Build := Build;
  Result.Progress := Progress;
  Result.Finished := Finished;
  Result.Message := HostMessage;
  Result.NoteText := TAtlasMatrixStrings.NoteText;
end;

{ TAtlasBuildShellMatrix }

/// <summary>Startet einen Lauf (AGroup: alle Projekte der Gruppe); läuft schon einer, bricht der Aufruf ihn
/// ab.</summary>
procedure StartOrCancel(AGroup: Boolean);
begin
  if GRun = nil then
  begin
    GRun := TAtlasMatrixRun.Create(Services);
  end;
  if GRun.Running then
  begin
    GRun.Cancel;
  end
  else
  begin
    GRun.Start(AGroup);
  end;
end;

class procedure TAtlasBuildShellMatrix.Run;
begin
  StartOrCancel(False);
end;

class procedure TAtlasBuildShellMatrix.RunGroup;
begin
  StartOrCancel(True);
end;

class procedure TAtlasBuildShellMatrix.Start;
begin
  GStarted := True;
end;

class function TAtlasBuildShellMatrix.OwnBuildRunning: Boolean;
begin
  Result := Busy;
end;

class function TAtlasBuildShellMatrix.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellMatrix.Stop;
begin
  GStarted := False;
  GRun := nil;
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
end;

end.
