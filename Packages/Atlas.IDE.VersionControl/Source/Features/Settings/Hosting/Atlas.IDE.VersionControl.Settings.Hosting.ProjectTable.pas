/// <summary>Zeilen der Tabelle „Projekte“ (vcs.projects) der Seite Versionsverwaltung, wie andere Teile sie
/// brauchen.</summary>
/// <remarks>
/// Die Knöpfe zum Hinzufügen (Shell.SettingsProjectAdd) und die Tabelle „Server“ (Shell.SettingsServers) lesen und
/// ändern die Zeilen darüber; die Tabelle selbst steht in Shell.SettingsProjects und kennt beide Teile.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.ProjectTable;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Versionsverwaltung: Zeilen der Tabelle „Projekte“ (#1286) ohne ihre Steuerelemente.</summary>
  TAtlasVcsProjectTablePart = class(TAtlasVcsSettingsPart)
  public const
    /// <summary>Schlüssel der Zeilen in settings.json.</summary>
    cProjectsKey = 'vcs.projects';
  private
    FOnVcsContext: TFunc<TAtlasVcsProjectContext>;
  protected
    /// <summary>Persönliche Zeilen, wie die Seite sie zeigt; gespeichert werden die mit Pfad.</summary>
    FVcsProjects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>Aktives Projekt, geöffnete .groupproj und Zeile aus der .atlas (beim Aufbau der Tabelle).</summary>
    FVcsContext: TAtlasVcsProjectContext;
    /// <summary>Fragt OnVcsContext neu; ohne Ereignis gibt es kein Projekt.</summary>
    procedure ReadVcsContext;
  public
    /// <summary>Alle Zeilen der Tabelle: persönliche, dann die aus der Teamdatei.</summary>
    function VcsProjectRows: TArray<TAtlasVcsProjectMapping>;
    /// <summary>Tabelle neu aufbauen; ohne Fenster folgt es in CreateWnd.</summary>
    procedure RefreshVcsProjects; virtual; abstract;
    /// <summary>Zeile für AMatch anlegen (Art AProvider) bzw. wählen.</summary>
    procedure VcsProjectAdd(const AMatch, AProvider: string); virtual; abstract;
    /// <summary>Hinweis AText unter den Feldern der Tabelle.</summary>
    procedure ShowVcsProjectNote(const AText: string); virtual; abstract;
    /// <summary>Tabelle Projekte (#1286): aktives Projekt, geöffnete .groupproj und Zeile aus der .atlas; nil =
    /// ohne Projekt.</summary>
    property OnVcsContext: TFunc<TAtlasVcsProjectContext> read FOnVcsContext write FOnVcsContext;
    /// <summary>Persönliche Zeilen, wie die Seite sie gerade zeigt.</summary>
    property VcsProjects: TArray<TAtlasVcsProjectMapping> read FVcsProjects;
    /// <summary>Aktives Projekt, geöffnete .groupproj und Zeilen aus der .atlas beim letzten Aufbau der
    /// Tabelle.</summary>
    property VcsContext: TAtlasVcsProjectContext read FVcsContext;
  end;

implementation

{ TAtlasVcsProjectTablePart }

procedure TAtlasVcsProjectTablePart.ReadVcsContext;
begin
  FVcsContext := TAtlasVcsProjectContext.Empty;
  if Assigned(FOnVcsContext) then
  begin
    FVcsContext := FOnVcsContext();
  end;
end;

function TAtlasVcsProjectTablePart.VcsProjectRows: TArray<TAtlasVcsProjectMapping>;
begin
  Result := FVcsProjects + FVcsContext.Team;
end;

end.
