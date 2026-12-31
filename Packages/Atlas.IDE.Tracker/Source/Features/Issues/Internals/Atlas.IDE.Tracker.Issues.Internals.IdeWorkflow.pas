/// <summary>Tracker nachführen in der IDE: Zustand, Zuständigkeit und Kommentar nach „Beginnen“ und beim
/// „Beenden“.</summary>
/// <remarks>
/// Tracker nachführen in der IDE (#1266):
/// - Nach „Beginnen“ (Branch angelegt, gewechselt oder Kennung gemerkt):
///   Zustand issues.startState, mit issues.assignOnStart mir zuweisen,
///   Kommentar issues.startComment; das Ergebnis als eine Zeile in der
///   Meldungsansicht, bei Fehler mit Grund (der Branch bleibt).
/// - „Beenden“: {commits} im Hintergrund über IAtlasVcsLocalWork.Outgoing,
///   dann der Dialog „ATL-123 beenden“ (IAtlasWorkflowDialogs.EndIssue) mit Benutzern
///   und Zuständen vom Tracker; geschrieben wird nur mit „Senden“.
/// - Zustandsmaschine (#2122): Bietet der Anbieter IAtlasTrackerStateRules,
///   liest „Beginnen“ zuerst die erlaubten Übergänge des Issues und löst den
///   Übergang nach issues.startState aus (TAtlasTrackerWorkflow.FitStart);
///   führt keiner dorthin, bleibt der Zustand, und die Zeile nennt die ab hier
///   erlaubten Übergänge. Nach einem Übergang liest Atlas den neuen Zustand
///   einmal (benannte Ereignisse verraten ihr Ziel nicht). Der
///   Beenden-Dialog bekommt die Regeln mit den übrigen Werten (SetRules).
/// - Sprint beim Beginnen (#2128): Ein mitgegebener Sprint geht im selben
///   Befehl wie Zustand und Zuweisung hinaus (TAtlasTrackerWrite.Sprint) und
///   steht in derselben Zeile; nach dem Schreiben lädt AWritten Board und
///   Sprint-Kachel neu.
/// - Ablauf-Reihenfolge (#2123): Mit issues.endTime und Zeiterfassung steht
///   die erfasste Zeit (Hook Time.Seconds) im Dialog, mit issues.endFields je
///   Feld eine Zeile mit Werten vom Tracker (IAtlasTrackerFields). „Senden“
///   schreibt über TAtlasTrackerEndSteps Zeit → Felder → Kommentar → Zustand
///   bzw. Übergang und hält beim ersten Fehler an; gebuchte Zeit meldet der
///   Hook Time.Booked an die Zeiterfassung (auch nach Abbrechen), damit sie
///   nicht noch einmal angeboten wird. Ohne Zeitbuchung des Anbieters bzw.
///   ohne Felder (GitHub) bleiben die Abschnitte weg.
/// - Schließgrund (#2135): Unter GitHub zeigt der Dialog den Abschnitt
///   „Abschluss“ (Request.CloseReasons); das Original eines Duplikats prüft
///   der Lauf über den Anbieter (TAtlasTrackerEndCall.Provider).
/// - Pull Request (#2136): Unter GitHub zeigt der Dialog den Abschnitt „Pull
///   Request anlegen“ (Atlas.IDE.Tracker.Issues.Internals.IdeEndPull); der Lauf pusht und legt
///   ihn vor dem Kommentar an, die Meldung nennt ihn mit Adresse.
/// - Kommentar aus der Vorschau (SendComment).
/// - Zustände und Übergänge eines Issues für „Prüfen“ (#2126, ReadStates).
/// - Zeit buchen (#1267, BookTime, TimeSettings) und eigene Buchungen lesen
///   (ReadTime) für die Zeiterfassung
///   (Atlas.IDE.Tracker.Issues.Internals.TimeTracking); unabhängig von issues.syncState.
/// - Kommentarfeld des Dialogs als Kommentar-Editor (#1278, Hook
///   Comments, Feld "end"); ohne Hook bzw. mit issues.commentEditor aus
///   ein einfaches Textfeld.
/// - Rechte (#2437, WriteRights): Was dem Benutzer am Issue fehlt, sperrt der
///   Beenden-Dialog und folgt neu gelesenen Rechten, solange er offen ist;
///   „Beginnen“ lässt den gesperrten Teil weg und nennt den Grund.
/// Nur mit issues.syncState und einem Anbieter, der IAtlasTrackerWriter
/// umsetzt (Enabled); sonst bleibt „Beenden“ die Rückfrage von „Meine Issues“.
/// Einstellungen je Verbindung (issues.connections) vor den globalen. Netz im
/// Hintergrund über TAtlasBackgroundJobs (Stop beim Entladen), je Schreiben
/// höchstens TAtlasTrackerWorkflow.cWriteTimeoutMs; nichts wird wiederholt.
/// Protokoll anonym: Anbieter, Art und Ergebnis, nie Adresse, Kennung,
/// Kommentar oder Token.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>{time} für AKey (#1267); '' ohne Zeiterfassung.</summary>
  TAtlasIdeTrackerTimeText = reference to function(const AKey: string): string;
  /// <summary>Erfasste Zeit des aktuellen Issues AKey in Sekunden (#2123); 0 ohne.</summary>
  TAtlasIdeTrackerTimeSeconds = reference to function(const AKey: string): Int64;
  /// <summary>Im Beenden-Dialog wurden ASeconds der erfassten Zeit von AKey gebucht (#2123).</summary>
  TAtlasIdeTrackerTimeBooked = reference to procedure(const AKey: string; ASeconds: Int64);

  /// <summary>Anschluss des Beenden-Dialogs an die Zeiterfassung; nil ohne.</summary>
  TAtlasIdeTrackerTimeHooks = record
    /// <summary>{time} für den Kommentar (#1267).</summary>
    Text: TAtlasIdeTrackerTimeText;
    /// <summary>Erfasste Zeit für den Abschnitt „Zeit“ (#2123).</summary>
    Seconds: TAtlasIdeTrackerTimeSeconds;
    /// <summary>Im Dialog gebuchte Zeit (#2123).</summary>
    Booked: TAtlasIdeTrackerTimeBooked;
  end;

  /// <summary>Kommentar-Editor für Feld AField zu AKey (#1278); nil mit issues.commentEditor aus.</summary>
  TAtlasIdeTrackerAssist = reference to function(const ATarget: TAtlasTrackerTarget;
    const AKey, AField: string): IAtlasCommentAssist;
  /// <summary>Was das Kommentarfeld im Beenden- und im Prüfen-Dialog dazubekommt.</summary>
  TAtlasIdeTrackerComments = record
    /// <summary>Kommentar-Editor (#1278); nil ohne.</summary>
    Assist: TAtlasIdeTrackerAssist;
    /// <summary>Neue Auswahl, wer den Kommentar sieht (#2436); nil ohne.</summary>
    Audience: TAtlasAudienceHook;
    /// <summary>Kommentar-Editor für Feld AField zu AKey; nil ohne.</summary>
    function AssistOf(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist;
    /// <summary>Auswahl, wer den Kommentar zu AKey sieht; nil ohne.</summary>
    function AudienceOf(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
  end;

  /// <summary>Hinweiszeilen beim Beenden von AKey (#2644); leer ohne.</summary>
  TAtlasIdeTrackerEndNotes = reference to function(const ATarget: TAtlasTrackerTarget; const AKey: string):
    TArray<string>;

  /// <summary>Hinweis auf offene Akzeptanzkriterien beim Beenden von AKey (#3640); Text '' ohne.</summary>
  TAtlasIdeTrackerEndAcceptance = reference to function(const ATarget: TAtlasTrackerTarget; const AKey: string):
    TAtlasTrackerEndNotice;

  /// <summary>Hinweise im Beenden-Dialog; jeder darf nil sein.</summary>
  TAtlasIdeTrackerEndHints = record
    /// <summary>Hinweise über den Schritten, etwa Punkte der Checkliste ohne Test (#2644).</summary>
    Notes: TAtlasIdeTrackerEndNotes;
    /// <summary>Offene Akzeptanzkriterien (#3640).</summary>
    Acceptance: TAtlasIdeTrackerEndAcceptance;
  end;

  /// <summary>Was „Beenden“ über das Issue weiß.</summary>
  TAtlasIdeTrackerEnd = record
    Key: string;
    Branch: string;
    /// <summary>Ordner des Projekts (Versionsverwaltung für {commits}).</summary>
    Folder: string;
    /// <summary>issues.branchBase; '' = main, sonst master.</summary>
    Base: string;
    /// <summary>Adresse des Pull Requests für {pr}; '' ohne.</summary>
    PullRequest: string;
    /// <summary>Titel des Issues für den Pull Request (#2136); '' unbekannt.</summary>
    Title: string;
    /// <summary>Wer das Issue angelegt hat (Anmeldename), für Rechte nur an eigenen Issues (#2437); '' unbekannt.
    /// </summary>
    Author: string;
    /// <summary>Angaben zum Beenden: Issue, Branch, Ordner, Basis und Pull Request.</summary>
    class function Create(const AKey, ABranch, AFolder, ABase, APullRequest: string): TAtlasIdeTrackerEnd; static;
  end;

  /// <summary>Zustände des Zustandsfeldes und Regeln eines Issues (#2122); leer, wenn nichts zu lesen war.</summary>
  TAtlasIdeTrackerStatesDone = reference to procedure(const AStates: TArray<string>;
    const ARules: TAtlasTrackerStateRules);

  /// <summary>Eigene Buchungen sind gelesen oder nicht lesbar.</summary>
  TAtlasIdeTimeReadDone = reference to procedure(const ARead: TAtlasTrackerTimeRead);

  /// <summary>Wofür „Beenden“ schreibt: Anbieter, Ziel, Issue und Ordner der Arbeitskopie (Pull Request, #2136).
  /// </summary>
  TAtlasIdeEndScope = record
    Provider: IAtlasTrackerProvider;
    Target: TAtlasTrackerTarget;
    Key: string;
    Folder: string;
  end;

  TAtlasIdeTrackerSync = class
  public const
    /// <summary>Zeitlimit je Aufruf der Versionsverwaltung für {commits}.</summary>
    cVcsTimeoutMs = 10000;
  private
    FWorker: TAtlasBackgroundJobs;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FTransport: TAtlasTrackerTransportHook;
    FMessage: TAtlasMessageSink;
    FTime: TAtlasIdeTrackerTimeHooks;
    FComments: TAtlasIdeTrackerComments;
    FEndHints: TAtlasIdeTrackerEndHints;
    /// <summary>Sperren ohne Recht (#2437); folgt dem offenen Beenden-Dialog.</summary>
    FWriteRights: TAtlasTrackerWriteRights;
    FStopped: Boolean;
    /// <summary>Beenden-Dialog zeigen; AEnded bekommt die geschriebene Änderung.</summary>
    procedure ShowEnd(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AInput: TAtlasIdeTrackerEnd; const AOptions: TAtlasTrackerSyncOptions; const ACommits: string;
      const AEnded: TProc<TAtlasTrackerWrite>);
    /// <summary>Anfrage für den Beenden-Dialog mit Vorlage, Zeit, Abschluss und Pull Request.</summary>
    function EndRequest(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AInput: TAtlasIdeTrackerEnd; const AOptions: TAtlasTrackerSyncOptions;
      const ACommits: string): TAtlasTrackerEndRequest;
    /// <summary>Ende des Dialogs: gebuchte Zeit melden und AEnded aufrufen.</summary>
    procedure Finished(const AKey: string; const AOutcome: TAtlasTrackerEndOutcome;
      const AEnded: TProc<TAtlasTrackerWrite>);
    /// <summary>Ereignis „Senden“ des Dialogs für AKey.</summary>
    function SendHandler(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey, AFolder: string): TAtlasTrackerEndSendEvent;
    /// <summary>Plan APlan im Hintergrund schreiben, ab AProgress; ADone im Hauptthread.</summary>
    procedure RunEnd(const AScope: TAtlasIdeEndScope; const APlan: TAtlasTrackerEndPlan;
      const AProgress: TAtlasTrackerEndProgress; const ADone: TAtlasTrackerEndDone);
    /// <summary>Ereignis „Dialog offen“: Kommentarfeld binden und Werte vom Tracker nachladen.</summary>
    function PrepareHandler(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey, AStateField: string; const ASession: IInterface): TAtlasEndPrepared;
    /// <summary>Kommentarfeld des Dialogs an den Kommentar-Editor binden.</summary>
    procedure BindComment(const AView: IAtlasEndView; const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Werte für den Dialog (Benutzer, Zustände, Felder, Zeit) im Hintergrund laden.</summary>
    procedure LoadEndValues(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey, AStateField: string; const ASession: IInterface);
    /// <summary>AChange beim „Beginnen“ von AIssue ohne die gesperrten Teile (#2437); eine Zeile nennt den Grund.
    /// False: Es bleibt nichts zu schreiben.</summary>
    function StartAllowed(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasTrackerSyncOptions;
      var AChange: TAtlasTrackerWrite): Boolean;
    /// <summary>Nach „Beginnen“ die Regeln des Zustandsfeldes lesen und AChange schreiben; AWritten danach.</summary>
    procedure StartWithRules(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; const AChange: TAtlasTrackerWrite; const AField: string; const AWritten: TProc);
  public
    /// <summary>AReport: Zeile in die Meldungsansicht. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const ATransport: TAtlasTrackerTransportHook; const AReport: TProc<string>;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Keine Ergebnisse mehr; kurz auf laufende Zugriffe warten (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Einstellungen issues.* mit den Werten der Verbindung zum Server von ATarget.</summary>
    class function Options(const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions; static;
    /// <summary>Felder des Anbieters (#2123); nil, wenn er keine benannten Felder hat (GitHub).</summary>
    class function FieldsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerFields; static;
    /// <summary>Schreibzugriff des Anbieters; nil, wenn er nicht schreiben kann.</summary>
    class function WriterOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerWriter; static;
    /// <summary>Regeln des Zustandsfeldes (#2122); nil, wenn der Anbieter keine kennt (GitHub).</summary>
    class function RulesOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerStateRules; static;
    /// <summary>issues.syncState an, der Anbieter kann schreiben und ein Server ist eingetragen.</summary>
    function Enabled(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Nach „Beginnen“ von AIssue: Zustand, Zuweisung, Kommentar und ASprint (#2128, nicht gesetzt = keiner)
    /// im Hintergrund schreiben, Ergebnis als Zeile; AWritten (darf nil sein) im Hauptthread nach dem Schreiben. Ohne
    /// Recht (#2437) bleibt der gesperrte Teil weg, eine Zeile nennt den Grund.</summary>
    procedure Started(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AIssue: TAtlasTrackerIssue; const ABranch: string; const ASprint: TAtlasTrackerSprintRef;
      const AWritten: TProc);
    /// <summary>„Beenden“ mit Dialog; AEnded nach erfolgreichem „Senden“ (bzw. ohne etwas zu schreiben) mit der
    /// geschriebenen Änderung. Abbrechen ändert nichts.</summary>
    procedure EndIssue(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AInput: TAtlasIdeTrackerEnd; const AEnded: TProc<TAtlasTrackerWrite>);
    /// <summary>AChange auf AKey schreiben (Hintergrund); ADone im Hauptthread, genau einmal (nach Stop nie).
    /// </summary>
    procedure Apply(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget; const AKey: string;
      const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
    /// <summary>Zustände und Regeln des Zustandsfeldes von AKey (#2126, Dialog „… prüfen“) im Hintergrund;
    /// ADone im Hauptthread, genau einmal (nach Stop nie), ohne Leserecht mit leeren Werten.</summary>
    procedure ReadStates(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; const ADone: TAtlasIdeTrackerStatesDone);
    /// <summary>Kommentar AComment (Text und wer ihn sieht) aus der Vorschau; ADone wie bei Apply.</summary>
    procedure SendComment(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; const AComment: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
    /// <summary>Zeit-Schreibzugriff des Anbieters (#1267); nil ohne Zeiterfassung (GitHub).</summary>
    class function TimeWriterOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerTimeWriter; static;
    /// <summary>AItem auf AKey buchen (#1267, Work Item); ADone wie bei Apply.</summary>
    procedure BookTime(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget; const AKey: string;
      const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone);
    /// <summary>Zeiterfassung und Arbeitstypen des Projekts von AKey (#1267) im Hintergrund; ADone im Hauptthread
    /// (nach Stop nie).</summary>
    procedure TimeSettings(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string; const ADone: TProc<TAtlasTrackerTimeSettings, TAtlasTrackerWriteResult>);
    /// <summary>Eigene Buchungen von AFirstDay bis ALastDay im Hintergrund lesen; ADone im Hauptthread, genau einmal
    /// (nach Stop nie).</summary>
    procedure ReadTime(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      AFirstDay, ALastDay: Integer; const ADone: TAtlasIdeTimeReadDone);
    /// <summary>Zeiterfassung im Beenden-Dialog.</summary>
    property Time: TAtlasIdeTrackerTimeHooks read FTime write FTime;
    /// <summary>Kommentar-Editor (#1278) und Sichtbarkeit (#2436) beim Beenden und Prüfen.</summary>
    property Comments: TAtlasIdeTrackerComments read FComments write FComments;
    /// <summary>Hinweise im Beenden-Dialog (#2644, #3640).</summary>
    property EndHints: TAtlasIdeTrackerEndHints read FEndHints write FEndHints;
    /// <summary>Sperren ohne Recht (#2437): Auskunft setzen und nach neuen Rechten Update rufen.</summary>
    property WriteRights: TAtlasTrackerWriteRights read FWriteRights;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  System.Math,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IdeEndPull,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TimeWeek,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

const
  /// <summary>So lange wartet Stop höchstens auf ein laufendes Schreiben.</summary>
  cStopTimeoutMs = 1000;

type
  /// <summary>Der offene Beenden-Dialog für nachgeladene Werte; nil, sobald er geschlossen ist.</summary>
  IAtlasTrackerEndSession = interface
    ['{8E2C5A17-3B94-4F0D-A6C1-D72E9B058F43}']
    function Dialog: IAtlasEndView;
    procedure SetDialog(const ADialog: IAtlasEndView);
  end;

  TAtlasTrackerEndSession = class(TInterfacedObject, IAtlasTrackerEndSession)
  private
    // Schwach (Pointer): Die Ansicht ist ein Fenster ohne Referenzzählung; nach dem Schließen nur noch nil.
    FDialog: Pointer;
  public
    function Dialog: IAtlasEndView;
    procedure SetDialog(const ADialog: IAtlasEndView);
  end;

{ TAtlasTrackerEndSession }

function TAtlasTrackerEndSession.Dialog: IAtlasEndView;
begin
  Result := IAtlasEndView(FDialog);
end;

procedure TAtlasTrackerEndSession.SetDialog(const ADialog: IAtlasEndView);
begin
  FDialog := Pointer(ADialog);
end;

/// <summary>Was der Dialog zusätzlich braucht (#2123): Namen seiner Feldzeilen und ob er „Zeit“ zeigt.</summary>
function EndValuesFor(const AView: IAtlasEndView): TAtlasTrackerEndValues;
begin
  Result := Default(TAtlasTrackerEndValues);
  if AView = nil then
  begin
    Exit;
  end;
  Result.FieldNames := AView.FieldNames;
  Result.WithTime := AView.ShowsTime;
end;

/// <summary>Nachgeladene Werte der Felder und der Zeiterfassung in den Dialog (#2123).</summary>
procedure ShowEndSteps(const AView: IAtlasEndView; const AValues: TAtlasTrackerEndValues);
var
  mIndex: Integer;
begin
  for mIndex := 0 to Min(High(AValues.FieldNames), High(AValues.FieldValues)) do
  begin
    AView.SetFieldValues(AValues.FieldNames[mIndex], AValues.FieldValues[mIndex]);
  end;
  AView.SetKnownFields(AValues.KnownFields);
  if AValues.TimeRead then
  begin
    AView.SetWorkTypes(AValues.Time.WorkTypes);
    if not AValues.Time.Enabled then
    begin
      AView.SetTimeOff;
    end;
  end;
end;

/// <summary>Zeigt Sperren im Dialog von ASession, solange er offen ist (#2437). Eigene Routine: Die Methodenreferenz
/// hält nur die Sitzung.</summary>
function EndLocksShow(const ASession: IAtlasTrackerEndSession): TAtlasTrackerLocksShow;
var
  mSession: IAtlasTrackerEndSession;
begin
  mSession := ASession;
  Result :=
    procedure(const ALocks: TAtlasTrackerWriteLocks)
    begin
      if mSession.Dialog <> nil then
      begin
        mSession.Dialog.SetLocks(ALocks);
      end;
    end;
end;

{ TAtlasIdeTrackerEnd }

class function TAtlasIdeTrackerEnd.Create(const AKey, ABranch, AFolder, ABase,
  APullRequest: string): TAtlasIdeTrackerEnd;
begin
  Result.Key := AKey;
  Result.Branch := ABranch;
  Result.Folder := AFolder;
  Result.Base := ABase;
  Result.PullRequest := APullRequest;
  Result.Title := '';
  Result.Author := '';
end;

{ TAtlasIdeTrackerComments }

function TAtlasIdeTrackerComments.AssistOf(const ATarget: TAtlasTrackerTarget;
  const AKey, AField: string): IAtlasCommentAssist;
begin
  Result := nil;
  if Assigned(Assist) then
  begin
    Result := Assist(ATarget, AKey, AField);
  end;
end;

function TAtlasIdeTrackerComments.AudienceOf(const ATarget: TAtlasTrackerTarget;
  const AKey: string): IAtlasAudienceChoice;
begin
  Result := nil;
  if Assigned(Audience) then
  begin
    Result := Audience(ATarget, AKey);
  end;
end;

/// <summary>Schreiben beim Anbieter protokollieren.</summary>
procedure Logged(const AProvider: IAtlasTrackerProvider; const AWhat: string;
  const AResult: TAtlasTrackerWriteResult);
begin
  TAtlasGuard.Log(TAtlasTrackerSyncPlan.LogLine(AProvider, AWhat, AResult));
end;

{ TAtlasIdeTrackerSync }

constructor TAtlasIdeTrackerSync.Create(const ATransport: TAtlasTrackerTransportHook; const AReport: TProc<string>;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FTransport := ATransport;
  FMessage := TAtlasMessageSink.Create(AReport);
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FWriteRights := TAtlasTrackerWriteRights.Create;
end;

destructor TAtlasIdeTrackerSync.Destroy;
begin
  Stop;
  FWorker.Free;
  FWriteRights.Free;
  inherited;
end;

procedure TAtlasIdeTrackerSync.ShowEnd(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AInput: TAtlasIdeTrackerEnd; const AOptions: TAtlasTrackerSyncOptions; const ACommits: string;
  const AEnded: TProc<TAtlasTrackerWrite>);
var
  mSession: IAtlasTrackerEndSession;
  mOutcome: TAtlasTrackerEndOutcome;
begin
  mSession := TAtlasTrackerEndSession.Create;
  FWriteRights.Follow(TAtlasTrackerRightAsk.ForIssue(ATarget, AInput.Key, AInput.Author), AOptions, AProvider,
    EndLocksShow(mSession));
  try
    FEnvironment.Views.Workflow.EndIssue(EndRequest(AProvider, ATarget, AInput, AOptions, ACommits),
      SendHandler(AProvider, ATarget, AInput.Key, AInput.Folder),
      PrepareHandler(AProvider, ATarget, AInput.Key, AOptions.StateField, mSession), mOutcome);
  finally
    // Nachgeladene Werte und Sperren kommen danach nicht mehr an den freigegebenen Dialog.
    FWriteRights.Release;
    mSession.SetDialog(nil);
  end;
  if not FStopped then
  begin
    Finished(AInput.Key, mOutcome, AEnded);
  end;
end;

/// <summary>Was der Dialog zeigt: ohne Felder des Anbieters keine Feldzeilen, Zeit nur mit issues.endTime,
/// Zeitbuchung des Anbieters und mindestens einer Minute erfasster Zeit.</summary>
function TAtlasIdeTrackerSync.EndRequest(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AInput: TAtlasIdeTrackerEnd; const AOptions: TAtlasTrackerSyncOptions;
  const ACommits: string): TAtlasTrackerEndRequest;
var
  mValues: TAtlasTrackerPlaceholders;
  mSeconds: Int64;
begin
  mValues := TAtlasTrackerPlaceholders.Create(AInput.Key, AInput.Branch);
  mValues.Commits := ACommits;
  mValues.PullRequest := AInput.PullRequest;
  if Assigned(FTime.Text) then
  begin
    mValues.Time := FTime.Text(AInput.Key);
  end;
  Result := TAtlasTrackerEndRequest.Create(AInput.Key, TAtlasTrackerSyncPlan.EndOptions(AOptions, AProvider),
    TAtlasTrackerWorkflow.Fill(AOptions.EndComment, mValues));
  Result.Rules := TAtlasEndRules.Create;
  Result.Locks := FWriteRights.Locks(TAtlasTrackerRightAsk.ForIssue(ATarget, AInput.Key, AInput.Author), AOptions,
    AProvider);
  if Assigned(FEndHints.Notes) then
  begin
    Result.Notes := FEndHints.Notes(ATarget, AInput.Key);
  end;
  if Assigned(FEndHints.Acceptance) then
  begin
    Result.Acceptance := FEndHints.Acceptance(ATarget, AInput.Key);
  end;
  Result.CloseReasons := (AProvider <> nil) and TAtlasTrackerWorkflow.ClosesWithReason(AProvider.Name);
  Result.Pull := TAtlasIdeEndPull.Offer(AProvider, ATarget, AOptions, AInput.Title, mValues);
  mSeconds := 0;
  if TAtlasTrackerSyncPlan.AsksEndTime(AOptions, AProvider) and Assigned(FTime.Seconds) then
  begin
    mSeconds := FTime.Seconds(AInput.Key);
  end;
  if TAtlasTrackerSyncPlan.ShowsEndTime(mSeconds) then
  begin
    Result.Time := TAtlasTrackerEndTime.Create(mSeconds, TAtlasTrackerIssuesSettings.Current.IssuesTimeRounding, Date,
      TAtlasTrackerWorkflow.CommitSubjects(ACommits));
  end;
end;

/// <summary>Nach dem Dialog: gebuchte Zeit melden (auch nach Abbrechen), Zeile in die Meldungsansicht und bei
/// vollständigem Beenden AEnded.</summary>
procedure TAtlasIdeTrackerSync.Finished(const AKey: string; const AOutcome: TAtlasTrackerEndOutcome;
  const AEnded: TProc<TAtlasTrackerWrite>);
var
  mSummary, mLine: string;
begin
  if AOutcome.Progress.TimeBooked and Assigned(FTime.Booked) then
  begin
    FTime.Booked(AKey, AOutcome.TimeSeconds);
  end;
  mSummary := TAtlasWorkflowMessages.EndSummary(AOutcome.Plan, AOutcome.Progress);
  if not AOutcome.Finished then
  begin
    // Abgebrochen nach einem Teilerfolg: sagen, was schon im Tracker steht.
    if AOutcome.Progress.Wrote then
    begin
      FMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerEndPartial, [AKey, mSummary]));
    end;
    Exit;
  end;
  if mSummary <> '' then
  begin
    FMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerEndSent, [AKey, mSummary]));
  end;
  // Status im Projekt (#2134) in eigenen Zeilen.
  for mLine in TAtlasGitHubMessages.ProjectLines(AKey, AOutcome.Progress.Project) do
  begin
    FMessage.Say(mLine);
  end;
  // Pull Request (#2136) mit Adresse in eigenen Zeilen.
  for mLine in TAtlasGitHubMessages.PullLines(AKey, AOutcome.Progress.Pull) do
  begin
    FMessage.Say(mLine);
  end;
  AEnded(AOutcome.Plan.Change);
end;

function TAtlasIdeTrackerSync.SendHandler(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey, AFolder: string): TAtlasTrackerEndSendEvent;
var
  mOwner: TAtlasIdeTrackerSync;
  mScope: TAtlasIdeEndScope;
begin
  // Eigene Routine: Die Methodenreferenz hält nur diese Werte, keinen Rahmen von ShowEnd.
  mOwner := Self;
  mScope.Provider := AProvider;
  mScope.Target := ATarget;
  mScope.Key := AKey;
  mScope.Folder := AFolder;
  Result :=
    procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
      const ADone: TAtlasTrackerEndDone)
    begin
      mOwner.RunEnd(mScope, APlan, AProgress, ADone);
    end;
end;

function TAtlasIdeTrackerSync.PrepareHandler(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey, AStateField: string;
  const ASession: IInterface): TAtlasEndPrepared;
var
  mOwner: TAtlasIdeTrackerSync;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mField: string;
  mSession: IInterface;
begin
  mOwner := Self;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mField := AStateField;
  mSession := ASession;
  Result :=
    procedure(const AView: IAtlasEndView)
    begin
      (mSession as IAtlasTrackerEndSession).SetDialog(AView);
      mOwner.BindComment(AView, mTarget, mKey);
      mOwner.LoadEndValues(mProvider, mTarget, mKey, mField, mSession);
    end;
end;

procedure TAtlasIdeTrackerSync.BindComment(const AView: IAtlasEndView; const ATarget: TAtlasTrackerTarget;
  const AKey: string);
begin
  // Vorlage steht schon im Feld (kein Entwurf); ein Entwurf des Felds "end" wird mit „Übernehmen“ angeboten.
  AView.BindComment(FComments.AssistOf(ATarget, AKey, TAtlasCommentDrafts.cFieldEnd),
    FComments.AudienceOf(ATarget, AKey));
end;

/// <summary>Ergebnis von „Beginnen“ über AMessage melden.</summary>
procedure ReportStart(const AMessage: TAtlasMessageSink; const AKey: string; const AStarted: TAtlasTrackerStarted);
var
  mNote: TAtlasTrackerStartNote;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNote := TAtlasTrackerSyncPlan.StartNote(AStarted);
  if mNote.Failed then
  begin
    AMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartFailed,
      [AKey, TAtlasWorkflowMessages.WriteError(AKey, AStarted.Outcome)]));
    Exit;
  end;
  if mNote.Synced then
  begin
    AMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartSynced,
      [AKey, TAtlasWorkflowMessages.SummaryText(AStarted.Change, AStarted.NewState)]));
  end;
  case mNote.Block of
    TAtlasTrackerStartBlock.NoTransitions:
      AMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartNoTransitionNone, [AKey,
        mNote.Current]));
    TAtlasTrackerStartBlock.Transitions:
      begin
        mNames := Copy(mNote.Transitions);
        for mIndex := 0 to High(mNames) do
        begin
          mNames[mIndex] := TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerQuoted, [mNames[mIndex]]);
        end;
        AMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartNoTransition,
          [AKey, mNote.Current, string.Join(', ', mNames)]));
      end;
    TAtlasTrackerStartBlock.None:
      begin
        // Übergang gefunden bzw. ohne Zustandsmaschine: nichts weiter.
      end;
  end;
