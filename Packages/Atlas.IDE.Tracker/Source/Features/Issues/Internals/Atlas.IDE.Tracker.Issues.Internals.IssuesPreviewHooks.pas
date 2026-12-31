/// <summary>Hooks der Vorschau „Atlas-Issue“ über die Verbindung der Dienste.</summary>
/// <remarks>Aus Atlas.IDE.Tracker.Issues.Internals.IssuesServices gelöst (#2437).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesPreviewHooks;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.IssuePreview,
  Atlas.IDE.Tracker.Issues.Internals.IssuesLink;

type
  /// <summary>Baut die Hooks der Vorschau.</summary>
  TAtlasIssuesPreviewHooks = class
  public
    /// <summary>Zugriff, Beginnen, Feldleiste, Beenden, Prüfen, Kommentare, Tests und Beobachten der Vorschau über
    /// ALink.</summary>
    class function Build(const ALink: TAtlasIssuesLink): TAtlasIssuePreviewHooks; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Internals.IdeStars,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Tracker.Issues.Internals.FieldPrompts,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.IssuesVotes,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.IDE.Base.Foundation.Tests;

/// <summary>Zugriff, Rechte und Beginnen der Vorschau.</summary>
procedure PreviewAccessHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  AHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  AHooks.Credentials :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := (mLink.Keep <> nil) and mLink.Context.CanEnterCredentials and
        mLink.Context.Hooks.Credentials(AProvider, ATarget);
      // Mit dem neuen Token auch die Issue-Nennungen gleich neu holen, nicht erst nach ihrer Sperre.
      if Result and Assigned(mLink.Context.Hooks.Requeried) then
      begin
        mLink.Context.Hooks.Requeried();
      end;
    end;
  AHooks.Rights := ALink.Services.Rights.Link;
  AHooks.StartLock :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.StartLock(ATarget, AIssue);
    end;
  AHooks.ReviewLock :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.ReviewLock(ATarget, AIssue);
    end;
  AHooks.Start :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(ATarget, AIssue);
    end;
  AHooks.CanStart :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanStart(ATarget);
    end;
  AHooks.Settings :=
    procedure
    begin
      mLink.Settings;
    end;
end;

/// <summary>„Anhängen …“, die Tracker für Kennungen und die Adressen der Issue-Links im Text.</summary>
procedure PreviewAttachHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Attach :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      mLink.Attach(ATarget, AKey);
    end;
  AHooks.CanAttach :=
    function: Boolean
    begin
      Result := mLink.CanAttach;
    end;
  AHooks.LinkTargets :=
    function: TArray<TAtlasTrackerTarget>
    begin
      Result := mLink.LinkTargets;
    end;
  AHooks.IssueUrl :=
    function(const AKey: string): string
    begin
      Result := '';
      if mLink.Keep <> nil then
      begin
        Result := mLink.Context.Selection.IssueUrl(AKey);
      end;
    end;
end;

/// <summary>Merkt den Anmeldenamen, der ab jetzt bei ATarget erfragt wird; mit einem anderen Zugang gilt er nicht mehr.
/// </summary>
function KeepLoginOf(const ALink: TAtlasIssuesLink; const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsLogin;
var
  mLink: TAtlasIssuesLink;
  mTarget: TAtlasTrackerTarget;
  mAccess: Integer;
begin
  Result := nil;
  if (ALink.Keep = nil) or (ALink.Services.Notify = nil) then
  begin
    Exit;
  end;
  mLink := ALink;
  mTarget := ATarget;
  mAccess := ALink.Services.Notify.Access;
  Result :=
    procedure(const ALogin: string)
    begin
      if (mLink.Keep <> nil) and (mLink.Services.Notify <> nil) then
      begin
        mLink.Services.Notify.KeepLogin(mTarget, ALogin, mAccess);
      end;
    end;
end;

/// <summary>Eigener Anmeldename für „Ich“ in der Feldleiste (#2434): der, den die Meldungen zu meinen Issues schon
/// kennen. Fragt die Feldleiste ihn selbst ab, merken ihn die Meldungen.</summary>
procedure PreviewFieldHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Me :=
    function(const ATarget: TAtlasTrackerTarget): string
    begin
      Result := '';
      if (mLink.Keep <> nil) and (mLink.Services.Notify <> nil) then
      begin
        Result := mLink.Services.Notify.LoginOf(ATarget);
      end;
    end;
  AHooks.KeepMe :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsLogin
    begin
      Result := KeepLoginOf(mLink, ATarget);
    end;
end;

/// <summary>Reiter „Entwicklung“, Beenden und Kommentare der Vorschau.</summary>
procedure PreviewWorkHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  // Reiter „Entwicklung“ (#1269): Branches und Commits aus der Arbeitskopie des Projekts zum Issue.
  AHooks.Project :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := mLink.WorkProject(ATarget);
    end;
  AHooks.CanWrite :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanWrite(ATarget);
    end;
  AHooks.IsActive :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): Boolean
    begin
      Result := mLink.IsActive(ATarget, AKey);
    end;
  AHooks.EndIssue :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      mLink.EndIssue(ATarget, AKey);
    end;
  AHooks.Comment :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const AComment: TAtlasTrackerWrite;
      const ADone: TAtlasTrackerSendDone)
    begin
      mLink.Comment(ATarget, AKey, AComment, ADone);
    end;
  AHooks.Audience := ALink.AudienceHook();
  AHooks.CommentAssist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasCommentAssist
    begin
      Result := mLink.Assist(ATarget, AKey, TAtlasCommentDrafts.cFieldPreview);
    end;
  AHooks.CommentSent :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      if (mLink.Keep <> nil) and (mLink.Services.Comments <> nil) then
      begin
        mLink.Services.Comments.DeleteDraft(ATarget, AKey, TAtlasCommentDrafts.cFieldPreview);
      end;
    end;
  AHooks.Votes :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; ACount: Integer)
    begin
      if mLink.Keep <> nil then
      begin
        TAtlasIssuesVotes.Keep(mLink.Context, ATarget, AKey, ACount);
      end;
    end;
