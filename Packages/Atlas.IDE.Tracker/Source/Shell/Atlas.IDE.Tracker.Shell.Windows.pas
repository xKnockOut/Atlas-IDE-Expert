/// <summary>Fenster und Dialoge des Trackers für die Steuerung: legt die Klassen aus Hosting an und reicht ihnen
/// Base.</summary>
/// <remarks>
/// Fenster und Dialoge des Trackers für die Steuerung (TAtlasTrackerWindows), Rolle Shell: legt die Klassen aus
/// Hosting an und reicht ihnen, was sie von Base brauchen (Maustasten Zurück/Vor, Bericht des Debuggers aus
/// Atlas.IDE.Tracker.Shell.IssueServices), dazu die Dienste aus Atlas.IDE.Tracker.Shell.Services.</remarks>
unit Atlas.IDE.Tracker.Shell.Windows;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasTrackerShellWindows = class
  public
    /// <summary>Fenster, Dialoge und Dienste der Umgebung des Moduls übergeben; Anfragen an den Server laufen über
    /// AScope.</summary>
    class procedure Install(const AScope: IAtlasModuleScope); static;
    /// <summary>Nach dem Abmelden: Fenster, Dialoge und Dienste loslassen.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Base.Core.MouseHistory,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Hosting.BoardWindow,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.FlowWindow,
  Atlas.IDE.Tracker.Issues.Hosting.Prompts,
  Atlas.IDE.Tracker.Issues.Hosting.Host,
  Atlas.IDE.Tracker.Issues.Hosting.Notice,
  Atlas.IDE.Tracker.Issues.Hosting.TimeDialog,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Hosting.LinkDialogs,
  Atlas.IDE.Tracker.Issues.Hosting.TagDialog,
  Atlas.IDE.Tracker.Issues.Hosting.AttachDialog,
  Atlas.IDE.Tracker.Issues.Hosting.DesignerImage,
  Atlas.IDE.Tracker.Issues.Hosting.FinishDialog,
  Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog,
  Atlas.IDE.Tracker.Issues.Hosting.VersionDialogs,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssuePlace,
  Atlas.IDE.Tracker.Issues.Hosting.IssueWindow,
  Atlas.IDE.Tracker.Shell.IssueServices,
  Atlas.IDE.Tracker.Shell.Services,
  Atlas.IDE.Tracker.Issues.Providers.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Shell.Environment;

/// <summary>Maustasten Zurück/Vor über dem Fenster „Atlas-Issue“ (#1889) über Base; die Anmeldung gehört AScope.
/// </summary>
function IssueMouse(const AScope: IAtlasModuleScope): TAtlasIssueMouseRegister;
begin
  Result :=
    function(AHandler: TAtlasMouseHistoryHandler): IAtlasRegistration
    begin
      Result := TAtlasMouseHistory.Provide(AScope, AHandler);
    end;
end;

/// <summary>Fenster, Dialoge und Dienste; Anfragen an den Server laufen über AScope.</summary>
function WindowsFor(const AScope: IAtlasModuleScope): TAtlasTrackerWindows;
var
  mCommentRules: IAtlasCommentRules;
begin
  mCommentRules := TAtlasCommentRulesProvider.Create;
  Result := Default(TAtlasTrackerWindows);
  Result.Board := TAtlasBoardWindowView.Create;
  Result.Flow := TAtlasFlowWindowView.Create;
  Result.Prompts := TAtlasTrackerPrompts.Create;
  Result.Host := TAtlasTrackerHost.Create(TAtlasIdeDebugger.Running);
  Result.Time := TAtlasTimeDialogs.Create;
  Result.Workflow := TAtlasWorkflowDialogs.Create(mCommentRules);
  Result.Links := TAtlasLinkDialogs.Create;
  Result.Tags := TAtlasTagDialogs.Create;
  Result.Attach := TAtlasAttachDialogs.Create(TAtlasTrackerIssueServices.DebugReports(),
    TAtlasIdeDesignerImage.Capture);
  Result.Review := TAtlasReviewDialogs.Create(mCommentRules);
  Result.Finish := TAtlasFinishDialogs.Create;
  Result.Bulk := TAtlasBulkDialogs.Create;
  Result.Versions := TAtlasTrackerVersionDialogs.Create;
  Result.NewIssue := TAtlasNewIssueDialogs.Create;
  Result.NewIssueEditor := TAtlasNewIssueEditor.Create;
  Result.Issue := TAtlasIssueWindowView.Create(IssueMouse(AScope));
  Result.Services := TAtlasTrackerShellServices.Services;
  Result.Services.ServerRequest := TAtlasTrackerIssueServices.Requester(AScope);
  Result.Services.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := TAtlasDirtyExport.ModifiedFiles;
    end;
  Result.Notice := TAtlasNoticeView.Create;
end;

{ TAtlasTrackerShellWindows }

class procedure TAtlasTrackerShellWindows.Install(const AScope: IAtlasModuleScope);
begin
  TAtlasTrackerShellEnvironment.UseWindows(WindowsFor(AScope));
end;

class procedure TAtlasTrackerShellWindows.Uninstall;
begin
  TAtlasTrackerShellEnvironment.UseWindows(Default(TAtlasTrackerWindows));
end;

end.
