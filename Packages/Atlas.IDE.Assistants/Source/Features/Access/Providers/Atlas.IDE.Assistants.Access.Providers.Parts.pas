/// <summary>Teile des Features Access, einmal je Anmeldung des Moduls.</summary>
/// <remarks>
/// Erfüllt IAtlasAccessParts: hält Pause und Anzeige (TAtlasAssistantsActivity), Protokoll (TAtlasAssistantsLog),
/// Nummern der Assistenten (TAtlasAssistantSessions) und Randmarken (TAtlasEditMarks) und gibt sie den Teilen aus
/// Atlas.IDE.Assistants.Access.Internals mit. Die Teile halten sie roh und müssen deshalb vorher enden. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Providers.Parts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Contract.EditMarks,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Contract.Questions,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Internals.Sessions;

type
  /// <summary>Gemeinsamer Stand der Teile; legt sie an.</summary>
  TAtlasAccessParts = class(TInterfacedObject, IAtlasAccessParts)
  private
    /// <summary>Pause und Anzeige „KI-Assistent aktiv“.</summary>
    FActivity: TAtlasAssistantsActivity;
    /// <summary>Protokoll; ausgeschaltet, bis die Shell es einschaltet.</summary>
    FLog: TAtlasAssistantsLog;
    /// <summary>Nummern der Assistenten für Protokoll und Randmarken.</summary>
    FSessions: TAtlasAssistantSessions;
    /// <summary>Randmarken geänderter Zeilen.</summary>
    FMarks: IAtlasEditMarks;
  public
    /// <summary>AMethodAt liefert die Methode an einer Zeile für neue Einträge im Protokoll; nil = ohne.</summary>
    constructor Create(const AMethodAt: TAtlasLogMethodAt);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Paused: Boolean;
    /// <inheritdoc/>
    procedure SetPaused(AValue: Boolean);
    /// <inheritdoc/>
    procedure EnableLog(AEnabled: Boolean);
    /// <inheritdoc/>
    procedure LimitLog(AMaxEntries: Integer);
    /// <inheritdoc/>
    function Marks: IAtlasEditMarks;
    /// <inheritdoc/>
    function LogAccess(const AServices: TAtlasAccessServices; const ARevertName, ARevertDone: string):
      IAtlasAssistantsLogAccess;
    /// <inheritdoc/>
    function NewBuilds(const ARequests: TFunc<IAtlasBuildRequests>; const AServices: TAtlasAccessServices):
      IAtlasAccessBuilds;
    /// <inheritdoc/>
    function NewEdits(const AServices: TAtlasAccessServices; const AOnEdited: TAtlasEditedProc): IAtlasAccessPart;
    /// <inheritdoc/>
    function NewQuestions(const ANewView: TAtlasQuestionViewFactory; const AStatusItem: TAtlasAccessStatusItem):
      IAtlasAccessPart;
    /// <inheritdoc/>
    function NewBanner(const AOnToggle, AOnLog: TProc; const AStatusItem: TAtlasAccessStatusItem):
      IAtlasAccessBanner;
    /// <inheritdoc/>
    function NewContext(const ARead: TAtlasIdeContextRead): IAtlasAccessContext;
    /// <inheritdoc/>
    function NewLink(const AServices: TAtlasAccessServices; const AHost: TAtlasLinkHost): IAtlasAccessLink;
    /// <inheritdoc/>
    function NewDebug(const AControl: TFunc<IAtlasDebugControl>; const ARights: TFunc<TAtlasDebugRights>;
      const AOnChange: TProc; const AOnMessage: TProc<string>; out ABar: IAtlasDebugBarSource): IAtlasAccessDebug;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Assistants.Access.Internals.Banner,
  Atlas.IDE.Assistants.Access.Internals.BuildIntake,
  Atlas.IDE.Assistants.Access.Internals.ContextExport,
  Atlas.IDE.Assistants.Access.Internals.DebugBarSource,
  Atlas.IDE.Assistants.Access.Internals.DebugIntake,
  Atlas.IDE.Assistants.Access.Internals.EditIntake,
  Atlas.IDE.Assistants.Access.Internals.EditMarks,
  Atlas.IDE.Assistants.Access.Internals.Link,
  Atlas.IDE.Assistants.Access.Internals.LogActions,
  Atlas.IDE.Assistants.Access.Internals.QuestionIntake;

