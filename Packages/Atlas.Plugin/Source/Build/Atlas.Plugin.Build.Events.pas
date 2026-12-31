/// <summary>Compile-Ereignisse der IDE: Dauer messen, an die Teilnehmer verteilen und an den Server melden.</summary>
/// <remarks>
/// Compile-Ereignisse der IDE (#527), ohne Open Tools API: Die IDE-Schicht
/// meldet Beginn und Ende von Gruppenlauf und Projekten, der Dienst misst die
/// Dauer, verteilt die Ereignisse an die Teilnehmer und sendet sie als
/// atlas/compileStarted bzw. atlas/compileFinished an den Server.
///
/// - Vor dem Compile fragt BeforeCompile alle Teilnehmer, ob abgebrochen
///   werden soll; der erste Grund gewinnt. Die Teilnehmer sehen dabei schon
///   Background und RequestedBy des beginnenden Laufs (Release-Wächter #533);
///   nach einem Abbruch erfahren alle über CompileCancelled davon (Läufer #261,
///   Schnellaktion „Öffnen und bauen“ #764).
/// - Hintergrund-Kompilierungen der Code Insight zählen nur mit (Anzahl,
///   Dauer); sie lösen keine Teilnehmer und keine Abbrüche aus.
/// - Ein Projekt, das schon läuft, beginnt nicht noch einmal (zwei Notifier
///   der IDE melden denselben Lauf).
/// - Ausnahmen eines Teilnehmers gehen ins Protokoll; der Build und die
///   übrigen Teilnehmer laufen weiter.
/// - Remove meldet einen Teilnehmer ab und gibt ihn frei (Module, #1455:
///   nach dem Abmelden erreicht ihn kein Ereignis mehr). Während einer
///   Verteilung bekommt er keine weiteren Aufrufe und wird danach frei.
/// - Schritte (#2302): Nach seinem CancelCompile darf jeder Teilnehmer einen Schritt zurückmelden (StepReport);
///   die Ereignisse messen dessen Dauer, fragen nach einem Abbruch die übrigen nach „nicht gelaufen“, ergänzen den
///   Compile und merken den Ablauf je Projekt (StepsOf). atlas/compileFinished trägt ihn als steps; ein Abbruch vor
///   dem Compile meldet sich ebenfalls als atlas/compileFinished mit cancelled und reason.
/// </remarks>
unit Atlas.Plugin.Build.Events;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Steps;

