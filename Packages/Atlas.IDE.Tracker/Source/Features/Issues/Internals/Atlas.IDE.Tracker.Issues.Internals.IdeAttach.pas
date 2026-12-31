/// <summary>„An Issue anhängen …“ in der IDE: sammelt, zeigt den Dialog und sendet im Hintergrund.</summary>
/// <remarks>
/// „An Issue anhängen …“ (#1276) in der IDE: sammelt, was der Dialog anbieten
/// kann, zeigt den Dialog (IAtlasAttachDialogs) und sendet nach „Senden“ im Hintergrund.
/// - Quellen: Fenster des debuggten Prozesses (IOTAProcess.ProcessId), das
///   Formular des aktiven Moduls im Designer (Bild über GetFormImage bzw.
///   PaintTo), Logdateien aus issues.attach.logFiles ($(ProjectDir) aus dem
///   Projekt des Debuggers, sonst dem aktiven), die Debug-Notiz (#582: Ort,
///   Ausschnitt, Aufrufstapel, letzte Exception; nur bei angehaltenem
///   Programm) und der Exception-Verlauf (#517, höchstens MaxExceptions);
///   gesammelt vom Dialog (IAtlasAttachDialogs).
/// - Senden: TAtlasAttachSender.Send im Hintergrund-Thread mit TimeoutMs,
///   Rückkehr über TAtlasMainThread; Stop bricht über IAtlasCiCancel ab.
///   Eine Sendung zur Zeit.
/// - GitHub (kein Hochladen): Bilder untereinander in die Zwischenablage,
///   Hinweis „In GitHub mit Strg+V einfügen“, dann öffnet der Browser die Seite
///   des Issues (nur http/https ohne Benutzer).
/// - Temporäre Dateien unter %TEMP%\Atlas\attach\&lt;Lauf&gt;: gelöscht nach Senden
///   oder Abbrechen; Reste abgestürzter Läufe räumt Start weg.
/// - Rechte (#2437): Der Dialog fragt je Issue, was gesperrt ist (Ask.LocksOf);
///   RightsChanged meldet ihm neu gelesene.
/// - Meldungen in die Meldungsansicht; das Protokoll bleibt anonym (Anbieter,
///   Anzahl, Ergebnis, Fehlerart; nie Kennung, Adresse oder Inhalt).
/// Anbieter, Transport, Vorschläge und Projekt kommen über Hooks („Meine
/// Issues“ bzw. die Komposition).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeAttach;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Attach,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIssueAttachHooks = record
    Provider: TAtlasTrackerProviderHook;
    /// <summary>Transport mit dem Token aus dem Anmeldespeicher; nil ohne Token.</summary>
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Vorschläge „KEY Titel“ für den Dialog (etwa die Liste aus „Meine Issues“).</summary>
    Issues: TFunc<TArray<string>>;
    /// <summary>Aktives Projekt (.dproj) für $(ProjectDir); '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Report: TProc<string>;
    /// <summary>Neue Auswahl, wer den Kommentar sieht (#2436); nil ohne.</summary>
    Audience: TAtlasAudienceHook;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
  end;

  TAtlasIdeIssueAttach = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze für Hochladen und Kommentar zusammen.</summary>
    cTimeoutMs = 60000;
    /// <summary>Abstand der Bilder in der Zwischenablage (GitHub).</summary>
    cImageGap = 16;
  private
    FHooks: TAtlasIssueAttachHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FMessage: TAtlasMessageSink;
    FStarted: Boolean;
    FWorker: TAtlasWorkerSlot;
    FCancel: IAtlasCiCancel;
    FTemp: IAtlasAttachTemp;
    /// <summary>Wer den Kommentar sieht (#2436), solange der Dialog offen ist.</summary>
    FAudiences: TAtlasAudienceChoices;
    /// <summary>Bewertet die Sperren im offenen Dialog neu (#2437); nil = keiner offen.</summary>
    FRecheck: TProc;
    /// <summary>Anfrage ARequest im Hintergrund senden; ohne Arbeit nur aufräumen.</summary>
    procedure Send(const AProvider: IAtlasTrackerProvider; const ARequest: TAtlasAttachRequest);
    /// <summary>Ergebnis des Sendens melden bzw. den Rückfall anbieten und aufräumen.</summary>
    procedure Sent(const AProvider: IAtlasTrackerProvider; const ARequest: TAtlasAttachRequest;
      const AOutcome: TAtlasAttachOutcome);
    /// <summary>Rückfall ohne Hochladen: Bilder in die Zwischenablage, Hinweis, dann die Seite im Browser.</summary>
    procedure Fallback(const ARequest: TAtlasAttachRequest; const AOutcome: TAtlasAttachOutcome);
    /// <summary>Temporären Ordner des Laufs löschen.</summary>
    procedure DropTemp;
    /// <summary>Projektdatei: beim Debuggen das gestartete Projekt, sonst das aktive.</summary>
    function ProjectFile: string;
    /// <summary>Nimmt entgegen, was nach jedem Lesen der Rechte laufen soll (#2437, Ask.Watch).</summary>
    function RightsWatch: TProc<TProc>;
  public
    /// <summary>Steuerung mit den Haken AHooks. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssueAttachHooks; const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Reste früherer Läufe aufräumen.</summary>
    procedure Start;
    /// <summary>Sendung abbrechen, kurz warten, Dateien löschen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Dialog für ATarget zeigen, AKey vorgewählt ('' = keins); nach „Senden“ im Hintergrund senden.
    /// </summary>
    procedure Execute(const ATarget: TAtlasTrackerTarget; const AKey: string); overload;
    /// <summary>Wie oben, mit weiteren Dateien, vorgewählt (etwa die eines Absturzfalls, #1355).</summary>
    procedure Execute(const ATarget: TAtlasTrackerTarget; const AKey: string;
      const AExtra: TArray<TAtlasAttachFile>); overload;
    /// <summary>Rechte im Tracker gelesen (#2437): Der offene Dialog bewertet seine Sperren neu.</summary>
    procedure RightsChanged;
    /// <summary>Läuft eine Sendung?</summary>
    function Busy: Boolean;
    /// <summary>issues.attach an?</summary>
    class function Active: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.AttachPlan,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Keys,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Files;