end;

/// <summary>Protokoll: AWhat mit der Ausnahme AError abgebrochen (nur die Klasse, nie die Meldung).</summary>
procedure LogAborted(const AWhat: string; AError: Exception);
begin
  TAtlasGuard.Log(Format('Tracker nachführen: %s mit %s abgebrochen', [AWhat, AError.ClassName]));
end;

procedure TAtlasIdeTrackerSync.LoadEndValues(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey, AStateField: string; const ASession: IInterface);
var
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mCall: TAtlasTrackerIssueCall;
  mSession: IAtlasTrackerEndSession;
  mValues: TAtlasTrackerEndValues;
begin
  mCall := TAtlasTrackerSyncPlan.IssueCall(AProvider, ATarget, AKey, AStateField);
  mTransports := FTransport;
  if (mCall.Writer = nil) or not Assigned(mTransports) then
  begin
    Exit;
  end;
  mProvider := AProvider;
  mSession := ASession as IAtlasTrackerEndSession;
  mValues := EndValuesFor(mSession.Dialog);
  FWorker.Run(
    procedure
    begin
      try
        mCall.Transport := mTransports(mProvider, mCall.Target);
        if mCall.Transport <> nil then
        begin
          TAtlasTrackerSyncPlan.ReadEndValues(mCall, mValues);
        end;
      except
        on E: Exception do
          LogAborted('Werte', E);
      end;
    end,
    procedure
    begin
      if mSession.Dialog = nil then
      begin
        Exit;
      end;
      mSession.Dialog.SetUsers(mValues.Users);
      mSession.Dialog.SetStates(mValues.States);
      mSession.Dialog.SetRules(mValues.Rules);
      ShowEndSteps(mSession.Dialog, mValues);
    end);
