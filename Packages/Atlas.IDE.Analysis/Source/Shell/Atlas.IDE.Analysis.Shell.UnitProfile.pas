/// <summary>Abschnitte „Kopf“, „Metriken“ und „Abhängigkeiten“ des Reiters „Atlas“ zusammensetzen und
/// anmelden.</summary>
/// <remarks>
/// Abschnitte „Kopf“, „Metriken“ und „Abhängigkeiten“ des Reiters „Atlas“ unter dem Editor (#2654) zusammensetzen und
/// über den Scope des Moduls anmelden: Anfragen gehen über TAtlasIdeHost.RunServerCommandAsync mit diesem Scope
/// (Antwort im Hauptthread, nach dem Abmelden keine mehr, Regel 3); die Abschnitte löst der Scope beim Abmelden.
/// </remarks>
unit Atlas.IDE.Analysis.Shell.UnitProfile;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Abschnitte des Moduls für den Reiter „Atlas“ über AScope anmelden.</summary>
procedure ProvideUnitProfileSections(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Analysis.MetricsLens.Adapters.Profile,
  Atlas.IDE.Analysis.UnitRelations.Contract,
  Atlas.IDE.Analysis.UnitRelations.Providers.Rules,
  Atlas.IDE.Analysis.UnitRelations.Adapters.Profile;

function ProfileUri(AFileName: string): string;
begin
  Result := TLspSession.PathToUri(AFileName);
end;

/// <summary>Anfragen der Kopf- und Metrik-Abschnitte: nebenläufig, startet keinen Server.</summary>
function MetricsRun(const AScope: IAtlasModuleScope): TAtlasMetricsProfileRun;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.UnitProfile, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

/// <summary>Anfragen des Abschnitts „Abhängigkeiten“: nebenläufig, startet keinen Server.</summary>
function RelationsRun(const AScope: IAtlasModuleScope): TAtlasRelationsProfileRun;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.UnitProfile, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

procedure ProvideUnitProfileSections(const AScope: IAtlasModuleScope);
var
  mSection: IAtlasUnitProfileSection;
  mRules: IAtlasUnitRelationsRules;
begin
  for mSection in TAtlasMetricsProfileSections.All(MetricsRun(AScope), ProfileUri) do
  begin
    AScope.Provide(IAtlasUnitProfileSection, mSection);
  end;
  mRules := TAtlasUnitRelationsRules.Create;
  mSection := TAtlasRelationsProfileSection.Create(RelationsRun(AScope), ProfileUri, mRules);
  AScope.Provide(IAtlasUnitProfileSection, mSection);
end;

end.
