unit Atlas.IDE.BuildPipeline.Shell.GateLevel;

// Stufe der Prüfung vor dem Compile je Branch (#2634) in der IDE: Die Shell setzt aus den Einstellungen (persönlich
// und atlas.json des Projekts) und dem Branch aus der Projekt-Zusammenfassung (Base, im Hintergrund aufgefrischt)
// die Stufe für einen Compile zusammen; die Entscheidung liegt in Atlas.Plugin.Build.GateBranches. Der Compile
// wartet nie auf git oder svn: Ist der Stand veraltet, stößt QueryIfStale eine Abfrage im Hintergrund an, der Compile
// nimmt den Branch, den die Zusammenfassung schon kennt. Dazu das Statusfeld „Gate: block (main)“ für das aktive
// Projekt, nur bei aktiver Zuordnung; Klick öffnet die Einstellung. Nur im Hauptthread.

interface

uses
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.Projects.Summaries;

type
  TAtlasPipelineGateLevel = class
  public const
    cStatusId = 'pipeline.gate';
  public
    /// <summary>Stufe für das Projekt AProjectFile (.dproj, .dpr oder .dpk): Zuordnung der atlas.json des Projekts
    /// vor der persönlichen (build.gateByBranch) gegen den Branch der Arbeitskopie; ADefault = build.gate.</summary>
    class function Of_(const AProjectFile: string; ADefault: TAtlasBuildGate): TAtlasGateLevel; static;
    /// <summary>Statusfeld führt die Stufe des aktiven Projekts, solange das Modul läuft.</summary>
    class procedure Start; static;
    /// <summary>Statusfeld entfernen.</summary>
    class procedure Stop; static;
    /// <summary>Statusfeld für das aktive Projekt nachführen: mit Zuordnung „Gate: block (main)“, sonst keine
    /// Zeile.</summary>
    class procedure UpdateStatus; static;
    /// <summary>Beobachter der Projekt-Zusammenfassungen (Branch geändert): führt das Statusfeld nach.</summary>
    class function Listener: IAtlasProjectSummaryListener; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.IOUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.BuildPipeline.Shell.Texts;

type
  /// <summary>Zuordnung aus der atlas.json eines Projekts, neu gelesen nur nach Änderung der Datei.</summary>
  TMappingEntry = record
    Stamp: string;
    Mapping: string;
  end;

  TGateLevelListener = class(TInterfacedObject, IAtlasProjectSummaryListener)
  public
    procedure SummaryChanged(const AProject: string);
  end;

var
  GMappings: TDictionary<string, TMappingEntry>;
  GActive: Boolean;

function Mappings: TDictionary<string, TMappingEntry>;
begin
  if GMappings = nil then
  begin
    GMappings := TDictionary<string, TMappingEntry>.Create;
  end;
  Result := GMappings;
end;

function StampOf(const AFileName: string): string;
var
  mAge: TDateTime;
begin
  Result := '-';
  if FileAge(AFileName, mAge) then
  begin
    Result := FloatToStr(mAge, TFormatSettings.Invariant);
  end;
end;

/// <summary>build.gateByBranch aus atlas.json neben dem Projekt (Textform); '' ohne Datei, ohne Eintrag oder bei
/// nicht lesbarer Datei.</summary>
function ProjectMapping(const AProjectFile: string): string;
var
  mName, mStamp: string;
  mEntry: TMappingEntry;
  mHasBom: Boolean;
begin
  Result := '';
  mName := TPath.Combine(ExtractFileDir(TAtlasIdeProjectSummaries.ProjectFileOf(AProjectFile)),
    TAtlasSettingsFiles.cProjectName);
  mStamp := StampOf(mName);
  if Mappings.TryGetValue(UpperCase(mName), mEntry) and (mEntry.Stamp = mStamp) then
  begin
    Exit(mEntry.Mapping);
  end;
  mEntry.Stamp := mStamp;
  mEntry.Mapping := '';
  if mStamp <> '-' then
  begin
    try
      mEntry.Mapping := TAtlasGateBranches.FromProjectFile(TAtlasTextFile.LoadIfExists(mName, mHasBom));
    except
      // Nicht lesbar: keine Zuordnung des Projekts, die persönliche gilt.
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Build, E);
    end;
  end;
  Mappings.AddOrSetValue(UpperCase(mName), mEntry);
  Result := mEntry.Mapping;