end;

procedure TAtlasIdeTrackerSync.StartWithRules(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string; const AChange: TAtlasTrackerWrite; const AField: string;
  const AWritten: TProc);
var
  mWritten: TProc;
  mOwner: TAtlasIdeTrackerSync;
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mCall: TAtlasTrackerIssueCall;
  mStarted: TAtlasTrackerStarted;
begin
  mOwner := Self;
  mProvider := AProvider;
  mTransports := FTransport;
  mCall := TAtlasTrackerSyncPlan.IssueCall(AProvider, ATarget, AKey, AField);
  mStarted := TAtlasTrackerStarted.Create(AChange);
  mWritten := AWritten;
  if (mCall.Writer = nil) or not Assigned(mTransports) then
  begin
    Exit;
  end;
  FWorker.Run(
    procedure
    begin
      try
        mCall.Transport := mTransports(mProvider, mCall.Target);
        if mCall.Transport = nil then
        begin
          mStarted.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
          Exit;
        end;
        TAtlasTrackerSyncPlan.RunStart(mCall, mStarted);
      except
        on E: Exception do
        begin
          mStarted.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
          LogAborted('Beginnen', E);
        end;
      end;
    end,
    procedure
    begin
      Logged(mProvider, 'Beginnen', mStarted.Outcome);
      ReportStart(mOwner.FMessage, mCall.Key, mStarted);
      if mStarted.Outcome.Succeeded and Assigned(mWritten) then
      begin
        mWritten();
      end;
    end);
