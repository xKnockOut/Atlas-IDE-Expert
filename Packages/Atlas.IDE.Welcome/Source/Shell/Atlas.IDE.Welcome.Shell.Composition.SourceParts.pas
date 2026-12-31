/// <summary>Texte, Dialoge und Tasten des Features Page für die Quellen der Bereiche.</summary>
/// <remarks>
/// Die Quellen sind Host-Adapters und binden Page.Hosting und Base.*.Hosting nicht ein. Was sie von dort brauchen,
/// bekommen sie als Methodenreferenzen; diese Unit baut sie für Atlas.IDE.Welcome.Shell.Composition.Sources.</remarks>
unit Atlas.IDE.Welcome.Shell.Composition.SourceParts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Adapters.Continue.IssueLink,
  Atlas.IDE.Welcome.Adapters.QuickActions,
  Atlas.IDE.Welcome.Adapters.Setup,
  Atlas.IDE.Welcome.Adapters.Unsaved,
  Atlas.IDE.Welcome.Adapters.WhatsNew,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  /// <summary>Teile für die Konstruktoren der Quellen.</summary>
  TAtlasWelcomeSourceParts = class
  public
    /// <summary>Reiter „Issues“ von „Weiterarbeiten“ (#2052) mit dem Zugang APage.</summary>
    class function Issues(const APage: TAtlasPageAccess): TAtlasIdeContinueIssuesCreate; static;
    /// <summary>Tasten, Zählung und Texte der Schnellaktionen (#764).</summary>
    class function QuickActions: TAtlasQuickActionParts; static;
    /// <summary>Baseline, „Neu mit Atlas“, Texte und Vorschau der Einrichtung (#759).</summary>
    class function Setup: TAtlasIdeSetupHooks; static;
    /// <summary>Titel der Karte „Neu in Atlas“ (#756).</summary>
    class function NewsTitle: TAtlasWhatsNewTitle; static;
    /// <summary>Rückfrage vor dem Push aus „Nicht gesichert“ (#762).</summary>
    class function PushConfirm: TAtlasUnsavedPushConfirm; static;
    /// <summary>Titel des Bereichs „Projektverlauf“ (#758).</summary>
    class function TrendsTitle: TFunc<string>; static;
    /// <summary>Titel des Bereichs „Hilfe und Rückmeldung“ (#766).</summary>
    class function HelpTitle: TFunc<string>; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Welcome.Adapters.Continue.Issues,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Unsaved,
  Atlas.IDE.Welcome.Page.Hosting.ContinueIssues,
  Atlas.IDE.Welcome.Page.Hosting.Help,
  Atlas.IDE.Welcome.Page.Hosting.Push,
  Atlas.IDE.Welcome.Page.Hosting.QuickActionKeys,
  Atlas.IDE.Welcome.Page.Hosting.Setup,
  Atlas.IDE.Welcome.Page.Hosting.SetupPreview,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Trends,
  Atlas.IDE.Welcome.Page.Hosting.WhatsNew,
  Atlas.IDE.Welcome.Shell.Neighbors,
  Atlas.Plugin.Projects.Setup;

{ TAtlasWelcomeSourceParts }

class function TAtlasWelcomeSourceParts.Issues(const APage: TAtlasPageAccess): TAtlasIdeContinueIssuesCreate;
var
  mPage: TAtlasPageAccess;
begin
  mPage := APage;
  Result :=
    function(const AMessage: TProc<string>; AChanges: TDictionary<string, TAtlasWorkTab>;
      const AChanged: TProc): TAtlasIdeContinueIssueLink
    begin
      Result := TAtlasIdeContinueIssues.Create(mPage, AMessage, AChanges, AChanged,
        function(ACount: Integer): string
        begin
          Result := TAtlasContinueIssueTexts.TabsText(ACount);
        end);
    end;
end;

class function TAtlasWelcomeSourceParts.QuickActions: TAtlasQuickActionParts;
begin
  Result := Default(TAtlasQuickActionParts);
  Result.NewKeys :=
    function(const AAccept: TAtlasQuickKeyAccept): TObject
    begin
      Result := TAtlasQuickActionKeys.Create(AAccept);
    end;
  Result.CountUse :=
    procedure(AId: string)
    begin
      TAtlasBaseServices.EditorMenuState.CommandInvoked(AId);
    end;
  Result.LocalChangesText :=
    function: string
    begin
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeQuickPullLocalChanges);
    end;
  Result.NoWorkingCopyText :=
    function: string
    begin
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeQuickPullNoWorkingCopy);
    end;
end;

class function TAtlasWelcomeSourceParts.Setup: TAtlasIdeSetupHooks;
begin
  Result := Default(TAtlasIdeSetupHooks);
  Result.StartBaseline := TAtlasWelcomeNeighbors.SetupBaseline();
  Result.NewFile := TAtlasWelcomeNeighbors.SetupNewFile();
  Result.TitleText :=
    function(const ACard: TAtlasSetupCard): string
    begin
      Result := TAtlasSetupTexts.TitleText(ACard);
    end;
  Result.TemplateCaption :=
    function(ATemplate: TAtlasSetupTemplate): string
    begin
      Result := TAtlasSetupTexts.TemplateCaption(ATemplate);
    end;
  Result.Confirm :=
    function(const AConfigName, AProjectName, ATemplate, AText: string): Boolean
    begin
      Result := TAtlasSetupPreviewDialog.Confirm(AConfigName, AProjectName, ATemplate, AText, nil);
    end;
end;

class function TAtlasWelcomeSourceParts.NewsTitle: TAtlasWhatsNewTitle;
begin
  Result :=
    function(AView: TAtlasWhatsNewView; const AVersions: TAtlasWhatsNewVersions): string
    begin
      Result := TAtlasWelcomeWhatsNewFrame.TitleFor(AView, AVersions);
    end;
end;

class function TAtlasWelcomeSourceParts.PushConfirm: TAtlasUnsavedPushConfirm;
begin
  Result :=
    function(const AName: string; const APlans: TArray<TAtlasUnsavedPush>): Boolean
    begin
      Result := TAtlasPushDialog.Confirm(AName, APlans, nil);
    end;
end;

class function TAtlasWelcomeSourceParts.TrendsTitle: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := TAtlasWelcomeTrendsFrame.TitleText;
    end;
end;

class function TAtlasWelcomeSourceParts.HelpTitle: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := TAtlasWelcomeHelpFrame.TitleText;
    end;
end;

end.
