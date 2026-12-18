/// <summary>Einstellungsabschnitte des Moduls Analyse im Optionsdialog: „Allgemein“ und die Code Lens mit
/// Code-Metriken.</summary>
/// <remarks>
/// Abschnitt „Allgemein“ des Moduls Analyse im Optionsdialog (#1456):
/// Modulschalter, Architekturübersicht (#1118) und Hotspots (#1354). Die Unterpunkte
/// „Architektur“ und „Hotspots“ entstehen über x-node. Auf der Seite „Editor“ (Unterpunkt Code Lens) steht die
/// Code Lens mit Code-Metriken (#66, #1756), darum eine zweite Klasse.</remarks>
unit Atlas.IDE.Analysis.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasAnalysisSettingsSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.analysis';
    cAreaId = 'Allgemein';
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

  TAtlasAnalysisEditorSection = class(TAtlasSettingsSection)
  public const
    cAreaId = 'Editor';
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.IDE.Analysis.Shell.Texts;

{ TAtlasAnalysisSettingsSection }

procedure TAtlasAnalysisSettingsSection.BuildRows;
begin
  ModuleSwitch('analysis.enabled');
  // Architekturübersicht (#1118); Reihenfolge wie die Werte von architecture.scope (projectGroup, project).
  Switch('architecture.enabled', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsArchitecture));
  Choice('architecture.scope', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsArchitectureScope),
    [TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeGroup),
    TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeProject)], ['projectGroup', 'project']);
  Switch('architecture.includeLibraryUnits',
    TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsArchitectureLibrary));
  Number('architecture.centralUnits', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsArchitectureCentral));
  // Hotspots (#1354).
  Switch('hotspots.enabled', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsHotspots));
  Number('hotspots.months', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsHotspotsMonths));
  Number('hotspots.coupling.minCommits', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsHotspotsMinCommits));
end;

function TAtlasAnalysisSettingsSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasAnalysisSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

{ TAtlasAnalysisEditorSection }

procedure TAtlasAnalysisEditorSection.BuildRows;
begin
  Switch('codeLens.metrics', TAtlasAnalysisStrings.Text(TAtlasAnalysisTextId.SettingsCodeLensMetrics));
end;

function TAtlasAnalysisEditorSection.OwnerId: string;
begin
  Result := TAtlasAnalysisSettingsSection.cOwnerId;
end;

function TAtlasAnalysisEditorSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