end;

procedure TAtlasIdeTrackerSync.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  // Höchstens die Zeitgrenze eines Schreibens; danach kommt kein Ergebnis mehr an.
  FWorker.Stop(cStopTimeoutMs);
  FTransport := nil;
  FMessage.Clear;
  FTime := Default(TAtlasIdeTrackerTimeHooks);
  FComments := Default(TAtlasIdeTrackerComments);
  FEndHints := Default(TAtlasIdeTrackerEndHints);
  FWriteRights.Rights := nil;
end;

class function TAtlasIdeTrackerSync.Options(const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions;
begin
  Result := TAtlasTrackerSyncPlan.Options(TAtlasSettings.Current, TAtlasWorkflowMessages.English, ATarget);
end;

class function TAtlasIdeTrackerSync.FieldsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerFields;
begin
  Result := TAtlasTrackerSyncPlan.FieldsOf(AProvider);
end;

class function TAtlasIdeTrackerSync.WriterOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerWriter;
begin
  Result := TAtlasTrackerSyncPlan.WriterOf(AProvider);
end;

class function TAtlasIdeTrackerSync.RulesOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerStateRules;
begin
  Result := TAtlasTrackerSyncPlan.RulesOf(AProvider);
end;

function TAtlasIdeTrackerSync.Enabled(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := not FStopped and TAtlasTrackerIssuesSettings.Current.IssuesSyncState and (WriterOf(AProvider) <> nil) and
    (ATarget.Server <> '') and Assigned(FTransport);
end;

/// <summary>Zugänge des Anbieters von AScope für die Schritte des Beendens (ohne Transport und Pull Request).
/// </summary>
function EndCallOf(const AScope: TAtlasIdeEndScope): TAtlasTrackerEndCall;
begin
  Result := Default(TAtlasTrackerEndCall);
  Result.Writer := TAtlasIdeTrackerSync.WriterOf(AScope.Provider);
  Result.Time := TAtlasIdeTrackerSync.TimeWriterOf(AScope.Provider);
  Result.Fields := TAtlasIdeTrackerSync.FieldsOf(AScope.Provider);
  // Original eines Duplikats vor dem ersten Schreiben prüfen (#2135).
  Result.Provider := AScope.Provider;
  Result.Target := AScope.Target;
  Result.Key := AScope.Key;
  Result.TimeoutMs := TAtlasTrackerWorkflow.cWriteTimeoutMs;
end;

procedure TAtlasIdeTrackerSync.RunEnd(const AScope: TAtlasIdeEndScope; const APlan: TAtlasTrackerEndPlan;
  const AProgress: TAtlasTrackerEndProgress; const ADone: TAtlasTrackerEndDone);
var
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mCall: TAtlasTrackerEndCall;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mDone: TAtlasTrackerEndDone;
  mFolder: string;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  mProvider := AScope.Provider;
  mFolder := AScope.Folder;
  mTransports := FTransport;
  mCall := EndCallOf(AScope);
  mPlan := APlan;
  mProgress := AProgress;
  mDone := ADone;
  if FStopped or (mCall.Writer = nil) or not Assigned(mTransports) then
  begin
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, ''));
    ADone(mProgress);
    Exit;
  end;
  if not FWorker.Run(
    procedure
    begin
      try
        // Token aus dem Anmeldespeicher ohne Dialog; ohne Token nichts schreiben.
        mCall.Transport := mTransports(mProvider, mCall.Target);
        if mCall.Transport = nil then
        begin
          mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
          Exit;
        end;
        // Pull Request (#2136): Push und Anlegen mit demselben Transport.
        mCall.Pull := TAtlasIdeEndPull.Runner(mAccess, mProvider, mCall.Target, mCall.Transport, mFolder, mCall.Key);
        TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
      except
        on E: Exception do
        begin
          mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
          LogAborted('Beenden', E);
        end;
      end;
    end,
    procedure
    begin
      Logged(mProvider, 'Beenden', mProgress.Outcome);
      mDone(mProgress);
    end) then
  begin
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
    ADone(mProgress);
  end;
