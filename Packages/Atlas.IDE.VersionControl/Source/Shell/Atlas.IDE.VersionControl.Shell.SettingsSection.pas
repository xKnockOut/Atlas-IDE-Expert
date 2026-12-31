/// <summary>Abschnitt des Moduls Versionsverwaltung im Optionsdialog: hält die Teile der Seite zusammen.</summary>
/// <remarks>
/// Abschnitt des Moduls Versionsverwaltung im Optionsdialog (#1891, #1905; die ganze Seite): Modulschalter
/// vcs.enabled, Art, Commits und Vergleich, Programme, Zeitlimit und aktuelles Projekt, Tabellen Projekte und Server,
/// Links, Branches mit Externals und Git, Merge-Konflikte und Lokaler Verlauf. Die Teile
/// (Atlas.IDE.VersionControl.Shell.Settings*) entstehen mit dem Abschnitt, damit die IDE-Schicht ihre Haken vor
/// Build setzen kann; ihre Steuerelemente gehören einem Besitzer, den Close freigibt (Regel 3).
/// Show mit dem Schlüssel vcs.projects und einem Ordner zeigt und prüft dessen Zeile in der Tabelle Server
/// („Anmeldung am Server nötig – prüfen …“, #1287). Die Werte liegen in settings.json und bleiben beim Abschalten
/// erhalten.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsSection;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.VersionControl.Shell.SettingsPart,
  Atlas.IDE.VersionControl.Shell.SettingsKind,
  Atlas.IDE.VersionControl.Shell.SettingsCommits,
  Atlas.IDE.VersionControl.Shell.SettingsTools,
  Atlas.IDE.VersionControl.Shell.SettingsProject,
  Atlas.IDE.VersionControl.Shell.SettingsProjects,
  Atlas.IDE.VersionControl.Shell.SettingsProjectAdd,
  Atlas.IDE.VersionControl.Shell.SettingsServers,
  Atlas.IDE.VersionControl.Shell.SettingsBranch,
  Atlas.IDE.VersionControl.Shell.SettingsConflicts,
  Atlas.IDE.VersionControl.Shell.SettingsLocalHistory;

type
  /// <summary>Offen, bis der Abschnitt schließt; Antworten im Hintergrund fragen es, ohne den Abschnitt zu halten.
  /// </summary>
  TAtlasVcsSectionAlive = class(TInterfacedObject)
  private
    FOpen: Boolean;
  public
    /// <summary>Offen ab dem Anlegen.</summary>
    constructor Create;
    /// <summary>Der Abschnitt ist noch offen; Close setzt False.</summary>
    property Open: Boolean read FOpen write FOpen;
  end;

  TAtlasVcsSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.vcs';
    cAreaId = 'Versionsverwaltung';
  private
    FParts: TList<TAtlasVcsSettingsPart>;
    FOwner: TAtlasVcsSettingsOwner;
    FKind: TAtlasSettingsVcsPart;
    /// <summary>Gruppen Commit-Nachricht, „Änderungen prüfen“, Commits aufteilen und Vergleich.</summary>
    FCommits: TAtlasSettingsVcsCommitsPart;
    FTools: TAtlasSettingsVcsToolsPart;
    FProject: TAtlasSettingsVcsProjectPart;
    FProjects: TAtlasSettingsVcsProjectsPart;
    FProjectAdd: TAtlasSettingsVcsProjectAddPart;
    FServers: TAtlasSettingsVcsServersPart;
    FBranch: TAtlasSettingsVcsBranchPart;
    /// <summary>Gruppe „Merge-Konflikte“.</summary>
    FConflicts: TAtlasSettingsVcsConflictsPart;
    /// <summary>Gruppe „Lokaler Verlauf“ (#4005).</summary>
    FLocalHistory: TAtlasSettingsVcsLocalHistoryPart;
    FAlive: TAtlasVcsSectionAlive;
    FAliveRef: IInterface;
    /// <summary>Nimmt APart in die Teile des Abschnitts auf und liefert ihn zurück.</summary>
    function Add(APart: TAtlasVcsSettingsPart): TAtlasVcsSettingsPart;
  protected
    procedure BuildRows; override;
  public
    constructor Create; override;
    destructor Destroy; override;
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure WindowReady; override;
    function Show(const AKey, AArgument: string): Boolean; override;
    procedure Close; override;
    /// <summary>Sagt, ob der Abschnitt noch offen ist; hält ihn nicht fest (kein Ring über die Haken).</summary>
    function Alive: TFunc<Boolean>;
    /// <summary>Teil „Art“ mit den Links.</summary>
    property Kind: TAtlasSettingsVcsPart read FKind;
    /// <summary>Teil „Programme“ (git und svn).</summary>
    property Tools: TAtlasSettingsVcsToolsPart read FTools;
    /// <summary>Teil „Zeitlimit und aktuelles Projekt“.</summary>
    property Project: TAtlasSettingsVcsProjectPart read FProject;
    /// <summary>Teil mit der Tabelle „Projekte“.</summary>
    property Projects: TAtlasSettingsVcsProjectsPart read FProjects;
    /// <summary>Knöpfe „Aktuelles Projekt“ und „Hinzufügen …“ der Tabelle Projekte.</summary>
    property ProjectAdd: TAtlasSettingsVcsProjectAddPart read FProjectAdd;
    /// <summary>Teil mit der Tabelle „Server“.</summary>
    property Servers: TAtlasSettingsVcsServersPart read FServers;
    /// <summary>Teil „Branches“ mit SVN, Externals und Git.</summary>
    property Branch: TAtlasSettingsVcsBranchPart read FBranch;
    /// <summary>Teil „Merge-Konflikte“ (#1892).</summary>
    property Conflicts: TAtlasSettingsVcsConflictsPart read FConflicts;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Repository.Contract.SettingsTables,
  Atlas.IDE.VersionControl.Repository.Providers.SettingsTables;

