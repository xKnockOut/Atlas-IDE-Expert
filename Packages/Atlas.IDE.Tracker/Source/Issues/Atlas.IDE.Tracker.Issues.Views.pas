unit Atlas.IDE.Tracker.Issues.Views;

// Fenster des Trackers für die Steuerung (#3093): Die Shell legt sie in Hosting an und setzt sie beim Anmelden
// über Use, beim Abmelden leert sie sie wieder. Ohne Fenster (Tests, Server) liefern die Abfragen nil.

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type
  /// <summary>Fenster des Trackers; nil = keins.</summary>
  TAtlasTrackerWindows = record
    Board: IAtlasBoardWindow;
    Flow: IAtlasFlowWindow;
    /// <summary>Rückfragen und Zwischenablage; nil = stille Fassung (antwortet „Nein“, kopiert nichts).</summary>
    Prompts: IAtlasTrackerPrompts;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; nil = still (kein Takt, nichts vorn, kein Menü).
    /// </summary>
    Host: IAtlasTrackerHost;
    /// <summary>Dialoge der Zeiterfassung; nil = still (Später bzw. Schließen).</summary>
    Time: IAtlasTimeDialogs;
    /// <summary>Dialoge von Beginnen und Beenden; nil = still (Abbrechen).</summary>
    Workflow: IAtlasWorkflowDialogs;
  end;

  TAtlasTrackerViews = class
  private class var
    FWindows: TAtlasTrackerWindows;
  public
    /// <summary>Fenster setzen (Shell beim Anmelden) bzw. mit Default(TAtlasTrackerWindows) leeren.</summary>
    class procedure Use(const AWindows: TAtlasTrackerWindows); static;
    /// <summary>Fenster „Atlas-Board“; nil ohne.</summary>
    class function Board: IAtlasBoardWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Board“, falls es existiert; nil ohne Fenster.</summary>
    class function BoardView: IAtlasBoardView; static;
    /// <summary>Fenster „Atlas-Ablauf“; nil ohne.</summary>
    class function Flow: IAtlasFlowWindow; static;
    /// <summary>Inhalt des Fensters „Atlas-Ablauf“, falls es existiert; nil ohne Fenster.</summary>
    class function FlowView: IAtlasFlowView; static;
    /// <summary>Rückfragen und Zwischenablage; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Prompts: IAtlasTrackerPrompts; static;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; ohne IDE die stille Fassung (nie nil).</summary>
    class function Host: IAtlasTrackerHost; static;
    /// <summary>Dialoge der Zeiterfassung; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Time: IAtlasTimeDialogs; static;
    /// <summary>Dialoge von Beginnen und Beenden; ohne Fenster die stille Fassung (nie nil).</summary>
    class function Workflow: IAtlasWorkflowDialogs; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist;

type
  /// <summary>Ohne Fenster: keine Abfrage, Antwort „Nein“ bzw. Abbruch.</summary>
  TSilentPrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    function Confirm(const AText: string): Boolean;
    procedure Inform(const AText: string);
    procedure Warn(const AText: string);
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    function AskCiLogin(const AServer: string; var AUser, AToken: string): Boolean;
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    function CopyText(const AText: string): Boolean;
  end;

  /// <summary>Ohne IDE: kein Takt, die IDE ist nicht vorn, kein Debugger, kein Menü.</summary>
  TSilentHost = class(TInterfacedObject, IAtlasTrackerHost)
  public
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    function AppActive: Boolean;
    function DebuggerRunning: Boolean;
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
  end;

  /// <summary>Ohne Fenster: Buchen „Später“, Liste geschlossen.</summary>
  TSilentTime = class(TInterfacedObject, IAtlasTimeDialogs)
  public
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; out AIndex: Integer): TAtlasTimeListAction;
  end;

  /// <summary>Ohne Fenster: Beenden und Zustand abgebrochen.</summary>
  TSilentWorkflow = class(TInterfacedObject, IAtlasWorkflowDialogs)
  public
    function EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
    function AskState(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      out AEntry: Integer; out AComment: string): Boolean;
  end;

{ TSilentWorkflow }

function TSilentWorkflow.EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
  const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
begin
  AOutcome := Default(TAtlasTrackerEndOutcome);
  Result := False;
end;

function TSilentWorkflow.AskState(const AKey: string; const ACaptions: TArray<string>;
  const AAssist: IAtlasCommentAssist; out AEntry: Integer; out AComment: string): Boolean;
begin
  AEntry := -1;
  AComment := '';
  Result := False;
end;

{ TSilentHost }

function TSilentHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  Result := nil;
end;

function TSilentHost.AppActive: Boolean;
begin
  Result := False;
end;

function TSilentHost.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TSilentHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // Ohne IDE kein Menü.
end;

{ TSilentTime }

function TSilentTime.Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
begin
  AItem := Default(TAtlasTrackerWorkItem);
  Result := TAtlasTimeDecision.Later;
end;

function TSilentTime.ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; out AIndex: Integer): TAtlasTimeListAction;
begin
  AIndex := -1;
  Result := TAtlasTimeListAction.Close;
end;

{ TSilentPrompts }

function TSilentPrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TSilentPrompts.Inform(const AText: string);
begin
  // Ohne Fenster kein Hinweis.
end;

procedure TSilentPrompts.Warn(const AText: string);
begin
  // Ohne Fenster keine Warnung.
end;

function TSilentPrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskCiLogin(const AServer: string; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TSilentPrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerViews }

class procedure TAtlasTrackerViews.Use(const AWindows: TAtlasTrackerWindows);
begin
  FWindows := AWindows;
end;

class function TAtlasTrackerViews.Board: IAtlasBoardWindow;
begin
  Result := FWindows.Board;
end;

class function TAtlasTrackerViews.BoardView: IAtlasBoardView;
begin
  Result := nil;
  if FWindows.Board <> nil then
  begin
    Result := FWindows.Board.View;
  end;
end;

class function TAtlasTrackerViews.Flow: IAtlasFlowWindow;
begin
  Result := FWindows.Flow;
end;

class function TAtlasTrackerViews.FlowView: IAtlasFlowView;
begin
  Result := nil;
  if FWindows.Flow <> nil then
  begin
    Result := FWindows.Flow.View;
  end;
end;

class function TAtlasTrackerViews.Prompts: IAtlasTrackerPrompts;
begin
  Result := FWindows.Prompts;
  if Result = nil then
  begin
    Result := TSilentPrompts.Create;
  end;
end;

class function TAtlasTrackerViews.Host: IAtlasTrackerHost;
begin
  Result := FWindows.Host;
  if Result = nil then
  begin
    Result := TSilentHost.Create;
  end;
end;

class function TAtlasTrackerViews.Time: IAtlasTimeDialogs;
begin
  Result := FWindows.Time;
  if Result = nil then
  begin
    Result := TSilentTime.Create;
  end;
end;

class function TAtlasTrackerViews.Workflow: IAtlasWorkflowDialogs;
begin
  Result := FWindows.Workflow;
  if Result = nil then
  begin
    Result := TSilentWorkflow.Create;
  end;
end;

end.