end;

function TAtlasIdeTrackerSync.StartAllowed(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue; const AOptions: TAtlasTrackerSyncOptions;
  var AChange: TAtlasTrackerWrite): Boolean;
var
  mLocks: TAtlasTrackerWriteLocks;
  mReason: string;
begin
  Result := True;
  // Nicht erst mit 403 scheitern: nur der freie Teil geht hinaus.
  mLocks := FWriteRights.Locks(TAtlasTrackerRightAsk.ForIssue(ATarget, AIssue.Key, AIssue.Author), AOptions,
    AProvider);
  mReason := mLocks.ReasonFor(AChange);
  if mReason <> '' then
  begin
    AChange := mLocks.Allowed(AChange);
    Result := AChange.HasWork;
    FMessage.Say(TAtlasWorkflowMessages.StartLockLine(AIssue.Key, mReason, Result));
  end;
end;

procedure TAtlasIdeTrackerSync.Started(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AIssue: TAtlasTrackerIssue; const ABranch: string; const ASprint: TAtlasTrackerSprintRef;
  const AWritten: TProc);
var
  mOptions: TAtlasTrackerSyncOptions;
  mChange: TAtlasTrackerWrite;
  mOwner: TAtlasIdeTrackerSync;
  mProvider: IAtlasTrackerProvider;
  mKey: string;
  mWritten: TProc;
