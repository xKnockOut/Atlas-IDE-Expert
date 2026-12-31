/// <summary>Haken der Issue-Kennungen im Code und der Zeilenhistorie über „Meine Issues“, Änderungsmarken und
/// Ergebnisfenster.</summary>
/// <remarks>
/// Haken der Issue-Kennungen im Code (#1265) und der Zeilenhistorie (#1275), Rolle Shell: alles über „Meine Issues“
/// (Tracker wie dort, Zwischenspeicher der Vorschau), Änderungsmarken und Ergebnisfenster von Base, offene Issues für
/// die Marken (#2139) aus Atlas.IDE.Tracker.Shell.Mentions. Ohne
/// „Meine Issues“ wirkungslos.</remarks>
unit Atlas.IDE.Tracker.Shell.CodeLinkHooks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

type
  TAtlasTrackerCodeLinkHooks = class
  public
    /// <summary>Haken für TAtlasIdeCodeLinks und TAtlasIdeBlameLinks; ASession liefert „Meine Issues“, solange es
    /// läuft (sonst nil).</summary>
    class function Hooks(const ASession: TFunc<TAtlasIdeIssues>): TAtlasCodeLinksHooks; static;
  end;

implementation

uses
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.ToolsApi.Results.Window,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.CodeLinkPlan,
  Atlas.IDE.Tracker.Issues.BlameLinks,
  Atlas.IDE.Tracker.Issues.IssueLookups,
  Atlas.IDE.Tracker.Issues.IssuePreview,
  Atlas.IDE.Tracker.Shell.IssueLists,
  Atlas.IDE.Tracker.Shell.Mentions,
  Atlas.IDE.Tracker.Shell.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Settings,
  Atlas.IDE.Tracker.Issues.Providers.Settings;

/// <summary>Ergebnisfenster für „Issues zu dieser Methode“ (#1275).</summary>
procedure AddResults(var AHooks: TAtlasCodeLinksHooks);
begin
  AHooks.ShowIssues :=
    procedure(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>)
    begin
      TAtlasIdeResultsWindow.ShowIssues(ATitle, AList, AIssues);
    end;
  AHooks.SetIssueText :=
    procedure(AList, AId: Integer; const AText: string)
    begin
      TAtlasIdeResultsWindow.SetIssueText(AList, AId, AText);
    end;
  AHooks.IssueActions :=
    procedure(const AOpen, ACommit: TAtlasCodeLinksListAction)
    begin
      TAtlasTrackerIssueLists.Use(TAtlasIssueListOwner.Blame, AOpen, ACommit);
    end;
end;

/// <summary>Tracker, Vorschau und Kurzabfrage aus „Meine Issues“.</summary>
procedure AddLookups(var AHooks: TAtlasCodeLinksHooks; const ASession: TFunc<TAtlasIdeIssues>);
begin
  AHooks.Target :=
    function(out ATarget: TAtlasTrackerTarget): Boolean
    var
      mIssues: TAtlasIdeIssues;
    begin
      ATarget := TAtlasTrackerTarget.Create('', '', '', '');
      mIssues := ASession();
      Result := (mIssues <> nil) and mIssues.Commands.CodeTarget(ATarget);
    end;
  AHooks.Lookups :=
    function: IAtlasIssueLookups
    var
      mIssues: TAtlasIdeIssues;
    begin
      Result := nil;
      mIssues := ASession();
      if (mIssues <> nil) and (mIssues.Services.Preview <> nil) then
      begin
        Result := TAtlasIssueLookupsAccess.Create(mIssues.Services.Preview.Parts.Lookups);
      end;
    end;
  AHooks.PreviewActive :=
    function: Boolean
    begin
      Result := TAtlasIdeIssuePreview.Active;
    end;
end;

/// <summary>Pull Requests zu einem Commit (#2588), solange issues.blame.pullRequests an ist.</summary>
procedure AddCommitPulls(var AHooks: TAtlasCodeLinksHooks; const ASession: TFunc<TAtlasIdeIssues>);
begin
  AHooks.CommitPulls :=
    function: IAtlasCommitPulls
    var
      mIssues: TAtlasIdeIssues;
    begin
      Result := nil;
      mIssues := ASession();
      if TAtlasTrackerShellSettings.Current.IssuesBlamePullRequests and (mIssues <> nil) and
        (mIssues.Services.Preview <> nil) then
      begin
        Result := mIssues.Services.Preview.Parts.CommitPulls;
      end;
    end;
end;

/// <summary>Vorschau, Browser und „Beginnen“ wie in „Meine Issues“.</summary>
procedure AddActions(var AHooks: TAtlasCodeLinksHooks; const ASession: TFunc<TAtlasIdeIssues>);
begin
  AHooks.Show :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      if ASession() <> nil then
      begin
        ASession().Commands.ShowIssue(ATarget, AKey);
      end;
    end;
  AHooks.Browse :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      if ASession() <> nil then
      begin
        ASession().Commands.BrowseIssue(ATarget, AKey);
      end;
    end;
  AHooks.Start :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      if ASession() <> nil then
      begin
        ASession().Commands.StartIssue(ATarget, AKey);
      end;
    end;
  AHooks.CanStart :=
    function: Boolean
    begin
      Result := (ASession() <> nil) and ASession().Context.CanStart;
    end;
end;

{ TAtlasTrackerCodeLinkHooks }

class function TAtlasTrackerCodeLinkHooks.Hooks(const ASession: TFunc<TAtlasIdeIssues>): TAtlasCodeLinksHooks;
begin
  Result := Default(TAtlasCodeLinksHooks);
  Result.CommitPattern :=
    function: string
    begin
      Result := (TAtlasIssuesSettingsAccess.Create as IAtlasIssuesSettings).CommitPattern;
    end;
  Result.Rules := TAtlasCodeLinkRules.Create;
  Result.BlameRules := TAtlasBlameRules.Create;
  Result.LineChanges :=
    function: IAtlasLineChanges
    begin
      Result := TAtlasLineChangeMarks.Current;
    end;
  Result.Mentions :=
    function: IAtlasIssueMentions
    begin
      Result := TAtlasTrackerShellMentions.Current;
    end;
  AddLookups(Result, ASession);
  AddCommitPulls(Result, ASession);
  AddActions(Result, ASession);
  AddResults(Result);
end;

end.
