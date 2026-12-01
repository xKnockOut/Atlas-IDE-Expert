unit Atlas.IDE.CodeInsight.Composition.EditorServices;

// Haken des CodeInsight-Managers für die Editor-Funktionen (#2935): Zu Serverprozess und Ordnerbeobachter aus
// Composition.HostAdapters kommen die Dienste, die der Manager ihnen über die Registry anbietet: Probleme an einer
// Stelle (IAtlasProblemsAt) und der Sprung zur Definition (IAtlasDefinitionJump). Die Editor-Features selbst findet
// der Manager über IAtlasEditorFeatureSource (Modul Atlas.IDE.Editor).

interface

uses
  Atlas.IDE.CodeInsight.Manager.State;

/// <summary>Alle Haken des Managers.</summary>
function ManagerAdapters: TAtlasCodeInsightAdapters;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.CodeInsight.Manager.Editors,
  Atlas.IDE.CodeInsight.Adapters.BaseServices,
  Atlas.IDE.CodeInsight.Composition.HostAdapters;

function ManagerAdapters: TAtlasCodeInsightAdapters;
begin
  Result := CodeInsightAdapters;
  Result.ProvideProblemsAt :=
    function(const AProblemsAt: TAtlasProblemsAtFunc): IAtlasRegistration
    begin
      Result := AtlasModuleRegistry.Provide(IAtlasProblemsAt,
        TAtlasProblemsAtAdapter.Create(AProblemsAt) as IAtlasProblemsAt);
    end;
  Result.ProvideDefinitionJump :=
    function(const AJump: TAtlasDefinitionJumpProc): IAtlasRegistration
    begin
      Result := AtlasModuleRegistry.Provide(IAtlasDefinitionJump,
        TAtlasDefinitionJumpAdapter.Create(AJump) as IAtlasDefinitionJump);
    end;
end;

end.