begin
  if not Enabled(AProvider, ATarget) then
  begin
    Exit;
  end;
  mOptions := Options(ATarget);
  if not TAtlasTrackerSyncPlan.WritesOnStart(mOptions, ASprint) then
  begin
    Exit;
  end;
  mKey := AIssue.Key;
  mChange := TAtlasTrackerWorkflow.StartChange(mOptions, TAtlasTrackerPlaceholders.Create(mKey, ABranch));
  // Sprint (#2128) im selben Befehl wie Zustand und Zuweisung.
  mChange.Sprint := ASprint;
  if not StartAllowed(AProvider, ATarget, AIssue, mOptions, mChange) then
  begin
    Exit;
  end;
  // Zustandsmaschine (#2122): erst die erlaubten Übergänge lesen, dann den passenden auslösen.
  if TAtlasTrackerSyncPlan.StartsWithRules(mChange, AProvider) then
  begin
    StartWithRules(AProvider, ATarget, mKey, mChange, mOptions.StateField, AWritten);
    Exit;
  end;
  mOwner := Self;
  mProvider := AProvider;
  mWritten := AWritten;
  Apply(AProvider, ATarget, mKey, mChange,
    procedure(const AResult: TAtlasTrackerWriteResult)
    var
      mLine: string;
    begin
      Logged(mProvider, 'Beginnen', AResult);
      if AResult.Succeeded then
      begin
        for mLine in TAtlasWorkflowMessages.StartLines(mKey, mChange, AResult) do
        begin
          mOwner.FMessage.Say(mLine);
        end;
        if Assigned(mWritten) then
        begin
          mWritten();
        end;
      end
      else
      begin
        mOwner.FMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerStartFailed,
          [mKey, TAtlasWorkflowMessages.WriteError(mKey, AResult)]));
      end;
    end);
