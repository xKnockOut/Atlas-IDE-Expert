/// <summary>Legt den Unterpunkt „Versionsverwaltung“ einer Optionsseite an, solange es eine Versionsverwaltung
/// gibt.</summary>
/// <remarks>
/// Den Abschnitt selbst (#1903) hält Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches. Ob ein Modul den Vertrag der
/// Versionsverwaltung bereitstellt, fragt die Composition; den Namen des Moduls kennt der Tracker nicht.</remarks>
unit Atlas.IDE.Tracker.Shell.SettingsBranches;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections;

type
  /// <summary>Unterpunkt „Versionsverwaltung“: je Optionsseite ein neuer Abschnitt.</summary>
  TAtlasIdeTrackerBranchSettings = class
  public
    /// <summary>Neuer Abschnitt für das Modul AModuleId; nil, wenn AVcsProvided fehlt oder False liefert.</summary>
    class function NewSection(const AModuleId: string; const AVcsProvided: TFunc<Boolean>): IAtlasSettingsSection;
      static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches;

{ TAtlasIdeTrackerBranchSettings }

class function TAtlasIdeTrackerBranchSettings.NewSection(const AModuleId: string;
  const AVcsProvided: TFunc<Boolean>): IAtlasSettingsSection;
begin
  Result := nil;
  if Assigned(AVcsProvided) and AVcsProvided() then
  begin
    Result := TAtlasSettingsSectionAdapter.Create(AModuleId, TAtlasTrackerBranchSection.Create);
  end;
end;

end.
