/// <summary>Abschnitt „Allgemein“ des Moduls Analyse: Modulschalter und Architekturübersicht.</summary>
/// <remarks>Seit #1456, Architekturübersicht aus #1118. Der Unterpunkt „Architektur“ entsteht über x-node.
/// Darunter steht der Abschnitt aus Atlas.IDE.Analysis.Hotspots.Hosting.SettingsSection.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt „Allgemein“ des Moduls Analyse: Modulschalter und Architekturübersicht.</summary>
  TAtlasArchitectureSettingsSection = class(TAtlasOptionsSection)
  public const
    /// <summary>Seite im Optionsdialog.</summary>
    cAreaId = 'Allgemein'; // german-ok Seite (x-page)
  protected
    /// <inheritdoc/>
    procedure BuildRows; override;
  public
    /// <inheritdoc/>
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Texts;

{ TAtlasArchitectureSettingsSection }

procedure TAtlasArchitectureSettingsSection.BuildRows;
begin
  ModuleSwitch('analysis.enabled');
  Switch('architecture.enabled', TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.SettingsArchitecture));
  // Reihenfolge wie die Werte von architecture.scope.
  Choice('architecture.scope', TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.SettingsArchitectureScope),
    [TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeGroup),
    TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureScopeProject)], ['projectGroup', 'project']);
  Switch('architecture.includeLibraryUnits',
    TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.SettingsArchitectureLibrary));
  Number('architecture.centralUnits',
    TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.SettingsArchitectureCentral));
end;

function TAtlasArchitectureSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

end.
