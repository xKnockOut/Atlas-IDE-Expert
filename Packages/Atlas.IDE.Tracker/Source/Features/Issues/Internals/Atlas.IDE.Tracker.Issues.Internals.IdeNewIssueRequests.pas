/// <summary>Anfragen des Dialogs „Issue anlegen“ beim Tracker: Listen lesen und Issue senden.</summary>
/// <remarks>
/// - Lesen und Senden laufen in eigenen Threads mit höchstens 10 s, die Ergebnisse kommen über TAtlasMainThread. Stop
///   wartet auf laufende Anfragen; danach kommt kein Ergebnis mehr an.
/// - GitHub-Vorlagen (#2137, issues.create.templates): Ist der gewählte Tracker der des Projekts, liest Atlas sie aus
///   der Arbeitskopie, sonst lädt der Kern sie aus dem Repository.
/// - Protokoll anonym: Anbieter und Ergebnis, nie Adresse, Projekt, Titel oder Kennung.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssueRequests;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues;

type
  /// <summary>Liest die Listen des Dialogs und legt das Issue an; gehört „Issue anlegen“.</summary>
  TAtlasIdeNewIssueRequests = class(TInterfacedObject)
  private
    /// <summary>Anbieter und Transport; nil nach Stop.</summary>
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FIssuesRef: IInterface;
    /// <summary>Laufende Anfragen; freigegeben beim Abschluss oder in Stop.</summary>
    FThreads: TList<TThread>;
    /// <summary>Wert von LastTarget.</summary>
    FLastTarget: TAtlasTrackerTarget;
    /// <summary>Wert von Project.</summary>
    FProject: string;
    /// <summary>AWork im Hintergrund, danach ADone über TAtlasMainThread; beim Entladen verfällt ADone.</summary>
    procedure RunInBackground(const AWork: TProc; const ADone: TProc);
    /// <summary>Ordner, ab dem die Vorlagen der Arbeitskopie gesucht werden: der des Projekts, wenn ATarget dessen
    /// Tracker ist; sonst '' (Vorlagen aus dem Repository).</summary>
    function TemplateStart(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Listen und Vorlagen zu ATarget lesen; ADone im Hauptthread, nach Stop nie.</summary>
    procedure LoadFields(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone);
    /// <summary>ADraft bei ATarget anlegen; ADone im Hauptthread, nach Stop sofort mit „nicht eingerichtet“.</summary>
    procedure Send(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone);
  public
    /// <summary>AIssues liefert Anbieter, Transport und Umgebung, bis Stop sie loslässt.</summary>
    constructor Create(AIssues: TAtlasIdeIssues);
    /// <summary>Wartet wie Stop auf laufende Anfragen.</summary>
    destructor Destroy; override;
    /// <summary>Beim Entladen: auf laufende Anfragen warten (höchstens deren Zeitgrenze), danach wirkungslos.
    /// </summary>
    procedure Stop;
    /// <summary>LoadFields für den Dialog; hält dieses Objekt, denn er kann die Sitzung überdauern.</summary>
    function OnLoad: TAtlasNewIssueLoadEvent;
    /// <summary>Send für den Dialog; hält dieses Objekt.</summary>
    function OnSend: TAtlasNewIssueSendEvent;
    /// <summary>Tracker der letzten Sendung (Send): Dorthin gehen danach die Dateien eines Absturzfalls, und dort
    /// beginnt „gleich beginnen“.</summary>
    property LastTarget: TAtlasTrackerTarget read FLastTarget;
    /// <summary>Projekt des offenen Dialogs: Nur für dessen Tracker gelten die Vorlagen der Arbeitskopie.</summary>
    property Project: string read FProject write FProject;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown;

const
  cOutcomeKeys: array[TAtlasNewIssueOutcome] of string = ('created', 'noToken', 'notConfigured', 'rejected',
    'projectUnknown', 'invalid', 'unreadable', 'serverError', 'unreachable');
  cLogAborted = 'Issue anlegen: Anfrage mit %s abgebrochen';
  cLogOutcome = 'Issue anlegen: %s, %s';

{ TAtlasIdeNewIssueRequests }

constructor TAtlasIdeNewIssueRequests.Create(AIssues: TAtlasIdeIssues);
begin
  inherited Create;
  FIssues := AIssues;
  FIssuesRef := AIssues;
  FThreads := TList<TThread>.Create;
end;

destructor TAtlasIdeNewIssueRequests.Destroy;
begin
  if FThreads <> nil then
  begin
    Stop;
  end;
  FThreads.Free;
  inherited;
end;

procedure TAtlasIdeNewIssueRequests.Stop;
var
  mThread: TThread;
begin
  // Höchstens die Zeitgrenze einer Anfrage (10 s); danach kommt kein Ergebnis mehr an.
  for mThread in FThreads do
  begin
    mThread.WaitFor;
    mThread.Free;
  end;
  FThreads.Clear;
  FIssues := nil;
  FIssuesRef := nil;
  FLastTarget := Default(TAtlasTrackerTarget);
  FProject := '';
end;

procedure TAtlasIdeNewIssueRequests.RunInBackground(const AWork: TProc; const ADone: TProc);
var
  mThread: TThread;
  mKeep: IInterface;
begin
  // Der Abschluss kann erst nach Stop an die Reihe kommen, wenn die Sitzung diesen Teil schon losgelassen hat.
  mKeep := Self;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AWork();
      except
        on E: Exception do
          TAtlasGuard.Log(Format(cLogAborted, [E.ClassName], TFormatSettings.Invariant));
      end;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if (mKeep = nil) or not FThreads.Contains(mThread) then
          begin
            Exit;
          end;
          FThreads.Remove(mThread);
          mThread.WaitFor;
          mThread.Free;
          ADone();
        end);
    end);
  mThread.FreeOnTerminate := False;
  FThreads.Add(mThread);
  mThread.Start;
