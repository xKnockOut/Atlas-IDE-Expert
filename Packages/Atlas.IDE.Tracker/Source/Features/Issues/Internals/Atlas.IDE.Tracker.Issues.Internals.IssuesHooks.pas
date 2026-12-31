/// <summary>Hooks von Board, Meldungen, Palette, Zeit und Anhängen über die Verbindung der Dienste.</summary>
/// <remarks>Aus Atlas.IDE.Tracker.Issues.Internals.IssuesServices gelöst (#2437); die der Vorschau baut
/// Atlas.IDE.Tracker.Issues.Internals.IssuesPreviewHooks.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesHooks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.IdeAttach,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotify,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.Internals.IdeFlowMap,
  Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.Internals.IdeReopened,
  Atlas.IDE.Tracker.Issues.Internals.IdeFinish,
  Atlas.IDE.Tracker.Issues.Internals.IssueState,
  Atlas.IDE.Tracker.Issues.Internals.IssuesLink;

type
  /// <summary>Baut die Hooks der Dienste.</summary>
  TAtlasIssuesHooks = class
  public
    /// <summary>Hilfe der Kommentarfelder (#1278).</summary>
    class function Comments(const ALink: TAtlasIssuesLink): TAtlasCommentAssistHooks; static;
    /// <summary>Anbieter, Transport, Feld, Meldungen, „Beenden …“ und Kommentar-Editor für Nachführen, Zeit und
    /// Statusfeld (#2124).</summary>
    class function Tracking(const ALink: TAtlasIssuesLink): TAtlasIdeIssueStateHooks; static;
    /// <summary>Fenster „Atlas-Board“ (#1272).</summary>
    class function Board(const ALink: TAtlasIssuesLink): TAtlasBoardHooks; static;
    /// <summary>Fenster „Atlas-Ablauf“ (#2125).</summary>
    class function FlowMap(const ALink: TAtlasIssuesLink): TAtlasFlowMapHooks; static;
    /// <summary>Zeigt das Board für die Kacheln (Atlas.IDE.Tracker.Issues.Internals.IssuesTiles).</summary>
    class function OpenBoard(const ALink: TAtlasIssuesLink): TProc; static;
    /// <summary>Lädt Board und Kacheln neu, nachdem Atlas Versionen geändert hat.</summary>
    class function Reload(const ALink: TAtlasIssuesLink): TProc; static;
    /// <summary>Issues in der Befehlspalette (#1270), mit den Übergängen des aktuellen (#2124).</summary>
    class function Search(const ALink: TAtlasIssuesLink): TAtlasIssueSearchHooks; static;
    /// <summary>Meldungen zu meinen Issues (#1271).</summary>
    class function Notify(const ALink: TAtlasIssuesLink): TAtlasIssueNotifyHooks; static;
    /// <summary>Wieder geöffnete Issues (#2127).</summary>
    class function Reopened(const ALink: TAtlasIssuesLink): TAtlasIssueReopenedHooks; static;
    /// <summary>„An Issue anhängen“ (#1276).</summary>
    class function Attach(const ALink: TAtlasIssuesLink): TAtlasIssueAttachHooks; static;
    /// <summary>Beschreibung für die Prüfung beim Beenden (#2053).</summary>
    class function Describe(const ALink: TAtlasIssuesLink): TAtlasFinishDescribe; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.IssuePreview,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.Plugin.Commands.Palette;

/// <summary>„Beginnen“, Rechte (#2437), aktuelles Issue und Zuweisen auf dem Board.</summary>
procedure BoardWorkHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasBoardHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Start :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(mLink.ActiveTarget, AIssue);
    end;
  AHooks.Review :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      mLink.Review(mLink.ActiveTarget, AIssue);
    end;
  AHooks.CanStart :=
    function: Boolean
    begin
      Result := mLink.CanStart(mLink.ActiveTarget);
    end;
  AHooks.Rights := ALink.Services.Rights.Link;
  AHooks.StartLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.StartLock(mLink.ActiveTarget, AIssue);
    end;
  AHooks.ReviewLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.ReviewLock(mLink.ActiveTarget, AIssue);
    end;
  AHooks.ActiveKey :=
    function: string
    begin
      Result := mLink.ActiveKey;
    end;
  AHooks.Assign :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone)
    begin
      mLink.AssignMe(ATarget, AKey, ADone);
    end;
  AHooks.Message :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
end;