type
  TAtlasCompileKind = Atlas.Plugin.Build.Contract.TAtlasCompileKind;

  TAtlasCompileProject = Atlas.Plugin.Build.Contract.TAtlasCompileProject;

  TAtlasBuildStep = Atlas.Plugin.Build.Steps.TAtlasBuildStep;

  TAtlasBuildStepResult = Atlas.Plugin.Build.Steps.TAtlasBuildStepResult;

  TAtlasBuildSteps = Atlas.Plugin.Build.Steps.TAtlasBuildSteps;

  /// <summary>Teilnehmer an den Compile-Ereignissen, der nur überschreibt, was er braucht: Alle Methoden sind
  /// leer.</summary>
  TAtlasCompileParticipant = class(TInterfacedObject, IAtlasCompileParticipant)
  public
    /// <summary>Ein Gruppenlauf der Art AKind beginnt.</summary>
    procedure GroupStarted(AKind: TAtlasCompileKind); virtual;
    /// <summary>Ein Gruppenlauf ist zu Ende: ASucceeded und Dauer ADurationMs.</summary>
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); virtual;
    /// <summary>True bricht den Compile ab; AReason erscheint im Meldungsfenster.</summary>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; virtual;
    /// <summary>Ein Teilnehmer hat den Compile von AProject abgebrochen; AReason wie im Meldungsfenster.</summary>
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); virtual;
    /// <summary>Der Compile von AProject beginnt.</summary>
    procedure ProjectStarted(const AProject: TAtlasCompileProject); virtual;
    /// <summary>Der Compile von AProject ist zu Ende: ASucceeded und Dauer ADurationMs.</summary>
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

  /// <summary>Verteilung der Ereignisse an die Teilnehmer in AParticipants (die Liste hält sie). Wer sich
  /// während einer Verteilung abmeldet, bekommt keine weiteren Aufrufe und wird erst nach deren Ende freigegeben.
  /// </summary>
  TAtlasCompileDispatch = class
  private
    FParticipants: TList<IAtlasCompileParticipant>;
    /// <summary>Während einer Verteilung abgemeldet; frei nach deren Ende.</summary>
    FRetired: TList<IAtlasCompileParticipant>;
    FDispatching: Integer;
  public
    /// <summary>Verteilung über AParticipants; die Liste hält die Teilnehmer und gehört dem Aufrufer.</summary>
    constructor Create(AParticipants: TList<IAtlasCompileParticipant>);
    destructor Destroy; override;
    /// <summary>Teilnehmer zu Beginn einer Verteilung; mit Leave paaren.</summary>
    function Enter: TArray<IAtlasCompileParticipant>;
    /// <summary>Ende einer Verteilung (Gegenstück zu Enter); danach werden abgemeldete Teilnehmer
    /// freigegeben.</summary>
    procedure Leave;
    /// <summary>Ist AParticipant (noch) angemeldet?</summary>
    function IsLive(const AParticipant: IAtlasCompileParticipant): Boolean;
    /// <summary>AParticipant aus der Liste nehmen und loslassen (nach der Verteilung); unbekannte: nichts.</summary>
    procedure Retire(AParticipant: IAtlasCompileParticipant);
  end;

  TAtlasCompileEvents = class
  private type
    TRunning = record
      Project: TAtlasCompileProject;
      Started: Int64;
    end;
  private
    FParticipants: TList<IAtlasCompileParticipant>;
    FDispatch: TAtlasCompileDispatch;
    FRunning: TList<TRunning>;
    /// <summary>Schritte vor dem Compile und Ablauf des letzten Builds je Projekt.</summary>
    FRunLog: TAtlasBuildRunLog;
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
    /// <summary>Jetzt in ms nach der Uhr der Ereignisse.</summary>
    function Now_: Int64;
    /// <summary>Index des laufenden Projekts AFileName; -1 ohne.</summary>
    function RunningIndex(const AFileName: string): Integer;
    /// <summary>AParams als Benachrichtigung AMethod an den Server senden (OnNotify); ohne OnNotify
    /// freigeben.</summary>
    procedure Notify(const AMethod: string; AParams: TJSONObject);
    /// <summary>AAction ausführen; eine Ausnahme kommt mit AWhat ins Protokoll statt nach außen.</summary>
    procedure Guard(const AWhat: string; const AAction: TProc);
    /// <summary>Fragt alle lebenden Teilnehmer, ob abgebrochen werden soll, und nach ihren Schritten; True = einer hat
    /// abgebrochen (AReason mit Projektname). ASteps ist der Ablauf bis dahin, danach „nicht gelaufen“.</summary>
    function AskParticipants(const AInfo: TAtlasCompileProject; out AReason: string;
      out ASteps: TAtlasBuildSteps): Boolean;
  public
    /// <summary>Mit der Uhr AClock; nil = monotone Uhr des Systems.</summary>
    constructor Create(const AClock: TAtlasClockFunc); overload;
    /// <summary>Wie oben mit AClock = nil.</summary>
    constructor Create; overload;
    destructor Destroy; override;
    /// <summary>AParticipant anmelden; der Dienst hält ihn bis Remove oder bis zu seinem eigenen Ende.</summary>
    procedure Add(AParticipant: IAtlasCompileParticipant);
    /// <summary>AParticipant abmelden und loslassen; unbekannte Teilnehmer: nichts.</summary>
    procedure Remove(AParticipant: IAtlasCompileParticipant);
    /// <summary>Ein Gruppenlauf der Art AKind beginnt; an die Teilnehmer weitergeben.</summary>
    procedure GroupStarted(AKind: TAtlasCompileKind);
    /// <summary>Der Gruppenlauf ist zu Ende; Dauer messen und an die Teilnehmer weitergeben.</summary>
    procedure GroupFinished(ASucceeded: Boolean);
    /// <summary>Vor einem Compile: True = abbrechen, AReason nennt den Grund. Code Insight bricht nie ab.</summary>
    function BeforeCompile(const AProject: TAtlasCompileProject; AIsCodeInsight: Boolean;
      out AReason: string): Boolean;
    /// <summary>Ende einer Code-Insight-Kompilierung (nur gezählt).</summary>
    procedure CodeInsightFinished;
    /// <summary>Der Compile von AProject beginnt; merken, melden und an die Teilnehmer weitergeben.</summary>
    procedure ProjectStarted(const AProject: TAtlasCompileProject);
    /// <summary>Der Compile von AFileName ist zu Ende; Dauer und Schritte an Teilnehmer und Server melden.</summary>
    procedure ProjectFinished(const AFileName: string; ASucceeded: Boolean);
    /// <summary>Art AKind als Text für den Server.</summary>
    class function KindText(AKind: TAtlasCompileKind): string; static;
    /// <summary>Läuft gerade ein Projekt, das nicht Atlas' eigene Hintergrundprüfung ist (Build des Benutzers oder
    /// auf Auftrag)? Für Tests im Hintergrund (#1775).</summary>
    function Compiling: Boolean;
    /// <summary>Ablauf des letzten Builds von AFileName (Schritte der Teilnehmer, dann der Compile); nil
    /// ohne.</summary>
    function StepsOf(const AFileName: string): TAtlasBuildSteps;
    /// <summary>Hängt AStep an den Ablauf des letzten Builds von AFileName (z. B. Tests nach dem Build); die
    /// Meldung an den Server ist da schon gesendet.</summary>
    procedure AddStep(const AFileName: string; const AStep: TAtlasBuildStep);
    /// <summary>Anzahl der Code-Insight-Kompilierungen.</summary>
    property CodeInsightCount: Integer read FCodeInsightCount;
    /// <summary>Gesamtdauer der Code-Insight-Kompilierungen in ms.</summary>
    property CodeInsightMs: Int64 read FCodeInsightMs;
    /// <summary>Solange True, sind beginnende Läufe Atlas-eigene Hintergrundprüfungen (#548).</summary>
    property Background: Boolean read FBackground write FBackground;
    /// <summary>Solange gesetzt, tragen beginnende Läufe diesen Auftraggeber (#261), z. B. "mcp".</summary>
    property RequestedBy: string read FRequestedBy write FRequestedBy;
    /// <summary>Senke für Benachrichtigungen an den Server (Methode und Parameter).</summary>
    property OnNotify: TAtlasNotifyProc read FOnNotify write FOnNotify;
    /// <summary>Senke für Protokollzeilen.</summary>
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
  System.Diagnostics,
  Atlas.Text.PathKeys;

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