end;

function TAtlasIdeNewIssueRequests.TemplateStart(const ATarget: TAtlasTrackerTarget): string;
var
  mConnection: string;
begin
  Result := '';
  if TAtlasNewIssuePlan.TemplatesPossible(FProject <> '',
    TAtlasTrackerIssuesSettings.Current.IssuesCreateTemplates, ATarget) and
    TAtlasNewIssuePlan.SameTracker(TAtlasIdeIssuesTargets.TrackerOf(FIssues.Context.Environment.Views,
    FProject, mConnection), ATarget) then
  begin
    Result := ExtractFileDir(FProject);
  end;
end;

procedure TAtlasIdeNewIssueRequests.LoadFields(const ATarget: TAtlasTrackerTarget;
  const ADone: TAtlasNewIssueFieldsDone);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mFields: TAtlasNewIssueFields;
  mLoaded, mTemplates: Boolean;
  mDone: TAtlasNewIssueFieldsDone;
  mStart: string;
begin
  if FIssues = nil then
  begin
    Exit;
  end;
  mProvider := FIssues.Context.ProviderOf(ATarget.Provider);
  mTarget := ATarget;
  mFields := TAtlasNewIssueFields.Empty;
  mLoaded := False;
  mDone := ADone;
  mTemplates := TAtlasTrackerIssuesSettings.Current.IssuesCreateTemplates;
  mStart := TemplateStart(ATarget);
  RunInBackground(
    procedure
    var
      mLocal: TArray<TAtlasIssueFormFile>;
    begin
      mLocal := nil;
      if mStart <> '' then
      begin
        mLocal := TAtlasGitHubNewIssue.LocalFiles(FIssues.Context.Environment.Files, mStart);
      end;
      mLoaded := TAtlasNewIssues.LoadFields(mProvider, mTarget, FIssues.Context.TransportOf(mProvider, mTarget),
        TAtlasGitHubMetaRequest.Create(mTemplates, mLocal), mFields);
    end,
    procedure
    begin
      mDone(mFields, mLoaded);
    end);
end;

procedure TAtlasIdeNewIssueRequests.Send(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
  const ADone: TAtlasNewIssueSendDone);
var
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mDraft: TAtlasNewIssueDraft;
  mResult: TAtlasNewIssueResult;
  mDone: TAtlasNewIssueSendDone;
begin
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  if FIssues = nil then
  begin
    ADone(mResult);
    Exit;
  end;
  mProvider := FIssues.Context.ProviderOf(ATarget.Provider);
  mTarget := ATarget;
  FLastTarget := ATarget;
  mDraft := ADraft;
  mDone := ADone;
  mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreachable);
  RunInBackground(
    procedure
    begin
      mResult := TAtlasNewIssues.CreateIssue(mProvider, mTarget, FIssues.Context.TransportOf(mProvider, mTarget),
        mDraft);
    end,
    procedure
    begin
      // Anonym: Anbieter und Ergebnis, nie Adresse, Projekt, Titel oder Kennung.
      TAtlasGuard.Log(Format(cLogOutcome, [mTarget.Provider, cOutcomeKeys[mResult.Outcome]],
        TFormatSettings.Invariant));
      mDone(mResult);
    end);
end;

function TAtlasIdeNewIssueRequests.OnLoad: TAtlasNewIssueLoadEvent;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Result :=
    procedure(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone)
    begin
      if mKeep <> nil then
      begin
        LoadFields(ATarget, ADone);
      end;
    end;
end;

function TAtlasIdeNewIssueRequests.OnSend: TAtlasNewIssueSendEvent;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Result :=
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      if mKeep <> nil then
      begin
        Send(ATarget, ADraft, ADone);
      end;
    end;
end;

end.
