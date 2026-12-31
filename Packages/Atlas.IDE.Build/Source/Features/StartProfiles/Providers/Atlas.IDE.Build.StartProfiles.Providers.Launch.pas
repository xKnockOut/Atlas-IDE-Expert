/// <summary>Ablauf der Aufgaben vor dem Start und nach dem Ende des Programms ohne IDE.</summary>
/// <remarks>
/// Aufgaben vor dem Start und nach dem Ende des Programms (#2300, Felder "before" und "after" eines Startprofils),
/// Ablauf ohne IDE. Die Shell hängt sich an „Start“ und „Ohne Debugger starten“ der IDE
/// (Atlas.ToolsApi.Commands.ActionHook) und ruft bei jedem Auslösen Intercept:
/// - Plan fragt, ob für diesen Start ein Startprofil mit Aufgaben gilt. Wenn nicht (kein Profil, kein before und
///   after, der Debugger läuft schon und „Start“ setzt nur fort, Test debuggen #585, Feature aus), startet das
///   Programm sofort wie ohne Atlas.
/// - before: Die Aufgabe läuft in der Gruppe Atlas-Aufgaben (Kopfzeile „vor „Profil““). Das Programm startet erst,
///   wenn sie mit Exit-Code 0 endet (TaskFinished). Exit-Code ungleich 0, Zeitlimit, Abbruch oder ein Prozess, der
///   nicht lief: kein Start, eine Meldung in der Gruppe Atlas. Fehlt die Aufgabe oder lässt sie sich nicht starten,
///   startet das Programm ebenfalls nicht; sonst bliebe die Vorbereitung unbemerkt aus. Der Compile vor dem Start
///   bleibt, wie die IDE ihn macht: Er gehört zur ausgelösten Aktion, die erst nach dem before läuft.
/// - after: Mit dem Start merkt TAtlasStartAfterWatch sich das Programm; endet es (mit und ohne Debugger), läuft
///   die Aufgabe genau einmal (Kopfzeile „nach Ende von X.exe“). Bei „Start“ (mit Debugger) kommen Anfang und Ende
///   von den Prozessen des Debuggers (DebugProcessCreated, DebugProcessDestroyed), bei „Ohne Debugger starten“ aus
///   der Prozessliste (Poll). Das Ergebnis wird nur gemeldet, wenn es nicht sauber war. Fehlt die Aufgabe, steht ein
///   Hinweis beim Start, das Programm startet trotzdem.
/// - Drückt jemand „Start“, während das before noch läuft, bleibt es bei einer Meldung; „Aufgaben abbrechen“ beendet
///   das before wie jeden Lauf (abgebrochen: kein Start).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.StartProfiles.Providers.Launch;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.StartProfiles.Contract.Launch,
  Atlas.IDE.Build.StartProfiles.Internals.AfterWatch;

type
  TAtlasStartLaunch = class(TInterfacedObject, IAtlasStartLaunch)
  private type
    /// <summary>Der Start wartet auf die Aufgabe vor dem Start.</summary>
    TWait = record
      Active: Boolean;
      Plan: TAtlasStartPlan;
      Debugger: Boolean;
      Trigger: string;
    end;

    /// <summary>Aufgabe nach dem Ende des Programms, die gestartet ist und deren Ergebnis noch fehlt.</summary>
    TAfterRun = record
      Profile: string;
      Task: string;
      Trigger: string;
    end;
  private
    FHost: TAtlasStartLaunchHost;
    FWatch: TAtlasStartAfterWatch;
    FWait: TWait;
    FAfterRuns: TArray<TAfterRun>;
    /// <summary>Gibt AText als Meldung aus.</summary>
    procedure Say(const AText: string);
    /// <summary>Gibt es die Aufgabe AName im Projekt AProject (ohne Dienst immer)?</summary>
    function Exists(const AProject, AName: string): Boolean;
    /// <summary>Startet die Aufgabe AName mit dem Auslöser ATrigger; False mit AReason, wenn sie nicht
    /// startet.</summary>
    function StartTask(const AProject, AName, ATrigger: string; out AReason: string): Boolean;
    /// <summary>Das Programm starten wie ohne Atlas.</summary>
    procedure Resume(ADebugger: Boolean);
    /// <summary>Gibt es die Aufgaben des Plans? Meldet fehlende; True: der Start muss ausfallen.</summary>
    function Missing(var APlan: TAtlasStartPlan): Boolean;
    /// <summary>Das Programm starten und das Ende abwarten.</summary>
    procedure Go(const APlan: TAtlasStartPlan; ADebugger: Boolean);
    /// <summary>Startet die Aufgabe vor dem Start und wartet auf ihr Ende; startet sie nicht, meldet es das.</summary>
    procedure BeginBefore(const APlan: TAtlasStartPlan; ADebugger: Boolean);
    /// <summary>Startet die Aufgabe ATask nach dem Ende des Programms und merkt den Lauf; startet sie nicht, meldet es
    /// das.</summary>
    procedure RunAfter(const AProject, AProfile, ATask, AProgram: string);
    /// <summary>Streicht den beendeten Lauf ARun und meldet, wenn er nicht sauber endete.</summary>
    procedure AfterFinished(const ARun: TAtlasStartRunEnd);
    /// <summary>Ausgang des Laufs ARun als Text (Exit-Code, Zeitüberschreitung, abgebrochen).</summary>
    class function Describe(const ARun: TAtlasStartRunEnd): string; static;
  public
    /// <summary>Merkt den Host.</summary>
    constructor Create(const AHost: TAtlasStartLaunchHost);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Intercept(ADebugger: Boolean);
    /// <inheritdoc/>
    procedure TaskFinished(const ARun: TAtlasStartRunEnd);
    /// <inheritdoc/>
    procedure Poll;
    /// <inheritdoc/>
    procedure DebugProcessCreated(APid: Cardinal);
    /// <inheritdoc/>
    procedure DebugProcessDestroyed(APid: Cardinal);
    /// <summary>Wartendes before und Beobachtung des Programms verwerfen (Feature aus, Modul beendet).</summary>
    procedure Discard;
    /// <summary>Wartet der Start auf ein before?</summary>
    function Waiting: Boolean;
    /// <summary>Beobachtet der Ablauf noch ein Programm?</summary>
    function Watching: Boolean;
    /// <inheritdoc/>
    function FastWatching: Boolean;
  end;

