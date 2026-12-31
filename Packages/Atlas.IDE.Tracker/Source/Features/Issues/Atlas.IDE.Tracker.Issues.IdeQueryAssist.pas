/// <summary>Hilfe beim Tippen von Abfragen in der IDE (#2438): fragt den Anbieter im Hintergrund.</summary>
/// <remarks>
/// Setzt IAtlasQueryAssist für die Eingabefelder und die Befehlspalette um.
/// - Höchstens eine Anfrage läuft; die nächste und Cancel brechen sie ab
///   (IAtlasCiCancel), ihre Antwort zählt nicht mehr (Generation). Entprellt
///   wird im Feld bzw. in der Palette.
/// - Je Anfrage ein neuer Transport mit dem Token aus dem Anmeldespeicher, ohne
///   Dialog. Ohne Token fragt YouTrack nicht; GitHub antwortet ohne Netz.
/// - Die letzten Antworten bleiben eine Minute: Rücktaste und neu getippt
///   braucht kein Netz.
/// - Fehler sieht der Benutzer nicht. Nach einem Fehler der Anmeldung, des
///   Netzes oder des Servers ruht dieser Server eine Minute, damit Tippen ohne
///   Verbindung nicht dauernd fragt. Eine abgelehnte Abfrage pausiert nichts.
/// - Protokoll anonym: Anbieter und Fehlerart, nie Text oder Adresse.</remarks>
unit Atlas.IDE.Tracker.Issues.IdeQueryAssist;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.IssueContext;

type
  /// <summary>Führt AWork aus.</summary>
  TAtlasQueryAssistStart = reference to procedure(const AWork: TProc);

  /// <summary>Was die Hilfe von außen braucht; die Shell setzt es.</summary>
  TAtlasQueryAssistHooks = record
    /// <summary>Anbieter zum Namen ("youtrack"); nil bei fremden.</summary>
    Provider: TAtlasIssuePreviewProviderHook;
    /// <summary>Neuer Transport mit dem Token aus dem Anmeldespeicher, ohne Dialog; nil ohne Token.</summary>
    Transport: TAtlasIssuePreviewTransportHook;
    /// <summary>Startet eine Anfrage; nil = im Hintergrundthread (Tests: ohne Thread).</summary>
    Start: TAtlasQueryAssistStart;
  end;

  /// <summary>Vorschläge und Fehlerstellen für Eingabefelder; eine Anfrage zur Zeit.</summary>
  TAtlasIdeQueryAssist = class(TInterfacedObject, IAtlasQueryAssist)
  public const
    /// <summary>Zeitgrenze einer Anfrage.</summary>
    cTimeoutMs = 5000;
    /// <summary>So viele Antworten bleiben höchstens gemerkt.</summary>
    cMaxRemembered = 50;
    /// <summary>So lange gilt eine gemerkte Antwort.</summary>
    cRememberMs = 60000;
    /// <summary>So lange ruht ein Server nach einem Fehler.</summary>
    cPauseMs = 60000;
  private type
    /// <summary>Eine Anfrage, wie sie in den Hintergrund geht.</summary>
    TAssistJob = record
      /// <summary>Zählt nur, solange sie der des Objekts gleicht.</summary>
      Generation: Integer;
      /// <summary>Anbieter des Trackers.</summary>
      Provider: IAtlasTrackerProvider;
      /// <summary>Seine Hilfe beim Tippen.</summary>
      Assist: IAtlasTrackerQueryAssist;
      /// <summary>Tracker und Projekt.</summary>
      Target: TAtlasTrackerTarget;
      /// <summary>Transport nur dieser Anfrage; nil ohne Token.</summary>
      Transport: IAtlasCiTransport;
      /// <summary>Text der Abfrage.</summary>
      Text: string;
      /// <summary>Einfügemarke, ab 0.</summary>
      Caret: Integer;
      /// <summary>Empfänger der Antwort.</summary>
      Done: TAtlasQueryAnswerProc;
    end;
    /// <summary>Gemerkte Antwort.</summary>
    TRemembered = record
      /// <summary>Antwort des Anbieters.</summary>
      Answer: TAtlasQueryAnswer;
      /// <summary>Wann sie kam (TAtlasTicks).</summary>
      Tick: UInt64;
    end;
  private
    /// <summary>Anbieter, Transport und Start.</summary>
    FHooks: TAtlasQueryAssistHooks;
    /// <summary>Stop war da: Es geht nichts mehr hinaus und kommt nichts mehr an.</summary>
    FStopped: Boolean;
    /// <summary>Generation der laufenden Anfrage.</summary>
    FGeneration: Integer;
    /// <summary>Bricht die laufende Anfrage ab; nil ohne.</summary>
    FCancel: IAtlasCiCancel;
    /// <summary>Hintergrundthreads.</summary>
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Letzte Antworten je Tracker, Text und Einfügemarke.</summary>
    FAnswers: TDictionary<string, TRemembered>;
    /// <summary>Zeitpunkt des letzten Fehlers je Server.</summary>
    FFailed: TDictionary<string, UInt64>;
    /// <summary>Gemerkte Antwort zu AKey, solange sie gilt.</summary>
    function Recall(const AKey: string; out AAnswer: TAtlasQueryAnswer): Boolean;
    /// <summary>Merkt AAnswer zu AKey; ist die Ablage voll, beginnt sie von vorn.</summary>
    procedure Remember(const AKey: string; const AAnswer: TAtlasQueryAnswer);
    /// <summary>Ruht der Server von ATarget nach einem Fehler?</summary>
    function Paused(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Schickt AJob in den Hintergrund.</summary>
    procedure Launch(const AJob: TAssistJob);
    /// <summary>Arbeit des Hintergrundthreads; die Antwort geht über den Hauptthread an Answered, solange AKeep
    /// das Objekt hält.</summary>
    function Worker(const AKeep: IInterface; const AJob: TAssistJob): TProc;
    /// <summary>Antwort AAnswer auf AJob merken und weitergeben bzw. den Server nach AError ruhen lassen, wenn sie
    /// noch zählt.</summary>
    procedure Answered(const AJob: TAssistJob; const AAnswer: TAtlasQueryAnswer; AError: TAtlasCiFetchError);
  public
    /// <summary>Hilfe über AHooks.</summary>
    constructor Create(const AHooks: TAtlasQueryAssistHooks);
    /// <summary>Hält an und gibt die Ablagen frei.</summary>
    destructor Destroy; override;
    { IAtlasQueryAssist }
    /// <inheritdoc/>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
      const ADone: TAtlasQueryAnswerProc);
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>AAssist für ein Eingabefeld; nil mit issues.queryAssist aus.</summary>
    class function Offered(const AAssist: IAtlasQueryAssist): IAtlasQueryAssist; static;
    /// <summary>Beim Abmelden des Moduls: abbrechen, kurz auf Threads warten, Haken lösen; danach wirkungslos.
    /// </summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.RequestCancel,
  Atlas.IDE.Tracker.Issues.Settings;

