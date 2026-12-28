/// <summary>Bau-Zwilling in der IDE: was im Hintergrund läuft, die Kopie des Arbeitsstands und die Tests nach dem Bau.
/// </summary>
/// <remarks>
/// Hintergrundarbeit des Bau-Zwillings (#2303) in der IDE; von Kopie und Tests läuft immer nur eins, und Cancel bricht
/// es ab. Background startet daneben kurze Fragen der Auslöser, die Cancel nicht berührt.
/// Kopie des Arbeitsstands: Im Hauptthread liest die Unit, was nur die IDE kennt (ungespeicherte Texte aus dem Editor
/// und dem Designer), den Rest erledigt Atlas.IDE.Build.Twin.Hosting.Snapshot in einem Hintergrund-Thread.
/// - Einstellung build.twin.snapshot aus: Der Zwilling baut den gespeicherten Stand im Arbeitsordner.
/// - Ein geändertes Formular im Designer kommt als Text dazu. Hängt es von einem Vorfahren ab (geerbt, eingebetteter
///   Frame), gilt der gespeicherte Stand: Der Designer liefert nur ganze Komponenten.
/// - Projektdateien (.dproj, .groupproj) haben keinen Puffer; ungespeicherte Änderungen daran nennt eine Zeile im
///   Meldungsfenster.
/// Tests nach dem Bau: Atlas.IDE.Build.Twin.Hosting.TestRun startet das gebaute Testprogramm und liest seinen Bericht.
/// Nur im Hauptthread aufrufen.</remarks>
unit Atlas.IDE.Build.Shell.TwinJobs;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Arbeit des Bau-Zwillings im Hintergrund: Kopie des Arbeitsstands und Tests.</summary>
  TAtlasBuildShellTwinJobs = class
  public
    /// <summary>Aufträge im Hintergrund erlauben (mit dem Bau-Zwilling).</summary>
    class procedure Start; static;
    /// <summary>Laufende Arbeit beenden; ihr Ergebnis kommt nicht mehr an.</summary>
    class procedure Stop; static;
    /// <summary>Laufende Arbeit abbrechen; ihr Ergebnis kommt mit einem Fehler an.</summary>
    class procedure Cancel; static;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde. Unabhängig vom
    /// Lauf, endet erst mit Stop.</summary>
    class function Background(const AWork, ADone: TProc): Boolean; static;
    /// <summary>Bereitet den Lauf für AProject vor und meldet das Ende über ADone.</summary>
    class procedure Prepare(const AProject: string; const ADone: TAtlasTwinPreparedProc); static;
    /// <summary>Führt das Testprogramm aus, das ABuilt gebaut hat, und meldet das Ende über ADone.</summary>
    class procedure RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested); static;
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.Text.AppData,
  Atlas.Plugin.Build.TwinSnapshot,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Twin.Hosting.Snapshot,
  Atlas.IDE.Build.Twin.Hosting.TestRun,
  Atlas.IDE.Build.Twin.Hosting.Texts;

const
  /// <summary>Ordner der Kopien unter %LOCALAPPDATA%.</summary>
  cCopiesFolder = 'Atlas\twin';

var
  /// <summary>Aufträge; nil, solange der Bau-Zwilling aus ist.</summary>
  GJobs: TAtlasBackgroundJobs;
  /// <summary>Zähler der Aufträge; ein laufender endet, sobald er weiterzählt.</summary>
  GRound: Integer;

/// <summary>Projekte und Gruppe mit ungespeicherten Änderungen: Ihre Dateien nimmt die Kopie von der Platte.</summary>
function UnsavedProjects: TArray<string>;
var
  mFile: string;
  mModule: IOTAModule;
begin
  Result := nil;
  for mFile in TAtlasIdeFiles.GroupProjectFiles do
  begin
    mModule := TAtlasIdeFiles.ProjectModule(mFile);
    if (mModule <> nil) and TAtlasIdeFiles.ProjectModified(mModule) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

/// <summary>Gibt APrepared an ADone. Gelang die Kopie, nennt vorher je eine Zeile die ungespeicherten Projekte
/// AUnsaved; ein Lauf, der noch auf die Kopie wartet, wiederholte sie sonst bei jedem Versuch.</summary>
procedure Deliver(const APrepared: TAtlasTwinPrepared; const AUnsaved: TArray<string>;
  const ADone: TAtlasTwinPreparedProc);
var
  mFile: string;
begin
  if APrepared.Error = '' then
  begin
    for mFile in AUnsaved do
    begin
      TAtlasIdeHost.Message(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgProjectUnsaved, [ExtractFileName(mFile)]));
    end;
  end;
  ADone(APrepared);
end;

/// <summary>Text des geänderten Formulars AFileName im Designer; False, wenn der gespeicherte Stand gilt (hängt von
/// einem Vorfahren ab, nicht lesbar oder nicht im Designer).</summary>
function DesignerText(const AFileName: string; out AText: string): Boolean;
var
  mSaved: string;
begin
  AText := '';
  Result := not FileExists(AFileName) or
    (TAtlasIdeFiles.SourceText(AFileName, mSaved) and not TAtlasTwinSnapshot.FormHasAncestor(mSaved));
  Result := Result and TAtlasIdeForms.IsOpen(AFileName) and TAtlasIdeForms.CurrentText(AFileName, AText);
