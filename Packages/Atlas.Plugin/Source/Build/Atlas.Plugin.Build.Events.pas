unit Atlas.Plugin.Build.Events;

// Compile-Ereignisse der IDE (#527), ohne Open Tools API: Die IDE-Schicht
// meldet Beginn und Ende von Gruppenlauf und Projekten, der Dienst misst die
// Dauer, verteilt die Ereignisse an die Teilnehmer und sendet sie als
// atlas/compileStarted bzw. atlas/compileFinished an den Server.
//
// - Vor dem Compile fragt BeforeCompile alle Teilnehmer, ob abgebrochen
//   werden soll; der erste Grund gewinnt. Die Teilnehmer sehen dabei schon
//   Background und RequestedBy des beginnenden Laufs (Release-Wächter #533);
//   nach einem Abbruch erfahren alle über CompileCancelled davon (Läufer #261,
//   Schnellaktion „Öffnen und bauen“ #764).
// - Hintergrund-Kompilierungen der Code Insight zählen nur mit (Anzahl,
//   Dauer); sie lösen keine Teilnehmer und keine Abbrüche aus.
// - Ein Projekt, das schon läuft, beginnt nicht noch einmal (zwei Notifier
//   der IDE melden denselben Lauf).
// - Ausnahmen eines Teilnehmers gehen ins Protokoll; der Build und die
//   übrigen Teilnehmer laufen weiter.
// - Remove meldet einen Teilnehmer ab und gibt ihn frei (Module, #1455:
//   nach dem Abmelden erreicht ihn kein Ereignis mehr). Während einer
//   Verteilung bekommt er keine weiteren Aufrufe und wird danach frei.
// - Schritte (#2302): Nach seinem CancelCompile darf jeder Teilnehmer einen Schritt zurückmelden (StepReport);
//   die Ereignisse messen dessen Dauer, fragen nach einem Abbruch die übrigen nach „nicht gelaufen“, ergänzen den
//   Compile und merken den Ablauf je Projekt (StepsOf). atlas/compileFinished trägt ihn als steps; ein Abbruch vor
//   dem Compile meldet sich ebenfalls als atlas/compileFinished mit cancelled und reason.

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Steps;