{ TAtlasCompileDispatch }

constructor TAtlasCompileDispatch.Create(AParticipants: TList<IAtlasCompileParticipant>);
begin
  inherited Create;
  FParticipants := AParticipants;
  FRetired := TList<IAtlasCompileParticipant>.Create;
end;

destructor TAtlasCompileDispatch.Destroy;
begin
  FRetired.Free;
  inherited;
end;

function TAtlasCompileDispatch.Enter: TArray<IAtlasCompileParticipant>;
begin
  Inc(FDispatching);
  Result := FParticipants.ToArray;
end;

procedure TAtlasCompileDispatch.Leave;
begin
  Dec(FDispatching);
  if FDispatching = 0 then
  begin
    FRetired.Clear;
  end;
end;

function TAtlasCompileDispatch.IsLive(const AParticipant: IAtlasCompileParticipant): Boolean;
begin
  Result := FParticipants.Contains(AParticipant);
end;

procedure TAtlasCompileDispatch.Retire(AParticipant: IAtlasCompileParticipant);
begin
  if (AParticipant = nil) or not FParticipants.Contains(AParticipant) then
  begin
    Exit;
  end;
  if FDispatching > 0 then
  begin
    FRetired.Add(AParticipant);
  end;
  FParticipants.Remove(AParticipant);
