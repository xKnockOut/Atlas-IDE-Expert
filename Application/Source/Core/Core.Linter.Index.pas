/// <summary>Symbolindex des Linter-Modus wie im Server und im MCP-Modus.</summary>
/// <remarks>
/// Host-Rolle Core: Symbolindex des Linter-Modus (#1112). Wie im Server und im MCP-Modus baut --check den
/// Index des Projekts (Ordner, .dproj oder Ordner der Datei, mit index.projectGroup die ganze Gruppe) und liest
/// dabei den gemeinsamen Index-Cache (--index-cache, sonst der Ordner des Servers).</remarks>
unit Core.Linter.Index;

interface

uses
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Diagnostics.CheckMemory,
  Core.CommandLine,
  Core.WorkspaceGroup,
  Core.Linter.Host,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Documents.Contract;

type
  TLinterIndex = class
  public
    const
      /// <summary>Höchstens so lange auf den Index warten; danach mit dem bis dahin aufgebauten prüfen.</summary>
      cTimeoutMs = 30 * 60 * 1000;
    /// <summary>Arbeitsbereiche mit Symbolindex, wie im MCP-Modus; wartet auf den Index und trägt Aufbauzeit und
    /// Speicher in ATimings ein (#1356). Mit AMemory (#1480) misst es den Speicher, wenn der Index des
    /// Zielprojekts und wenn der aller Projekte fertig ist; nil erlaubt.</summary>
    class function Load(const AOptions: TCommandLineOptions; const AConfigRoot: string;
      var ATimings: TCheckTimings; AMemory: TCheckMemoryTrack; const AHost: TCoreLinterHost): TCoreWorkspaceGroup;
      static;
    /// <summary>Projekt einer geprüften Datei: Package aus APackages, Formulare der Programme, Formulardatei
    /// daneben und mit AGroup Index und Projektdienste (#1112) wie im Server.</summary>
    class function ProjectOf(const AFileName: string; const APackages: TArray<TPackageSource>;
      const APrograms: TArray<TProgramFacts>; AGroup: TCoreWorkspaceGroup;
      const AEncodings: IFileEncodings): TCheckProject; static;
    /// <summary>Wie ProjectOf mit Index und Projekt je Datei aus AIndexed statt aus einer Gruppe (#2585); nil = ohne
    /// Index.</summary>
    class function ProjectWith(const AFileName: string; const APackages: TArray<TPackageSource>;
      const APrograms: TArray<TProgramFacts>; const AIndexed: TCheckProjectFunc): TCheckProject; static;
    /// <summary>Index und Projekt je Datei aus AGroup; nil ohne Gruppe.</summary>
    class function ProjectsOf(AGroup: TCoreWorkspaceGroup): TCheckProjectFunc; static;
    /// <summary>Speicher eines Laufs mit --timings (#1480), misst ab jetzt im Hintergrund den Gipfel; der
    /// Aufrufer gibt ihn nach der Gruppe frei.</summary>
    class function MemoryTrack: TCheckMemoryTrack; static;
    /// <summary>Hält AGroup an und gibt sie frei; nil erlaubt.</summary>
    class procedure Release(AGroup: TCoreWorkspaceGroup); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Processes,
  Framework.Server,
  Core.Bootstrap,
  Core.Linter.Output,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TLinterIndexText = (NotReady, NoProject, Ready);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterIndexText] of TAtlasText = (
    (De: 'Symbolindex nach %d Minuten nicht fertig; Prüfung mit dem bisher aufgebauten Index';
    En: 'Symbol index not ready after %d minutes; checking with the index built so far'),
    (De: 'Kein Projekt gefunden; Prüfung ohne Symbolindex'; En: 'No project found; checking without symbol index'),
    (De: 'Symbolindex: %d Units in %.1f s (%d aus dem Cache)';
    En: 'Symbol index: %d units in %.1f s (%d from the cache)'));

/// <summary>Projektdatei, Cache-Ordner, Speichergrenze und Anmeldung am Index-Cache für „Prozesse am Projekt“
/// (#62).</summary>
procedure Configure(AGroup: TCoreWorkspaceGroup; const AOptions: TCommandLineOptions);
var
  mIdentity: TIndexProcessInfo;
begin
  if SameText(ExtractFileExt(AOptions.CheckTarget), '.dproj') then
  begin
    AGroup.Main.Setup.ProjectFile := TPath.GetFullPath(AOptions.CheckTarget);
  end;
  if AOptions.IndexCacheFolder <> '' then
  begin
    AGroup.CacheRoot := ExcludeTrailingPathDelimiter(TPath.GetFullPath(AOptions.IndexCacheFolder));
  end;
  AGroup.UnlimitedIndex := AOptions.ExportScipFile <> '';
  mIdentity := Default(TIndexProcessInfo);
  mIdentity.Pid := TServerPlatform.CurrentProcessId;
  mIdentity.Kind := TIndexProcessInfo.cKindCheck;
  mIdentity.Client := 'atlas --check';
  AGroup.ProcessIdentity := mIdentity;
end;

/// <summary>Speicher (#1480) beim fertigen Index des Zielprojekts; die übrigen Projekte zählen nur zum Gipfel.
/// </summary>
procedure TrackIndex(AGroup: TCoreWorkspaceGroup; AMemory: TCheckMemoryTrack);
begin
  if AMemory = nil then
  begin
    Exit;
  end;
  AGroup.OnIndexFinished :=
    procedure(AMain: Boolean)
    begin
      AMemory.IndexFinished(AMain);
    end;
end;