type
  TAtlasCompileKind = Atlas.Plugin.Build.Contract.TAtlasCompileKind;

  TAtlasCompileProject = Atlas.Plugin.Build.Contract.TAtlasCompileProject;

  TAtlasBuildStep = Atlas.Plugin.Build.Steps.TAtlasBuildStep;

  TAtlasBuildStepResult = Atlas.Plugin.Build.Steps.TAtlasBuildStepResult;

  TAtlasBuildSteps = Atlas.Plugin.Build.Steps.TAtlasBuildSteps;

  /// <summary>Teilnehmer an den Compile-Ereignissen; alle Methoden sind optional.</summary>
  TAtlasCompileParticipant = class
  public
    procedure GroupStarted(AKind: TAtlasCompileKind); virtual;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); virtual;
    /// <summary>True bricht den Compile ab; AReason erscheint im Meldungsfenster.</summary>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; virtual;
    /// <summary>Ein Teilnehmer hat den Compile von AProject abgebrochen; AReason wie im Meldungsfenster.</summary>
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); virtual;
    procedure ProjectStarted(const AProject: TAtlasCompileProject); virtual;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64); virtual;
    /// <summary>Schritt dieses Teilnehmers im Ablauf des Builds von AProject (#2302): True mit AStep, wenn er einen
    /// meldet. ARan = True kurz nach seinem CancelCompile (Ergebnis Passed oder Finding; die Dauer misst der Dienst,
    /// wenn AStep.DurationMs kleiner null ist), False, wenn ein Teilnehmer davor abgebrochen hat und er nicht
    /// lief (der Dienst setzt Skipped). Ohne Rückmeldung erscheint er nicht.</summary>
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      virtual;
  end;

  TAtlasClockFunc = reference to function: Int64;

  /// <summary>Uhr der Compile-Teilnehmer: eine eingesetzte Uhr (Tests) oder die des Systems.</summary>
  TAtlasClocks = record
  public
    /// <summary>Millisekunden von AClock; ohne AClock die monotone Uhr des Systems.</summary>
    class function Millis(const AClock: TAtlasClockFunc): Int64; static;
  end;
  TAtlasNotifyProc = reference to procedure(const AMethod: string; AParams: TJSONObject);
  TAtlasTextProc = reference to procedure(const AText: string);

  TAtlasCompileEvents = class
  private type
    TRunning = record
      Project: TAtlasCompileProject;
      Started: Int64;
    end;
  private
    FParticipants: TObjectList<TAtlasCompileParticipant>;
    /// <summary>Während einer Verteilung abgemeldet; frei nach deren Ende.</summary>
    FRetired: TObjectList<TAtlasCompileParticipant>;
    FDispatching: Integer;
    FRunning: TList<TRunning>;
    /// <summary>Schritte vor dem Compile je Projekt (Großschreibung); gelten bis zu dessen Ende oder Abbruch.</summary>
    FPending: TDictionary<string, TAtlasBuildSteps>;
    /// <summary>Ablauf des letzten Builds je Projekt (Großschreibung).</summary>
    FRuns: TDictionary<string, TAtlasBuildSteps>;
    FClock: TAtlasClockFunc;
    FOnNotify: TAtlasNotifyProc;
    FOnLog: TAtlasTextProc;
    FGroupStarted: Int64;
    FInGroup: Boolean;
    FCodeInsightStarted: Int64;
    FCodeInsightCount: Integer;
    FCodeInsightMs: Int64;
    FBackground: Boolean;
    FRequestedBy: string;
    function Now_: Int64;
    function RunningIndex(const AFileName: string): Integer;
    procedure Notify(const AMethod: string; AParams: TJSONObject);
    procedure Guard(const AWhat: string; const AAction: TProc);
    /// <summary>Teilnehmer zu Beginn einer Verteilung; mit LeaveDispatch paaren.</summary>
    function EnterDispatch: TArray<TAtlasCompileParticipant>;
    procedure LeaveDispatch;
    function IsLive(AParticipant: TAtlasCompileParticipant): Boolean;
    /// <summary>Fragt AParticipant nach seinem Schritt und hängt ihn an ASteps; ACancelled: Er hat abgebrochen (auch
    /// ohne Schritt erscheint dann eine Zeile mit AReason).</summary>
    procedure CollectStep(AParticipant: TAtlasCompileParticipant; const AProject: TAtlasCompileProject;
      ARan, ACancelled: Boolean; AElapsedMs: Int64; const AReason: string; var ASteps: TAtlasBuildSteps);
    /// <summary>Fragt alle lebenden Teilnehmer; True = einer hat abgebrochen (AReason mit Projektname). ASteps ist
    /// der Ablauf bis dahin, danach „nicht gelaufen“.</summary>
    function AskParticipants(const AInfo: TAtlasCompileProject; out AReason: string;
      out ASteps: TAtlasBuildSteps): Boolean;
    /// <summary>Merkt den Ablauf eines Abbruchs (mit Compile als nicht gelaufen) und meldet ihn dem Server.</summary>
    procedure RecordCancel(const AInfo: TAtlasCompileProject; const AReason: string; var ASteps: TAtlasBuildSteps);
    class function KeyOf(const AFileName: string): string; static;
    /// <summary>Ablauf eines beendeten Projekts: Schritte vor dem Compile (falls gefragt), dann der Compile; wird als
    /// Ablauf des Projekts gemerkt.</summary>
    function FinishedSteps(const AFileName: string; ASucceeded: Boolean; ADurationMs: Int64): TAtlasBuildSteps;
  public
    constructor Create(const AClock: TAtlasClockFunc); overload;
    /// <summary>Wie oben mit AClock = nil.</summary>
    constructor Create; overload;
    destructor Destroy; override;
    /// <summary>Der Dienst übernimmt AParticipant.</summary>
    procedure Add(AParticipant: TAtlasCompileParticipant);
    /// <summary>AParticipant abmelden und freigeben; unbekannte Teilnehmer: nichts.</summary>
    procedure Remove(AParticipant: TAtlasCompileParticipant);
    procedure GroupStarted(AKind: TAtlasCompileKind);
    procedure GroupFinished(ASucceeded: Boolean);
    /// <summary>Vor einem Compile: True = abbrechen, AReason nennt den Grund. Code Insight bricht nie ab.</summary>
    function BeforeCompile(const AProject: TAtlasCompileProject; AIsCodeInsight: Boolean; out AReason: string): Boolean;
    /// <summary>Ende einer Code-Insight-Kompilierung (nur gezählt).</summary>
    procedure CodeInsightFinished;
    procedure ProjectStarted(const AProject: TAtlasCompileProject);
    procedure ProjectFinished(const AFileName: string; ASucceeded: Boolean);
    class function KindText(AKind: TAtlasCompileKind): string; static;
    /// <summary>Läuft gerade ein Projekt, das nicht Atlas' eigene Hintergrundprüfung ist (Build des Benutzers oder
    /// auf Auftrag)? Für Tests im Hintergrund (#1775).</summary>
    function Compiling: Boolean;
    /// <summary>Ablauf des letzten Builds von AFileName (Schritte der Teilnehmer, dann der Compile); nil ohne.</summary>
    function StepsOf(const AFileName: string): TAtlasBuildSteps;
    /// <summary>Hängt AStep an den Ablauf des letzten Builds von AFileName (z. B. Tests nach dem Build); die
    /// Meldung an den Server ist da schon gesendet.</summary>
    procedure AddStep(const AFileName: string; const AStep: TAtlasBuildStep);
    property CodeInsightCount: Integer read FCodeInsightCount;
    property CodeInsightMs: Int64 read FCodeInsightMs;
    /// <summary>Solange True, sind beginnende Läufe Atlas-eigene Hintergrundprüfungen (#548).</summary>
    property Background: Boolean read FBackground write FBackground;
    /// <summary>Solange gesetzt, tragen beginnende Läufe diesen Auftraggeber (#261), z. B. "mcp".</summary>
    property RequestedBy: string read FRequestedBy write FRequestedBy;
    property OnNotify: TAtlasNotifyProc read FOnNotify write FOnNotify;
    property OnLog: TAtlasTextProc read FOnLog write FOnLog;
  end;

  /// <summary>Schreibt jedes Ereignis als Zeile, z. B. ins Diagnoseprotokoll.</summary>
  TAtlasCompileLog = class(TAtlasCompileParticipant)
  private
    FEvents: TAtlasCompileEvents;
    FLog: TAtlasTextProc;
  public
    /// <summary>AEvents liefert die Zahlen der Code-Insight-Kompilierungen; ALog schreibt eine Zeile.</summary>
    constructor Create(AEvents: TAtlasCompileEvents; const ALog: TAtlasTextProc);
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
    procedure ProjectStarted(const AProject: TAtlasCompileProject); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64); override;
  end;