end;

/// <summary>Ungespeicherter Text von AFileName; False ohne Puffer und ohne brauchbaren Stand im Designer.</summary>
function UnsavedText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  if TAtlasIdeFiles.BufferOf(AFileName) <> nil then
  begin
    Result := TAtlasIdeFiles.SourceText(AFileName, AText);
    Exit;
  end;
  Result := TAtlasIdeFiles.IsFormFile(AFileName) and DesignerText(AFileName, AText);
end;

/// <summary>Ungespeicherte Texte aller offenen Dateien in der Kodierung ihrer Datei.</summary>
function UnsavedBuffers: TArray<TAtlasTwinBuffer>;
var
  mFile, mText: string;
  mContent: TAtlasTextFileContent;
  mBuffer: TAtlasTwinBuffer;
begin
  Result := nil;
  for mFile in TAtlasDirtyExport.ModifiedFiles do
  begin
    if TAtlasIdeFiles.IsProjectFile(mFile) or not UnsavedText(mFile, mText) then
    begin
      Continue;
    end;
    mContent := TAtlasIdeFiles.DiskEncoding(mFile);
    mContent.Text := mText;
    mBuffer.FileName := mFile;
    mBuffer.Content := TAtlasTextFile.Encode(mContent);
    Result := Result + [mBuffer];
  end;
end;

/// <summary>Abbruchfrage des Auftrags ARound; eigene Routine, damit der Auftrag sich nicht selbst festhält.
/// </summary>
function CancelledSince(ARound: Integer): TFunc<Boolean>;
begin
  Result := function: Boolean
    begin
      Result := GRound <> ARound;
    end;
end;

/// <summary>Öffnet die Arbeitskopie eines Ordners; ihre Aufrufe von git bzw. svn enden mit ACancelled.</summary>
function WorkingCopyOpener(const ACancelled: TFunc<Boolean>): TFunc<string, IAtlasVersionControl>;
begin
  Result := function(AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, TAtlasVcsProcessRunner.Create(False,
        ACancelled));
    end;
end;

/// <summary>Auftrag für AProject mit dem Stand der IDE von jetzt.</summary>
function RequestOf(const AProject: string): TAtlasTwinSnapshotRequest;
begin
  Result := Default(TAtlasTwinSnapshotRequest);
  Result.Project := AProject;
  Result.Base := TPath.Combine(TAppData.Local, cCopiesFolder);
  Result.Buffers := UnsavedBuffers;
  Result.Cancelled := CancelledSince(GRound);
  Result.Open := WorkingCopyOpener(Result.Cancelled);
end;

{ TAtlasBuildShellTwinJobs }

class function TAtlasBuildShellTwinJobs.Background(const AWork, ADone: TProc): Boolean;
begin
  Result := (GJobs <> nil) and GJobs.Run(AWork, ADone);
end;

class procedure TAtlasBuildShellTwinJobs.Cancel;
begin
  Inc(GRound);
end;

class procedure TAtlasBuildShellTwinJobs.Prepare(const AProject: string; const ADone: TAtlasTwinPreparedProc);
var
  mRequest: TAtlasTwinSnapshotRequest;
  mPrepared: TAtlasTwinPrepared;
  mUnsaved: TArray<string>;
begin
  Inc(GRound);
  mPrepared := Default(TAtlasTwinPrepared);
  if not TAtlasBuildShellSettings.Current.BuildTwinSnapshot then
  begin
    mPrepared.Project := AProject;
    ADone(mPrepared);
    Exit;
  end;
  mUnsaved := UnsavedProjects;
  mRequest := RequestOf(AProject);
  // Gilt, wenn der Auftrag nicht anläuft oder mit einer Ausnahme endet.
  mPrepared.Error := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgSnapshotAborted);
  if (GJobs = nil) or not GJobs.Run(
    procedure
    begin
      mPrepared := TAtlasTwinPreparation.Prepare(mRequest);
    end,
    procedure
    begin
      Deliver(mPrepared, mUnsaved, ADone);
    end) then
  begin
    ADone(mPrepared);
  end;
end;

class procedure TAtlasBuildShellTwinJobs.RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);
var
  mBuilt, mRow: TAtlasMatrixRow;
  mRunner: IAtlasVcsRunner;
begin
  Inc(GRound);
  mBuilt := ABuilt;
  // Gilt, wenn der Auftrag nicht anläuft oder mit einer Ausnahme endet.
  mRow := TAtlasTwinTestProgram.Stopped(ABuilt);
  mRunner := TAtlasVcsProcessRunner.Create(False, CancelledSince(GRound));
  if (GJobs = nil) or not GJobs.Run(
    procedure
    begin
      mRow := TAtlasTwinTestProgram.Run(mRunner, mBuilt);
    end,
    procedure
    begin
      ADone(mRow);
    end) then
  begin
    ADone(mRow);
  end;
end;

class procedure TAtlasBuildShellTwinJobs.Start;
begin
  GJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Build);
end;

class procedure TAtlasBuildShellTwinJobs.Stop;
begin
  Cancel;
  FreeAndNil(GJobs);
end;

end.
