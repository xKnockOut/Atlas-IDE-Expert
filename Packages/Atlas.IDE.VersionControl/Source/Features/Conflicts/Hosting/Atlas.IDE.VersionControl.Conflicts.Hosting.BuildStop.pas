/// <summary>Hält den Build an, solange im Projekt Merge-Konflikte stehen, und nennt die Stellen im
/// Meldungsfenster.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#1892, vcs.conflicts.blockBuild): Stehen in Units, Formularen oder im
/// Projektquelltext noch vollständige Konfliktblöcke, bricht Atlas den Compile mit dem Grund ab und schreibt jede
/// Stelle mit Sprung in einen eigenen Reiter des Meldungsfensters, den die nächste Prüfung leert. Offene,
/// ungespeicherte Dateien zählen mit ihrem Puffer. Bereinigen, Syntaxprüfung und die eigene Prüfung im Hintergrund
/// bleiben frei. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.BuildStop;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

type
  /// <summary>Hält Kompilieren und Erzeugen an, solange Dateien des Projekts Konfliktmarken haben.</summary>
  TAtlasConflictBuildStop = class(TAtlasCompileParticipant)
  private
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Meldungen der vorigen Prüfung entfernen.</summary>
    procedure ClearReport;
    /// <summary>Jede Stelle aus AFiles als Zeile mit Sprung in den Reiter der Prüfung schreiben und ihn
    /// zeigen.</summary>
    procedure Report(const AFiles: TArray<TAtlasConflictFile>);
  public
    /// <summary>Teilnehmer mit den Diensten AServices; TAtlasCompileEvents.Add übernimmt ihn.</summary>
    constructor Create(const AServices: TAtlasConflictServices);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Captions,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Files,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

/// <summary>Projektdatei AProjectFile und die Dateien ihrer Module; nur die Projektdatei, wenn sie nicht offen
/// ist.</summary>
function ProjectFiles(const AProjectFile: string): TArray<string>;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  if mProject <> nil then
  begin
    SetLength(Result, mProject.GetModuleCount);
  end;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mProject.GetModule(mIndex).FileName;
  end;
  Result := Result + [AProjectFile];
end;

/// <summary>Reiter im Meldungsfenster; ein eigener, damit nur die Meldungen dieser Prüfung verschwinden.</summary>
function GroupName: string;
begin
  Result := TAtlasConflictTexts.Text(TAtlasConflictTextId.BuildGroup);
end;

{ TAtlasConflictBuildStop }

constructor TAtlasConflictBuildStop.Create(const AServices: TAtlasConflictServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasConflictBuildStop.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mFound: TArray<TAtlasConflictFile>;
begin
  AReason := '';
  Result := False;
  if TAtlasGuard.Disabled(TAtlasFeature.Conflicts) or not TAtlasConflictsSettings.Current.VcsConflictsBlockBuild or
    not FServices.Plan.ChecksBuild(AProject.Kind, AProject.Background) then
  begin
    Exit;
  end;
  ClearReport;
  mFound := FServices.Scan.Find(FServices.Plan.BuildSources(ProjectFiles(AProject.FileName)),
    TAtlasIdeConflictFiles.OpenTexts());
  Result := mFound <> nil;
  if Result then
  begin
    AReason := TAtlasConflictCaptions.BuildReason(FServices.Plan.Count(mFound));
    Report(mFound);
  end;
end;

procedure TAtlasConflictBuildStop.ClearReport;
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mGroup := mMessages.GetGroup(GroupName);
  if mGroup <> nil then
  begin
    mMessages.ClearMessageGroup(mGroup);
  end;
end;

procedure TAtlasConflictBuildStop.Report(const AFiles: TArray<TAtlasConflictFile>);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mLineRef: Pointer;
  mFile: TAtlasConflictFile;
  mLine: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  // Gruppe nicht dauerhaft halten (Hinweis in ToolsAPI); bei Bedarf neu anlegen.
  mGroup := mMessages.GetGroup(GroupName);
  if mGroup = nil then
  begin
    mGroup := mMessages.AddMessageGroup(GroupName);
  end;
  for mFile in AFiles do
  begin
    for mLine in mFile.Lines do
    begin
      mMessages.AddToolMessage(mFile.FileName, TAtlasConflictTexts.Text(TAtlasConflictTextId.BuildBlock),
        GroupName, mLine + 1, 1, nil, mLineRef, mGroup);
    end;
  end;
  mMessages.ShowMessageView(mGroup);
end;

end.