{ TAtlasIdeIssueAttach }

constructor TAtlasIdeIssueAttach.Create(const AHooks: TAtlasIssueAttachHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FMessage := TAtlasMessageSink.Create(FHooks.Report);
  FWorker := TAtlasWorkerSlot.Create(HInstance);
  FAudiences := TAtlasAudienceChoices.Create(FHooks.Audience);
end;

destructor TAtlasIdeIssueAttach.Destroy;
begin
  FWorker.Free;
  FAudiences.Free;
  DropTemp;
  inherited;
end;

procedure TAtlasIdeIssueAttach.Sent(const AProvider: IAtlasTrackerProvider; const ARequest: TAtlasAttachRequest;
  const AOutcome: TAtlasAttachOutcome);
begin
  FCancel := nil;
  FWorker.Prune;
  // Die Dateien sind gesendet bzw. gescheitert: der Ordner des Laufs geht in jedem Fall.
  DropTemp;
  TAtlasGuard.Log(TAtlasAttachPlan.SentLog(AProvider.Name, Length(ARequest.Files), AOutcome.Succeeded,
    AOutcome.Error));
  case TAtlasAttachPlan.ReportOf(AOutcome.Succeeded, AOutcome.Error, AOutcome.Uploaded, AOutcome.Commented,
    AOutcome.Fallback) of
    TAtlasAttachReport.Silent:
      ; // Abgebrochen: keine Meldung.
    TAtlasAttachReport.CommentFailed:
      FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachCommentFailed, [ARequest.Key,
        TAtlasAttachPlan.ErrorText(AOutcome, ARequest.Key)]));
    TAtlasAttachReport.Failed:
      FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachFailed, [ARequest.Key,
        TAtlasAttachPlan.ErrorText(AOutcome, ARequest.Key)]));
    TAtlasAttachReport.Fallback:
      Fallback(ARequest, AOutcome);
    TAtlasAttachReport.DoneComment:
      FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachDoneComment, [ARequest.Key,
        AOutcome.Uploaded]));
    TAtlasAttachReport.Done:
      FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachDone, [ARequest.Key, AOutcome.Uploaded]));
    TAtlasAttachReport.Commented:
      FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachCommented, [ARequest.Key]));
    TAtlasAttachReport.Nothing:
      ; // Weder Dateien noch Kommentar: nichts zu melden.
  end;
