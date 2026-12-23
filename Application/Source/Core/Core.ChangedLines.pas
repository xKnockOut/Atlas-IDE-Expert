/// <summary>Geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für
/// atlas/changedLines.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für den Serverbefehl
/// atlas/changedLines (#2405; dieselbe Basiswahl braucht „Nur neuer Code“, #2374). Wählt, wie TVcsChanges.Load
/// aufgerufen wird:
///   uncommitted   Arbeitsverzeichnis gegen den letzten Stand (Git: HEAD, SVN: BASE), neue Dateien eingeschlossen
///   branch        Abzweig vom Zweig Ref der Anfrage, sonst vom Hauptzweig (Git: Merge-Base): der aus vcs.projects,
///                 sonst main bzw. master, jeweils der von origin vor dem lokalen; die Antwort nennt ihn. SVN kennt
///                 keinen, dort gilt uncommitted und die Antwort sagt es (Substituted). Ist der Abzweig der letzte
///                 übertragene Stand selbst (Hauptzweig ausgecheckt, Zweig gemergt), sagt sie AtHead
///   days          Stand vor N Tagen (TVcsChanges.RefBefore), N von 1 bis 365
/// Bei branch und days zählt Nicht-Übertragenes mit, solange die Anfrage es nicht ausschließt.
/// Verglichen wird die Arbeitskopie der Datei der Anfrage: Eine Unit aus einem Submodul oder einem eigenen Repository
/// liegt oft unter dem Projektordner einer anderen. Nur eine Datei ohne Versionsverwaltung nimmt die des
/// Arbeitsbereichs. Die Pfade der Antwort beginnen mit der gefundenen Wurzel, damit sie zu denen des Aufrufers
/// passen.</remarks>
unit Core.ChangedLines;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.History.ChangedLinesReport,
  Core.VersionControlChanges;

type
  TCoreChangedQuery = record
    /// <summary>Datei der Anfrage: Ihre Arbeitskopie zählt; '' = die von WorkingDir.</summary>
    FileName: string;
    /// <summary>Ordner in der Arbeitskopie; dort laufen git bzw. svn.</summary>
    WorkingDir: string;
    Base: TChangedBase;
    /// <summary>Zweig, von dem bei Base = Branch abgezweigt wurde (#2053); '' = der Hauptzweig.</summary>
    Ref: string;
    /// <summary>Eingestellter Hauptzweig (vcs.projects); '' = main bzw. master.</summary>
    MainBranch: string;
    /// <summary>Tage bei Base = Days; außerhalb von 1 bis 365 wird begrenzt.</summary>
    Days: Integer;
    /// <summary>Nicht Übertragenes mitzählen (bei uncommitted immer).</summary>
    IncludeUncommitted: Boolean;
  end;

  TCoreChangedLines = class
  public const
    /// <summary>Hauptzweig bei branch, wie die Vorgabe der betroffenen Tests, und sein älterer Name.</summary>
    cMainBranch = 'main';
    cOldMainBranch = 'master';
    cMinDays = 1;
    cMaxDays = 365;
  public
    /// <summary>Lädt die Änderungen aus AChanges (Load nach AQuery; ANow ist der Bezugspunkt für days) und fasst sie
    /// als Antwort zusammen.</summary>
    class function Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
      ANow: TDateTime): TChangedLinesAnswer; static;
    /// <summary>Wurzel der Arbeitskopie von AFileName nach vcs.provider (AProvider); AWorkspaceDir ohne.</summary>
    class function WorkingDirOf(const AFileName, AWorkspaceDir, AProvider: string): string; static;
    /// <summary>Hauptzweig für AFileName aus vcs.projects (AProjects), sonst der für AWorkingDir; '' ohne.</summary>
    class function MainBranchOf(const AProjects, AFileName, AWorkingDir: string): string; static;
    /// <summary>Wählt Git oder SVN für die Datei der Anfrage nach vcs.provider und ermittelt; EVcsChanges ohne
    /// Arbeitskopie oder bei Fehlern von git bzw. svn.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer; static;
  end;

implementation

uses
  System.Math,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Detection,
  Core.VcsProjects;

