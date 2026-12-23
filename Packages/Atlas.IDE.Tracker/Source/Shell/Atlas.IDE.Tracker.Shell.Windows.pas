/// <summary>Fenster und Dialoge des Trackers für die Steuerung: legt die Klassen aus Hosting an und reicht ihnen
/// Base.</summary>
/// <remarks>
/// Fenster und Dialoge des Trackers für die Steuerung (TAtlasTrackerWindows), Rolle Shell: legt die Klassen aus
/// Hosting an und reicht ihnen, was sie von Base brauchen (Maustasten Zurück/Vor, Bericht des Debuggers), dazu die
/// Dienste aus Atlas.IDE.Tracker.Shell.Services.</remarks>
unit Atlas.IDE.Tracker.Shell.Windows;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasTrackerShellWindows = class
  public
    /// <summary>Fenster, Dialoge und Dienste bei TAtlasTrackerViews anmelden; Anfragen an den Server laufen über
    /// AScope.</summary>
    class procedure Install(const AScope: IAtlasModuleScope); static;
    /// <summary>Nach dem Abmelden: Fenster, Dialoge und Dienste loslassen.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Base.Core.MouseHistory,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.BoardWindow,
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
  Atlas.IDE.Tracker.Shell.Services;

/// <summary>Maustasten Zurück/Vor über dem Fenster „Atlas-Issue“ (#1889) über Base.</summary>
function IssueMouse: TAtlasIssueMouseHooks;
begin
  Result.Register :=
    function(AHandler: TAtlasMouseHistoryHandler): Integer
    begin
      Result := TAtlasMouseHistory.Register(AHandler);
    end;
  Result.Unregister :=
    procedure(AId: Integer)
    begin
      TAtlasMouseHistory.Unregister(AId);
    end;
end;

/// <summary>Bericht des Debuggers (#1455) aus der Registry; nil, solange kein Modul eine Debug-Sitzung kennt.
/// </summary>
function DebugReports: TFunc<IAtlasDebugReportSource>;
begin
  Result :=
    function: IAtlasDebugReportSource
    var
      mItem: IInterface;
    begin
      Result := nil;
      if AtlasModuleRegistry = nil then
      begin
        Exit;
      end;
      for mItem in AtlasModuleRegistry.FindAll(IAtlasDebugReportSource) do
      begin
        if Supports(mItem, IAtlasDebugReportSource, Result) then
        begin
          Exit;
        end;
      end;
    end;
end;

/// <summary>Fenster, Dialoge und Dienste; Anfragen an den Server laufen über AScope.</summary>
function WindowsFor(const AScope: IAtlasModuleScope): TAtlasTrackerWindows;
var
  mCommentRules: IAtlasCommentRules;
begin
  mCommentRules := TAtlasCommentRules.Create;
  Result := Default(TAtlasTrackerWindows);
  Result.Board := TAtlasBoardWindowView.Create;
  Result.Flow := TAtlasFlowWindowView.Create;
  Result.Prompts := TAtlasTrackerPrompts.Create;
  Result.Host := TAtlasTrackerHost.Create(TAtlasIdeDebugger.Running);
  Result.Time := TAtlasTimeDialogs.Create;
  Result.Workflow := TAtlasWorkflowDialogs.Create(mCommentRules);
  Result.Links := TAtlasLinkDialogs.Create;
  Result.Tags := TAtlasTagDialogs.Create;
  Result.Attach := TAtlasAttachDialogs.Create(DebugReports(), TAtlasIdeDesignerImage.Capture);
  Result.Review := TAtlasReviewDialogs.Create(mCommentRules);
  Result.Finish := TAtlasFinishDialogs.Create;
  Result.Versions := TAtlasTrackerVersionDialogs.Create;
  Result.NewIssue := TAtlasNewIssueDialogs.Create;
  Result.NewIssueEditor := TAtlasNewIssueEditor.Create;
  Result.Issue := TAtlasIssueWindowView.Create(IssueMouse);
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
  TAtlasTrackerViews.Use(WindowsFor(AScope));
end;

class procedure TAtlasTrackerShellWindows.Uninstall;
begin
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

end.