end;

procedure TAtlasIdeTrackerSync.EndIssue(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AInput: TAtlasIdeTrackerEnd; const AEnded: TProc<TAtlasTrackerWrite>);
var
  mOwner: TAtlasIdeTrackerSync;
  mProvider: IAtlasTrackerProvider;
  mTarget: TAtlasTrackerTarget;
  mInput: TAtlasIdeTrackerEnd;
  mOptions: TAtlasTrackerSyncOptions;
  mEnded: TProc<TAtlasTrackerWrite>;
  mCommits: string;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  if not Enabled(AProvider, ATarget) then
  begin
    Exit;
  end;
  mOwner := Self;
  mProvider := AProvider;
  mTarget := ATarget;
  mInput := AInput;
  mOptions := Options(ATarget);
  mEnded := AEnded;
  mCommits := '';
  // {commits} aus der Versionsverwaltung im Hintergrund, danach der Dialog im Hauptthread.
  if not mAccess.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mWork: IAtlasVcsLocalWork;
    begin
      mVcs := mAccess.ForFolder(mInput.Folder, cVcsTimeoutMs);
      if Supports(mVcs, IAtlasVcsLocalWork, mWork) then
      begin
        mCommits := TAtlasTrackerWorkflow.CommitsFor(mWork, mInput.Branch, mInput.Base, mInput.Key);
      end;
    end,
    procedure
    begin
      if not mOwner.FStopped then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            mOwner.ShowEnd(mProvider, mTarget, mInput, mOptions, mCommits, mEnded);
          end);
      end;
    end) then
  begin
    ShowEnd(AProvider, ATarget, AInput, mOptions, '', AEnded);
  end;
end;

procedure TAtlasIdeTrackerSync.Apply(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AKey: string; const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
var
  mWriter: IAtlasTrackerWriter;
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mChange: TAtlasTrackerWrite;
  mDone: TAtlasTrackerSendDone;
  mResult: TAtlasTrackerWriteResult;
begin
  mWriter := WriterOf(AProvider);
  mTransports := FTransport;
  if FStopped or (mWriter = nil) or not Assigned(mTransports) then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, ''));
    Exit;
  end;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mChange := AChange;
  mDone := ADone;
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  if not FWorker.Run(
    procedure
    var
      mTransport: IAtlasCiTransport;
    begin
      try
        // Token aus dem Anmeldespeicher ohne Dialog; ohne Token nichts schreiben.
        mTransport := mTransports(mProvider, mTarget);
        if mTransport = nil then
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
        end
        else
        begin
          mResult := mWriter.Apply(mTarget, mTransport, mKey, mChange, TAtlasTrackerWorkflow.cWriteTimeoutMs);
        end;
      except
        on E: Exception do
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
          LogAborted('Schreiben', E);
        end;
      end;
    end,
    procedure
    begin
      mDone(mResult);
    end) then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
  end;
end;

procedure TAtlasIdeTrackerSync.ReadStates(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasIdeTrackerStatesDone);
var
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mCall: TAtlasTrackerIssueCall;
  mValues: TAtlasTrackerEndValues;
  mDone: TAtlasIdeTrackerStatesDone;