end;

/// <summary>Art und Branch der Versionsverwaltung aus der Projekt-Zusammenfassung; eine veraltete Abfrage läuft im
/// Hintergrund neu, der Compile wartet nicht darauf.</summary>
procedure VcsOf(const AProjectFile: string; out AKind, ABranch: string);
var
  mSummaries: TAtlasIdeProjectSummaries;
  mProject: string;
  mVcs: TAtlasProjectVcs;
begin
  AKind := '';
  ABranch := '';
  mSummaries := TAtlasIdeProjectSummaries.Current;
  if (mSummaries = nil) or (AProjectFile = '') then
  begin
    Exit;
  end;
  mProject := TAtlasIdeProjectSummaries.ProjectFileOf(AProjectFile);
  mSummaries.QueryIfStale(mProject);
  mVcs := mSummaries.VcsOf(mProject);
  AKind := mVcs.Kind;
  ABranch := mVcs.Branch;
end;

/// <summary>build.gate der persönlichen Einstellungen.</summary>
function PersonalGate: TAtlasBuildGate;
begin
  Result := TAtlasBuildPipelineSettings.GateOf(TAtlasSettings.Current.BuildGate);
end;

{ TAtlasPipelineGateLevel }

class function TAtlasPipelineGateLevel.Of_(const AProjectFile: string; ADefault: TAtlasBuildGate): TAtlasGateLevel;
var
  mPersonal, mKind, mBranch: string;
begin
  mPersonal := TAtlasSettings.Current.BuildGateByBranch;
  if (AProjectFile = '') or ((mPersonal = '') and (ProjectMapping(AProjectFile) = '')) then
  begin
    // Ohne Zuordnung bleibt es bei build.gate; die Versionsverwaltung wird gar nicht gefragt.
    Exit(TAtlasGateBranches.LevelFor('', '', '', '', ADefault));
  end;
  VcsOf(AProjectFile, mKind, mBranch);
  Result := TAtlasGateBranches.LevelFor(ProjectMapping(AProjectFile), mPersonal, mKind, mBranch, ADefault);
end;

class procedure TAtlasPipelineGateLevel.Start;
begin
  GActive := True;
  UpdateStatus;
end;

class procedure TAtlasPipelineGateLevel.Stop;
begin
  GActive := False;
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
  FreeAndNil(GMappings);
end;

class procedure TAtlasPipelineGateLevel.UpdateStatus;
var
  mProject: IOTAProject;
  mLevel: TAtlasGateLevel;
  mName: string;
begin
  if not GActive then
  begin
    Exit;
  end;
  mLevel := Default(TAtlasGateLevel);
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    mLevel := Of_(mProject.FileName, PersonalGate);
  end;
  if not mLevel.ByBranch then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  mName := TAtlasBuildPipelineSettings.cGateNames[mLevel.Gate];
  TAtlasIdeHost.SetStatusField(cStatusId, TAtlasBuildPipelineShellTexts.Fmt(TAtlasBuildPipelineShellTextId.GateStatus,
    [mName, mLevel.Branch]), TAtlasBuildPipelineShellTexts.Fmt(TAtlasBuildPipelineShellTextId.GateStatusHint,
    [mName, mLevel.Branch]),
    procedure(APoint: TPoint)
    begin
      TAtlasIdeHost.OpenOptions;
    end);
end;

class function TAtlasPipelineGateLevel.Listener: IAtlasProjectSummaryListener;
begin
  Result := TGateLevelListener.Create;
end;

{ TGateLevelListener }

procedure TGateLevelListener.SummaryChanged(const AProject: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasPipelineGateLevel.UpdateStatus;
    end);
end;

initialization

finalization
  FreeAndNil(GMappings);

end.