{ TAtlasVcsSectionAlive }

constructor TAtlasVcsSectionAlive.Create;
begin
  inherited Create;
  FOpen := True;
end;

{ TAtlasVcsSettingsSection }

constructor TAtlasVcsSettingsSection.Create;
var
  mTables: IAtlasVcsSettingsTables;
begin
  inherited Create;
  FAlive := TAtlasVcsSectionAlive.Create;
  FAliveRef := FAlive;
  FParts := TList<TAtlasVcsSettingsPart>.Create;
  mTables := TAtlasVcsSettingsTables.Create;
  FKind := Add(TAtlasSettingsVcsPart.Create) as TAtlasSettingsVcsPart;
  FCommits := Add(TAtlasSettingsVcsCommitsPart.Create) as TAtlasSettingsVcsCommitsPart;
  FTools := Add(TAtlasSettingsVcsToolsPart.Create) as TAtlasSettingsVcsToolsPart;
  FProject := Add(TAtlasSettingsVcsProjectPart.Create) as TAtlasSettingsVcsProjectPart;
  FProjects := Add(TAtlasSettingsVcsProjectsPart.Create(mTables)) as TAtlasSettingsVcsProjectsPart;
  FProjectAdd := Add(TAtlasSettingsVcsProjectAddPart.Create(mTables)) as TAtlasSettingsVcsProjectAddPart;
  FServers := Add(TAtlasSettingsVcsServersPart.Create(mTables)) as TAtlasSettingsVcsServersPart;
  FBranch := Add(TAtlasSettingsVcsBranchPart.Create) as TAtlasSettingsVcsBranchPart;
  FConflicts := Add(TAtlasSettingsVcsConflictsPart.Create) as TAtlasSettingsVcsConflictsPart;
  FLocalHistory := Add(TAtlasSettingsVcsLocalHistoryPart.Create) as TAtlasSettingsVcsLocalHistoryPart;
end;

destructor TAtlasVcsSettingsSection.Destroy;
var
  mPart: TAtlasVcsSettingsPart;
begin
  Close;
  if FParts <> nil then
  begin
    for mPart in FParts do
    begin
      mPart.Free;
    end;
  end;
  FreeAndNil(FParts);
  FAlive := nil;
  FAliveRef := nil;
  inherited Destroy;
end;

procedure TAtlasVcsSettingsSection.BuildRows;
var
  mPart: TAtlasVcsSettingsPart;
begin
  ModuleSwitch('vcs.enabled');
  FOwner := TAtlasVcsSettingsOwner.CreateFor(Host, FParts);
  for mPart in FParts do
  begin
    mPart.Attached(FOwner);
  end;
  // Reihenfolge der Seite wie vor #1905: Art, Commits, Programme, Projekt, Tabellen, Links, Branches; danach
  // Konflikte und lokaler Verlauf.
  FKind.Build;
  FCommits.Build;
  FTools.Build;
  FProject.Build;
  FProjects.Build;
  FServers.Build;
  FKind.Build2;
  FBranch.Build;
  FConflicts.Build;
  FLocalHistory.Build;
end;

function TAtlasVcsSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasVcsSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasVcsSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mPart: TAtlasVcsSettingsPart;
begin
  if Closed or (FOwner = nil) then
  begin
    Exit;
  end;
  for mPart in FParts do
  begin
    mPart.Load(AValues);
  end;
end;

procedure TAtlasVcsSettingsSection.Save(const AValues: IAtlasSettingsValues);
var
  mPart: TAtlasVcsSettingsPart;
begin
  if Closed or (FOwner = nil) then
  begin
    Exit;
  end;
  for mPart in FParts do
  begin
    mPart.Save(AValues);
  end;
end;

procedure TAtlasVcsSettingsSection.WindowReady;
var
  mPart: TAtlasVcsSettingsPart;
begin
  if Closed or (FOwner = nil) then
  begin
    Exit;
  end;
  for mPart in FParts do
  begin
    mPart.WindowReady;
  end;
end;

function TAtlasVcsSettingsSection.Show(const AKey, AArgument: string): Boolean;
begin
  // „Anmeldung am Server nötig – prüfen …“ (#1287): Zeile für den Ordner zeigen und prüfen.
  Result := not Closed and (FOwner <> nil) and SameText(AKey, TAtlasSettingsVcsProjectsPart.cProjectsKey) and
    (Trim(AArgument) <> '');
  if Result then
  begin
    FServers.RevealVcsServer(AArgument);
  end;
end;

procedure TAtlasVcsSettingsSection.Close;
var
  mPart: TAtlasVcsSettingsPart;
begin
  if FAlive <> nil then
  begin
    FAlive.Open := False;
  end;
  if FParts <> nil then
  begin
    for mPart in FParts do
    begin
      mPart.Attached(nil);
    end;
  end;
  FreeAndNil(FOwner);
  inherited Close;
end;

function TAtlasVcsSettingsSection.Add(APart: TAtlasVcsSettingsPart): TAtlasVcsSettingsPart;
begin
  FParts.Add(APart);
  Result := APart;
end;

function TAtlasVcsSettingsSection.Alive: TFunc<Boolean>;
var
  mRef: IInterface;
  mAlive: TAtlasVcsSectionAlive;
begin
  mRef := FAliveRef;
  mAlive := FAlive;
  Result :=
    function: Boolean
    begin
      Result := (mRef <> nil) and mAlive.Open;
    end;
end;

end.