end;

/// <summary>„Prüfen …“ in der Vorschau (#2126): Issue im Prüfzustand, nicht das aktuelle.</summary>
procedure PreviewReviewHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.CanReview :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): Boolean
    begin
      Result := (mLink.Keep <> nil) and (mLink.Services.Tracking.Review <> nil) and
        (mLink.Context.Selection.ProjectOf(ATarget) <> '') and not mLink.IsActive(ATarget, AIssue.Key) and
        TAtlasTrackerReview.Offered(AIssue.State, TAtlasIdeTrackerSync.Options(ATarget).ReviewStates);
    end;
  AHooks.Review :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Review(ATarget, AIssue);
    end;
end;

/// <summary>Tests zu den Punkten der Checkliste (#2644).</summary>
procedure PreviewTestHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Tests.Catalog :=
    function: IAtlasTestCatalog
    begin
      Result := mLink.TestCatalog;
    end;
  AHooks.Tests.Links :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): TArray<TAtlasChecklistTestLink>
    begin
      Result := mLink.TestLinks(ATarget, AKey);
    end;
  AHooks.Tests.Save :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string; ALinks: TArray<TAtlasChecklistTestLink>)
    begin
      mLink.SaveTestLinks(ATarget, AKey, ALinks);
    end;
end;

/// <summary>„★ Beobachten“ in der Vorschau (#2435): derselbe Dienst wie in „Meine Issues“.</summary>
procedure PreviewStarHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Star.State :=
    function(AAsk: TAtlasTrackerStarAsk): TAtlasTrackerStarState
    begin
      Result := Default(TAtlasTrackerStarState);
      if (mLink.Keep <> nil) and (mLink.Services.Stars.Service <> nil) then
      begin
        Result := mLink.Services.Stars.Service.StateOf(AAsk);
      end;
    end;
  AHooks.Star.Toggle :=
    procedure(AAsk: TAtlasTrackerStarAsk; ADone: TAtlasTrackerSendDone)
    begin
      if (mLink.Keep <> nil) and (mLink.Services.Stars.Service <> nil) then
      begin
        mLink.Services.Stars.Service.Toggle(AAsk, ADone);
      end;
    end;
end;

{ TAtlasIssuesPreviewHooks }

class function TAtlasIssuesPreviewHooks.Build(const ALink: TAtlasIssuesLink): TAtlasIssuePreviewHooks;
begin
  Result := Default(TAtlasIssuePreviewHooks);
  PreviewAccessHooks(ALink, Result);
  PreviewAttachHooks(ALink, Result);
  PreviewFieldHooks(ALink, Result);
  PreviewWorkHooks(ALink, Result);
  PreviewReviewHooks(ALink, Result);
  // Klick auf ein Tag der Vorschau (#3803); die Shell prüft selbst, ob es die Kachel gerade gibt.
  Result.FilterTag := ALink.Context.Hooks.FilterTag;
  PreviewTestHooks(ALink, Result);
  PreviewStarHooks(ALink, Result);
end;

end.