function TickCount: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

{ TAtlasAccessParts }

constructor TAtlasAccessParts.Create(const AMethodAt: TAtlasLogMethodAt);
begin
  inherited Create;
  FActivity := TAtlasAssistantsActivity.Create;
  FSessions := TAtlasAssistantSessions.Create;
  FLog := TAtlasAssistantsLog.Create;
  FLog.MethodAt := AMethodAt;
  FLog.Sessions := FSessions;
  FMarks := TAtlasEditMarks.Create(FSessions, TickCount);
end;

destructor TAtlasAccessParts.Destroy;
begin
  // Marken und Protokoll halten die Nummern roh: vor ihnen freigeben.
  FMarks := nil;
  FLog.Free;
  FSessions.Free;
  FActivity.Free;
  inherited Destroy;
end;

function TAtlasAccessParts.Paused: Boolean;
begin
  Result := FActivity.Paused;
end;

procedure TAtlasAccessParts.SetPaused(AValue: Boolean);
begin
  FActivity.Paused := AValue;
end;

procedure TAtlasAccessParts.EnableLog(AEnabled: Boolean);
begin
  FLog.Enabled := AEnabled;
end;

procedure TAtlasAccessParts.LimitLog(AMaxEntries: Integer);
begin
  FLog.MaxEntries := AMaxEntries;
end;

function TAtlasAccessParts.Marks: IAtlasEditMarks;
begin
  Result := FMarks;
end;

function TAtlasAccessParts.LogAccess(const AServices: TAtlasAccessServices; const ARevertName,
  ARevertDone: string): IAtlasAssistantsLogAccess;
begin
  Result := TAtlasAssistantsLogActions.Create(FLog, AServices, ARevertName, ARevertDone);
end;

function TAtlasAccessParts.NewBuilds(const ARequests: TFunc<IAtlasBuildRequests>;
  const AServices: TAtlasAccessServices): IAtlasAccessBuilds;
begin
  Result := TAtlasIdeBuildInbox.Create(ARequests, FActivity, FLog, AServices);
end;

function TAtlasAccessParts.NewEdits(const AServices: TAtlasAccessServices;
  const AOnEdited: TAtlasEditedProc): IAtlasAccessPart;
var
  mEdits: TAtlasIdeEditInbox;
begin
  mEdits := TAtlasIdeEditInbox.Create(AServices, FActivity, FLog);
  Result := mEdits;
  mEdits.OnEdited := AOnEdited;
end;

function TAtlasAccessParts.NewQuestions(const ANewView: TAtlasQuestionViewFactory;
  const AStatusItem: TAtlasAccessStatusItem): IAtlasAccessPart;
begin
  Result := TAtlasIdeQuestionInbox.Create(FActivity, FLog, ANewView, AStatusItem);
end;

function TAtlasAccessParts.NewBanner(const AOnToggle, AOnLog: TProc;
  const AStatusItem: TAtlasAccessStatusItem): IAtlasAccessBanner;
begin
  Result := TAtlasIdeAssistantsBanner.Create(FActivity, AOnToggle, AOnLog, AStatusItem);
end;

function TAtlasAccessParts.NewContext(const ARead: TAtlasIdeContextRead): IAtlasAccessContext;
begin
  Result := TAtlasIdeContextExport.Create(ARead);
end;

function TAtlasAccessParts.NewLink(const AServices: TAtlasAccessServices;
  const AHost: TAtlasLinkHost): IAtlasAccessLink;
begin
  Result := TAtlasIdeLink.Create(FActivity, AServices, AHost);
end;

function TAtlasAccessParts.NewDebug(const AControl: TFunc<IAtlasDebugControl>;
  const ARights: TFunc<TAtlasDebugRights>; const AOnChange: TProc; const AOnMessage: TProc<string>;
  out ABar: IAtlasDebugBarSource): IAtlasAccessDebug;
var
  mInbox: TAtlasIdeDebugInbox;
begin
  mInbox := TAtlasIdeDebugInbox.Create(AControl, ARights, AOnChange, AOnMessage);
  Result := mInbox;
  ABar := TAtlasDebugBarSource.Create(mInbox);
end;

end.