/// <summary>Zweig, mit dem AQuery bei branch vergleicht: der verlangte, sonst der erste vorhandene Hauptzweig. Gibt es
/// keinen, der erste Name; git nennt dann den Grund.</summary>
function BranchOf(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery): string;
var
  mNames: TArray<string>;
begin
  Result := AQuery.Ref;
  if Result <> '' then
  begin
    Exit;
  end;
  mNames := [TCoreChangedLines.cMainBranch, TCoreChangedLines.cOldMainBranch];
  if AQuery.MainBranch <> '' then
  begin
    mNames := TArray<string>.Create(AQuery.MainBranch) + mNames;
  end;
  Result := AChanges.ExistingBranch(mNames);
  if Result = '' then
  begin
    Result := mNames[0];
  end;
end;

{ TCoreChangedLines }

class function TCoreChangedLines.Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
  ANow: TDateTime): TChangedLinesAnswer;
var
  mBase: TChangedBase;
begin
  Result := Default(TChangedLinesAnswer);
  Result.Vcs := AChanges.Name;
  mBase := AQuery.Base;
  if (mBase = TChangedBase.Branch) and not AChanges.HasMergeBase then
  begin
    mBase := TChangedBase.Uncommitted;
    Result.Substituted := True;
  end;
  Result.Base := mBase;
  case mBase of
    TChangedBase.Uncommitted:
      begin
        // SVN liest die geänderten Dateien aus svn status (Vorgabebasis), Git vergleicht mit HEAD.
        Result.Ref := AChanges.HeadRef;
        AChanges.Load(Result.Ref, False, not AChanges.HasMergeBase, True, True);
      end;
    TChangedBase.Branch:
      begin
        Result.Ref := BranchOf(AChanges, AQuery);
        AChanges.Load(Result.Ref, True, False, AQuery.IncludeUncommitted, True);
        Result.AtHead := AChanges.BaseIsHead;
      end;
    TChangedBase.Days:
      begin
        Result.Days := EnsureRange(AQuery.Days, cMinDays, cMaxDays);
        Result.Ref := AChanges.RefBefore(Result.Days, ANow);
        AChanges.Load(Result.Ref, False, False, AQuery.IncludeUncommitted, True);
      end;
  end;
  // Nicht RepoRoot: Unter einem subst-Laufwerk passte sonst kein Pfad zu denen des Aufrufers.
  Result.RepoRoot := AChanges.CopyRoot;
  Result.Files := TChangedLinesReport.Sources(AChanges.Lines);
end;

class function TCoreChangedLines.WorkingDirOf(const AFileName, AWorkspaceDir, AProvider: string): string;
var
  mFolder: string;
  mCopy: TAtlasVcsWorkingCopy;
begin
  Result := AWorkspaceDir;
  mFolder := ExtractFileDir(AFileName);
  if (mFolder = '') or not DirectoryExists(mFolder) then
  begin
    Exit;
  end;
  mCopy := TAtlasVcsDetection.Find(mFolder, AtlasVcsProviderOf(AProvider));
  if mCopy.Kind <> TAtlasVcsKind.None then
  begin
    Result := mCopy.Root;
  end;
end;

class function TCoreChangedLines.MainBranchOf(const AProjects, AFileName, AWorkingDir: string): string;
begin
  Result := TCoreVcsProjects.MainBranchOf(AProjects, ExtractFileDir(AFileName));
  if Result = '' then
  begin
    Result := TCoreVcsProjects.MainBranchOf(AProjects, AWorkingDir);
  end;
end;

class function TCoreChangedLines.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer;
var
  mQuery: TCoreChangedQuery;
  mChanges: TVcsChanges;
begin
  mQuery := AQuery;
  mQuery.WorkingDir := WorkingDirOf(AQuery.FileName, AQuery.WorkingDir, ASettings.VcsProvider);
  mQuery.MainBranch := MainBranchOf(ASettings.VcsProjects, AQuery.FileName, mQuery.WorkingDir);
  mChanges := TVcsChanges.Detect(AAccess, mQuery.WorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
  try
    Result := Determine(mChanges, mQuery, ANow);
  finally
    mChanges.Free;
  end;
end;

end.