end;

procedure TAtlasIdeIssueAttach.Fallback(const ARequest: TAtlasAttachRequest; const AOutcome: TAtlasAttachOutcome);
var
  mCount: Integer;
  mText: string;
begin
  if AOutcome.Commented then
  begin
    FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachCommented, [ARequest.Key]));
  end;
  if Length(AOutcome.Images) > 0 then
  begin
    mCount := FEnvironment.Views.Attach.CopyImages(AOutcome.Images, cImageGap);
    // Erst der Hinweis, dann der Browser: Der Nutzer weiß, was er dort tun soll.
    mText := TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachPasteHint, [mCount, ARequest.Key]);
    FMessage.Say(mText);
    FEnvironment.Views.Prompts.Inform(mText);
  end;
  TAtlasIssuePreview.Browse(FEnvironment.Shell, AOutcome.Page);
end;

procedure TAtlasIdeIssueAttach.DropTemp;
begin
  if FTemp = nil then
  begin
    Exit;
  end;
  FTemp.Cleanup;
  FTemp := nil;
end;

function TAtlasIdeIssueAttach.ProjectFile: string;
begin
  // Beim Debuggen das gestartete Projekt, sonst das aktive.
  Result := FEnvironment.Views.Attach.LaunchProject;
  if (Result = '') and Assigned(FHooks.Project) then
  begin
    Result := FHooks.Project();
  end;
end;

procedure TAtlasIdeIssueAttach.Start;
begin
  if FStarted then
  begin
    Exit;
  end;
  FStarted := True;
  try
    TAtlasAttachTemp.PruneStale(FEnvironment.Files, TAtlasAttachTemp.DefaultRoot(FEnvironment.Files), Now,
      TAtlasAttachTemp.cStaleHours);
  except
    on E: Exception do
      TAtlasGuard.Log('Anhängen: Aufräumen alter Läufe mit ' + E.ClassName + ' abgebrochen');
  end;
end;

procedure TAtlasIdeIssueAttach.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  if FCancel <> nil then
  begin
    FCancel.Cancel;
  end;
  FWorker.Stop(TAtlasShutdown.cStopMs);
  DropTemp;
  FHooks := Default(TAtlasIssueAttachHooks);
  FRecheck := nil;
  FMessage.Clear;
end;

function TAtlasIdeIssueAttach.RightsWatch: TProc<TProc>;
begin
  Result :=
    procedure(ARecheck: TProc)
    begin
      FRecheck := ARecheck;
    end;
end;

procedure TAtlasIdeIssueAttach.RightsChanged;
begin
  if Assigned(FRecheck) then
  begin
    FRecheck();
  end;
end;