/// <summary>Lädt AGroup, wartet auf den Index und meldet das Ergebnis auf stderr; mit AMemory der Speicher, wenn
/// alle Projekte fertig sind.</summary>
procedure LoadAndWait(AGroup: TCoreWorkspaceGroup; const AIndex: ISymbolIndex; const AWatch: TStopwatch;
  AMemory: TCheckMemoryTrack);
begin
  AGroup.Load(TCoreBootstrap.LoadGlobalSettings(nil));
  if not AGroup.WaitForIndex(TLinterIndex.cTimeoutMs) then
  begin
    TLinterOutput.Error(cTexts[TLinterIndexText.NotReady].Fmt([TLinterIndex.cTimeoutMs div 60000]));
    Exit;
  end;
  if AMemory <> nil then
  begin
    AMemory.MarkGroup;
  end;
  if AIndex.UnitCount = 0 then
  begin
    TLinterOutput.Error(cTexts[TLinterIndexText.NoProject].Text);
  end
  else
  begin
    // Anzeige für Menschen auf stderr: Dezimaltrenner des Gebietsschemas.
    TLinterOutput.Error(Format(cTexts[TLinterIndexText.Ready].Text, [AIndex.UnitCount,
      AWatch.ElapsedMilliseconds / 1000, AGroup.Main.IndexStatus.FromCache], FormatSettings));
  end;
end;

/// <summary>Zeitprofil (#1356): Aufbau und Speicher des Index.</summary>
procedure RecordTimings(const AIndex: ISymbolIndex; const AWatch: TStopwatch; var ATimings: TCheckTimings);
begin
  ATimings.IndexMs := AWatch.ElapsedMilliseconds;
  ATimings.IndexUnits := AIndex.UnitCount;
  ATimings.ProjectBytes := AIndex.MemoryParts.ProjectBytes;
  ATimings.LibraryBytes := AIndex.MemoryParts.LibraryBytes;
  ATimings.UsageBytes := AIndex.MemoryParts.UsageBytes;
end;

{ TLinterIndex }

class function TLinterIndex.Load(const AOptions: TCommandLineOptions; const AConfigRoot: string;
  var ATimings: TCheckTimings; AMemory: TCheckMemoryTrack; const AHost: TCoreLinterHost): TCoreWorkspaceGroup;
var
  mIndex: ISymbolIndex;
  mWatch: TStopwatch;
begin
  mIndex := TSymbolIndex.Create;
  Result := AHost.NewGroup(AConfigRoot, mIndex);
  try
    Configure(Result, AOptions);
    TrackIndex(Result, AMemory);
    mWatch := TStopwatch.StartNew;
    LoadAndWait(Result, mIndex, mWatch, AMemory);
    RecordTimings(mIndex, mWatch, ATimings);
  except
    Result.Free;
    raise;
  end;
end;

class function TLinterIndex.MemoryTrack: TCheckMemoryTrack;
begin
  Result := TCheckMemoryTrack.Create(
    function: Int64
    begin
      Result := TServerPlatform.MemoryInUseBytes;
    end);
  Result.StartSampling;
end;

class function TLinterIndex.ProjectsOf(AGroup: TCoreWorkspaceGroup): TCheckProjectFunc;
begin
  Result := nil;
  if AGroup <> nil then
  begin
    Result :=
      function(const AFileName: string): TCheckProject
      begin
        Result := AGroup.RuleProject(AFileName);
      end;
  end;
end;

class function TLinterIndex.ProjectOf(const AFileName: string; const APackages: TArray<TPackageSource>;
  const APrograms: TArray<TProgramFacts>; AGroup: TCoreWorkspaceGroup;
  const AEncodings: IFileEncodings): TCheckProject;
begin
  Result := ProjectWith(AFileName, APackages, APrograms, ProjectsOf(AGroup));
  Result.ReadForm := TCoreBootstrap.SourceReader(AEncodings);
end;

class function TLinterIndex.ProjectWith(const AFileName: string; const APackages: TArray<TPackageSource>;
  const APrograms: TArray<TProgramFacts>; const AIndexed: TCheckProjectFunc): TCheckProject;
var
  mIndexed: TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Name := TProjectFacts.PackageNameOf(APackages, ChangeFileExt(ExtractFileName(AFileName), ''));
  if Result.Name <> '' then
  begin
    Result.Application := TApplicationKind.Package;
  end
  else
  begin
    Result.AutoCreateForms := TProjectFacts.FormsOfProgram(APrograms,
      ChangeFileExt(ExtractFileName(AFileName), ''));
  end;
  // Formulardatei und Dateien neben der Unit wie im Server (form-resource-missing, #1054).
  Result.FileName := TPath.GetFullPath(AFileName);
  if not Assigned(AIndexed) then
  begin
    Exit;
  end;
  // Index, Nachladen und Projekte der Gruppe auf demselben Weg wie Server und MCP (#1112); gehört die
  // Datei zu einem geladenen Projekt, gelten dessen Anwendungsart und Formulare.
  mIndexed := AIndexed(Result.FileName);
  Result.Services := mIndexed.Services;
  if mIndexed.Application <> TApplicationKind.Unknown then
  begin
    Result.Application := mIndexed.Application;
    Result.Name := mIndexed.Name;
    Result.AutoCreateForms := mIndexed.AutoCreateForms;
    Result.ProjectMainSource := mIndexed.ProjectMainSource;
  end;
end;

class procedure TLinterIndex.Release(AGroup: TCoreWorkspaceGroup);
begin
  if AGroup <> nil then
  begin
    AGroup.Stop;
  end;
  AGroup.Free;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Index', cTexts);

end.