/// <summary>AHooks mit den Übergängen des aktuellen Issues (#2124) für die Palette.</summary>
function StateSearchHooks(const ALink: TAtlasIssuesLink; const AHooks: TAtlasIssueSearchHooks):
  TAtlasIssueSearchHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := AHooks;
  Result.States :=
    function(const APattern: string): TArray<TAtlasCommand>
    begin
      Result := nil;
      if (mLink.Keep <> nil) and (mLink.Services.Tracking.IssueState <> nil) then
      begin
        Result := mLink.Services.Tracking.IssueState.PaletteRows(APattern);
      end;
    end;
  Result.StateRun :=
    function(AId: string): Boolean
    begin
      Result := (mLink.Keep <> nil) and (mLink.Services.Tracking.IssueState <> nil) and
        mLink.Services.Tracking.IssueState.PaletteRun(AId);
    end;
end;

/// <summary>Wieder geöffnet (#2127): Erkennung an der Benachrichtigung über Services.Reopened.</summary>
function NotifyReopenedHook(const ALink: TAtlasIssuesLink): TAtlasIssueNotifyReopenedHook;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    function(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
      out AReopen: TAtlasTrackerReopen): Boolean
    begin
      AReopen := Default(TAtlasTrackerReopen);
      Result := (mLink.Keep <> nil) and (mLink.Services.Reopened <> nil) and
        mLink.Services.Reopened.FromNotice(ATarget, ANotice, AReopen);
    end;
end;

/// <summary>Offene Akzeptanzkriterien (#3640) von AKey; „Anzeigen“ blättert in der Vorschau dorthin, ohne Vorschau
/// steht nur der Text da.</summary>
function AcceptanceNotice(const ALink: TAtlasIssuesLink; const ATarget: TAtlasTrackerTarget;
  const AKey: string): TAtlasTrackerEndNotice;
var
  mLink: TAtlasIssuesLink;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
begin
  Result := Default(TAtlasTrackerEndNotice);
  if (ALink.Keep = nil) or (ALink.Services.Preview = nil) then
  begin
    Exit;
  end;
  mLink := ALink;
  mTarget := ATarget;
  mKey := AKey;
  Result.Text := ALink.Services.Preview.Parts.Checklists.OpenAcceptance(ATarget, AKey);
  if TAtlasIdeIssuePreview.Active then
  begin
    Result.Show :=
      procedure
      begin
        if (mLink.Keep <> nil) and (mLink.Services.Preview <> nil) then
        begin
          mLink.Services.Preview.ShowAcceptance(mTarget, mKey);
        end;
      end;
  end;
end;

{ TAtlasIssuesHooks }

class function TAtlasIssuesHooks.Comments(const ALink: TAtlasIssuesLink): TAtlasCommentAssistHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasCommentAssistHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Recent :=
    function(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>
    begin
      Result := mLink.Recent(ATarget);
    end;
  Result.Folder :=
    function: string
    begin
      // Haupt-Arbeitskopie (#1926), sonst der Ordner des Projekts.
      Result := TAtlasIdeTrackerWorkingCopies.FolderOf(mLink.Project);
    end;
  Result.Adapt :=
    function(AAssist: TAtlasIdeCommentAssist): IAtlasCommentAssist
    begin
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := AAssist;
      end;
    end;
end;

class function TAtlasIssuesHooks.Tracking(const ALink: TAtlasIssuesLink): TAtlasIdeIssueStateHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIdeIssueStateHooks);
  Result.Audience := ALink.AudienceHook();
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Rights := ALink.Services.Rights.Link;
  Result.Field := ALink.Context.Hooks.TimeStatus;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
  Result.EndIssue :=
    procedure
    begin
      mLink.EndCurrent;
    end;
  Result.Assist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist
    begin
      Result := mLink.Assist(ATarget, AKey, AField);
    end;
  Result.EndHints.Notes :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<string>
    begin
      Result := nil;
      if (mLink.Keep <> nil) and (mLink.Services.Preview <> nil) then
      begin
        Result := mLink.Services.Preview.Parts.Tests.EndNotes(ATarget, AKey);
      end;
    end;
  Result.EndHints.Acceptance :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): TAtlasTrackerEndNotice
    begin
      Result := AcceptanceNotice(mLink, ATarget, AKey);
    end;
end;