begin
  mCall := TAtlasTrackerSyncPlan.IssueCall(AProvider, ATarget, AKey, Options(ATarget).StateField);
  mTransports := FTransport;
  mValues := Default(TAtlasTrackerEndValues);
  if FStopped or (mCall.Writer = nil) or not Assigned(mTransports) then
  begin
    ADone(mValues.States, mValues.Rules);
    Exit;
  end;
  mProvider := AProvider;
  mDone := ADone;
  if not FWorker.Run(
    procedure
    begin
      try
        mCall.Transport := mTransports(mProvider, mCall.Target);
        if mCall.Transport <> nil then
        begin
          mValues := TAtlasTrackerSyncPlan.ReadReviewValues(mCall);
        end;
      except
        on E: Exception do
          LogAborted('Review', E);
      end;
    end,
    procedure
    begin
      mDone(mValues.States, mValues.Rules);
    end) then
  begin
    ADone(mValues.States, mValues.Rules);
  end;
end;

procedure TAtlasIdeTrackerSync.SendComment(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string; const AComment: TAtlasTrackerWrite;
  const ADone: TAtlasTrackerSendDone);
var
  mOwner: TAtlasIdeTrackerSync;
  mProvider: IAtlasTrackerProvider;
  mKey: string;
  mDone: TAtlasTrackerSendDone;
begin
  if not Enabled(AProvider, ATarget) or (Trim(AComment.Comment) = '') then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
    Exit;
  end;
  mOwner := Self;
  mProvider := AProvider;
  mKey := AKey;
  mDone := ADone;
  Apply(AProvider, ATarget, AKey, AComment,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      Logged(mProvider, 'Kommentar', AResult);
      if AResult.Succeeded then
      begin
        mOwner.FMessage.Say(TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerCommentSent, [mKey]));
      end;
      mDone(AResult);
    end);
end;

class function TAtlasIdeTrackerSync.TimeWriterOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerTimeWriter;
begin
  Result := TAtlasTrackerSyncPlan.TimeWriterOf(AProvider);
end;

procedure TAtlasIdeTrackerSync.BookTime(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AKey: string; const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone);
var
  mWriter: IAtlasTrackerTimeWriter;
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mItem: TAtlasTrackerWorkItem;
  mDone: TAtlasTrackerSendDone;
  mResult: TAtlasTrackerWriteResult;
begin
  mWriter := TimeWriterOf(AProvider);
  mTransports := FTransport;
  if FStopped or (mWriter = nil) or not Assigned(mTransports) then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, ''));
    Exit;
  end;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mItem := AItem;
  mDone := ADone;
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  if not FWorker.Run(
    procedure
    var
      mTransport: IAtlasCiTransport;
    begin
      try
        mTransport := mTransports(mProvider, mTarget);
        if mTransport = nil then
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
        end
        else
        begin
          mResult := mWriter.BookTime(mTarget, mTransport, mKey, mItem, TAtlasTrackerWorkflow.cWriteTimeoutMs);
        end;
      except
        on E: Exception do
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
          TAtlasGuard.Log('Zeiterfassung: Buchen mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
    end,
    procedure
    begin
      Logged(mProvider, 'Zeitbuchung', mResult);
      mDone(mResult);
    end) then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
  end;
end;

procedure TAtlasIdeTrackerSync.TimeSettings(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TProc<TAtlasTrackerTimeSettings, TAtlasTrackerWriteResult>);
var
  mWriter: IAtlasTrackerTimeWriter;
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
  mDone: TProc<TAtlasTrackerTimeSettings, TAtlasTrackerWriteResult>;
  mSettings: TAtlasTrackerTimeSettings;
  mResult: TAtlasTrackerWriteResult;
begin
  mWriter := TimeWriterOf(AProvider);
  mTransports := FTransport;
  if FStopped or (mWriter = nil) or not Assigned(mTransports) then
  begin
    Exit;
  end;
  mProvider := AProvider;
  mTarget := ATarget;
  mKey := AKey;
  mDone := ADone;
  mSettings.Enabled := True;
  mSettings.WorkTypes := nil;
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FWorker.Run(
    procedure
    var
      mTransport: IAtlasCiTransport;
    begin
      try
        mTransport := mTransports(mProvider, mTarget);
        if mTransport = nil then
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
        end
        else
        begin
          mResult := mWriter.TimeSettings(mTarget, mTransport, mKey, TAtlasTrackerWorkflow.cWriteTimeoutMs, mSettings);
        end;
      except
        on E: Exception do
        begin
          mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
          TAtlasGuard.Log('Zeiterfassung: Einstellungen mit ' + E.ClassName + ' abgebrochen');
        end;
      end;
    end,
    procedure
    begin
      mDone(mSettings, mResult);
    end);
end;

procedure TAtlasIdeTrackerSync.ReadTime(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  AFirstDay, ALastDay: Integer; const ADone: TAtlasIdeTimeReadDone);
var
  mReader: IAtlasTrackerTimeReader;
  mProvider: IAtlasTrackerProvider;
  mTransports: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mDone: TAtlasIdeTimeReadDone;
  mRead: TAtlasTrackerTimeRead;
begin
  if FStopped then
  begin
    Exit;
  end;
  mReader := TAtlasTimeWeekPlan.ReaderOf(AProvider);
  mTransports := FTransport;
  if (mReader = nil) or not Assigned(mTransports) then
  begin
    ADone(TAtlasTrackerTimeRead.Failed(TAtlasCiFetchError.UnknownProvider));
    Exit;
  end;
  mProvider := AProvider;
  mTarget := ATarget;
  mDone := ADone;
  mRead := TAtlasTrackerTimeRead.Failed(TAtlasCiFetchError.Network);
  if not FWorker.Run(
    procedure
    begin
      try
        // Ohne Token gibt es keinen Transport; der Anbieter meldet das als NotConfigured.
        mRead := mReader.ReadTime(TAtlasTrackerCall.Create(mTarget, mTransports(mProvider, mTarget),
          TAtlasIssuePages.cPageTimeoutMs), AFirstDay, ALastDay);
      except
        on E: Exception do
        begin
          mRead := TAtlasTrackerTimeRead.Failed(TAtlasCiFetchError.Network);
          TAtlasGuard.Log('Zeiterfassung: Woche, ' + E.ClassName);
        end;
      end;
    end,
    procedure
    begin
      TAtlasGuard.Log(Format('Zeiterfassung: Woche %s, %s', [mProvider.Name, TAtlasCiBuild.ErrorKey(mRead.Error)]));
      mDone(mRead);
    end) then
  begin
    ADone(TAtlasTrackerTimeRead.Failed(TAtlasCiFetchError.Cancelled));
  end;
end;

end.
