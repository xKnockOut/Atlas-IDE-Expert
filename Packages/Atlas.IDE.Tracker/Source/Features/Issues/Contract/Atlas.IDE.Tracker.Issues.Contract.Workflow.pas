/// <summary>Vertrag von Beginnen und Beenden ohne VCL: Einstellungen, Plan und Fortschritt, Beenden- und
/// Zustandsdialog.</summary>
/// <remarks>
/// Beginnen und Beenden (#1266, #2123), ohne VCL und Open Tools API: Einstellungen des Ablaufs, Plan und
/// Fortschritt der Schritte sowie Beenden- und Zustandsdialog als Ansichten (die Fenster liegen im Hosting).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Workflow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist;

type
{$SCOPEDENUMS ON}
  /// <summary>Schritte beim Beenden in der Reihenfolge, in der sie geschrieben werden.</summary>
  TAtlasTrackerEndStep = (Time, Fields, PullRequest, Comment, Transition);
  /// <summary>Stand eines Schritts: nicht geplant, offen, geschrieben, gescheitert.</summary>
  TAtlasTrackerStepState = (Skipped, Pending, Done, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Feld mit dem Wert, den es bekommen soll.</summary>
  TAtlasTrackerFieldValue = record
    Name: string;
    Value: string;
    /// <summary>Feldwert ohne Leerraum am Rand.</summary>
    class function Create(const AName, AValue: string): TAtlasTrackerFieldValue; static;
    /// <summary>Vergleichsform mit Wert: Name klein, „name=wert“.</summary>
    function Key: string;
  end;

  /// <summary>Was „Senden“ im Beenden-Dialog schreibt.</summary>
  TAtlasTrackerEndPlan = record
    /// <summary>Zeitbuchung; Minutes 0 = keine.</summary>
    Time: TAtlasTrackerWorkItem;
    /// <summary>Felder mit Wert; leere werden nicht geschrieben.</summary>
    Fields: TArray<TAtlasTrackerFieldValue>;
    /// <summary>Kommentar, Zuständigkeit und Zustand bzw. Übergang.</summary>
    Change: TAtlasTrackerWrite;
    /// <summary>Pull Request (#2136); Wanted False = keiner.</summary>
    Pull: TAtlasTrackerPullSpec;
    /// <summary>Nur AChange, ohne Zeit und Felder.</summary>
    class function Create(const AChange: TAtlasTrackerWrite): TAtlasTrackerEndPlan; static;
    /// <summary>Feld AName mit AValue anhängen; leere Werte entfallen.</summary>
    procedure AddField(const AName, AValue: string);
    /// <summary>Kommentar und Zuständigkeit ohne Zustand und Übergang.</summary>
    function CommentPart: TAtlasTrackerWrite;
    /// <summary>Nur Zustand bzw. Übergang (zuletzt).</summary>
    function TransitionPart: TAtlasTrackerWrite;
    /// <summary>Der Schritt hat etwas zu schreiben.</summary>
    function Has(AStep: TAtlasTrackerEndStep): Boolean;
    /// <summary>Irgendein Schritt hat etwas zu schreiben.</summary>
    function HasWork: Boolean;
  end;

  /// <summary>Was schon geschrieben ist und woran es scheiterte; bleibt zwischen zwei „Senden“ erhalten.</summary>
  TAtlasTrackerEndProgress = record
    TimeBooked: Boolean;
    /// <summary>Geschriebene Felder als Vergleichsform „name=wert“.</summary>
    FieldsDone: TArray<string>;
    /// <summary>Kommentar und Übergabe sind geschrieben.</summary>
    CommentDone: Boolean;
    /// <summary>Der Kommentar steht, auch wenn die Übergabe desselben Schritts scheiterte (#2436); ein weiterer Lauf
    /// schreibt nur noch sie.</summary>
    CommentWritten: Boolean;
    TransitionDone: Boolean;
    /// <summary>Der letzte Lauf hielt bei FailedStep an.</summary>
    Failed: Boolean;
    FailedStep: TAtlasTrackerEndStep;
    /// <summary>Name des Feldes, an dem der Lauf anhielt; '' sonst.</summary>
    FailedField: string;
    /// <summary>Ergebnis des letzten Laufs (Ok oder der Fehler mit dem Text des Trackers).</summary>
    Outcome: TAtlasTrackerWriteResult;
    /// <summary>Der letzte Lauf hielt vor dem Schreiben an: Das Original eines Duplikats ist ungültig, das Issue
    /// selbst oder unbekannt (#2135).</summary>
    DuplicateMissing: Boolean;
    /// <summary>Zustand bzw. Schließen ging über einen Ersatzweg (#2135, „Duplikat“ als „nicht geplant“).</summary>
    Fallback: Boolean;
    /// <summary>Zustand im Projekt (#2134, GitHub) aus dem Schreiben des Zustands; Project '' ohne.</summary>
    Project: TAtlasTrackerProjectStatus;
    /// <summary>Pull Request (#2136) aus dem letzten Versuch; Outcome None ohne.</summary>
    Pull: TAtlasTrackerPullResult;
    /// <summary>Fortschritt vor dem ersten Schritt.</summary>
    class function Empty: TAtlasTrackerEndProgress; static;
    /// <summary>Wurde das Feld AField schon geschrieben?</summary>
    function FieldDone(const AField: TAtlasTrackerFieldValue): Boolean;
    /// <summary>Stand von AStep für APlan.</summary>
    function StateOf(const APlan: TAtlasTrackerEndPlan; AStep: TAtlasTrackerEndStep): TAtlasTrackerStepState;
    /// <summary>Alle Schritte von APlan sind geschrieben.</summary>
    function Finished(const APlan: TAtlasTrackerEndPlan): Boolean;
    /// <summary>Mindestens ein Schritt ist geschrieben.</summary>
    function Wrote: Boolean;
    /// <summary>Lauf scheiterte mit AResult vor dem ersten offenen Schritt von APlan (kein Transport, Ausnahme).
    /// </summary>
    procedure Fail(const APlan: TAtlasTrackerEndPlan; const AResult: TAtlasTrackerWriteResult);
  end;

  /// <summary>Sperren beim Schreiben ohne Recht (#2437): je Teil der Grund als fertiger Text, '' = frei. Gesperrtes
  /// geht nicht hinaus, statt mit 403 zu scheitern.</summary>
  TAtlasTrackerWriteLocks = record
    /// <summary>Zeitbuchung.</summary>
    Time: string;
    /// <summary>Felder.</summary>
    Fields: string;
    /// <summary>Zustand bzw. Übergang.</summary>
    State: string;
    /// <summary>Schließen und Schließgrund.</summary>
    Close: string;
    /// <summary>Zuständigkeit und Sprint.</summary>
    Assign: string;
    /// <summary>Kommentar.</summary>
    Comment: string;
    /// <summary>Alles frei.</summary>
    class function None: TAtlasTrackerWriteLocks; static;
    /// <summary>AChange ohne die gesperrten Teile; ein gesperrter Abschluss lässt das Issue offen.</summary>
    function Allowed(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
    /// <summary>APlan ohne die gesperrten Schritte. Was nach AProgress schon geschrieben ist, bleibt, wie es in
    /// ASent hinausging.</summary>
    function AllowedPlan(const APlan, ASent: TAtlasTrackerEndPlan;
      const AProgress: TAtlasTrackerEndProgress): TAtlasTrackerEndPlan;
    /// <summary>Grund des ersten Teils von AChange, der gesperrt ist; '' = keiner.</summary>
    function ReasonFor(const AChange: TAtlasTrackerWrite): string;
  end;

  TAtlasTrackerSyncOptions = record
  public const
    cDefaultStateField = 'State';
    cDefaultAssigneeField = 'Assignee';
    /// <summary>Werte von issues.github.stateTarget (#2134), wie im Schema.</summary>
    cStateTargetProject = 'project';
    cStateTargetLabel = 'label';
  public
    /// <summary>issues.syncState: Zustand, Zuweisung und Kommentar beim Beginnen und Beenden anbieten.</summary>
    SyncState: Boolean;
    /// <summary>Zustandsfeld (YouTrack); nie leer.</summary>
    StateField: string;
    /// <summary>Benutzerfeld für die Zuständigkeit (YouTrack); nie leer.</summary>
    AssigneeField: string;
    /// <summary>Zustand beim Beginnen; '' = nicht ändern.</summary>
    StartState: string;
    AssignOnStart: Boolean;
    /// <summary>Kommentarvorlage beim Beginnen; '' = kein Kommentar.</summary>
    StartComment: string;
    /// <summary>Zielzustände im Beenden-Dialog.</summary>
    EndStates: TArray<string>;
    /// <summary>Kommentarvorlage beim Beenden.</summary>
    EndComment: string;
    /// <summary>Felder im Beenden-Dialog (#2123, issues.endFields).</summary>
    EndFields: TArray<string>;
    /// <summary>Erfasste Zeit im Beenden-Dialog buchen (#2123, issues.endTime).</summary>
    EndTime: Boolean;
    /// <summary>Prüfzustände (#2126, #2127, issues.reviewStates).</summary>
    ReviewStates: TArray<string>;
    /// <summary>Wo GitHub den Zustand führt (#2134, issues.github.*).</summary>
    GitHub: TAtlasTrackerGitHubState;
    /// <summary>Aus den Einstellungen; leere Feldnamen werden zu den Vorgaben. Beginnen und Beenden setzen
    /// WithStart und WithEnd.</summary>
    class function Create(ASyncState: Boolean; const AStateField, AAssigneeField: string): TAtlasTrackerSyncOptions;
      static;
    /// <summary>Kopie mit den Werten beim Beginnen.</summary>
    function WithStart(const AStartState: string; AAssignOnStart: Boolean;
      const AStartComment: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit den Werten beim Beenden; AEndStates ist eine Liste mit Komma, Semikolon oder
    /// Zeilenumbruch.</summary>
    function WithEnd(const AEndStates, AEndComment: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit Feldern und Zeit im Beenden-Dialog (#2123); AEndFields wie bei WithEnd.</summary>
    function WithEndSteps(const AEndFields: string; AEndTime: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit den Prüfzuständen; AReviewStates wie bei WithEnd.</summary>
    function WithReview(const AReviewStates: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit dem Ziel des Zustands bei GitHub (#2134): AStateTarget "label" = Label, sonst Projektfeld.
    /// </summary>
    function WithGitHub(const AStateTarget, AProject: string; AAddToProject: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Mit issues.github.linkBranch (#2138).</summary>
    function WithLinkBranch(ALinkBranch: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Mit issues.github.createPr, prBase, prBody und prDraft (#2136).</summary>
    function WithPullRequest(ACreatePr: Boolean; const APrBase, APrBody: string;
      APrDraft: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Beim Beginnen gibt es etwas zu schreiben.</summary>
    function HasStartWork: Boolean;
    /// <summary>Liste aus Text (Komma, Semikolon oder Zeilenumbruch); leere und doppelte Einträge entfallen.
    /// </summary>
    class function ParseList(const AText: string): TArray<string>; static;
    /// <summary>AItems als Text für ein Eingabefeld, mit Komma getrennt.</summary>
    class function ListText(const AItems: TArray<string>): string; static;
    /// <summary>issues.github.stateTarget (#2134): alles außer "label" führt den Zustand im Projektfeld.</summary>
    class function StateInProject(const AStateTarget: string): Boolean; static;
  end;

  /// <summary>Was der Abschnitt anbietet; Offered False = kein Abschnitt.</summary>
  TAtlasEndPullOffer = record
    Offered: Boolean;
    /// <summary>Vorab angehakt (issues.github.createPr, ohne offenen Pull Request).</summary>
    Checked: Boolean;
    Head: string;
    /// <summary>Ziel; '' = Standard-Branch des Repositorys.</summary>
    Base: string;
    Title: string;
    /// <summary>Ausgefüllte Textvorlage (Zeilen mit #10).</summary>
    Body: string;
    Draft: Boolean;
    /// <summary>Adresse eines offenen Pull Requests für den Branch; '' ohne.</summary>
    Existing: string;
    /// <summary>Repository des Trackers „owner/repo“ (für den Hinweis bei einem Fork).</summary>
    Repository: string;
    /// <summary>Kein Pull Request angeboten.</summary>
    class function None: TAtlasEndPullOffer; static;
  end;

  /// <summary>Fortschritt nach einem Lauf der Schritte (#2123), im Hauptthread.</summary>
  TAtlasTrackerEndDone = reference to procedure(const AProgress: TAtlasTrackerEndProgress);

  /// <summary>Offene Schritte von APlan ab AProgress im Hintergrund schreiben und ADone im Hauptthread aufrufen
  /// (genau einmal).</summary>
  TAtlasTrackerEndSendEvent = reference to procedure(const APlan: TAtlasTrackerEndPlan;
    const AProgress: TAtlasTrackerEndProgress; const ADone: TAtlasTrackerEndDone);

  /// <summary>Erfasste Zeit für den Abschnitt „Zeit“ (#2123): Seconds 0 = kein Abschnitt; Rounding
  /// issues.timeRounding, Date Tag der Buchung, Text Beschreibung (Commit-Betreffe).</summary>
  TAtlasTrackerEndTime = record
    Seconds: Int64;
    Rounding: Integer;
    Date: TDateTime;
    Text: string;
    /// <summary>Keine Zeit zu buchen.</summary>
    class function None: TAtlasTrackerEndTime; static;
    /// <summary>Zeit von ASeconds Sekunden mit Rundung, Datum und Text.</summary>
    class function Create(ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
      const AText: string): TAtlasTrackerEndTime; static;
  end;

  /// <summary>Entscheidungen des Beenden-Dialogs, die die Logik des Ablaufs trifft (Internals): Änderung aus den
  /// Feldern, Abschluss, Original eines Duplikats, in einer Ablehnung genanntes Feld und Fehlertexte.</summary>
  IAtlasEndRules = interface
    ['{3E7A9C14-58B2-4F06-A1D3-9C4E2B7F6A81}']
    /// <summary>Änderung ohne Zustandsmaschine: Zustand AState ('' = nicht ändern), Kommentar, Übergabe.</summary>
    function EndChange(const AOptions: TAtlasTrackerSyncOptions; const AState, AComment: string;
      AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
    /// <summary>Änderung unter der Zustandsmaschine ARules mit dem Übergang AIndex.</summary>
    function EndTransition(const AOptions: TAtlasTrackerSyncOptions; const ARules: TAtlasTrackerStateRules;
      AIndex: Integer; const AComment: string; AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
    /// <summary>Vorbelegter Abschluss zum Zielzustand AState (#2135).</summary>
    function DefaultClose(const AState: string): TAtlasTrackerClose;
    /// <summary>AChange mit Abschluss AClose; bei Duplicate mit Original und Kommentar für den Ersatzweg.</summary>
    function WithClose(const AChange: TAtlasTrackerWrite; AClose: TAtlasTrackerClose;
      const ADuplicateOf, ANote: string): TAtlasTrackerWrite;
    /// <summary>Original eines Duplikats aus AText ("#123", "123" oder Adresse); False ohne gültiges.</summary>
    function DuplicateKey(const AKey, AText: string; out ADuplicate: string): Boolean;
    /// <summary>Längster Name aus ANames, der in AText als ganzes Wort steht; '' ohne.</summary>
    function MentionedField(const AText: string; const ANames: TArray<string>): string;
    /// <summary>Text zu einem gescheiterten Schreiben in AKey.</summary>
    function ErrorText(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
    /// <summary>Grund, warum kein Pull Request angelegt wurde; '' sonst.</summary>
    function PullProblem(const APull: TAtlasTrackerPullResult; const AHead, ARepository: string): string;
  end;

  /// <summary>Hinweis ganz oben im Beenden-Dialog: offene Akzeptanzkriterien (#3640). Sperrt nichts.</summary>
  TAtlasTrackerEndNotice = record
    /// <summary>Zeile; '' = kein Hinweis.</summary>
    Text: string;
    /// <summary>„Anzeigen“: läuft, nachdem der Dialog ohne Senden geschlossen ist; nil ohne.</summary>
    Show: TProc;
  end;

  /// <summary>Was der Dialog zeigt: Kennung, Einstellungen, ausgefüllte Kommentarvorlage (Zeilen mit #10) und Zeit.
  /// </summary>
  TAtlasTrackerEndRequest = record
    Key: string;
    Options: TAtlasTrackerSyncOptions;
    Comment: string;
    Time: TAtlasTrackerEndTime;
    /// <summary>Abschnitt „Abschluss“ mit Schließgrund zeigen (#2135, GitHub).</summary>
    CloseReasons: Boolean;
    /// <summary>Abschnitt „Pull Request anlegen“ (#2136, GitHub).</summary>
    Pull: TAtlasEndPullOffer;
    /// <summary>Entscheidungen des Dialogs (Änderung, Abschluss, Fehlertexte).</summary>
    Rules: IAtlasEndRules;
    /// <summary>Hinweiszeilen, die nicht am Senden hindern (Punkte der Checkliste ohne Test, #2644).</summary>
    Notes: TArray<string>;
    /// <summary>Offene Akzeptanzkriterien (#3640).</summary>
    Acceptance: TAtlasTrackerEndNotice;
    /// <summary>Beim Öffnen gesperrte Abschnitte (#2437); Änderungen kommen über IAtlasEndView.SetLocks.</summary>
    Locks: TAtlasTrackerWriteLocks;
    /// <summary>Anfrage zum Beenden von AKey mit Optionen und Kommentar.</summary>
    class function Create(const AKey: string; const AOptions: TAtlasTrackerSyncOptions;
      const AComment: string): TAtlasTrackerEndRequest; static;
  end;

  /// <summary>Ergebnis von Execute: Plan und Fortschritt (auch nach Abbrechen), ob alles geschrieben ist und die
  /// gezeigte erfasste Zeit (gilt mit Progress.TimeBooked).</summary>
  TAtlasTrackerEndOutcome = record
    Plan: TAtlasTrackerEndPlan;
    Progress: TAtlasTrackerEndProgress;
    Finished: Boolean;
    TimeSeconds: Int64;
  end;

  /// <summary>Der offene Beenden-Dialog für nachgeladene Werte (Benutzer, Zustände, Felder, Zeit) und den
  /// Kommentar-Editor (#1278).</summary>
  IAtlasEndView = interface
    ['{B81F2D47-3C69-4E0A-9D52-6A7E1C3F8B04}']
    /// <summary>Namen der Feldzeilen.</summary>
    function FieldNames: TArray<string>;
    /// <summary>Der Dialog zeigt den Abschnitt „Zeit“.</summary>
    function ShowsTime: Boolean;
    /// <summary>Benutzer vom Tracker für „Zuständigkeit übergeben an“ setzen.</summary>
    procedure SetUsers(const AUsers: TArray<string>);
    /// <summary>Zustände vom Tracker für die Klappliste setzen.</summary>
    procedure SetStates(const AStates: TArray<string>);
    /// <summary>Regeln des Zustandsfeldes setzen: unter einer Zustandsmaschine nur die erlaubten Übergänge.</summary>
    procedure SetRules(const ARules: TAtlasTrackerStateRules);
    /// <summary>Werte vom Tracker für die Zeile des Feldes AName setzen.</summary>
    procedure SetFieldValues(const AName: string; const AValues: TArray<string>);
    /// <summary>Felder des Projekts setzen, damit eine Ablehnung „Feld hinzufügen“ anbieten kann.</summary>
    procedure SetKnownFields(const ANames: TArray<string>);
    /// <summary>Arbeitstypen vom Tracker für die Zeile „Zeit“ setzen.</summary>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <summary>Zeiterfassung im Projekt aus: „Zeit“ abgewählt und gesperrt.</summary>
    procedure SetTimeOff;
    /// <summary>Kommentar-Editor mit Vorschlägen und Entwurf; nil = einfaches Feld. AAudience ist die Auswahl, wer
    /// den Kommentar sieht (#2436); nil = keine.</summary>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <summary>Abschnitte nach geänderten Rechten sperren bzw. freigeben (#2437).</summary>
    procedure SetLocks(const ALocks: TAtlasTrackerWriteLocks);
  end;

  /// <summary>Der Beenden-Dialog ist offen (vor dem Zeigen); AView gilt bis zum Schließen.</summary>
  TAtlasEndPrepared = reference to procedure(const AView: IAtlasEndView);

  /// <summary>Dialoge von Beginnen und Beenden; in der IDE Fenster, ohne Fenster still (Abbrechen).</summary>
  IAtlasWorkflowDialogs = interface
    ['{6C2E8A15-9F47-4B3D-8E01-D5A3B7C94F62}']
    /// <summary>„ATL-123 beenden“ modal; True, wenn nach „Senden“ alles geschrieben ist. AOutcome trägt Plan und
    /// Fortschritt auch nach Abbrechen.</summary>
    function EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
    /// <summary>„Zustand mit Kommentar“ (#2124) für AKey mit den Übergängen ACaptions; False bei Abbrechen. AAssist
    /// (darf nil sein) bindet den Kommentar-Editor; gesendet gilt der Entwurf als erledigt. AAudience wählt, wer den
    /// Kommentar sieht (#2436); nil = keine Auswahl.</summary>
    function AskState(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      const AAudience: IAtlasAudienceChoice; out AEntry: Integer; out AComment: string): Boolean;
    /// <summary>Kommentar zu einer anderen Änderung (#2434) mit der Überschrift ACaption; False bei Abbrechen.
    /// AComment: Vorgabe für das Feld, danach die Eingabe, mit #10 als Zeilenumbruch, '' = keiner. AAudience: Auswahl,
    /// wer ihn sieht (nil = keine).</summary>
    function AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice; var AComment: string): Boolean;
  end;

implementation

class function TAtlasTrackerFieldValue.Create(const AName, AValue: string): TAtlasTrackerFieldValue;
begin
  Result.Name := Trim(AName);
  Result.Value := Trim(AValue);
end;

class function TAtlasTrackerEndPlan.Create(const AChange: TAtlasTrackerWrite): TAtlasTrackerEndPlan;
begin
  Result.Time := TAtlasTrackerWorkItem.Create(0, 0, '', '');
  Result.Fields := nil;
  Result.Change := AChange;
  Result.Pull := TAtlasTrackerPullSpec.None;
end;

procedure TAtlasTrackerEndPlan.AddField(const AName, AValue: string);
begin
  if (Trim(AName) <> '') and (Trim(AValue) <> '') then
  begin
    Fields := Fields + [TAtlasTrackerFieldValue.Create(AName, AValue)];
  end;
end;

function TAtlasTrackerEndPlan.CommentPart: TAtlasTrackerWrite;
begin
  Result := Change;
  Result.State := '';
  Result.PreviousState := '';
  Result.Transition := TAtlasTrackerTransition.Create('', '');
  Result.FieldId := '';
  Result.Close := TAtlasTrackerClose.ByState;
  Result.DuplicateOf := '';
  Result.DuplicateNote := '';
end;

function TAtlasTrackerEndPlan.TransitionPart: TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.Empty;
  Result.StateField := Change.StateField;
  Result.State := Change.State;
  Result.PreviousState := Change.PreviousState;
  Result.AssigneeField := Change.AssigneeField;
  Result.Transition := Change.Transition;
  Result.FieldId := Change.FieldId;
  Result.Close := Change.Close;
  Result.DuplicateOf := Change.DuplicateOf;
  Result.DuplicateNote := Change.DuplicateNote;
  Result.GitHub := Change.GitHub;
end;

function TAtlasTrackerEndPlan.Has(AStep: TAtlasTrackerEndStep): Boolean;
begin
  case AStep of
    TAtlasTrackerEndStep.Time:
      Result := Time.Minutes > 0;
    TAtlasTrackerEndStep.Fields:
      Result := Length(Fields) > 0;
    TAtlasTrackerEndStep.PullRequest:
      Result := Pull.Wanted;
    TAtlasTrackerEndStep.Comment:
      Result := CommentPart.HasWork;
  else
    Result := TransitionPart.HasWork;
  end;
end;

function TAtlasTrackerEndPlan.HasWork: Boolean;
var
  mStep: TAtlasTrackerEndStep;
begin
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    if Has(mStep) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTrackerEndProgress.Empty: TAtlasTrackerEndProgress;
begin
  Result := Default(TAtlasTrackerEndProgress);
  Result.FailedStep := TAtlasTrackerEndStep.Time;
  Result.Outcome := TAtlasTrackerWriteResult.Ok;
  Result.Pull := TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.None);
end;

function TAtlasTrackerEndProgress.FieldDone(const AField: TAtlasTrackerFieldValue): Boolean;
var
  mKey, mDone: string;
begin
  mKey := AField.Key;
  for mDone in FieldsDone do
  begin
    if mDone = mKey then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasTrackerEndProgress.StateOf(const APlan: TAtlasTrackerEndPlan;
  AStep: TAtlasTrackerEndStep): TAtlasTrackerStepState;
var
  mDone: Boolean;
  mField: TAtlasTrackerFieldValue;
begin
  if not APlan.Has(AStep) then
  begin
    Exit(TAtlasTrackerStepState.Skipped);
  end;
  case AStep of
    TAtlasTrackerEndStep.Time:
      mDone := TimeBooked;
    TAtlasTrackerEndStep.Fields:
      begin
        mDone := True;
        for mField in APlan.Fields do
        begin
          mDone := mDone and FieldDone(mField);
        end;
      end;
    TAtlasTrackerEndStep.PullRequest:
      mDone := Pull.Stands;
    TAtlasTrackerEndStep.Comment:
      mDone := CommentDone;
  else
    mDone := TransitionDone;
  end;
  if mDone then
  begin
    Result := TAtlasTrackerStepState.Done;
  end
  else if Failed and (FailedStep = AStep) then
  begin
    Result := TAtlasTrackerStepState.Failed;
  end
  else
  begin
    Result := TAtlasTrackerStepState.Pending;
  end;
end;

function TAtlasTrackerEndProgress.Finished(const APlan: TAtlasTrackerEndPlan): Boolean;
var
  mStep: TAtlasTrackerEndStep;
begin
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    if StateOf(APlan, mStep) in [TAtlasTrackerStepState.Pending, TAtlasTrackerStepState.Failed] then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TAtlasTrackerEndProgress.Wrote: Boolean;
begin
  Result := TimeBooked or (Length(FieldsDone) > 0) or Pull.Stands or CommentDone or CommentWritten or TransitionDone;
end;

procedure TAtlasTrackerEndProgress.Fail(const APlan: TAtlasTrackerEndPlan; const AResult: TAtlasTrackerWriteResult);
var
  mStep: TAtlasTrackerEndStep;
begin
  Failed := False;
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    if StateOf(APlan, mStep) = TAtlasTrackerStepState.Pending then
    begin
      FailedStep := mStep;
      Break;
    end;
  end;
  Failed := True;
  FailedField := '';
  Outcome := AResult;
  DuplicateMissing := False;
end;

class function TAtlasTrackerWriteLocks.None: TAtlasTrackerWriteLocks;
begin
  Result := Default(TAtlasTrackerWriteLocks);
end;

function TAtlasTrackerWriteLocks.Allowed(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
begin
  Result := AChange;
  if State <> '' then
  begin
    Result.State := '';
    Result.PreviousState := '';
    Result.Transition := TAtlasTrackerTransition.Create('', '');
    Result.FieldId := '';
  end;
  if Close <> '' then
  begin
    // Nicht ByState: Ein freier Zustand im Projekt (GitHub) darf das Issue nicht schließen.
    Result.Close := TAtlasTrackerClose.KeepOpen;
    Result.DuplicateOf := '';
    Result.DuplicateNote := '';
  end;
  if Assign <> '' then
  begin
    Result.Assign := TAtlasTrackerAssign.Keep;
    Result.Assignee := '';
    Result.Sprint := TAtlasTrackerSprintRef.None;
  end;
  if Comment <> '' then
  begin
    Result.Comment := '';
    // Ersatz für „Duplikat“ auf älteren Servern: Auch das ginge als Kommentar hinaus.
    Result.DuplicateNote := '';
  end;
end;

function TAtlasTrackerWriteLocks.AllowedPlan(const APlan, ASent: TAtlasTrackerEndPlan;
  const AProgress: TAtlasTrackerEndProgress): TAtlasTrackerEndPlan;
var
  mField: TAtlasTrackerFieldValue;
  mFields: TArray<TAtlasTrackerFieldValue>;
begin
  Result := APlan;
  Result.Change := Allowed(APlan.Change);
  if AProgress.CommentDone or AProgress.CommentWritten then
  begin
    Result.Change.Comment := ASent.Change.Comment;
  end;
  if AProgress.CommentDone then
  begin
    Result.Change.Assign := ASent.Change.Assign;
    Result.Change.Assignee := ASent.Change.Assignee;
  end;
  if (Time <> '') and not AProgress.TimeBooked then
  begin
    Result.Time.Minutes := 0;
  end;
  if Fields <> '' then
  begin
    // Eigene Liste: Weist der Aufrufer APlan selbst zu, kann Result dieselbe Variable sein.
    mFields := nil;
    for mField in APlan.Fields do
    begin
      if AProgress.FieldDone(mField) then
      begin
        mFields := mFields + [mField];
      end;
    end;
    Result.Fields := mFields;
  end;
end;

function TAtlasTrackerWriteLocks.ReasonFor(const AChange: TAtlasTrackerWrite): string;
begin
  Result := '';
  if (Trim(AChange.State) <> '') or (AChange.Transition.Id <> '') then
  begin
    Result := State;
  end;
  if (Result = '') and ((AChange.Assign <> TAtlasTrackerAssign.Keep) or AChange.Sprint.IsSet) then
  begin
    Result := Assign;
  end;
  if (Result = '') and (Trim(AChange.Comment) <> '') then
  begin
    Result := Comment;
  end;
end;

class function TAtlasTrackerSyncOptions.Create(ASyncState: Boolean; const AStateField,
  AAssigneeField: string): TAtlasTrackerSyncOptions;
begin
  Result := Default(TAtlasTrackerSyncOptions);
  Result.SyncState := ASyncState;
  Result.StateField := Trim(AStateField);
  if Result.StateField = '' then
  begin
    Result.StateField := cDefaultStateField;
  end;
  Result.AssigneeField := Trim(AAssigneeField);
  if Result.AssigneeField = '' then
  begin
    Result.AssigneeField := cDefaultAssigneeField;
  end;
end;

function TAtlasTrackerSyncOptions.WithStart(const AStartState: string; AAssignOnStart: Boolean;
  const AStartComment: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.StartState := Trim(AStartState);
  Result.AssignOnStart := AAssignOnStart;
  Result.StartComment := AStartComment;
end;

function TAtlasTrackerSyncOptions.WithEnd(const AEndStates, AEndComment: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.EndStates := ParseList(AEndStates);
  Result.EndComment := AEndComment;
end;

function TAtlasTrackerSyncOptions.WithEndSteps(const AEndFields: string; AEndTime: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.EndFields := ParseList(AEndFields);
  Result.EndTime := AEndTime;
end;

function TAtlasTrackerSyncOptions.WithReview(const AReviewStates: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.ReviewStates := ParseList(AReviewStates);
end;

function TAtlasTrackerSyncOptions.WithGitHub(const AStateTarget, AProject: string;
  AAddToProject: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.ToProject := StateInProject(AStateTarget);
  Result.GitHub.Project := Trim(AProject);
  Result.GitHub.AddToProject := AAddToProject;
end;

function TAtlasTrackerSyncOptions.WithLinkBranch(ALinkBranch: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.LinkBranch := ALinkBranch;
end;

function TAtlasTrackerSyncOptions.WithPullRequest(ACreatePr: Boolean; const APrBase, APrBody: string;
  APrDraft: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.CreatePr := ACreatePr;
  Result.GitHub.PrBase := Trim(APrBase);
  Result.GitHub.PrBody := APrBody;
  Result.GitHub.PrDraft := APrDraft;
end;

function TAtlasTrackerSyncOptions.HasStartWork: Boolean;
begin
  Result := SyncState and ((StartState <> '') or AssignOnStart or (Trim(StartComment) <> ''));
end;

class function TAtlasEndPullOffer.None: TAtlasEndPullOffer;
begin
  Result := Default(TAtlasEndPullOffer);
  Result.Offered := False;
end;

class function TAtlasTrackerEndTime.None: TAtlasTrackerEndTime;
begin
  Result := Create(0, 1, 0, '');
end;

class function TAtlasTrackerEndTime.Create(ASeconds: Int64; ARounding: Integer; ADate: TDateTime;
  const AText: string): TAtlasTrackerEndTime;
begin
  Result.Seconds := ASeconds;
  Result.Rounding := ARounding;
  Result.Date := ADate;
  Result.Text := AText;
end;

class function TAtlasTrackerEndRequest.Create(const AKey: string; const AOptions: TAtlasTrackerSyncOptions;
  const AComment: string): TAtlasTrackerEndRequest;
begin
  Result.Key := AKey;
  Result.Options := AOptions;
  Result.Comment := AComment;
  Result.Time := TAtlasTrackerEndTime.None;
  Result.CloseReasons := False;
  Result.Pull := TAtlasEndPullOffer.None;
  Result.Rules := nil;
  Result.Locks := TAtlasTrackerWriteLocks.None;
end;

class function TAtlasTrackerSyncOptions.ParseList(const AText: string): TArray<string>;
var
  mText, mPart, mItem: string;
  mFound: Boolean;
begin
  Result := nil;
  // Zeilenumbrüche wie Kommas: erst das Paar, dann die einzelnen Zeichen.
  mText := StringReplace(StringReplace(AText, ';', ',', [rfReplaceAll]), #13#10, ',', [rfReplaceAll]);
  mText := StringReplace(StringReplace(mText, #13, ',', [rfReplaceAll]), #10, ',', [rfReplaceAll]);
  for mPart in mText.Split([',']) do
  begin
    if Trim(mPart) = '' then
    begin
      Continue;
    end;
    mFound := False;
    for mItem in Result do
    begin
      if SameText(mItem, Trim(mPart)) then
      begin
        mFound := True;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TAtlasTrackerSyncOptions.ListText(const AItems: TArray<string>): string;
begin
  Result := string.Join(', ', AItems);
end;

class function TAtlasTrackerSyncOptions.StateInProject(const AStateTarget: string): Boolean;
begin
  Result := not SameText(Trim(AStateTarget), cStateTargetLabel);
end;

function TAtlasTrackerFieldValue.Key: string;
begin
  Result := LowerCase(Trim(Name)) + '=' + Trim(Value);
end;

end.