class function TAtlasIssuesHooks.Board(const ALink: TAtlasIssuesLink): TAtlasBoardHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasBoardHooks);
  Result.Audience := ALink.AudienceHook();
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := mLink.ActiveTarget;
    end;
  Result.Preview :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      if mLink.PreviewActive then
      begin
        mLink.Show(ATarget, AKey);
      end;
    end;
  Result.Versions := ALink.Services.Tiles.BoardSource();
  BoardWorkHooks(ALink, Result);
end;

class function TAtlasIssuesHooks.FlowMap(const ALink: TAtlasIssuesLink): TAtlasFlowMapHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasFlowMapHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := mLink.ActiveTarget;
    end;
  Result.StateField :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := TAtlasIdeTrackerSync.Options(ATarget).StateField;
    end;
  Result.Preview :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      if mLink.PreviewActive then
      begin
        mLink.Show(ATarget, AKey);
      end;
    end;
end;

class function TAtlasIssuesHooks.OpenBoard(const ALink: TAtlasIssuesLink): TProc;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    procedure
    begin
      mLink.OpenBoard;
    end;
end;

class function TAtlasIssuesHooks.Reload(const ALink: TAtlasIssuesLink): TProc;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    procedure
    begin
      mLink.Updated;
    end;
end;

class function TAtlasIssuesHooks.Search(const ALink: TAtlasIssuesLink): TAtlasIssueSearchHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueSearchHooks);
  Result.Target :=
    function(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider
    begin
      ATarget := TAtlasTrackerTarget.Create('', '', '', '');
      Result := nil;
      if (mLink.Keep <> nil) and mLink.Context.Started then
      begin
        Result := mLink.Context.ActiveTarget(ATarget);
      end;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Show :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      mLink.Show(ATarget, AKey);
    end;
  Result.PreviewActive :=
    function: Boolean
    begin
      Result := mLink.PreviewActive;
    end;
  Result.Recent :=
    function(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>
    begin
      Result := mLink.Recent(ATarget);
    end;
  Result.Start :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(ATarget, AIssue);
    end;
  Result.CanStart :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanStart(ATarget);
    end;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
  Result := StateSearchHooks(ALink, Result);
end;

class function TAtlasIssuesHooks.Notify(const ALink: TAtlasIssuesLink): TAtlasIssueNotifyHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueNotifyHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Targets :=
    function: TArray<TAtlasTrackerTarget>
    begin
      Result := mLink.NotifyTargets;
    end;
  Result.Open :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime)
    begin
      mLink.OpenNotified(ATarget, AKey, AAnchor);
    end;
  Result.Settings :=
    procedure
    begin
      mLink.Settings;
    end;
  Result.Changed :=
    procedure
    begin
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.UpdateTileInfo;
        mLink.Context.Changed;
      end;
    end;
  Result.Updated :=
    procedure
    begin
      mLink.Updated;
    end;
  Result.Reopened := NotifyReopenedHook(ALink);
end;

class function TAtlasIssuesHooks.Reopened(const ALink: TAtlasIssuesLink): TAtlasIssueReopenedHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueReopenedHooks);
  Result.Peek :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean
    begin
      ADetails := Default(TAtlasTrackerDetails);
      Result := (mLink.Keep <> nil) and (mLink.Services.Preview <> nil) and
        mLink.Services.Preview.Parts.Lookups.Peek(ATarget, AKey, ADetails);
    end;
  Result.Me :=
    function(const ATarget: TAtlasTrackerTarget): string
    begin
      Result := '';
      if (mLink.Keep <> nil) and (mLink.Services.Notify <> nil) then
      begin
        Result := mLink.Services.Notify.LoginOf(ATarget);
      end;
    end;
  Result.Open :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime)
    begin
      mLink.OpenNotified(ATarget, AKey, AAnchor);
    end;
end;

class function TAtlasIssuesHooks.Attach(const ALink: TAtlasIssuesLink): TAtlasIssueAttachHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueAttachHooks);
  Result.Audience := ALink.AudienceHook();
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Issues :=
    function: TArray<string>
    begin
      Result := mLink.AttachIssues;
    end;
  Result.Rights := ALink.Services.Rights.Link;
  Result.Project :=
    function: string
    begin
      Result := mLink.Project;
    end;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
end;

class function TAtlasIssuesHooks.Describe(const ALink: TAtlasIssuesLink): TAtlasFinishDescribe;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TProc<Boolean, string>)
    begin
      mLink.Describe(ATarget, AKey, ADone);
    end;
end;

end.