end;

/// <summary>Klassenname des Teilnehmers für das Protokoll.</summary>
function NameOf(const AParticipant: IAtlasCompileParticipant): string;
begin
  Result := (AParticipant as TObject).ClassName;
end;

{ TAtlasCompileEvents }

constructor TAtlasCompileEvents.Create(const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FParticipants := TList<IAtlasCompileParticipant>.Create;
  FDispatch := TAtlasCompileDispatch.Create(FParticipants);
  FRunning := TList<TRunning>.Create;
  FRunLog := TAtlasBuildRunLog.Create;
  FClock := AClock;
end;

constructor TAtlasCompileEvents.Create;
begin
  Create(nil);
end;

destructor TAtlasCompileEvents.Destroy;
begin
  FRunLog.Free;
  FRunning.Free;
  FDispatch.Free;
  FParticipants.Free;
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
    if TPathKeys.Same(FRunning[Result].Project.FileName, AFileName) then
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

procedure TAtlasCompileEvents.Add(AParticipant: IAtlasCompileParticipant);
begin
  FParticipants.Add(AParticipant);
end;

procedure TAtlasCompileEvents.Remove(AParticipant: IAtlasCompileParticipant);
begin
  FDispatch.Retire(AParticipant);
end;

procedure TAtlasCompileEvents.GroupStarted(AKind: TAtlasCompileKind);
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
begin
  // Ein neuer Gruppenlauf ersetzt einen nicht beendeten (z. B. Hintergrund-Compile ohne Ende).
  FInGroup := True;
  FGroupStarted := Now_;
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if FDispatch.IsLive(mParticipant) then
      begin
        Guard(NameOf(mParticipant), procedure begin mParticipant.GroupStarted(AKind); end);
      end;
    end;
  finally
    FDispatch.Leave;
  end;
  Notify('atlas/compileStarted', TJSONObject.Create.AddPair('group', TJSONBool.Create(True))
    .AddPair('kind', KindText(AKind)));
end;

procedure TAtlasCompileEvents.GroupFinished(ASucceeded: Boolean);
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
  mDuration: Int64;
begin
  if not FInGroup then
  begin
    Exit;
  end;
  FInGroup := False;
  mDuration := Now_ - FGroupStarted;
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if FDispatch.IsLive(mParticipant) then
      begin
        Guard(NameOf(mParticipant), procedure begin mParticipant.GroupFinished(ASucceeded, mDuration); end);
      end;
    end;
  finally
    FDispatch.Leave;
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

function TAtlasCompileEvents.AskParticipants(const AInfo: TAtlasCompileProject; out AReason: string;
  out ASteps: TAtlasBuildSteps): Boolean;
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
  mCancel, mRan, mReported: Boolean;
  mReason: string;
  mStarted, mElapsed: Int64;
  mStep: TAtlasBuildStep;
begin
  AReason := '';
  ASteps := nil;
  Result := False;
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if not FDispatch.IsLive(mParticipant) then
      begin
        Continue;
      end;
      // Nach einem Abbruch wird niemand mehr gefragt; er nennt nur, was nicht lief.
      mRan := not Result;
      mCancel := False;
      mReason := '';
      mStarted := Now_;
      if mRan then
      begin
        Guard(NameOf(mParticipant), procedure begin mCancel := mParticipant.CancelCompile(AInfo, mReason); end);
      end;
      mElapsed := Now_ - mStarted;
      mStep := Default(TAtlasBuildStep);
      mReported := False;
      Guard(NameOf(mParticipant), procedure begin mReported := mParticipant.StepReport(AInfo, mRan, mStep); end);
      if mCancel and not mReported then
      begin
        // Ein Teilnehmer ohne Schritt, der abbricht, soll im Ablauf nicht fehlen.
        mStep := TAtlasBuildStep.Make('other', '', TAtlasBuildStepResult.Cancelled, mReason);
        mReported := True;
      end;
      if mReported then
      begin
        ASteps := ASteps + [TAtlasBuildStepList.Settled(mStep, mRan, mCancel, mElapsed)];
      end;
      if mCancel then
      begin
        AReason := Format('%s: %s', [ExtractFileName(AInfo.FileName), mReason]);
        Result := True;
      end;
    end;
  finally
    FDispatch.Leave;
  end;
end;

function TAtlasCompileEvents.BeforeCompile(const AProject: TAtlasCompileProject; AIsCodeInsight: Boolean;
  out AReason: string): Boolean;
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
  mText: string;
  mInfo: TAtlasCompileProject;
  mSteps: TAtlasBuildSteps;
  mParams: TJSONObject;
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
    FRunLog.Pend(AProject.FileName, mSteps);
    Exit;
  end;
  mText := AReason;
  mSteps := FRunLog.Cancelled(mInfo.FileName, mSteps);
  mParams := ProjectJson(mInfo);
  mParams.AddPair('success', TJSONBool.Create(False));
  mParams.AddPair('cancelled', TJSONBool.Create(True));
  mParams.AddPair('reason', mText);
  mParams.AddPair('durationMs', TJSONNumber.Create(0));
  mParams.AddPair('steps', TAtlasBuildStepList.ToJson(mSteps));
  Notify('atlas/compileFinished', mParams);
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if FDispatch.IsLive(mParticipant) then
      begin
        Guard(NameOf(mParticipant), procedure begin mParticipant.CompileCancelled(mInfo, mText); end);
      end;
    end;
  finally
    FDispatch.Leave;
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

function TAtlasCompileEvents.StepsOf(const AFileName: string): TAtlasBuildSteps;
begin
  Result := FRunLog.StepsOf(AFileName);
end;

procedure TAtlasCompileEvents.AddStep(const AFileName: string; const AStep: TAtlasBuildStep);
begin
  FRunLog.Add(AFileName, AStep);
end;

procedure TAtlasCompileEvents.ProjectStarted(const AProject: TAtlasCompileProject);
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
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
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if FDispatch.IsLive(mParticipant) then
      begin
        Guard(NameOf(mParticipant), procedure begin mParticipant.ProjectStarted(mRunning.Project); end);
      end;
    end;
  finally
    FDispatch.Leave;
  end;
  Notify('atlas/compileStarted', ProjectJson(mRunning.Project));
end;

procedure TAtlasCompileEvents.ProjectFinished(const AFileName: string; ASucceeded: Boolean);
var
  mParticipants: TArray<IAtlasCompileParticipant>;
  mParticipant: IAtlasCompileParticipant;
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
  mSteps := FRunLog.Finished(mRunning.Project.FileName, ASucceeded, mDuration);
  mParticipants := FDispatch.Enter;
  try
    for mParticipant in mParticipants do
    begin
      if FDispatch.IsLive(mParticipant) then
      begin
        Guard(NameOf(mParticipant),
          procedure
          begin
            mParticipant.ProjectFinished(mRunning.Project, ASucceeded, mDuration);
          end);
      end;
    end;
  finally
    FDispatch.Leave;
  end;
  mParams := ProjectJson(mRunning.Project);
  mParams.AddPair('success', TJSONBool.Create(ASucceeded));
  mParams.AddPair('durationMs', TJSONNumber.Create(mDuration));
  mParams.AddPair('steps', TAtlasBuildStepList.ToJson(mSteps));
  Notify('atlas/compileFinished', mParams);
end;

end.
