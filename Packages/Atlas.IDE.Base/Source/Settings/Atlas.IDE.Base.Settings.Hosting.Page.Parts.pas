unit Atlas.IDE.Base.Settings.Hosting.Page.Parts;

// Teile der Optionsseite „Atlas“ (#227) je Bereich: legt sie in der Reihenfolge der Reiter an und baut ihre
// Elemente. Die Seite selbst kennt nur den Ablauf (Bindung, Abschnitte der Module, Baum). Base baut nur seine
// eigenen Einstellungen; die der Module (Debugger, Tests, Suche …) bringen die Module als Abschnitte mit (#1456).

interface

uses
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  TAtlasSettingsPageParts = class
  private
    class procedure CreateParts(APage: TAtlasSettingsPageHost); static;
  public
    /// <summary>Legt die Teile der Bereiche auf APage an und baut ihre Reiter in der Reihenfolge der Seite.</summary>
    class procedure Build(APage: TAtlasSettingsPageHost); static;
  end;

implementation

uses
  Atlas.IDE.Base.Settings.Hosting.Page.Build,
  Atlas.IDE.Base.Settings.Hosting.Page.Colors,
  Atlas.IDE.Base.Settings.Hosting.Page.Commands,
  Atlas.IDE.Base.Settings.Hosting.Page.Completion,
  Atlas.IDE.Base.Settings.Hosting.Page.EditorCode,
  Atlas.IDE.Base.Settings.Hosting.Page.EditorView,
  Atlas.IDE.Base.Settings.Hosting.Page.General,
  Atlas.IDE.Base.Settings.Hosting.Page.Index,
  Atlas.IDE.Base.Settings.Hosting.Page.Robustness,
  Atlas.IDE.Base.Settings.Hosting.Page.Rules,
  Atlas.IDE.Base.Settings.Hosting.Page.Startup,
  Atlas.IDE.Base.Settings.Hosting.Page.TeamFile,
  Atlas.IDE.Base.Settings.Hosting.Page.Transfer,
  Atlas.IDE.Base.Settings.Hosting.Page.Sections;

{ TAtlasSettingsPageParts }

class procedure TAtlasSettingsPageParts.CreateParts(APage: TAtlasSettingsPageHost);
begin
  APage.AddPart(TAtlasSettingsGeneralPart.Create(APage));
  APage.AddPart(TAtlasSettingsNotificationsPart.Create(APage));
  APage.AddPart(TAtlasSettingsTransferPart.Create(APage));
  APage.AddPart(TAtlasSettingsCompletionPart.Create(APage));
  APage.AddPart(TAtlasSettingsFavoritesPart.Create(APage));
  APage.AddPart(TAtlasSettingsTeamFilePart.Create(APage));
  APage.AddPart(TAtlasSettingsEditorViewPart.Create(APage));
  APage.AddPart(TAtlasSettingsEditorCodePart.Create(APage));
  APage.AddPart(TAtlasSettingsColorsPart.Create(APage));
  APage.AddPart(TAtlasSettingsIndexPart.Create(APage));
  APage.AddPart(TAtlasSettingsBuildPart.Create(APage));
  APage.AddPart(TAtlasSettingsRulesPart.Create(APage));
  APage.AddPart(TAtlasSettingsCommandsPart.Create(APage));
  APage.AddPart(TAtlasSettingsRobustnessPart.Create(APage));
  APage.AddPart(TAtlasSettingsStartupPart.Create(APage));
  // Seite Versionsverwaltung: Abschnitt des Moduls Versionsverwaltung (#1905).
  // Zuletzt: Die Abschnitte der Module laden und speichern nach den Einstellungen von Base.
  APage.AddPart(TAtlasSettingsSectionsPart.Create(APage));
end;

class procedure TAtlasSettingsPageParts.Build(APage: TAtlasSettingsPageHost);
begin
  CreateParts(APage);
  APage.Part<TAtlasSettingsGeneralPart>.Build;
  APage.Part<TAtlasSettingsGeneralPart>.Build2;
  APage.Part<TAtlasSettingsNotificationsPart>.Build;
  APage.Part<TAtlasSettingsTransferPart>.Build;
  APage.Part<TAtlasSettingsCompletionPart>.Build;
  APage.Part<TAtlasSettingsCompletionPart>.Build2;
  APage.Part<TAtlasSettingsFavoritesPart>.Build;
  APage.Part<TAtlasSettingsTeamFilePart>.Build;
  APage.Part<TAtlasSettingsEditorViewPart>.Build;
  APage.Part<TAtlasSettingsEditorViewPart>.Build2;
  APage.Part<TAtlasSettingsEditorViewPart>.Build3;
  APage.Part<TAtlasSettingsEditorCodePart>.Build;
  APage.Part<TAtlasSettingsEditorCodePart>.Build2;
  APage.Part<TAtlasSettingsEditorCodePart>.Build3;
  APage.Part<TAtlasSettingsColorsPart>.Build;
  APage.Part<TAtlasSettingsIndexPart>.Build;
  APage.Part<TAtlasSettingsBuildPart>.Build;
  APage.Part<TAtlasSettingsRulesPart>.Build;
  APage.Part<TAtlasSettingsCommandsPart>.Build;
  APage.Part<TAtlasSettingsCommandsPart>.Build2;
  APage.Part<TAtlasSettingsRobustnessPart>.Build;
  APage.Part<TAtlasSettingsStartupPart>.Build;
  APage.Part<TAtlasSettingsTeamFilePart>.Build2;
end;

end.