implementation

uses
  Atlas.IDE.Build.StartProfiles.Internals.Texts;

{ TAtlasStartLaunch }

constructor TAtlasStartLaunch.Create(const AHost: TAtlasStartLaunchHost);
var
  mWatch: TAtlasStartAfterHost;
begin
  inherited Create;
  FHost := AHost;
  mWatch := AHost.Watch;
  mWatch.Ended :=
    procedure(const AProject, AProfile, ATask, AProgram: string)
    begin
      RunAfter(AProject, AProfile, ATask, AProgram);
    end;
  FWatch := TAtlasStartAfterWatch.Create(mWatch);
end;

destructor TAtlasStartLaunch.Destroy;
begin
  FreeAndNil(FWatch);
  inherited Destroy;
end;

procedure TAtlasStartLaunch.Say(const AText: string);
begin
  if Assigned(FHost.Say) then
  begin
    FHost.Say(AText);
  end;
end;

function TAtlasStartLaunch.Exists(const AProject, AName: string): Boolean;
begin
  Result := not Assigned(FHost.TaskExists) or FHost.TaskExists(AProject, AName);
end;

function TAtlasStartLaunch.StartTask(const AProject, AName, ATrigger: string; out AReason: string): Boolean;
begin
  AReason := '';
  Result := Assigned(FHost.RunTask) and FHost.RunTask(AProject, AName, ATrigger, AReason);
end;

procedure TAtlasStartLaunch.Resume(ADebugger: Boolean);
begin
  if Assigned(FHost.Proceed) then
  begin
    FHost.Proceed(ADebugger);
  end;
end;

function TAtlasStartLaunch.Waiting: Boolean;
begin
  Result := FWait.Active;
end;

function TAtlasStartLaunch.Watching: Boolean;
begin
  Result := FWatch.Waiting;
end;

function TAtlasStartLaunch.FastWatching: Boolean;
begin
  Result := FWatch.FastPolling;
end;

function TAtlasStartLaunch.Missing(var APlan: TAtlasStartPlan): Boolean;
begin
  Result := False;
  if (APlan.Before <> '') and not Exists(APlan.Project, APlan.Before) then
  begin
    Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.BeforeMissing, [APlan.Profile, APlan.Before]));
    Result := True;
  end;
  if (APlan.After <> '') and not Exists(APlan.Project, APlan.After) then
  begin
    Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.AfterMissing, [APlan.Profile, APlan.After]));
    APlan.After := '';
  end;
end;

procedure TAtlasStartLaunch.Go(const APlan: TAtlasStartPlan; ADebugger: Boolean);
begin
  // Vor dem Start vormerken, damit schon laufende Prozesse des Programms nicht als dieser Start zählen.
  if ADebugger then
  begin
    FWatch.ArmDebugger(APlan.Project, APlan.Profile, APlan.After, APlan.ProgramName);
  end
  else
  begin
    FWatch.Arm(APlan.Project, APlan.Profile, APlan.After, APlan.ProgramName);
  end;
  Resume(ADebugger);
end;

procedure TAtlasStartLaunch.BeginBefore(const APlan: TAtlasStartPlan; ADebugger: Boolean);
var
  mTrigger, mReason: string;
