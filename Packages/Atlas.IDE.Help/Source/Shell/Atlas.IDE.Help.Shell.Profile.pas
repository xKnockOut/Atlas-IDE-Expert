/// <summary>Setzt den Abschnitt „Doku“ des Reiters „Atlas“ unter dem Editor zusammen und meldet ihn an.</summary>
/// <remarks>
/// Abschnitt „Doku“ des Reiters „Atlas“ unter dem Editor (#2654) zusammensetzen und über den Scope des Moduls
/// anmelden: Anfragen über TAtlasIdeHost.RunRequestAsync mit diesem Scope (Antwort im Hauptthread, nach dem Abmelden
/// keine mehr, Regel 3); den Abschnitt löst der Scope beim Abmelden.</remarks>
unit Atlas.IDE.Help.Shell.Profile;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Abschnitt „Doku“ über AScope anmelden.</summary>
procedure ProvideUnitProfileSection(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Help.UnitDocs.Adapters.Profile;

const
  cTimeoutMs = 8000;

function NotCancelled: Boolean;
begin
  Result := False;
end;

function RunOf(const AScope: IAtlasModuleScope): TAtlasHelpDocsRun;
begin
  Result :=
    function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.UnitProfile,
        TAtlasServerRequest.Create(AMethod, AParamsJson, cTimeoutMs, NotCancelled), ADone);
    end;
end;

procedure ProvideUnitProfileSection(const AScope: IAtlasModuleScope);
var
  mSection: IAtlasUnitProfileSection;
begin
  mSection := TAtlasHelpDocsProfileSection.Create(RunOf(AScope));
  AScope.Provide(IAtlasUnitProfileSection, mSection);
end;

end.