procedure TAtlasIdeIssueAttach.Execute(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  Execute(ATarget, AKey, nil);
end;

function TAtlasIdeIssueAttach.Busy: Boolean;
begin
  Result := FWorker.Busy;
end;

class function TAtlasIdeIssueAttach.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesAttach;
end;

/// <summary>Kennung aus einer Eingabe für den Anbieter AProvider; eigene Routine (fängt nur den Namen).</summary>
function KeyOfFor(const AProvider: string): TFunc<string, string>;
begin
  Result :=
    function(AInput: string): string
    begin
      Result := TAtlasTrackerKeys.KeyOf(AProvider, AInput);
    end;
end;

/// <summary>Was bei ATarget nach ARights gesperrt ist, je Kennung (#2437); eigene Routine (fängt nur ihre
/// Parameter).</summary>
function LocksFor(const ARights: IAtlasTrackerRights; const ATarget: TAtlasTrackerTarget;
  ACanUpload: Boolean): TFunc<string, TAtlasAttachLocks>;
begin
  Result :=
    function(AKey: string): TAtlasAttachLocks
    begin
      Result := TAtlasAttachPlan.LocksOf(ARights, ATarget, AKey, ACanUpload);
    end;
end;

/// <summary>Liest über AFiles das Ende einer Protokolldatei, höchstens TAtlasAttachLog.cMaxBytes; eigene Routine (fängt
/// nur AFiles).</summary>
function LogTailReader(const AFiles: IAtlasTrackerFiles): TAtlasAttachLogRead;
begin
  Result :=
    function(const AFileName: string; ALines: Integer; out AText: string): Boolean
    begin
      Result := TAtlasAttachLog.ReadTail(AFiles, AFileName, ALines, TAtlasAttachLog.cMaxBytes, AText);
    end;
end;

/// <summary>Öffnet über AShell eine Datei mit dem zugeordneten Programm; eigene Routine (fängt nur AShell).</summary>
function FileOpener(const AShell: IAtlasTrackerShell): TProc<string>;
begin
  Result :=
    procedure(AFileName: string)
    begin
      AShell.Open(AFileName);
    end;
end;

/// <summary>Auswahl je Kennung bei ATarget (#2436) aus AChoices.</summary>
function AudienceFor(AChoices: TAtlasAudienceChoices; const ATarget: TAtlasTrackerTarget):
  TFunc<string, IAtlasAudienceChoice>;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := ATarget;
  Result :=
    function(AKey: string): IAtlasAudienceChoice
    begin
      Result := AChoices.Choice(mTarget, AKey);
    end;
end;

/// <summary>Was der Dialog anbietet: Tracker, Vorschläge, Kennung, Protokolle, Einstellungen, weitere Dateien und
/// Rechte.</summary>
function AskOf(AOwner: TAtlasIdeIssueAttach; const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string; const AExtra: TArray<TAtlasAttachFile>): TAtlasAttachAsk;
var
  mAttach: IAtlasTrackerAttach;
begin
  Result := Default(TAtlasAttachAsk);
  Result.Tracker := AProvider.Caption;
  Result.CanUpload := Supports(AProvider, IAtlasTrackerAttach, mAttach) and mAttach.CanUpload;
  if Assigned(AOwner.FHooks.Issues) then
  begin
    Result.Issues := AOwner.FHooks.Issues();
  end;
  Result.Key := AKey;
  Result.KeyOf := KeyOfFor(ATarget.Provider);
  Result.LogFiles := TAtlasAttachLog.Candidates(AOwner.FEnvironment.Files,
    TAtlasTrackerIssuesSettings.Current.IssuesAttachLogFiles,
    AOwner.ProjectFile);
  Result.LogLines := TAtlasAttachLog.cDefaultLines;
  Result.ReadLog := LogTailReader(AOwner.FEnvironment.Files);
  Result.MaxImageWidth := TAtlasTrackerIssuesSettings.Current.IssuesAttachMaxImageWidth;
  Result.RaiseProgram := TAtlasTrackerIssuesSettings.Current.IssuesAttachRaiseProgram;
  Result.Extra := AExtra;
  Result.OpenFile := FileOpener(AOwner.FEnvironment.Shell);
  Result.Temp := AOwner.FTemp;
  Result.LocksOf := LocksFor(AOwner.FHooks.Rights, ATarget, Result.CanUpload);
  Result.Watch := AOwner.RightsWatch();
  Result.AudienceOf := AudienceFor(AOwner.FAudiences, ATarget);
end;

procedure TAtlasIdeIssueAttach.Execute(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const AExtra: TArray<TAtlasAttachFile>);
var
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mExtra: TArray<TAtlasAttachFile>;
begin
  mTarget := ATarget;
  mKey := AKey;
  mExtra := AExtra;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mProvider: IAtlasTrackerProvider;
      mAnswer: TAtlasAttachAnswer;
      mRequest: TAtlasAttachRequest;
    begin
      if not FStarted or not Active then
      begin
        Exit;
      end;
      if Busy then
      begin
        FMessage.Say(TAtlasAttachMessages.Text(TAtlasAttachMessageId.AttachBusy));
        Exit;
      end;
      mProvider := nil;
      if Assigned(FHooks.Provider) and (mTarget.Provider <> '') then
      begin
        mProvider := FHooks.Provider(mTarget.Provider);
      end;
      if (mProvider = nil) or (mTarget.Server = '') then
      begin
        FMessage.Say(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewNoTracker));
        Exit;
      end;
      DropTemp;
      FAudiences.Clear;
      FTemp := TAtlasAttachTemp.Create(TAtlasAttachTemp.DefaultRoot(FEnvironment.Files), FEnvironment.Files);
      if FEnvironment.Views.Attach.Ask(AskOf(Self, mProvider, mTarget, mKey, mExtra), mAnswer) then
      begin
        mRequest := Default(TAtlasAttachRequest);
        mRequest.Target := mTarget;
        mRequest.Key := mAnswer.Key;
        mRequest.Files := mAnswer.Files;
        mRequest.Comment := mAnswer.Comment;
        mRequest.Audience := mAnswer.Audience;
        mRequest.WithComment := mAnswer.WithComment;
        Send(mProvider, mRequest);
      end
      else
      begin
        DropTemp;
      end;
    end);