begin
  mTrigger := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.TriggerBefore, [APlan.Profile]);
  if not StartTask(APlan.Project, APlan.Before, mTrigger, mReason) then
  begin
    Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.BeforeNotStarted,
      [APlan.Profile, APlan.Before, mReason]));
    Exit;
  end;
  FWait.Active := True;
  FWait.Plan := APlan;
  FWait.Debugger := ADebugger;
  FWait.Trigger := mTrigger;
end;

procedure TAtlasStartLaunch.Intercept(ADebugger: Boolean);
var
  mPlan: TAtlasStartPlan;
begin
  if FWait.Active then
  begin
    Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.StillWaiting, [FWait.Plan.Profile, FWait.Plan.Before]));
    Exit;
  end;
  mPlan := Default(TAtlasStartPlan);
  if not Assigned(FHost.Plan) or not FHost.Plan(mPlan) or ((mPlan.Before = '') and (mPlan.After = '')) then
  begin
    Resume(ADebugger);
    Exit;
  end;
  if Missing(mPlan) then
  begin
    Exit;
  end;
  if mPlan.Before = '' then
  begin
    Go(mPlan, ADebugger);
  end
  else
  begin
    BeginBefore(mPlan, ADebugger);
  end;
end;

class function TAtlasStartLaunch.Describe(const ARun: TAtlasStartRunEnd): string;
begin
  case ARun.Outcome of
    TAtlasStartRunOutcome.Finished:
      Result := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.OutcomeExit, [ARun.ExitCode]);
    TAtlasStartRunOutcome.TimedOut:
      Result := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.OutcomeTimeout);
    TAtlasStartRunOutcome.Cancelled:
      Result := TAtlasStartProfilesTexts.Text(TAtlasStartProfilesTextId.OutcomeCancelled);
  else
    Result := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.OutcomeNotRun, [ARun.Error]);
  end;
end;

procedure TAtlasStartLaunch.TaskFinished(const ARun: TAtlasStartRunEnd);
var
  mPlan: TAtlasStartPlan;
  mDebugger: Boolean;
begin
  // Erkannt wird der Lauf am Auslöser seiner Kopfzeile; eine gleichnamige Aufgabe von Hand zählt nicht.
  if not FWait.Active or (ARun.Trigger <> FWait.Trigger) or not SameText(ARun.Name, FWait.Plan.Before) then
  begin
    AfterFinished(ARun);
    Exit;
  end;
  mPlan := FWait.Plan;
  mDebugger := FWait.Debugger;
  FWait := Default(TWait);
  if ARun.Clean then
  begin
    Go(mPlan, mDebugger);
    Exit;
  end;
  Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.BeforeFailed,
    [mPlan.Profile, mPlan.Before, Describe(ARun)]));
end;

procedure TAtlasStartLaunch.RunAfter(const AProject, AProfile, ATask, AProgram: string);
var
  mRun: TAfterRun;
  mReason: string;
begin
  mRun.Profile := AProfile;
  mRun.Task := ATask;
  mRun.Trigger := TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.TriggerAfter, [AProgram]);
  if not StartTask(AProject, ATask, mRun.Trigger, mReason) then
  begin
    Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.AfterNotStarted, [AProfile, ATask, mReason]));
    Exit;
  end;
  FAfterRuns := FAfterRuns + [mRun];
end;

procedure TAtlasStartLaunch.AfterFinished(const ARun: TAtlasStartRunEnd);
var
  mIndex: Integer;
  mRun: TAfterRun;
begin
  for mIndex := High(FAfterRuns) downto 0 do
  begin
    mRun := FAfterRuns[mIndex];
    if (mRun.Trigger = ARun.Trigger) and SameText(mRun.Task, ARun.Name) then
    begin
      Delete(FAfterRuns, mIndex, 1);
      if not ARun.Clean then
      begin
        Say(TAtlasStartProfilesTexts.Fmt(TAtlasStartProfilesTextId.AfterFailed,
          [mRun.Profile, mRun.Task, Describe(ARun)]));
      end;
      Exit;
    end;
  end;
end;

procedure TAtlasStartLaunch.Poll;
begin
  if FWatch.Waiting then
  begin
    FWatch.Poll;
  end;
end;

procedure TAtlasStartLaunch.DebugProcessCreated(APid: Cardinal);
begin
  FWatch.DebugStarted(APid);
end;

procedure TAtlasStartLaunch.DebugProcessDestroyed(APid: Cardinal);
begin
  FWatch.DebugEnded(APid);
end;

procedure TAtlasStartLaunch.Discard;
begin
  FWait := Default(TWait);
  FAfterRuns := nil;
  FWatch.Clear;
end;

end.
