/// <summary>Modulklasse der Versionsverwaltung: IAtlasModule, übernommene Einstellungen, Ansicht des Editors, Thema der
/// IDE und gespeicherte Dateien.</summary>
/// <remarks>
/// Modulklasse der Versionsverwaltung (#1891): erfüllt IAtlasModule und, nach dem Speichern der Optionen (#1905),
/// IAtlasAppliesSettings und IAtlasFollowsTheme: settings.json neu lesen, damit ein neuer Pfad und ein neues
/// Zeitlimit sofort gelten, und die Änderungsmarken (#507), die Leiste über erzeugten Dateien (#3855), die Fenster
/// „Atlas-Branches“ (#2586) und „Atlas-Commits aufteilen“ (#2589) und die Merge-Konflikte (#1892) nachziehen, solange
/// der Teil „Vcs“ der Feature-Tabelle läuft. Über IAtlasFollowsEditorView bleibt die Leiste der Merge-Risiken (#3637)
/// nach einem anderen Reiter bedienbar und erscheint in neuen Editorfenstern. Nach dem Speichern einer Datei
/// (IAtlasFollowsSaves) gilt das Ergebnis von „Änderungen prüfen“ (#2585) nicht mehr. Die Befehle und Menüeinträge des
/// Moduls gibt sie weiter (IAtlasCommandSource, IAtlasMenuSource). Ob der Teil läuft und was dabei
/// geschieht, reicht ihr die Composition
/// (Atlas.IDE.VersionControl.Shell.Composition) als Methodenreferenzen.</remarks>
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
    /// <summary>Features im Editor und Fenster nach neuen Einstellungen auffrischen (nur bei laufendem Teil).</summary>
    ApplyFeatures: TProc;
    /// <summary>Features im Editor und Fenster nach einem neuen Thema neu zeichnen (nur bei laufendem Teil).</summary>
    FeaturesThemeChanged: TProc;
    /// <summary>Features im Editor nach einem anderen Reiter neu einordnen (nur bei laufendem Teil).</summary>
    FeaturesViewChanged: TProc;
    /// <summary>Datei gespeichert (nur bei laufendem Teil).</summary>
    FileSaved: TProc<string>;
    /// <summary>Befehle für die Palette.</summary>
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    /// <summary>Einträge der Menüs.</summary>
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
  end;

  TAtlasVcsModule = class(TInterfacedObject, IAtlasModule, IAtlasAppliesSettings, IAtlasFollowsTheme,
    IAtlasFollowsEditorView, IAtlasFollowsSaves, IAtlasCommandSource, IAtlasMenuSource)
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
    /// <inheritdoc/>
    procedure EditorViewActivated;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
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
  // Änderungsmarken (#507), Leiste über erzeugten Dateien (#3855), Branch-Übersicht (#2586), Commit-Dialog (#2587) und
  // „Commits aufteilen“ (#2589), „Änderungen prüfen“ (#2585), Merge-Konflikte (#1892): nur, solange der Teil läuft.
  if FHooks.Started() then
  begin
    FHooks.ApplyFeatures();
  end;
end;

procedure TAtlasVcsModule.ThemeChanged;
begin
  if FHooks.Started() then
  begin
    FHooks.FeaturesThemeChanged();
  end;
end;

procedure TAtlasVcsModule.EditorViewActivated;
begin
  if FHooks.Started() then
  begin
    FHooks.FeaturesViewChanged();
  end;
end;

procedure TAtlasVcsModule.FileSaved(const AFileName: string);
begin
  if FHooks.Started() then
  begin
    FHooks.FileSaved(AFileName);
  end;
end;

function TAtlasVcsModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasVcsModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

end.