implementation

uses
  System.Diagnostics;

{ TAtlasCompileLog }

constructor TAtlasCompileLog.Create(AEvents: TAtlasCompileEvents; const ALog: TAtlasTextProc);
begin
  inherited Create;
  FEvents := AEvents;
  FLog := ALog;
end;

procedure TAtlasCompileLog.GroupStarted(AKind: TAtlasCompileKind);
begin
  FLog(Format('Compile: Gruppe %s beginnt', [TAtlasCompileEvents.KindText(AKind)]));
end;

procedure TAtlasCompileLog.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
const
  cResults: array[Boolean] of string = ('fehlgeschlagen', 'erfolgreich');
begin
  FLog(Format('Compile: Gruppe %s nach %d ms; Code Insight bisher %d-mal, %d ms',
    [cResults[ASucceeded], ADurationMs, FEvents.CodeInsightCount, FEvents.CodeInsightMs]));
end;

procedure TAtlasCompileLog.ProjectStarted(const AProject: TAtlasCompileProject);
begin
  FLog(Format('Compile: %s %s (%s, %s) beginnt', [TAtlasCompileEvents.KindText(AProject.Kind),
    ExtractFileName(AProject.FileName), AProject.Configuration, AProject.Platform]));
end;

procedure TAtlasCompileLog.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
const
  cResults: array[Boolean] of string = ('fehlgeschlagen', 'erfolgreich');