end;

/// <summary>Arbeit des Hintergrundthreads: hochladen und kommentieren; das Ergebnis geht über den Hauptthread an
/// AOwner, solange AKeep ihn hält. Eigene Routine: Die anonyme Methode hält nur ihre Parameter.</summary>
function SendWorker(AOwner: TAtlasIdeIssueAttach; const AKeep: IInterface; const AProvider: IAtlasTrackerProvider;
  const ATransport: IAtlasCiTransport; const ARequest: TAtlasAttachRequest): TProc;
var
  mKeep: IInterface;
  mTransport: IAtlasCiTransport;
begin
  mKeep := AKeep;
  mTransport := ATransport;
  Result :=
    procedure
    var
      mResult: TAtlasAttachOutcome;
    begin
      mResult := Default(TAtlasAttachOutcome);
      try
        mResult := TAtlasAttachSender.Send(AProvider, mTransport, ARequest, TAtlasIdeIssueAttach.cTimeoutMs);
      except
        // Kein Dialog aus dem Hintergrund: als Netzfehler werten.
        on E: Exception do
        begin
          mResult.Error := TAtlasCiFetchError.Network;
          TAtlasGuard.Log('Anhängen: Senden mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
      mTransport := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if (mKeep <> nil) and AOwner.FStarted then
          begin
            AOwner.Sent(AProvider, ARequest, mResult);
          end;
        end);
    end;
end;

procedure TAtlasIdeIssueAttach.Send(const AProvider: IAtlasTrackerProvider; const ARequest: TAtlasAttachRequest);
var
  mTransport: IAtlasCiTransport;
  mOutcome: TAtlasAttachOutcome;
begin
  if not TAtlasAttachPlan.HasWork(ARequest.Key, Length(ARequest.Files), ARequest.Comment) then
  begin
    DropTemp;
    Exit;
  end;
  mTransport := nil;
  if Assigned(FHooks.Transport) then
  begin
    mTransport := FHooks.Transport(AProvider, ARequest.Target);
  end;
  if mTransport = nil then
  begin
    mOutcome := Default(TAtlasAttachOutcome);
    mOutcome.Error := TAtlasCiFetchError.Unauthorized;
    Sent(AProvider, ARequest, mOutcome);
    Exit;
  end;
  if not Supports(mTransport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  FMessage.Say(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachSending, [ARequest.Key]));
  FWorker.Start(TThread.CreateAnonymousThread(SendWorker(Self, Self, AProvider, mTransport, ARequest)));
end;

end.
