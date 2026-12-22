/// <summary>Modulklasse der Versionsverwaltung: IAtlasModule, übernommene Einstellungen und Thema der IDE.</summary>
/// <remarks>
/// Modulklasse der Versionsverwaltung (#1891): erfüllt IAtlasModule und, nach dem Speichern der Optionen (#1905),
/// IAtlasAppliesSettings und IAtlasFollowsTheme: settings.json neu lesen, damit ein neuer Pfad und ein neues
/// Zeitlimit sofort gelten, und die Änderungsmarken (#507) und die Fenster „Atlas-Branches“ (#2586) und
/// „Atlas-Commits aufteilen“ (#2589) nachziehen, solange der Teil „Vcs“ der Feature-Tabelle läuft. Ob er läuft und
/// was dabei geschieht, reicht ihr die Composition (Atlas.IDE.VersionControl.Shell.Composition) als
/// Methodenreferenzen.</remarks>
unit Atlas.IDE.VersionControl.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Teile der Modulklasse aus der Composition.</summary>
  TAtlasVcsModuleHooks = record
    /// <summary>Läuft der Teil „Vcs“ der Feature-Tabelle?</summary>
    Started: TFunc<Boolean>;
    /// <summary>settings.json neu lesen (auch ohne laufenden Teil).</summary>
    Reload: TProc;
    /// <summary>Änderungsmarken nach neuen Einstellungen bzw. neuem Thema (nur bei laufendem Teil).</summary>
    ApplyLineChanges: TProc;
    LineChangesThemeChanged: TProc;
    /// <summary>Fenster „Atlas-Branches“ nach neuen Einstellungen bzw. neuem Thema (nur bei laufendem Teil).
    /// </summary>
    ApplyBranches: TProc;
    BranchesThemeChanged: TProc;
    /// <summary>Füllen des Commit-Dialogs (#2587) und Fenster „Atlas-Commits aufteilen“ (#2589) nach neuen
    /// Einstellungen bzw. neuem Thema (nur bei laufendem Teil).</summary>
    ApplyCommits: TProc;
    CommitsThemeChanged: TProc;
  end;

  TAtlasVcsModule = class(TInterfacedObject, IAtlasModule, IAtlasAppliesSettings, IAtlasFollowsTheme)
  public const
    cModuleId = 'atlas.vcs';
    cSwitch = 'vcs';
  private
    FName: string;
    FActive: Boolean;
    FHooks: TAtlasVcsModuleHooks;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AHooks: TAtlasVcsModuleHooks);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasVcsModule }

constructor TAtlasVcsModule.Create(const AName: string; const AHooks: TAtlasVcsModuleHooks);
begin
  inherited Create;
  FName := AName;
  FHooks := AHooks;
end;

function TAtlasVcsModule.Info: TAtlasModuleInfo;
begin
  // Die Versionsverwaltung lief bisher auch im abgesicherten Start (Projektzustand, Änderungsmarken).
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasVcsModule.Start;
begin
  FActive := True;
end;

procedure TAtlasVcsModule.Stop;
begin
  FActive := False;
end;

function TAtlasVcsModule.IsActive: Boolean;
begin
  Result := FActive;
end;

procedure TAtlasVcsModule.ApplySettings;
begin
  FHooks.Reload();
  // Änderungsmarken (#507), Branch-Übersicht (#2586), Commit-Dialog (#2587) und „Commits aufteilen“ (#2589): nur,
  // solange der Teil läuft.
  if FHooks.Started() then
  begin
    FHooks.ApplyLineChanges();
    FHooks.ApplyBranches();
    FHooks.ApplyCommits();
  end;
end;

procedure TAtlasVcsModule.ThemeChanged;
begin
  if FHooks.Started() then
  begin
    FHooks.LineChangesThemeChanged();
    FHooks.BranchesThemeChanged();
    FHooks.CommitsThemeChanged();
  end;
end;

end.