begin
  FLog(Format('Compile: %s %s nach %d ms', [ExtractFileName(AProject.FileName), cResults[ASucceeded], ADurationMs]));
end;

{ TAtlasCompileParticipant }

procedure TAtlasCompileParticipant.GroupStarted(AKind: TAtlasCompileKind);
begin
end;

procedure TAtlasCompileParticipant.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
end;

function TAtlasCompileParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := '';
  Result := False;
end;

procedure TAtlasCompileParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
end;

procedure TAtlasCompileParticipant.ProjectStarted(const AProject: TAtlasCompileProject);
begin
end;

procedure TAtlasCompileParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
end;

function TAtlasCompileParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
begin
  AStep := Default(TAtlasBuildStep);
  Result := False;
end;

{ TAtlasClocks }

class function TAtlasClocks.Millis(const AClock: TAtlasClockFunc): Int64;
begin
  if Assigned(AClock) then
  begin
    Result := AClock();
  end
  else
  begin
    Result := TStopwatch.GetTimeStamp div (TStopwatch.Frequency div 1000);
  end;
end;

{ TAtlasCompileEvents }

constructor TAtlasCompileEvents.Create(const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FParticipants := TObjectList<TAtlasCompileParticipant>.Create(True);
  FRetired := TObjectList<TAtlasCompileParticipant>.Create(True);
  FRunning := TList<TRunning>.Create;
  FPending := TDictionary<string, TAtlasBuildSteps>.Create;
  FRuns := TDictionary<string, TAtlasBuildSteps>.Create;
  FClock := AClock;
end;

constructor TAtlasCompileEvents.Create;
begin
  Create(nil);
end;

destructor TAtlasCompileEvents.Destroy;
begin
  FRuns.Free;
  FPending.Free;
  FRunning.Free;
  FParticipants.Free;
  FRetired.Free;
  inherited;
end;

function TAtlasCompileEvents.Now_: Int64;
begin
  Result := TAtlasClocks.Millis(FClock);
end;

function TAtlasCompileEvents.RunningIndex(const AFileName: string): Integer;
begin
  for Result := 0 to FRunning.Count - 1 do
  begin
    if SameText(FRunning[Result].Project.FileName, AFileName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

procedure TAtlasCompileEvents.Notify(const AMethod: string; AParams: TJSONObject);
begin
  if Assigned(FOnNotify) then
  begin
    FOnNotify(AMethod, AParams);
  end
  else
  begin
    AParams.Free;
  end;
end;

procedure TAtlasCompileEvents.Guard(const AWhat: string; const AAction: TProc);
begin
  try
    AAction();
  except
    on E: Exception do
      if Assigned(FOnLog) then
      begin
        FOnLog(Format('Compile-Ereignis %s: %s: %s', [AWhat, E.ClassName, E.Message]));
      end;
  end;
end;

function TAtlasCompileEvents.EnterDispatch: TArray<TAtlasCompileParticipant>;
begin
  Inc(FDispatching);
  Result := FParticipants.ToArray;
end;

procedure TAtlasCompileEvents.LeaveDispatch;
begin
  Dec(FDispatching);
  if FDispatching = 0 then
  begin
    FRetired.Clear;
  end;
end;

function TAtlasCompileEvents.IsLive(AParticipant: TAtlasCompileParticipant): Boolean;
begin
  Result := FParticipants.Contains(AParticipant);
end;

procedure TAtlasCompileEvents.Add(AParticipant: TAtlasCompileParticipant);
begin
  FParticipants.Add(AParticipant);
end;

procedure TAtlasCompileEvents.Remove(AParticipant: TAtlasCompileParticipant);
begin
  if (AParticipant = nil) or not FParticipants.Contains(AParticipant) then
  begin
    Exit;
  end;
  FParticipants.Extract(AParticipant);
  if FDispatching > 0 then
  begin
    FRetired.Add(AParticipant);
  end
  else
  begin
    AParticipant.Free;
  end;
end;

procedure TAtlasCompileEvents.GroupStarted(AKind: TAtlasCompileKind);
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
begin
  // Ein neuer Gruppenlauf ersetzt einen nicht beendeten (z. B. Hintergrund-Compile ohne Ende).
  FInGroup := True;
  FGroupStarted := Now_;
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if IsLive(mParticipant) then
      begin
        Guard(mParticipant.ClassName, procedure begin mParticipant.GroupStarted(AKind); end);
      end;
    end;
  finally
    LeaveDispatch;
  end;
  Notify('atlas/compileStarted', TJSONObject.Create.AddPair('group', TJSONBool.Create(True))
    .AddPair('kind', KindText(AKind)));
end;

procedure TAtlasCompileEvents.GroupFinished(ASucceeded: Boolean);
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
  mDuration: Int64;
begin
  if not FInGroup then
  begin
    Exit;
  end;
  FInGroup := False;
  mDuration := Now_ - FGroupStarted;
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if IsLive(mParticipant) then
      begin
        Guard(mParticipant.ClassName, procedure begin mParticipant.GroupFinished(ASucceeded, mDuration); end);
      end;
    end;
  finally
    LeaveDispatch;
  end;
  Notify('atlas/compileFinished', TJSONObject.Create.AddPair('group', TJSONBool.Create(True))
    .AddPair('success', TJSONBool.Create(ASucceeded)).AddPair('durationMs', TJSONNumber.Create(mDuration)));
end;

function ProjectJson(const AProject: TAtlasCompileProject): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AProject.FileName);
  Result.AddPair('kind', TAtlasCompileEvents.KindText(AProject.Kind));
  Result.AddPair('configuration', AProject.Configuration);
  Result.AddPair('platform', AProject.Platform);
  if AProject.OutputFile <> '' then
  begin
    Result.AddPair('output', AProject.OutputFile);
  end;
  if AProject.Background then
  begin
    Result.AddPair('background', TJSONBool.Create(True));
  end;
  if AProject.RequestedBy <> '' then
  begin
    Result.AddPair('requestedBy', AProject.RequestedBy);
  end;
end;

class function TAtlasCompileEvents.KeyOf(const AFileName: string): string;
begin
  Result := UpperCase(AFileName);
end;

procedure TAtlasCompileEvents.CollectStep(AParticipant: TAtlasCompileParticipant;
  const AProject: TAtlasCompileProject; ARan, ACancelled: Boolean; AElapsedMs: Int64; const AReason: string;
  var ASteps: TAtlasBuildSteps);
var
  mStep: TAtlasBuildStep;
  mReported: Boolean;
begin
  mStep := Default(TAtlasBuildStep);
  mReported := False;
  Guard(AParticipant.ClassName, procedure begin mReported := AParticipant.StepReport(AProject, ARan, mStep); end);
  if not mReported then
  begin
    // Ein Teilnehmer ohne Schritt, der abbricht, soll im Ablauf nicht fehlen.
    if not ACancelled then
    begin
      Exit;
    end;
    mStep := TAtlasBuildStep.Make('other', '', TAtlasBuildStepResult.Cancelled, AReason);
  end;
  if not ARan then
  begin
    mStep.Result := TAtlasBuildStepResult.Skipped;
    mStep.DurationMs := -1;
  end
  else if ACancelled then
  begin
    mStep.Result := TAtlasBuildStepResult.Cancelled;
  end;
  if ARan and (mStep.DurationMs < 0) then
  begin
    mStep.DurationMs := AElapsedMs;
  end;
  ASteps := ASteps + [mStep];
end;

function TAtlasCompileEvents.AskParticipants(const AInfo: TAtlasCompileProject; out AReason: string;
  out ASteps: TAtlasBuildSteps): Boolean;
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
  mCancel: Boolean;
  mReason: string;
  mStarted: Int64;
begin
  AReason := '';
  ASteps := nil;
  Result := False;
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if not IsLive(mParticipant) then
      begin
        Continue;
      end;
      if Result then
      begin
        // Nach einem Abbruch wird niemand mehr gefragt; er nennt nur, was nicht lief.
        CollectStep(mParticipant, AInfo, False, False, 0, '', ASteps);
        Continue;
      end;
      mCancel := False;
      mReason := '';
      mStarted := Now_;
      Guard(mParticipant.ClassName, procedure begin mCancel := mParticipant.CancelCompile(AInfo, mReason); end);
      CollectStep(mParticipant, AInfo, True, mCancel, Now_ - mStarted, mReason, ASteps);
      if mCancel then
      begin
        AReason := Format('%s: %s', [ExtractFileName(AInfo.FileName), mReason]);
        Result := True;
      end;
    end;
  finally
    LeaveDispatch;
  end;
end;

procedure TAtlasCompileEvents.RecordCancel(const AInfo: TAtlasCompileProject; const AReason: string;
  var ASteps: TAtlasBuildSteps);
var
  mParams: TJSONObject;
begin
  ASteps := ASteps +
    [TAtlasBuildStep.Make(TAtlasBuildStepList.cCompileId, 'Compile', TAtlasBuildStepResult.Skipped, '')];
  FPending.Remove(KeyOf(AInfo.FileName));
  FRuns.AddOrSetValue(KeyOf(AInfo.FileName), ASteps);
  mParams := ProjectJson(AInfo);
  mParams.AddPair('success', TJSONBool.Create(False));
  mParams.AddPair('cancelled', TJSONBool.Create(True));
  mParams.AddPair('reason', AReason);
  mParams.AddPair('durationMs', TJSONNumber.Create(0));
  mParams.AddPair('steps', TAtlasBuildStepList.ToJson(ASteps));
  Notify('atlas/compileFinished', mParams);
end;

function TAtlasCompileEvents.BeforeCompile(const AProject: TAtlasCompileProject; AIsCodeInsight: Boolean;
  out AReason: string): Boolean;
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
  mText: string;
  mInfo: TAtlasCompileProject;
  mSteps: TAtlasBuildSteps;
begin
  AReason := '';
  Result := False;
  if AIsCodeInsight then
  begin
    FCodeInsightStarted := Now_;
    Inc(FCodeInsightCount);
    Exit;
  end;
  // Wie ProjectStarted: Hintergrundprüfung (#548) und Auftraggeber (#261) gelten schon hier.
  mInfo := AProject;
  mInfo.Background := FBackground;
  mInfo.RequestedBy := FRequestedBy;
  Result := AskParticipants(mInfo, AReason, mSteps);
  if not Result then
  begin
    FPending.AddOrSetValue(KeyOf(AProject.FileName), mSteps);
    Exit;
  end;
  mText := AReason;
  RecordCancel(mInfo, mText, mSteps);
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if IsLive(mParticipant) then
      begin
        Guard(mParticipant.ClassName, procedure begin mParticipant.CompileCancelled(mInfo, mText); end);
      end;
    end;
  finally
    LeaveDispatch;
  end;
end;

procedure TAtlasCompileEvents.CodeInsightFinished;
begin
  if FCodeInsightStarted <> 0 then
  begin
    Inc(FCodeInsightMs, Now_ - FCodeInsightStarted);
  end;
  FCodeInsightStarted := 0;
end;

class function TAtlasCompileEvents.KindText(AKind: TAtlasCompileKind): string;
const
  cTexts: array[TAtlasCompileKind] of string = ('make', 'build', 'check', 'makeUnit', 'clean', 'link');
begin
  Result := cTexts[AKind];
end;

function TAtlasCompileEvents.Compiling: Boolean;
var
  mRunning: TRunning;
begin
  Result := False;
  for mRunning in FRunning do
  begin
    if not mRunning.Project.Background then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasCompileEvents.FinishedSteps(const AFileName: string; ASucceeded: Boolean;
  ADurationMs: Int64): TAtlasBuildSteps;
var
  mResult: TAtlasBuildStepResult;
begin
  Result := nil;
  FPending.TryGetValue(KeyOf(AFileName), Result);
  FPending.Remove(KeyOf(AFileName));
  mResult := TAtlasBuildStepResult.Passed;
  if not ASucceeded then
  begin
    mResult := TAtlasBuildStepResult.Finding;
  end;
  Result := Result +
    [TAtlasBuildStep.Make(TAtlasBuildStepList.cCompileId, 'Compile', mResult, '').Took(ADurationMs)];
  FRuns.AddOrSetValue(KeyOf(AFileName), Result);
end;

function TAtlasCompileEvents.StepsOf(const AFileName: string): TAtlasBuildSteps;
begin
  Result := nil;
  FRuns.TryGetValue(KeyOf(AFileName), Result);
end;

procedure TAtlasCompileEvents.AddStep(const AFileName: string; const AStep: TAtlasBuildStep);
var
  mSteps: TAtlasBuildSteps;
begin
  mSteps := StepsOf(AFileName);
  FRuns.AddOrSetValue(KeyOf(AFileName), mSteps + [AStep]);
end;

procedure TAtlasCompileEvents.ProjectStarted(const AProject: TAtlasCompileProject);
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
  mRunning: TRunning;
begin
  if (AProject.FileName = '') or (RunningIndex(AProject.FileName) >= 0) then
  begin
    Exit;
  end;
  mRunning.Project := AProject;
  mRunning.Project.Background := FBackground;
  mRunning.Project.RequestedBy := FRequestedBy;
  mRunning.Started := Now_;
  FRunning.Add(mRunning);
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if IsLive(mParticipant) then
      begin
        Guard(mParticipant.ClassName, procedure begin mParticipant.ProjectStarted(mRunning.Project); end);
      end;
    end;
  finally
    LeaveDispatch;
  end;
  Notify('atlas/compileStarted', ProjectJson(mRunning.Project));
end;

procedure TAtlasCompileEvents.ProjectFinished(const AFileName: string; ASucceeded: Boolean);
var
  mParticipants: TArray<TAtlasCompileParticipant>;
  mParticipant: TAtlasCompileParticipant;
  mIndex: Integer;
  mRunning: TRunning;
  mDuration: Int64;
  mParams: TJSONObject;
  mSteps: TAtlasBuildSteps;
begin
  mIndex := RunningIndex(AFileName);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mRunning := FRunning[mIndex];
  FRunning.Delete(mIndex);
  mDuration := Now_ - mRunning.Started;
  mSteps := FinishedSteps(mRunning.Project.FileName, ASucceeded, mDuration);
  mParticipants := EnterDispatch;
  try
    for mParticipant in mParticipants do
    begin
      if IsLive(mParticipant) then
      begin
        Guard(mParticipant.ClassName,
          procedure
          begin
            mParticipant.ProjectFinished(mRunning.Project, ASucceeded, mDuration);
          end);
      end;
    end;
  finally
    LeaveDispatch;
  end;
  mParams := ProjectJson(mRunning.Project);
  mParams.AddPair('success', TJSONBool.Create(ASucceeded));
  mParams.AddPair('durationMs', TJSONNumber.Create(mDuration));
  mParams.AddPair('steps', TAtlasBuildStepList.ToJson(mSteps));
  Notify('atlas/compileFinished', mParams);
end;

end.