/// <summary>Schlüssel der Ablage: Tracker, Projekt, Einfügemarke und Text.</summary>
function QuestionKey(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer): string;
begin
  // Groß- und Kleinschreibung zählt: Die Antwort gehört zum genauen Text.
  Result := string.Join(#10, TArray<string>.Create(ATarget.Provider, ATarget.Url, ATarget.Project,
    IntToStr(ACaret), AText));
end;

/// <summary>Lässt AError den Server ruhen? Eine abgelehnte Abfrage liegt am Text, ein Abbruch am Benutzer.
/// </summary>
function PausesServer(AError: TAtlasCiFetchError): Boolean;
begin
  Result := (AError <> TAtlasCiFetchError.None) and (AError <> TAtlasCiFetchError.Invalid) and
    (AError <> TAtlasCiFetchError.Cancelled);
end;

{ TAtlasIdeQueryAssist }

constructor TAtlasIdeQueryAssist.Create(const AHooks: TAtlasQueryAssistHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FAnswers := TDictionary<string, TRemembered>.Create;
  FFailed := TDictionary<string, UInt64>.Create;
end;

destructor TAtlasIdeQueryAssist.Destroy;
begin
  Stop;
  FFailed.Free;
  FAnswers.Free;
  FWorkers.Free;
  inherited;
end;

function TAtlasIdeQueryAssist.Recall(const AKey: string; out AAnswer: TAtlasQueryAnswer): Boolean;
var
  mEntry: TRemembered;
begin
  Result := FAnswers.TryGetValue(AKey, mEntry) and (TAtlasTicks.Since(mEntry.Tick) < cRememberMs);
  if Result then
  begin
    AAnswer := mEntry.Answer;
  end;
end;

procedure TAtlasIdeQueryAssist.Remember(const AKey: string; const AAnswer: TAtlasQueryAnswer);
var
  mEntry: TRemembered;
begin
  if FAnswers.Count >= cMaxRemembered then
  begin
    FAnswers.Clear;
  end;
  mEntry.Answer := AAnswer;
  mEntry.Tick := TAtlasTicks.Now;
  FAnswers.AddOrSetValue(AKey, mEntry);
end;

function TAtlasIdeQueryAssist.Paused(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mTick: UInt64;
begin
  Result := FFailed.TryGetValue(ATarget.Server, mTick) and (TAtlasTicks.Since(mTick) < cPauseMs);
end;

procedure TAtlasIdeQueryAssist.Ask(const ATarget: TAtlasTrackerTarget; const AText: string; ACaret: Integer;
  const ADone: TAtlasQueryAnswerProc);
var
  mJob: TAssistJob;
  mAnswer: TAtlasQueryAnswer;
begin
  Cancel;
  if FStopped or not Assigned(ADone) then
  begin
    Exit;
  end;
  if Recall(QuestionKey(ATarget, AText, ACaret), mAnswer) then
  begin
    ADone(mAnswer);
    Exit;
  end;
  mJob := Default(TAssistJob);
  if Assigned(FHooks.Provider) and not Paused(ATarget) then
  begin
    mJob.Provider := FHooks.Provider(ATarget.Provider);
  end;
  if not Supports(mJob.Provider, IAtlasTrackerQueryAssist, mJob.Assist) then
  begin
    Exit;
  end;
  mJob.Generation := FGeneration;
  mJob.Target := ATarget;
  mJob.Text := AText;
  mJob.Caret := ACaret;
  mJob.Done := ADone;
  Launch(mJob);
end;

procedure TAtlasIdeQueryAssist.Launch(const AJob: TAssistJob);
var
  mJob: TAssistJob;
begin
  FWorkers.Release(False);
  mJob := AJob;
  if Assigned(FHooks.Transport) then
  begin
    // Er entsteht hier, damit die nächste Eingabe ihn abbrechen kann; das Token liest er ohne Dialog.
    mJob.Transport := FHooks.Transport(AJob.Provider, AJob.Target);
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  if Assigned(FHooks.Start) then
  begin
    FHooks.Start(Worker(Self, mJob));
  end
  else
  begin
    FWorkers.Start(TThread.CreateAnonymousThread(Worker(Self, mJob)));
  end;
end;

function TAtlasIdeQueryAssist.Worker(const AKeep: IInterface; const AJob: TAssistJob): TProc;
var
  mJob: TAssistJob;
  mKeep: IInterface;
  mOwner: TAtlasIdeQueryAssist;
begin
  // Eigene Routine: Die anonyme Methode hält nur diese Werte.
  mJob := AJob;
  mKeep := AKeep;
  mOwner := Self;
  Result :=
    procedure
    var
      mAnswer: TAtlasQueryAnswer;
      mError: TAtlasCiFetchError;
    begin
      mAnswer := TAtlasQueryAnswer.None(mJob.Text, mJob.Caret);
      try
        if mJob.Assist.AssistQuery(TAtlasTrackerCall.Create(mJob.Target, mJob.Transport, cTimeoutMs), mJob.Text,
          mJob.Caret, mAnswer, mError) then
        begin
          mError := TAtlasCiFetchError.None;
        end
        else if mError = TAtlasCiFetchError.None then
        begin
          mError := TAtlasCiFetchError.Invalid;
        end;
      except
        // Kein Dialog, kein Fehler an die IDE: als Netzfehler werten.
        on E: Exception do
        begin
          mError := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Abfrage-Hilfe: Anfrage mit ' + E.ClassName + ' abgebrochen'); // german-ok: Protokoll
        end;
      end;
      mJob.Transport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            mOwner.Answered(mJob, mAnswer, mError);
          end;
        end);
    end;
end;

procedure TAtlasIdeQueryAssist.Answered(const AJob: TAssistJob; const AAnswer: TAtlasQueryAnswer;
  AError: TAtlasCiFetchError);
begin
  FWorkers.Release(False);
  // Neuere Eingabe, abgebrochen oder angehalten: Diese Antwort zählt nicht.
  if FStopped or (AJob.Generation <> FGeneration) then
  begin
    Exit;
  end;
  FCancel := nil;
  if AError <> TAtlasCiFetchError.None then
  begin
    TAtlasGuard.Log(Format('Abfrage-Hilfe %s: %s', [AJob.Target.Provider, TAtlasCiBuild.ErrorKey(AError)]));
    if PausesServer(AError) then
    begin
      FFailed.AddOrSetValue(AJob.Target.Server, TAtlasTicks.Now);
    end;
    Exit;
  end;
  Remember(QuestionKey(AJob.Target, AJob.Text, AJob.Caret), AAnswer);
  AJob.Done(AAnswer);
end;

procedure TAtlasIdeQueryAssist.Cancel;
begin
  // Die Antwort einer abgebrochenen Anfrage zählt nicht mehr (Generation).
  Inc(FGeneration);
  TAtlasRequestCancel.Drop(FCancel);
end;

class function TAtlasIdeQueryAssist.Offered(const AAssist: IAtlasQueryAssist): IAtlasQueryAssist;
begin
  Result := nil;
  if TAtlasTrackerIssuesSettings.Current.IssuesQueryAssist then
  begin
    Result := AAssist;
  end;
end;

procedure TAtlasIdeQueryAssist.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  Cancel;
  FWorkers.Release(True);
  FHooks := Default(TAtlasQueryAssistHooks);
end;

end.
