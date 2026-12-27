/// <summary>Dialog „ATL-123 beenden“ ohne Open Tools API: Zielzustand, Kommentar, Übergabe, Zeit und Pull
/// Request.</summary>
/// <remarks>
/// Dialog „ATL-123 beenden“ (#1266), ohne Open Tools API: Zielzustand
/// (issues.endStates und „Zustand nicht ändern“, dazu Werte vom Tracker,
/// Eingabe von Hand), Kommentar vorgefüllt aus issues.endComment und das
/// Häkchen „Zuständigkeit übergeben an“ mit der Benutzerliste vom Tracker.
/// - Geschrieben wird nur mit „Senden“: OnSend schreibt im Hintergrund und
///   meldet über StepsDone im Hauptthread. Solange gesendet wird, sind Felder
///   und „Abbrechen“ gesperrt und der Dialog schließt nicht (die Zeitgrenze
///   des Schreibens setzt der Aufrufer).
/// - Fehler erscheinen im Dialog mit dem Text des Trackers (ErrorText, z. B.
///   „Keine Schreibrechte für ATL-123 (403).“); nichts wird wiederholt, der
///   Benutzer kann ändern und erneut senden oder abbrechen.
/// - Strg+Enter sendet; Esc bricht ab.
/// - Das Kommentarfeld ist der Kommentar-Editor (#1278): Vorschläge, Textbausteine
///   und Entwurf, sobald APrepare ihn bindet; die Vorlage gilt nicht als Entwurf,
///   ein vorhandener Entwurf wird mit „Übernehmen“ angeboten. Abbrechen behält
///   den Entwurf, erfolgreiches Senden löscht ihn.
/// - Unter einer Zustandsmaschine (#2122, SetRules) heißt die Klappliste
///   „Übergang (ab „In Bearbeitung“)“ und bietet nur „Zustand nicht ändern“
///   und die erlaubten Übergänge an, mit bekanntem Ziel dahinter („Zur Prüfung
///   geben → Zur Prüfung“). Vorgewählt ist der erste Übergang in einen
///   Zustand aus issues.endStates (Reihenfolge = Vorliebe); ist der erste
///   Wunsch ab hier nicht erlaubt, sagt es die Hinweiszeile.
/// - Ablauf-Reihenfolge (#2123): Mit erfasster Zeit (TAtlasTrackerEndTime,
///   issues.endTime) steht oben „Zeit“ mit Dauer und Arbeitstyp, darunter je
///   Feld aus issues.endFields eine Zeile mit den Werten vom Tracker
///   (Rows.SetFieldValues). „Senden“ übergibt den Plan (TAtlasTrackerEndPlan) mit
///   dem bisherigen Fortschritt an OnSend; geschrieben wird Zeit → Felder →
///   Kommentar → Zustand bzw. Übergang (IAtlasEndRules). Die Zeile über
///   den Knöpfen zeigt die Schritte mit ✓/✗; Geschriebenes wird gesperrt und
///   beim erneuten Senden übersprungen. Nennt die Ablehnung ein gezeigtes Feld,
///   wird seine Zeile markiert; nennt sie ein anderes Feld des Projekts
///   (Rows.SetKnownFields), bietet „Feld „…“ hinzufügen“ eine Zeile dafür an (nur
///   für dieses Mal). Abbrechen nach einem Teilerfolg liefert den Fortschritt
///   trotzdem (Execute), damit gebuchte Zeit nicht noch einmal angeboten wird.
/// - Abschluss (#2135, nur GitHub, Request.CloseReasons; TAtlasEndCloseRows):
///   „Erledigt“, „Nicht geplant“, „Duplikat von [#123]“ oder „Offen lassen“.
///   Vorbelegt nach dem Zielzustand (Request.Rules.DefaultClose), bis
///   der Benutzer selbst wählt; „Senden“ heißt dann „Als Duplikat schließen“
///   bzw. „Als nicht geplant schließen“. Ein gültiges Original setzt
///   „Duplikat von #n.“ in den Kommentar, solange er nicht von Hand geändert
///   ist. Ohne gültiges Original wird nicht gesendet; ob es das Original gibt,
///   prüft der Lauf vor dem ersten Schreiben (Progress.DuplicateMissing).
/// - Pull Request (#2136, nur GitHub mit Git, Request.Pull; TAtlasEndPullRows):
///   Abschnitt „Pull Request anlegen“ nach dem Abschluss; angehakt heißt
///   „Offen lassen“ „Schließt der Merge“ und ist vorbelegt (das Issue schließt
///   „Closes #n“ beim Merge), „Senden“ heißt „Pushen und PR anlegen“. Bei
///   „Nicht geplant“ und „Duplikat“ entfällt der Pull Request.
/// - Offene Akzeptanzkriterien (#3640, Request.Acceptance): Zeile ganz oben in der Warnfarbe, sie sperrt nichts;
///   „Anzeigen“ schließt den Dialog ohne zu senden (der Entwurf bleibt) und zeigt sie in der Issue-Vorschau.
/// - Hinweise (#2644, Request.Notes): je Hinweis eine umbrechende Zeile über den Schritten, etwa Punkte der
///   Checkliste ohne Test; sie halten nichts auf.
/// - Ohne Recht (#2437, Request.Locks bzw. SetLocks; TAtlasEndLocks): Der Abschnitt ist grau mit Schloss und Grund und
///   geht nicht hinaus, auch wenn die Rechte erst nach dem Öffnen eintreffen. „Senden“ bleibt frei: Ist nichts mehr
///   zu schreiben, endet das Issue ohne Schreiben. Ein nicht gesendeter Kommentar bleibt im Entwurf.
/// Entscheidungen (Übergang, Abschluss, Fehlertexte) kommen über IAtlasEndRules
/// aus dem Root; die Zusammenfassung nach dem Beenden bildet der Root.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.EndDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.StateDialog,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.EndPullRows,
  Atlas.IDE.Tracker.Issues.Hosting.CommentLock,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type

  /// <summary>Zeile eines Feldes aus issues.endFields (#2123).</summary>
  TAtlasEndFieldRow = record
    Name: string;
    Caption: TLabel;
    Box: TAtlasValueBox;
  end;

  TAtlasEndCloseRows = class;

  TAtlasEndLocks = class;
  TAtlasEndHintRows = class;

  /// <summary>Die Steuerelemente des Dialogs (für Tests und APrepare). Comment ist das Memo des Editors.</summary>
  TAtlasEndDialogParts = record
    /// <summary>Abschnitt „Zeit“ (#2123); nil ohne erfasste Zeit.</summary>
    BookTime: TCheckBox;
    Duration: TEdit;
    WorkType: TAtlasValueBox;
    Fields: TArray<TAtlasEndFieldRow>;
    StateLabel: TLabel;
    State: TAtlasValueBox;
    /// <summary>Abschnitt „Abschluss“ (#2135); die Knöpfe sind nil ohne Request.CloseReasons.</summary>
    Close: TAtlasEndCloseRows;
    /// <summary>Beschriftung des Abschlusses.</summary>
    CloseLabel: TLabel;
    CloseCompleted: TRadioButton;
    CloseNotPlanned: TRadioButton;
    CloseDuplicate: TRadioButton;
    CloseKeepOpen: TRadioButton;
    DuplicateOf: TEdit;
    /// <summary>Abschnitt „Pull Request anlegen“ (#2136); ohne Steuerelemente ohne Request.Pull.Offered.</summary>
    Pull: TAtlasEndPullRows;
    Editor: TAtlasCommentEditor;
    Comment: TMemo;
    /// <summary>Beschriftung des Kommentars.</summary>
    CommentLabel: TLabel;
    HandOver: TCheckBox;
    Assignee: TAtlasValueBox;
    Note: TLabel;
    /// <summary>Offene Akzeptanzkriterien (Request.Acceptance, #3640) mit „Anzeigen“; nil ohne.</summary>
    Acceptance: TAtlasWrapLabel;
    AcceptanceShow: TLabel;
    /// <summary>Hinweise aus Request.Notes; leer ohne.</summary>
    Notes: TArray<TAtlasWrapLabel>;
    /// <summary>Zeilen für Acceptance und Notes.</summary>
    Hints: TAtlasEndHintRows;
    /// <summary>Schritte mit ✓/✗ nach dem ersten Senden.</summary>
    Steps: TLabel;
    /// <summary>„Feld „…“ hinzufügen“; sichtbar, wenn eine Ablehnung ein nicht gezeigtes Feld nennt.</summary>
    AddField: TButton;
    Send: TButton;
    Cancel: TButton;
    /// <summary>Sperren der Abschnitte ohne Recht (#2437).</summary>
    Locks: TAtlasEndLocks;
  end;

  TAtlasTrackerEndDialog = class;

  /// <summary>Hinweise des Beenden-Dialogs: offene Akzeptanzkriterien (#3640) ganz oben, die übrigen (#2644) über den
  /// Schritten. Sie sperren nichts. Gehört dem Dialog.</summary>
  TAtlasEndHintRows = class(TComponent)
  private
    FDialog: TAtlasTrackerEndDialog;
    FShowsAcceptance: Boolean;
    /// <summary>„Anzeigen“: schließen, ohne zu senden.</summary>
    procedure ShowClick(Sender: TObject);
  public
    /// <summary>Zeile mit den offenen Akzeptanzkriterien ANotice und „Anzeigen“; ohne Text nichts.</summary>
    constructor CreateRows(ADialog: TAtlasTrackerEndDialog; const ANotice: TAtlasTrackerEndNotice);
    /// <summary>Je Hinweis aus ANotes eine umbrechende Zeile.</summary>
    procedure AddNotes(const ANotes: TArray<string>);
    /// <summary>Farben aus dem Thema übernehmen.</summary>
    procedure ApplyColors;
    /// <summary>„Anzeigen“ wurde geklickt: Nach dem Schließen Request.Acceptance.Show rufen.</summary>
    property ShowsAcceptance: Boolean read FShowsAcceptance;
  end;

  /// <summary>Abschnitte „Zeit“ und Felder des Beenden-Dialogs (#2123): Werte vom Tracker, Sperren nach dem
  /// Schreiben, Markieren des abgelehnten Feldes und „Feld hinzufügen“. Gehört dem Dialog.</summary>
  TAtlasEndStepRows = class(TComponent)
  private
    FDialog: TAtlasTrackerEndDialog;
    FTime: TAtlasTrackerEndTime;
    FKnownFields: TArray<string>;
    FMissingField: string;
    FTimeOff: Boolean;
    /// <summary>Häkchen „Zeit“, wie es vor der Sperre stand (#2437).</summary>
    FBookTime: Boolean;
    /// <summary>Zeile für die erfasste Zeit anlegen.</summary>
    procedure AddTime;
    /// <summary>Abschnitt „Zeit“ sperren bzw. freigeben; ATimeBooked: schon gebucht.</summary>
    procedure LockTime(ABusy, ATimeBooked: Boolean);
    /// <summary>„Feld hinzufügen“ zeigen, solange ein Feld fehlt und Felder frei sind.</summary>
    procedure ShowAddField;
    /// <summary>Zeile für das Feld AName bei ATop anlegen.</summary>
    function NewFieldRow(const AName: string; ATop: Integer): TAtlasEndFieldRow;
    /// <summary>Fehlendes Feld hinzufügen.</summary>
    procedure AddFieldClick(Sender: TObject);
  public
    /// <summary>Zeilen der Schritte im Dialog ADialog.</summary>
    constructor CreateRows(ADialog: TAtlasTrackerEndDialog; const ATime: TAtlasTrackerEndTime;
      const AFields: TArray<string>);
    /// <summary>Arbeitstypen vom Tracker für den Abschnitt „Zeit“.</summary>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <summary>Zeiterfassung im Projekt aus: „Zeit“ abgewählt und gesperrt.</summary>
    procedure SetTimeOff;
    /// <summary>Werte vom Tracker für die Zeile des Feldes AName.</summary>
    procedure SetFieldValues(const AName: string; const AValues: TArray<string>);
    /// <summary>Felder des Projekts, damit eine Ablehnung, die ein nicht gezeigtes nennt, „Feld hinzufügen“
    /// anbietet.</summary>
    procedure SetKnownFields(const ANames: TArray<string>);
    /// <summary>Zeile für Feld AName unter den übrigen Feldern (nur für dieses Mal); die vorhandene, wenn es sie
    /// schon gibt. Liefert ihren Index in Parts.Fields.</summary>
    function AddFieldRow(const AName: string): Integer;
    /// <summary>Zeit und Felder in APlan; ist die Zeit schon gebucht, bleibt ABookedTime. False bei ungültiger
    /// Dauer.</summary>
    function Fill(var APlan: TAtlasTrackerEndPlan; const ABookedTime: TAtlasTrackerWorkItem;
      ATimeBooked: Boolean): Boolean;
    /// <summary>Zeit und Felder sperren (ABusy) bzw. wieder freigeben, Geschriebenes bleibt gesperrt.</summary>
    procedure Lock(ABusy: Boolean; const AProgress: TAtlasTrackerEndProgress);
    /// <summary>Ablehnung: genanntes Feld markieren bzw. „Feld hinzufügen“ anbieten; liefert den Namen des Feldes
    /// für die Hinweiszeile ('' ohne).</summary>
    function MarkRejected(const AProgress: TAtlasTrackerEndProgress): string;
  end;

  /// <summary>Abschnitt „Abschluss“ des Beenden-Dialogs (#2135, GitHub): Schließgrund, Original eines Duplikats,
  /// Beschriftung von „Senden“. Ohne Request.CloseReasons ohne Steuerelemente; Apply lässt die Änderung dann, wie
  /// sie ist. Gehört dem Dialog.</summary>
  TAtlasEndCloseRows = class(TComponent)
  private
    FDialog: TAtlasTrackerEndDialog;
    FTouched: Boolean;
    FUpdating: Boolean;
    /// <summary>Kommentar, den der Dialog zuletzt selbst eingesetzt hat (Vorlage bzw. „Duplikat von #n.“).</summary>
    FFilled: string;
    /// <summary>Auswahl der Art des Abschlusses anlegen.</summary>
    procedure AddRadios;
    /// <summary>Zielzustand geändert: Abschluss vorbelegen, bis der Benutzer ihn selbst wählt.</summary>
    procedure StateChange(Sender: TObject);
    /// <summary>Abschluss vom Benutzer gewählt.</summary>
    procedure RadioClick(Sender: TObject);
    /// <summary>Duplikat geändert: Kommentar vorbelegen, solange er unverändert ist.</summary>
    procedure DuplicateChange(Sender: TObject);
    /// <summary>Kommentar mit LF als Zeilenende.</summary>
    function CommentText: string;
    /// <summary>Abschluss AClose zeigen.</summary>
    procedure Show(AClose: TAtlasTrackerClose);
    /// <summary>Beschriftung von „Senden“ nach AClose; ohne Recht zum Schließen bleibt sie neutral.</summary>
    procedure ShowSend(AClose: TAtlasTrackerClose);
    /// <summary>Vorbelegung: mit Pull Request „Offen lassen“ (schließt der Merge), sonst nach dem Zielzustand.
    /// </summary>
    function Preset: TAtlasTrackerClose;
  public
    /// <summary>Zeilen des Abschlusses im Dialog ADialog; AShow blendet sie ein.</summary>
    constructor CreateRows(ADialog: TAtlasTrackerEndDialog; AShow: Boolean);
    /// <summary>Nach dem Aufbau des Dialogs: Vorbelegung nach dem Zielzustand, Kommentar merken.</summary>
    procedure Start;
    /// <summary>Gewählter Abschluss; ByState ohne Abschnitt.</summary>
    function Chosen: TAtlasTrackerClose;
    /// <summary>Abschluss wählen wie mit der Maus (auch für Tests).</summary>
    procedure Choose(AClose: TAtlasTrackerClose);
    /// <summary>AChange mit dem gewählten Abschluss.</summary>
    function Apply(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
    /// <summary>„Duplikat von“ ohne gültiges Original: Hinweis zeigen; dann nicht senden.</summary>
    function Blocked(const AProgress: TAtlasTrackerEndProgress): Boolean;
    /// <summary>Häkchen „Pull Request anlegen“ geändert (#2136): Vorbelegung und Beschriftungen neu.</summary>
    procedure PullChanged(Sender: TObject);
    /// <summary>Knöpfe sperren (ABusy) bzw. freigeben; nach dem Schreiben des Zustands bleibt der Abschluss.</summary>
    procedure Lock(ABusy: Boolean; const AProgress: TAtlasTrackerEndProgress);
  end;

  /// <summary>Sperren des Beenden-Dialogs ohne Recht (#2437): Gründe je Abschnitt, Schloss und Tooltip, Häkchen
  /// während der Sperre, und welcher Kommentar im Entwurf bleibt. Gehört dem Dialog.</summary>
  TAtlasEndLocks = class(TComponent)
  strict private
    /// <summary>Der Dialog.</summary>
    FDialog: TAtlasTrackerEndDialog;
    /// <summary>Gründe je Abschnitt; '' = frei.</summary>
    FReasons: TAtlasTrackerWriteLocks;
    /// <summary>Gesperrte Steuerelemente.</summary>
    FControls: TAtlasControlLocks;
    /// <summary>Sperre des Kommentarfelds; nil, bis es angelegt ist.</summary>
    FComment: TAtlasCommentLock;
    /// <summary>Beschriftung des Zustands ohne Schloss.</summary>
    FStateCaption: string;
    /// <summary>Hinweis der Beschriftung des Zustands ohne Sperre.</summary>
    FStateHint: string;
    /// <summary>Häkchen „Zuständigkeit übergeben an“, wie es vor der Sperre stand.</summary>
    FHandOver: Boolean;
  public
    /// <summary>Sperren des Dialogs ADialog mit den Gründen AReasons.</summary>
    constructor CreateLocks(ADialog: TAtlasTrackerEndDialog; const AReasons: TAtlasTrackerWriteLocks);
    /// <summary>ALabel zeigt ACaption mit Hinweis AHint; mit AReason ein Schloss davor und den Grund als Hinweis.
    /// </summary>
    procedure ShowLabel(ALabel: TLabel; const ACaption, AHint, AReason: string);
    /// <summary>ABox sperren bzw. freigeben: gesperrt ohne Haken, AWanted merkt sich den bisherigen.</summary>
    procedure LockCheck(ABox: TCheckBox; AOpen: Boolean; const AReason: string; var AWanted: Boolean);
    /// <summary>Zustand mit der Beschriftung ACaption und ihrem Hinweis AHint.</summary>
    procedure ShowState(const ACaption, AHint: string);
    /// <summary>Zustand sperren bzw. freigeben (AOpen: es wird nicht gesendet).</summary>
    procedure LockState(AOpen: Boolean);
    /// <summary>Kommentarfeld sperren bzw. freigeben (AOpen: es wird nicht gesendet); Geschriebenes bleibt zu, ohne
    /// Schloss.</summary>
    procedure LockComment(AOpen: Boolean);
    /// <summary>Übergabe sperren bzw. freigeben wie den Kommentar, mit dem sie hinausgeht. Gesperrt rückt die
    /// Klappliste für das Schloss nach rechts.</summary>
    procedure LockHandOver(AOpen: Boolean);
    /// <summary>Der gesendete Kommentar braucht keinen Entwurf mehr; ein wegen der Sperre zurückgehaltener bleibt
    /// darin.</summary>
    procedure CommentSent;
    /// <summary>Gründe je Abschnitt; '' = frei. Wirkt mit dem nächsten Sperren.</summary>
    property Reasons: TAtlasTrackerWriteLocks read FReasons write FReasons;
    /// <summary>Gesperrte Steuerelemente.</summary>
    property Controls: TAtlasControlLocks read FControls;
  end;

  /// <summary>Was der Beenden-Dialog bekommt: Issue, Optionen, Zustände und Regeln.</summary>
  TAtlasEndDialogInput = record
    Key: string;
    Options: TAtlasTrackerSyncOptions;
    /// <summary>Regeln des Zustandsfeldes vom Tracker (#2122).</summary>
    StateRules: TAtlasTrackerStateRules;
    States: TArray<string>;
    /// <summary>Entscheidungen aus Request.Rules.</summary>
    EndRules: IAtlasEndRules;
  end;

  /// <summary>Lauf des Sendens: Plan, Fortschritt und Stand.</summary>
  TAtlasEndDialogRun = record
    Plan: TAtlasTrackerEndPlan;
    Progress: TAtlasTrackerEndProgress;
    Sending: Boolean;
    Sent: Boolean;
  end;

  TAtlasTrackerEndDialog = class(TAtlasDialog, IAtlasEndView)
  private
    FRows: TAtlasEndStepRows;
    FParts: TAtlasEndDialogParts;
    FOnSend: TAtlasTrackerEndSendEvent;
    FInput: TAtlasEndDialogInput;
    FRun: TAtlasEndDialogRun;
    /// <summary>Zeile für den Zielzustand anlegen.</summary>
    procedure AddState;
    /// <summary>Kommentarfeld mit AComment anlegen.</summary>
    procedure AddComment(const AComment: string);
    /// <summary>Zeile für die Übergabe anlegen.</summary>
    function AddHandOver: TPanel;
    /// <summary>Schalter bei ATop anlegen.</summary>
    procedure AddButtons(ATop: Integer);
    /// <summary>Senden.</summary>

    procedure SendClick(Sender: TObject);
    /// <summary>Name eingetragen: übergeben.</summary>
    procedure AssigneeChange(Sender: TObject);
    /// <summary>Während des Sendens nicht schließen.</summary>
    procedure DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
    /// <summary>Tasten des Dialogs; im Kommentarfeld sendet der Editor selbst.</summary>
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Sendezustand AValue setzen.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>Esc im Kommentarfeld: schließen, außer beim Senden.</summary>
    procedure EditorCancel(Sender: TObject);
    /// <summary>Übergänge des aktuellen Zustands zeigen.</summary>
    procedure ShowTransitions;
    /// <summary>Index des gewählten Übergangs.</summary>
    function ChosenTransition: Integer;
    /// <summary>Schritte erledigt mit Fortschritt AProgress.</summary>
    procedure StepsDone(const AProgress: TAtlasTrackerEndProgress);
  protected
    procedure ThemeChanged; override;
  public
    /// <summary>Dialog für die Anfrage ARequest.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARequest: TAtlasTrackerEndRequest);
    /// <summary>Plan nach den Feldern, ohne gesperrte Abschnitte; False bei ungültiger Dauer.</summary>
    function Plan(out APlan: TAtlasTrackerEndPlan): Boolean;
    /// <summary>Werte des Zustandsfeldes vom Tracker als weitere Vorschläge hinter issues.endStates.</summary>
    procedure SetStates(const AStates: TArray<string>);
    /// <summary>Regeln des Zustandsfeldes vom Tracker (#2122): Unter einer Zustandsmaschine bietet die Klappliste
    /// nur die erlaubten Übergänge an; ohne bleibt sie bei den Zuständen.</summary>
    procedure SetRules(const ARules: TAtlasTrackerStateRules);
    /// <summary>Benutzer vom Tracker für „Zuständigkeit übergeben an“.</summary>
    procedure SetUsers(const AUsers: TArray<string>);
    /// <summary>Namen der Feldzeilen (IAtlasEndView).</summary>
    function FieldNames: TArray<string>;
    /// <inheritdoc/>
    function ShowsTime: Boolean;
    /// <inheritdoc/>
    procedure SetFieldValues(const AName: string; const AValues: TArray<string>);
    /// <inheritdoc/>
    procedure SetKnownFields(const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <inheritdoc/>
    procedure SetTimeOff;
    /// <summary>Kommentar-Editor mit Vorschlägen und Entwurf binden; nil = einfaches Feld.</summary>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasTrackerWriteLocks);
    /// <summary>Änderung nach den Feldern, auch den gesperrten; ohne sie: Plan.</summary>
    function Change: TAtlasTrackerWrite;
    /// <summary>Modal zeigen; True, wenn nach „Senden“ alles geschrieben ist. AOutcome trägt Plan und Fortschritt
    /// auch nach Abbrechen. APrepare (darf nil sein) passt das Fenster vorher an und kann Werte nachladen
    /// (SetUsers, SetFieldValues, SetWorkTypes).</summary>
    class function Execute(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TProc<TAtlasTrackerEndDialog>; out AOutcome: TAtlasTrackerEndOutcome): Boolean; static;
    /// <summary>Meldet das Senden.</summary>
    property OnSend: TAtlasTrackerEndSendEvent read FOnSend write FOnSend;
    /// <summary>Abschnitte „Zeit“ und Felder (#2123).</summary>
    property Rows: TAtlasEndStepRows read FRows;
    /// <summary>Senden war erfolgreich.</summary>
    property Sent: Boolean read FRun.Sent;
    /// <summary>Wird gesendet?</summary>

    property Sending: Boolean read FRun.Sending;
    /// <summary>Gesendete Änderung (gilt mit Sent).</summary>
    property SentChange: TAtlasTrackerWrite read FRun.Plan.Change;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasEndDialogParts read FParts;
  end;

  /// <summary>Beenden- und Zustandsdialog als Fenster (IAtlasWorkflowDialogs).</summary>
  TAtlasWorkflowDialogs = class(TInterfacedObject, IAtlasWorkflowDialogs)
  private
    FCommentRules: IAtlasCommentRules;
  public
    /// <summary>ACommentRules: Entscheidungen der Kommentarfelder beider Dialoge.</summary>
    constructor Create(const ACommentRules: IAtlasCommentRules);
    /// <inheritdoc/>
    function EndIssue(const ARequest: TAtlasTrackerEndRequest; const AOnSend: TAtlasTrackerEndSendEvent;
      const APrepare: TAtlasEndPrepared; out AOutcome: TAtlasTrackerEndOutcome): Boolean;
    /// <inheritdoc/>
    function AskState(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      const AAudience: IAtlasAudienceChoice; out AEntry: Integer; out AComment: string): Boolean;
    /// <summary>Dialog von AskState, noch nicht gezeigt; der Aufrufer gibt ihn frei.</summary>
    function NewStateDialog(const AKey: string; const ACaptions: TArray<string>; const AAssist: IAtlasCommentAssist;
      const AAudience: IAtlasAudienceChoice): TAtlasTrackerStateDialog;
    /// <inheritdoc/>
    function AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice; var AComment: string): Boolean;
    /// <summary>Dialog von AskComment mit AText im Feld, noch nicht gezeigt; der Aufrufer gibt ihn frei.</summary>
    function NewCommentDialog(const ACaption: string; const AAudience: IAtlasAudienceChoice;
      const AText: string): TAtlasTrackerStateDialog;
  end;

  /// <summary>Texte des Beenden-Dialogs ohne Fenster.</summary>
  TAtlasTrackerEndTexts = class
  public
    /// <summary>Vorschläge der Klappliste Zielzustand: „Zustand nicht ändern“, dann AOptions.EndStates.</summary>
    class function StateChoices(const AOptions: TAtlasTrackerSyncOptions): TArray<string>; static;
    /// <summary>Einträge der Klappliste unter ARules: „Zustand nicht ändern“, dann je Übergang ChoiceText mit
    /// bekanntem Ziel aus AStates.</summary>
    class function TransitionChoices(const ARules: TAtlasTrackerStateRules;
      const AStates: TArray<string>): TArray<string>; static;
    /// <summary>„✓ 1 Zeit   ✗ 2 Felder   3 Kommentar   4 Übergang“: geplante Schritte mit ihrem Stand.</summary>
    class function StepsText(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress): string;
      static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Contract.Time;

const
  cGap = 8;
  cDialogWidth = 520;
  cCommentHeight = 150;
  /// <summary>Leiste des Kommentar-Editors (Vorschau, Textbaustein, Entwurf).</summary>
  cEditorBarHeight = 30;
  /// <summary>Breite der Beschriftungen vor den Klapplisten.</summary>
  cLabelWidth = 176;
  /// <summary>Höhe der Zeilen für Kommentar-Beschriftung, Hinweis und Schritte.</summary>
  cTextRowHeight = 20;
  /// <summary>Oberkante der Häkchen in einer Zeile mit Klappliste.</summary>
  cCheckTop = 3;
  /// <summary>Breite eines Knopfes über seiner Beschriftung.</summary>
  cButtonPadding = 32;
  /// <summary>Linker Rand der Eingaben hinter den Beschriftungen.</summary>
  cFieldLeft = 180;
  cFieldWidth = 240;
  cDurationWidth = 80;
  cRowHeight = 26;
  /// <summary>Oberkante der Beschriftung in einer Zeile mit Klappliste.</summary>
  cLabelTop = 4;
  /// <summary>Breite eines Auswahlknopfs über seiner Beschriftung.</summary>
  cRadioPadding = 24;
  cDuplicateWidth = 110;
  /// <summary>Platz für das Schloss vor einer Beschriftung.</summary>
  cLockWidth = 24;
  cDoneMark = '✓ ';
  cFailedMark = '✗ ';

/// <summary>Breite von AButton nach seiner Beschriftung.</summary>
procedure FitButton(ADialog: TAtlasTrackerEndDialog; AButton: TButton);
begin
  ADialog.Canvas.Font := ADialog.Font;
  AButton.Width := ADialog.Canvas.TextWidth(AButton.Caption) + ADialog.ScaleValue(cButtonPadding);
end;

/// <summary>Knopf mit ACaption in der Knopfleiste AParent.</summary>
function NewButton(ADialog: TAtlasTrackerEndDialog; AParent: TWinControl; const ACaption: string): TButton;
begin
  Result := TButton.Create(ADialog);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  FitButton(ADialog, Result);
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, 0, 0, cGap, cGap div 2);
end;

/// <summary>Fehler rot in der Hinweiszeile ANote.</summary>
procedure ShowErrorNote(ANote: TLabel; const AText: string);
begin
  ANote.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  // Mit seFont übergeht der Stil Font.Color.
  ANote.StyleElements := ANote.StyleElements - [seFont];
  ANote.Caption := AText;
end;

{ TAtlasEndStepRows }

constructor TAtlasEndStepRows.CreateRows(ADialog: TAtlasTrackerEndDialog; const ATime: TAtlasTrackerEndTime;
  const AFields: TArray<string>);
var
  mName: string;
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  FTime := ATime;
  AddTime;
  for mName in AFields do
  begin
    FDialog.FParts.Fields := FDialog.FParts.Fields + [NewFieldRow(mName, FDialog.NextTop)];
  end;
end;

/// <summary>Abschnitt „Zeit“ mit Dauer (gerundet) und Arbeitstyp; nur mit erfasster Zeit.</summary>
procedure TAtlasEndStepRows.AddTime;
var
  mRow: TPanel;
  mDialog: TAtlasTrackerEndDialog;
begin
  if FTime.Seconds <= 0 then
  begin
    Exit;
  end;
  mDialog := FDialog;
  mRow := mDialog.AddRow(cRowHeight);
  mDialog.FParts.BookTime := TCheckBox.Create(mDialog);
  mDialog.FParts.BookTime.Parent := mRow;
  mDialog.FParts.BookTime.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndTime);
  mDialog.FParts.BookTime.Left := 0;
  mDialog.FParts.BookTime.Top := mDialog.ScaleValue(cCheckTop);
  mDialog.FParts.BookTime.Width := mDialog.ScaleValue(cLabelWidth);
  mDialog.FParts.BookTime.Checked := True;
  mDialog.FParts.Duration := TEdit.Create(mDialog);
  mDialog.FParts.Duration.Parent := mRow;
  mDialog.FParts.Duration.Left := mDialog.ScaleValue(cFieldLeft);
  mDialog.FParts.Duration.Top := 0;
  mDialog.FParts.Duration.Width := mDialog.ScaleValue(cDurationWidth);
  mDialog.FParts.Duration.Text := TAtlasTimeRounding.ClockText(Int64(TAtlasTimeRounding.Minutes(FTime.Seconds,
    FTime.Rounding)) * SecsPerMin);
  mDialog.FParts.WorkType := TAtlasValueBox.Create(mDialog);
  mDialog.FParts.WorkType.Parent := mRow;
  mDialog.FParts.WorkType.Left := mDialog.ScaleValue(cFieldLeft + cDurationWidth + cGap);
  mDialog.FParts.WorkType.Top := 0;
  mDialog.FParts.WorkType.Width := mDialog.ScaleValue(cFieldWidth - cDurationWidth - cGap);
end;

/// <summary>Zeile für Feld AName mit Oberkante ATop (alTop ordnet nach Top ein).</summary>
function TAtlasEndStepRows.NewFieldRow(const AName: string; ATop: Integer): TAtlasEndFieldRow;
var
  mRow: TPanel;
  mDialog: TAtlasTrackerEndDialog;
begin
  mDialog := FDialog;
  mRow := TPanel.Create(mDialog);
  // Lage vor Align und Parent, damit die Zeile an ihrer Stelle einsortiert wird.
  mRow.Top := ATop;
  mRow.Height := mDialog.ScaleValue(cRowHeight);
  mRow.AlignWithMargins := True;
  mRow.Margins.SetBounds(mDialog.ScaleValue(TAtlasDialog.cRowGap), mDialog.ScaleValue(TAtlasDialog.cRowGap div 2),
    mDialog.ScaleValue(TAtlasDialog.cRowGap), 0);
  mRow.BevelOuter := bvNone;
  mRow.Caption := '';
  mRow.Align := alTop;
  mRow.Parent := mDialog;
  Result.Name := Trim(AName);
  Result.Caption := mDialog.AddLabel(mRow, Result.Name + ':');
  Result.Caption.AutoSize := False;
  Result.Caption.Width := mDialog.ScaleValue(cLabelWidth);
  Result.Caption.EllipsisPosition := epEndEllipsis;
  Result.Caption.Hint := Result.Name;
  Result.Caption.ShowHint := True;
  Result.Box := TAtlasValueBox.Create(mDialog);
  Result.Box.Parent := mRow;
  Result.Box.Left := mDialog.ScaleValue(cFieldLeft);
  Result.Box.Top := 0;
  Result.Box.Width := mDialog.ScaleValue(cFieldWidth);
end;

procedure TAtlasEndStepRows.AddFieldClick(Sender: TObject);
var
  mIndex: Integer;
begin
  if (FMissingField = '') or FDialog.Sending then
  begin
    Exit;
  end;
  mIndex := AddFieldRow(FMissingField);
  FMissingField := '';
  FDialog.FParts.AddField.Visible := False;
  if FDialog.FParts.Fields[mIndex].Box.CanFocus and FDialog.Showing then
  begin
    FDialog.FParts.Fields[mIndex].Box.SetFocus;
  end;
end;

procedure TAtlasEndStepRows.SetWorkTypes(const ATypes: TArray<string>);
begin
  if FDialog.FParts.WorkType <> nil then
  begin
    FDialog.FParts.WorkType.SetValues(ATypes);
  end;
end;

procedure TAtlasEndStepRows.SetTimeOff;
var
  mParts: TAtlasEndDialogParts;
begin
  mParts := FDialog.FParts;
  if (mParts.BookTime = nil) or FDialog.FRun.Progress.TimeBooked then
  begin
    Exit;
  end;
  FTimeOff := True;
  // Nimmt auch das Schloss: Ohne Zeiterfassung im Projekt hilft kein Recht.
  LockTime(FDialog.Sending, False);
  mParts.BookTime.Checked := False;
  mParts.BookTime.Hint := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookOff);
  mParts.BookTime.ShowHint := True;
end;

procedure TAtlasEndStepRows.SetFieldValues(const AName: string; const AValues: TArray<string>);
var
  mRow: TAtlasEndFieldRow;
begin
  for mRow in FDialog.FParts.Fields do
  begin
    if SameText(mRow.Name, Trim(AName)) then
    begin
      mRow.Box.SetValues(AValues);
    end;
  end;
end;

procedure TAtlasEndStepRows.SetKnownFields(const ANames: TArray<string>);
begin
  FKnownFields := Copy(ANames);
end;

function TAtlasEndStepRows.AddFieldRow(const AName: string): Integer;
var
  mRow: TAtlasEndFieldRow;
  mIndex: Integer;
begin
  for mIndex := 0 to High(FDialog.FParts.Fields) do
  begin
    if SameText(FDialog.FParts.Fields[mIndex].Name, Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  // Direkt über dem Übergang, also unter Zeit und den übrigen Feldern.
  mRow := NewFieldRow(AName, FDialog.FParts.StateLabel.Parent.Top - 1);
  FDialog.FParts.Fields := FDialog.FParts.Fields + [mRow];
  FDialog.FitRight(mRow.Box);
  FDialog.ClientHeight := FDialog.ClientHeight + mRow.Box.Parent.Height + mRow.Box.Parent.Margins.Top;
  Result := High(FDialog.FParts.Fields);
end;

function TAtlasEndStepRows.Fill(var APlan: TAtlasTrackerEndPlan; const ABookedTime: TAtlasTrackerWorkItem;
  ATimeBooked: Boolean): Boolean;
var
  mMinutes: Integer;
  mRow: TAtlasEndFieldRow;
  mParts: TAtlasEndDialogParts;
begin
  Result := True;
  mParts := FDialog.FParts;
  // Schon gebucht: gleiche Buchung behalten, damit der Schritt als erledigt gilt.
  if ATimeBooked then
  begin
    APlan.Time := ABookedTime;
  end
  else if (mParts.BookTime <> nil) and mParts.BookTime.Checked and mParts.BookTime.Enabled then
  begin
    Result := TAtlasTimeRounding.ParseDuration(mParts.Duration.Text, mMinutes) and (mMinutes > 0);
    APlan.Time := TAtlasTrackerWorkItem.Create(mMinutes, FTime.Date, mParts.WorkType.Value, FTime.Text);
  end;
  for mRow in mParts.Fields do
  begin
    APlan.AddField(mRow.Name, mRow.Box.Value);
  end;
end;

procedure TAtlasEndStepRows.LockTime(ABusy, ATimeBooked: Boolean);
var
  mParts: TAtlasEndDialogParts;
  mReason: string;
begin
  mParts := FDialog.FParts;
  if mParts.BookTime = nil then
  begin
    Exit;
  end;
  // Gebucht bleibt gesperrt, ebenso bei ausgeschalteter Zeiterfassung (SetTimeOff); dann zählt das Recht nicht.
  mReason := '';
  if not ATimeBooked and not FTimeOff then
  begin
    mReason := mParts.Locks.Reasons.Time;
  end;
  mParts.Locks.LockCheck(mParts.BookTime, not ABusy and not ATimeBooked and not FTimeOff, mReason, FBookTime);
  mParts.Locks.Controls.Apply(mParts.Duration, mParts.BookTime.Enabled, mReason);
  mParts.Locks.Controls.Apply(mParts.WorkType, mParts.BookTime.Enabled, mReason);
end;

procedure TAtlasEndStepRows.ShowAddField;
begin
  FDialog.FParts.AddField.Visible := (FMissingField <> '') and (FDialog.FParts.Locks.Reasons.Fields = '');
end;

procedure TAtlasEndStepRows.Lock(ABusy: Boolean; const AProgress: TAtlasTrackerEndProgress);
var
  mRow: TAtlasEndFieldRow;
  mParts: TAtlasEndDialogParts;
  mDone: Boolean;
  mReason: string;
begin
  mParts := FDialog.FParts;
  LockTime(ABusy, AProgress.TimeBooked);
  for mRow in mParts.Fields do
  begin
    mDone := AProgress.FieldDone(TAtlasTrackerFieldValue.Create(mRow.Name, mRow.Box.Value));
    mReason := '';
    if not mDone then
    begin
      mReason := mParts.Locks.Reasons.Fields;
    end;
    mParts.Locks.ShowLabel(mRow.Caption, mRow.Name + ':', mRow.Name, mReason);
    mParts.Locks.Controls.Apply(mRow.Box, not ABusy and not mDone, mReason);
  end;
  mParts.AddField.Enabled := not ABusy;
  ShowAddField;
end;

function TAtlasEndStepRows.MarkRejected(const AProgress: TAtlasTrackerEndProgress): string;
var
  mShown: TArray<string>;
  mRow: TAtlasEndFieldRow;
  mParts: TAtlasEndDialogParts;
begin
  mParts := FDialog.FParts;
  mShown := nil;
  for mRow in mParts.Fields do
  begin
    mShown := mShown + [mRow.Name];
  end;
  Result := AProgress.FailedField;
  if Result = '' then
  begin
    Result := FDialog.FInput.EndRules.MentionedField(AProgress.Outcome.Message, mShown);
  end;
  for mRow in mParts.Fields do
  begin
    if SameText(mRow.Name, Result) then
    begin
      mRow.Caption.Font.Style := [fsBold];
      mRow.Caption.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
      mRow.Caption.StyleElements := mRow.Caption.StyleElements - [seFont];
    end;
  end;
  FMissingField := '';
  if Result = '' then
  begin
    FMissingField := FDialog.FInput.EndRules.MentionedField(AProgress.Outcome.Message, FKnownFields);
    Result := FMissingField;
  end;
  ShowAddField;
  if FMissingField <> '' then
  begin
    mParts.AddField.Caption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndAddField, [FMissingField]);
    FitButton(FDialog, mParts.AddField);
  end;
end;

{ TAtlasEndCloseRows }

constructor TAtlasEndCloseRows.CreateRows(ADialog: TAtlasTrackerEndDialog; AShow: Boolean);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  if AShow then
  begin
    AddRadios;
  end;
end;

/// <summary>Auswahlknopf ACaption an ALeft/ATop in ARow, so breit wie seine Beschriftung.</summary>
function NewRadio(ADialog: TAtlasTrackerEndDialog; ARow: TWinControl; const ACaption: string;
  ALeft, ATop: Integer): TRadioButton;
begin
  Result := TRadioButton.Create(ADialog);
  Result.Parent := ARow;
  Result.Caption := ACaption;
  ADialog.Canvas.Font := ADialog.Font;
  Result.SetBounds(ALeft, ATop, ADialog.Canvas.TextWidth(ACaption) + ADialog.ScaleValue(cRadioPadding),
    ADialog.ScaleValue(cRowHeight - cCheckTop));
end;

/// <summary>Zwei Zeilen in einem Feld, damit die Knöpfe eine Gruppe bilden: „Erledigt“, „Nicht geplant“, „Offen
/// lassen“, darunter „Duplikat von“ mit dem Original.</summary>
procedure TAtlasEndCloseRows.AddRadios;
var
  mRow: TPanel;
  mDialog: TAtlasTrackerEndDialog;
  mTop, mSecond: Integer;
begin
  mDialog := FDialog;
  mRow := mDialog.AddRow(2 * cRowHeight);
  mDialog.FParts.CloseLabel := mDialog.AddLabel(mRow, TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndClose));
  mDialog.FParts.CloseLabel.Top := mDialog.ScaleValue(cLabelTop);
  mTop := mDialog.ScaleValue(cCheckTop);
  mSecond := mDialog.ScaleValue(cRowHeight + cCheckTop);
  mDialog.FParts.CloseCompleted := NewRadio(mDialog, mRow,
    TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseCompleted), mDialog.ScaleValue(cFieldLeft), mTop);
  mDialog.FParts.CloseNotPlanned := NewRadio(mDialog, mRow,
    TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseNotPlanned),
    mDialog.FParts.CloseCompleted.BoundsRect.Right + mDialog.ScaleValue(cGap), mTop);
  mDialog.FParts.CloseKeepOpen := NewRadio(mDialog, mRow,
    TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseKeepOpen),
    mDialog.FParts.CloseNotPlanned.BoundsRect.Right + mDialog.ScaleValue(cGap), mTop);
  mDialog.FParts.CloseDuplicate := NewRadio(mDialog, mRow,
    TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseDuplicate), mDialog.ScaleValue(cFieldLeft),
    mSecond);
  mDialog.FParts.DuplicateOf := TEdit.Create(mDialog);
  mDialog.FParts.DuplicateOf.Parent := mRow;
  mDialog.FParts.DuplicateOf.SetBounds(mDialog.FParts.CloseDuplicate.BoundsRect.Right + mDialog.ScaleValue(cGap),
    mDialog.ScaleValue(cRowHeight), mDialog.ScaleValue(cDuplicateWidth), mDialog.FParts.DuplicateOf.Height);
  mDialog.FParts.DuplicateOf.TextHint := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndDuplicateHint);
  mDialog.FParts.DuplicateOf.OnChange := DuplicateChange;
  mDialog.FParts.CloseCompleted.OnClick := RadioClick;
  mDialog.FParts.CloseNotPlanned.OnClick := RadioClick;
  mDialog.FParts.CloseKeepOpen.OnClick := RadioClick;
  mDialog.FParts.CloseDuplicate.OnClick := RadioClick;
  mDialog.FParts.State.OnChange := StateChange;
end;

procedure TAtlasEndCloseRows.StateChange(Sender: TObject);
begin
  // Vorbelegung folgt dem Zielzustand, bis der Benutzer den Abschluss selbst wählt.
  if not FTouched then
  begin
    Show(Preset);
  end;
end;

procedure TAtlasEndCloseRows.RadioClick(Sender: TObject);
begin
  // Checked := True im Code klickt auch: nur echte Wahl zählt.
  if FUpdating then
  begin
    Exit;
  end;
  FTouched := True;
  Show(Chosen);
  if (Sender = FDialog.FParts.CloseDuplicate) and FDialog.FParts.DuplicateOf.CanFocus and FDialog.Showing then
  begin
    FDialog.FParts.DuplicateOf.SetFocus;
  end;
end;

procedure TAtlasEndCloseRows.DuplicateChange(Sender: TObject);
var
  mKey, mText: string;
begin
  // „Duplikat von #n.“ in den Kommentar, solange der Benutzer ihn nicht selbst geändert hat.
  if not FDialog.FInput.EndRules.DuplicateKey(FDialog.FInput.Key, FDialog.FParts.DuplicateOf.Text, mKey) or
    (CommentText <> FFilled) then
  begin
    Exit;
  end;
  mText := TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateComment, [mKey]);
  FDialog.FParts.Comment.Text := mText;
  FFilled := mText;
end;

/// <summary>Kommentar mit #10 als Zeilenende.</summary>
function TAtlasEndCloseRows.CommentText: string;
begin
  Result := StringReplace(FDialog.FParts.Comment.Text, #13#10, #10, [rfReplaceAll]);
end;

procedure TAtlasEndCloseRows.ShowSend(AClose: TAtlasTrackerClose);
var
  mParts: TAtlasEndDialogParts;
  mClose: TAtlasTrackerClose;
begin
  mParts := FDialog.FParts;
  mClose := AClose;
  // Ohne Recht wird nichts geschlossen, was auch immer gewählt ist.
  if mParts.Locks.Reasons.Close <> '' then
  begin
    mClose := TAtlasTrackerClose.KeepOpen;
  end;
  case mClose of
    TAtlasTrackerClose.Duplicate:
      mParts.Send.Caption := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendDuplicate);
    TAtlasTrackerClose.NotPlanned:
      mParts.Send.Caption := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendNotPlanned);
  else
    mParts.Send.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndSend);
    if mParts.Pull.Wanted then
    begin
      mParts.Send.Caption := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendPull);
    end;
  end;
  FitButton(FDialog, mParts.Send);
end;

/// <summary>Knöpfe, Feld „Duplikat von“ und Beschriftung von „Senden“ nach AClose.</summary>
procedure TAtlasEndCloseRows.Show(AClose: TAtlasTrackerClose);
var
  mParts: TAtlasEndDialogParts;
begin
  mParts := FDialog.FParts;
  FUpdating := True;
  try
    mParts.CloseCompleted.Checked := AClose = TAtlasTrackerClose.Completed;
    mParts.CloseNotPlanned.Checked := AClose = TAtlasTrackerClose.NotPlanned;
    mParts.CloseDuplicate.Checked := AClose = TAtlasTrackerClose.Duplicate;
    mParts.CloseKeepOpen.Checked := AClose = TAtlasTrackerClose.KeepOpen;
  finally
    FUpdating := False;
  end;
  mParts.DuplicateOf.Enabled := mParts.CloseDuplicate.Checked and mParts.CloseDuplicate.Enabled;
  // Mit Pull Request schließt der Merge das Issue („Closes #n“).
  mParts.CloseKeepOpen.Caption := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseKeepOpen);
  if mParts.Pull.Wanted then
  begin
    mParts.CloseKeepOpen.Caption := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseByMerge);
  end;
  ShowSend(AClose);
end;

function TAtlasEndCloseRows.Preset: TAtlasTrackerClose;
begin
  if FDialog.FParts.Pull.Wanted then
  begin
    Result := TAtlasTrackerClose.KeepOpen;
  end
  else
  begin
    Result := FDialog.FInput.EndRules.DefaultClose(FDialog.FParts.State.Value);
  end;
end;

procedure TAtlasEndCloseRows.Start;
begin
  FFilled := CommentText;
  if FDialog.FParts.CloseCompleted <> nil then
  begin
    Show(Preset);
  end;
end;

function TAtlasEndCloseRows.Chosen: TAtlasTrackerClose;
var
  mParts: TAtlasEndDialogParts;
begin
  Result := TAtlasTrackerClose.ByState;
  mParts := FDialog.FParts;
  if mParts.CloseCompleted = nil then
  begin
    Exit;
  end;
  if mParts.CloseCompleted.Checked then
  begin
    Result := TAtlasTrackerClose.Completed;
  end
  else if mParts.CloseNotPlanned.Checked then
  begin
    Result := TAtlasTrackerClose.NotPlanned;
  end
  else if mParts.CloseDuplicate.Checked then
  begin
    Result := TAtlasTrackerClose.Duplicate;
  end
  else if mParts.CloseKeepOpen.Checked then
  begin
    Result := TAtlasTrackerClose.KeepOpen;
  end;
end;

procedure TAtlasEndCloseRows.Choose(AClose: TAtlasTrackerClose);
begin
  if FDialog.FParts.CloseCompleted = nil then
  begin
    Exit;
  end;
  FTouched := True;
  Show(AClose);
end;

function TAtlasEndCloseRows.Apply(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
var
  mClose: TAtlasTrackerClose;
  mKey: string;
begin
  Result := AChange;
  mClose := Chosen;
  if mClose = TAtlasTrackerClose.ByState then
  begin
    Exit;
  end;
  if not FDialog.FInput.EndRules.DuplicateKey(FDialog.FInput.Key, FDialog.FParts.DuplicateOf.Text, mKey) then
  begin
    mKey := Trim(FDialog.FParts.DuplicateOf.Text);
  end;
  Result := FDialog.FInput.EndRules.WithClose(AChange, mClose, mKey,
    TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateComment, [mKey]));
end;

function TAtlasEndCloseRows.Blocked(const AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mKey: string;
begin
  Result := (Chosen = TAtlasTrackerClose.Duplicate) and not AProgress.TransitionDone and
    (FDialog.FParts.Locks.Reasons.Close = '') and
    not FDialog.FInput.EndRules.DuplicateKey(FDialog.FInput.Key, FDialog.FParts.DuplicateOf.Text, mKey);
  if Result then
  begin
    ShowErrorNote(FDialog.FParts.Note, TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndDuplicateMissing));
  end;
end;

procedure TAtlasEndCloseRows.PullChanged(Sender: TObject);
begin
  if FDialog.FParts.CloseCompleted = nil then
  begin
    Exit;
  end;
  if FTouched then
  begin
    Show(Chosen);
  end
  else
  begin
    Show(Preset);
  end;
end;

procedure TAtlasEndCloseRows.Lock(ABusy: Boolean; const AProgress: TAtlasTrackerEndProgress);
var
  mParts: TAtlasEndDialogParts;
  mOpen: Boolean;
  mReason: string;
begin
  mParts := FDialog.FParts;
  if mParts.CloseCompleted = nil then
  begin
    Exit;
  end;
  mReason := mParts.Locks.Reasons.Close;
  // Schloss an der Beschriftung, der Grund über der ganzen Zeile: Vor jedem Knopf wäre kein Platz.
  mParts.Locks.ShowLabel(mParts.CloseLabel, TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndClose), '', mReason);
  mParts.CloseCompleted.Parent.Hint := mReason;
  mParts.CloseCompleted.Parent.ShowHint := mReason <> '';
  ShowSend(Chosen);
  // Der Abschluss geht mit dem Zustand hinaus; danach bleibt er.
  mOpen := not ABusy and not AProgress.TransitionDone and (mReason = '');
  mParts.CloseCompleted.Enabled := mOpen;
  mParts.CloseNotPlanned.Enabled := mOpen;
  mParts.CloseDuplicate.Enabled := mOpen;
  mParts.CloseKeepOpen.Enabled := mOpen;
  mParts.DuplicateOf.Enabled := mOpen and mParts.CloseDuplicate.Checked;
end;

{ TAtlasEndLocks }

constructor TAtlasEndLocks.CreateLocks(ADialog: TAtlasTrackerEndDialog; const AReasons: TAtlasTrackerWriteLocks);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  FReasons := AReasons;
  FControls := TAtlasControlLocks.Create(Self);
end;

procedure TAtlasEndLocks.ShowLabel(ALabel: TLabel; const ACaption, AHint, AReason: string);
begin
  ALabel.Caption := TAtlasControlLocks.LockedCaption(ACaption, AReason);
  ALabel.Hint := AHint;
  if AReason <> '' then
  begin
    ALabel.Hint := AReason;
  end;
  ALabel.ShowHint := True;
end;

procedure TAtlasEndLocks.LockCheck(ABox: TCheckBox; AOpen: Boolean; const AReason: string; var AWanted: Boolean);
var
  mLocked: Boolean;
begin
  mLocked := FControls.ReasonOf(ABox) <> '';
  if (AReason <> '') and not mLocked then
  begin
    AWanted := ABox.Checked;
    ABox.Checked := False;
  end;
  FControls.Apply(ABox, AOpen, AReason);
  if (AReason = '') and mLocked then
  begin
    ABox.Checked := AWanted;
  end;
end;

procedure TAtlasEndLocks.ShowState(const ACaption, AHint: string);
begin
  FStateCaption := ACaption;
  FStateHint := AHint;
  ShowLabel(FDialog.FParts.StateLabel, FStateCaption, FStateHint, FReasons.State);
end;

procedure TAtlasEndLocks.LockState(AOpen: Boolean);
begin
  ShowLabel(FDialog.FParts.StateLabel, FStateCaption, FStateHint, FReasons.State);
  FControls.Apply(FDialog.FParts.State, AOpen, FReasons.State);
end;

procedure TAtlasEndLocks.LockComment(AOpen: Boolean);
var
  mReason: string;
  mDone: Boolean;
begin
  if FComment = nil then
  begin
    FComment := TAtlasCommentLock.CreateLock(FDialog, FDialog.FParts.Editor, FDialog.FParts.CommentLabel);
  end;
  // Der Kommentar kann vor der Übergabe desselben Schritts geschrieben sein (#2436); offen ist dann nur noch sie.
  mDone := FDialog.FRun.Progress.CommentDone or FDialog.FRun.Progress.CommentWritten;
  mReason := FReasons.Comment;
  // Der Schritt schreibt Kommentar und Übergabe; ein dabei zurückgehaltener Kommentar behält sein Schloss.
  if mDone and (FDialog.FRun.Plan.Change.Comment <> '') then
  begin
    mReason := '';
  end;
  FComment.Apply(AOpen and not mDone, mReason);
end;

procedure TAtlasEndLocks.LockHandOver(AOpen: Boolean);
var
  mParts: TAtlasEndDialogParts;
  mReason: string;
  mLocked, mDone: Boolean;
  mShift, mLeft: Integer;
begin
  mParts := FDialog.FParts;
  mDone := FDialog.FRun.Progress.CommentDone;
  mReason := FReasons.Assign;
  if mDone and (FDialog.FRun.Plan.Change.Assign <> TAtlasTrackerAssign.Keep) then
  begin
    mReason := '';
  end;
  mLocked := FControls.ReasonOf(mParts.HandOver) <> '';
  LockCheck(mParts.HandOver, AOpen and not mDone, mReason, FHandOver);
  FControls.Apply(mParts.Assignee, AOpen and not mDone, mReason);
  if mLocked = (mReason <> '') then
  begin
    Exit;
  end;
  mShift := 0;
  if mReason <> '' then
  begin
    mShift := cLockWidth;
  end;
  mParts.HandOver.Width := FDialog.ScaleValue(cLabelWidth + mShift);
  mLeft := FDialog.ScaleValue(cFieldLeft + mShift);
  mParts.Assignee.SetBounds(mLeft, mParts.Assignee.Top, mParts.Assignee.BoundsRect.Right - mLeft,
    mParts.Assignee.Height);
end;

procedure TAtlasEndLocks.CommentSent;
begin
  if (FDialog.FRun.Plan.Change.Comment <> '') or (Trim(FDialog.FParts.Comment.Text) = '') then
  begin
    FDialog.FParts.Editor.Sent;
  end;
end;

{ TAtlasEndHintRows }

constructor TAtlasEndHintRows.CreateRows(ADialog: TAtlasTrackerEndDialog; const ANotice: TAtlasTrackerEndNotice);
var
  mRow: TPanel;
  mLink: TLabel;
  mText: TAtlasWrapLabel;
  mWidth: Integer;
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  if ANotice.Text = '' then
  begin
    Exit;
  end;
  mRow := ADialog.AddRow(cTextRowHeight);
  mWidth := ADialog.ClientWidth - ADialog.ScaleValue(2 * cGap);
  if Assigned(ANotice.Show) then
  begin
    mLink := TLabel.Create(ADialog);
    mLink.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndShowAcceptance);
    mLink.Font.Style := [fsUnderline];
    mLink.Cursor := crHandPoint;
    mLink.Align := alRight;
    mLink.Parent := mRow;
    mLink.OnClick := ShowClick;
    Dec(mWidth, mLink.Width + ADialog.ScaleValue(cGap));
    ADialog.FParts.AcceptanceShow := mLink;
  end;
  mText := TAtlasWrapLabel.Create(ADialog);
  // Breite vor dem Text: Die Höhe zählt für die Zeile.
  mText.Width := mWidth;
  mText.Caption := ANotice.Text;
  mText.Align := alTop;
  mText.Parent := mRow;
  mRow.Height := Max(mRow.Height, mText.Height);
  ADialog.FParts.Acceptance := mText;
  ApplyColors;
end;

procedure TAtlasEndHintRows.AddNotes(const ANotes: TArray<string>);
var
  mLabel: TAtlasWrapLabel;
  mIndex: Integer;
begin
  SetLength(FDialog.FParts.Notes, Length(ANotes));
  for mIndex := 0 to High(ANotes) do
  begin
    mLabel := TAtlasWrapLabel.Create(FDialog);
    // Lage vor Align und Parent, damit die Zeile unter den bisherigen einsortiert wird.
    mLabel.Top := FDialog.NextTop;
    mLabel.AlignWithMargins := True;
    TAtlasControlScaling.SetMargins(mLabel, cGap, cGap div 2, cGap, 0);
    // Breite vor dem Text: Die Höhe zählt für die Zeilen darunter.
    mLabel.Width := FDialog.ClientWidth - FDialog.ScaleValue(2 * cGap);
    mLabel.Caption := ANotes[mIndex];
    mLabel.Align := alTop;
    mLabel.Parent := FDialog;
    FDialog.FParts.Notes[mIndex] := mLabel;
  end;
end;

procedure TAtlasEndHintRows.ApplyColors;
begin
  if FDialog.FParts.Acceptance <> nil then
  begin
    TAtlasUiTheme.UseFontColor(FDialog.FParts.Acceptance, TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn));
  end;
  if FDialog.FParts.AcceptanceShow <> nil then
  begin
    TAtlasUiTheme.UseFontColor(FDialog.FParts.AcceptanceShow, TColor(TAtlasUiTheme.Colors.Accent));
  end;
end;

procedure TAtlasEndHintRows.ShowClick(Sender: TObject);
begin
  if not FDialog.FRun.Sending then
  begin
    FShowsAcceptance := True;
    FDialog.ModalResult := mrCancel;
  end;
end;

{ TAtlasTrackerEndDialog }

constructor TAtlasTrackerEndDialog.CreateDialog(AOwner: TComponent; const ARequest: TAtlasTrackerEndRequest);
var
  mSteps: TPanel;
  mRow: TAtlasEndFieldRow;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FInput.Key := ARequest.Key;
  FInput.EndRules := ARequest.Rules;
  FInput.Options := ARequest.Options;
  FRun.Plan := TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.Empty);
  FRun.Progress := TAtlasTrackerEndProgress.Empty;
  FParts.Locks := TAtlasEndLocks.CreateLocks(Self, ARequest.Locks);
  Caption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndCaption, [FInput.Key]);
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;
  OnCloseQuery := DialogCloseQuery;
  FParts.Hints := TAtlasEndHintRows.CreateRows(Self, ARequest.Acceptance);
  // Reihenfolge wie beim Schreiben: Zeit, Felder, Übergang; Kommentar darunter.
  FRows := TAtlasEndStepRows.CreateRows(Self, ARequest.Time, FInput.Options.EndFields);
  AddState;
  FParts.Close := TAtlasEndCloseRows.CreateRows(Self, ARequest.CloseReasons);
  FParts.Pull := TAtlasEndPullRows.CreateRows(Self, ARequest.Pull);
  FParts.Pull.OnToggle := FParts.Close.PullChanged;
  AddComment(ARequest.Comment);
  AddHandOver;
  FParts.Hints.AddNotes(ARequest.Notes);
  mSteps := AddRow(cTextRowHeight);
  FParts.Steps := TLabel.Create(Self);
  FParts.Steps.Parent := mSteps;
  FParts.Steps.Align := alClient;
  FParts.Steps.Caption := '';
  AddButtons(mSteps.BoundsRect.Bottom + 1);
  // Größer ziehen: Klapplisten werden breiter, der Kommentar nimmt die Höhe auf.
  FitRight(FParts.State);
  FitRight(FParts.Assignee);
  for mRow in FParts.Fields do
  begin
    FitRight(mRow.Box);
  end;
  if FParts.WorkType <> nil then
  begin
    FitRight(FParts.WorkType);
  end;
  AllowResize(FParts.Editor);
  ActiveControl := FParts.Comment;
  FParts.Close.Start;
  SetBusy(False);
end;

procedure TAtlasTrackerEndDialog.ThemeChanged;
begin
  inherited ThemeChanged;
  if FParts.Hints <> nil then
  begin
    FParts.Hints.ApplyColors;
  end;
end;

/// <summary>Zielzustand; Vorgabe ist der erste angebotene, ohne Liste „Zustand nicht ändern“.</summary>
procedure TAtlasTrackerEndDialog.AddState;
var
  mRow: TPanel;
  mLabel: TLabel;
  mChoices: TArray<string>;
begin
  mRow := AddRow(cRowHeight);
  mLabel := TLabel.Create(Self);
  mLabel.Parent := mRow;
  mLabel.Left := 0;
  mLabel.Top := ScaleValue(cLabelTop);
  // Lange Beschriftung „Übergang (ab „…“)“ endet mit „…“ vor der Klappliste, voll im Hinweis.
  mLabel.AutoSize := False;
  mLabel.Width := ScaleValue(cLabelWidth);
  mLabel.EllipsisPosition := epEndEllipsis;
  FParts.StateLabel := mLabel;
  FParts.Locks.ShowState(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndState), '');
  FParts.State := TAtlasValueBox.Create(Self);
  FParts.State.Parent := mRow;
  FParts.State.Left := ScaleValue(cFieldLeft);
  FParts.State.Top := 0;
  FParts.State.Width := ScaleValue(cFieldWidth);
  mChoices := TAtlasTrackerEndTexts.StateChoices(FInput.Options);
  FParts.State.SetValues(mChoices);
  FParts.State.Value := mChoices[Min(1, High(mChoices))];
end;

/// <summary>Kommentar-Editor (#1278) mit seiner Leiste unter dem Feld; die Vorlage ist kein Entwurf.</summary>
procedure TAtlasTrackerEndDialog.AddComment(const AComment: string);
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cTextRowHeight);
  mLabel := TLabel.Create(Self);
  mLabel.Parent := mRow;
  mLabel.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndComment);
  mLabel.Left := 0;
  mLabel.Top := ScaleValue(2);
  FParts.CommentLabel := mLabel;
  FParts.Editor := TAtlasCommentEditor.Create(Self);
  FParts.Editor.Parent := Self;
  FParts.Editor.Align := alTop;
  FParts.Editor.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Editor, cGap, cGap div 2, cGap, 0);
  FParts.Editor.Top := mRow.Top + mRow.Height + 1;
  FParts.Editor.Height := ScaleValue(cCommentHeight + cEditorBarHeight);
  FParts.Editor.Events := TAtlasCommentEditorEvents.Create(SendClick, EditorCancel);
  FParts.Editor.SetText(AComment);
  FParts.Comment := FParts.Editor.Memo;
end;

/// <summary>„Zuständigkeit übergeben an“ und die Zeile für Hinweise; liefert die Hinweiszeile.</summary>
function TAtlasTrackerEndDialog.AddHandOver: TPanel;
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  mRow.Top := FParts.Editor.Top + FParts.Editor.Height + 1;
  FParts.HandOver := TCheckBox.Create(Self);
  FParts.HandOver.Parent := mRow;
  FParts.HandOver.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndHandOver);
  FParts.HandOver.Left := 0;
  FParts.HandOver.Top := ScaleValue(cCheckTop);
  FParts.HandOver.Width := ScaleValue(cLabelWidth);
  FParts.Assignee := TAtlasValueBox.Create(Self);
  FParts.Assignee.Parent := mRow;
  FParts.Assignee.Left := ScaleValue(cFieldLeft);
  FParts.Assignee.Top := 0;
  FParts.Assignee.Width := ScaleValue(cFieldWidth);
  FParts.Assignee.OnChange := AssigneeChange;

  Result := AddRow(cTextRowHeight);
  FParts.Note := TAtlasWrapLabel.Create(Self);
  FParts.Note.Parent := Result;
  FParts.Note.Align := alClient;
  FParts.Note.Caption := '';
end;

procedure TAtlasTrackerEndDialog.AddButtons(ATop: Integer);
var
  mButtons: TFlowPanel;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := ATop;
  FParts.AddField := NewButton(Self, mButtons, '');
  FParts.AddField.Visible := False;
  FParts.AddField.OnClick := FRows.AddFieldClick;
  FParts.Send := NewButton(Self, mButtons, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndSend));
  FParts.Send.OnClick := SendClick;
  FParts.Send.Default := True;
  FParts.Cancel := NewButton(Self, mButtons, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndCancel));
  FParts.Cancel.ModalResult := mrCancel;
  FParts.Cancel.Cancel := True;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
end;

{ TAtlasTrackerEndTexts }

class function TAtlasTrackerEndTexts.StateChoices(const AOptions: TAtlasTrackerSyncOptions): TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState))
    + Copy(AOptions.EndStates);
end;

procedure TAtlasTrackerEndDialog.SendClick(Sender: TObject);
var
  mDialog: TAtlasTrackerEndDialog;
  mPlan: TAtlasTrackerEndPlan;
  mValid: Boolean;
begin
  if FRun.Sending then
  begin
    Exit;
  end;
  // Nicht gleich nach FRun.Plan: Plan liest daraus, was schon geschrieben ist.
  mValid := Plan(mPlan);
  FRun.Plan := mPlan;
  if not mValid then
  begin
    ShowErrorNote(FParts.Note, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookInvalid));
    Exit;
  end;
  if FParts.Close.Blocked(FRun.Progress) then
  begin
    Exit;
  end;
  // Nichts (mehr) zu schreiben: nur beenden.
  if FRun.Progress.Finished(FRun.Plan) or not Assigned(FOnSend) then
  begin
    FRun.Sent := True;
    FParts.Locks.CommentSent;
    ModalResult := mrOk;
    Exit;
  end;
  // ShowErrorNote nahm dem Hinweis seFont: zurück an den Stil, sonst bliebe die Schrift im dunklen Thema schwarz.
  TAtlasUiTheme.UseFontColor(FParts.Note, clDefault);
  FParts.Note.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndSending);
  SetBusy(True);
  mDialog := Self;
  FOnSend(FRun.Plan, FRun.Progress,
    procedure(const AProgress: TAtlasTrackerEndProgress)
    begin
      mDialog.StepsDone(AProgress);
    end);
end;

class function TAtlasTrackerEndTexts.TransitionChoices(const ARules: TAtlasTrackerStateRules;
  const AStates: TArray<string>): TArray<string>;
var
  mTransition: TAtlasTrackerTransition;
begin
  Result := TArray<string>.Create(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState));
  for mTransition in ARules.Transitions do
  begin
    Result := Result + [TAtlasTrackerTransitions.ChoiceText(mTransition, AStates)];
  end;
end;

procedure TAtlasTrackerEndDialog.AssigneeChange(Sender: TObject);
begin
  // Wer einen Namen einträgt, will übergeben.
  if FParts.Assignee.Value <> '' then
  begin
    FParts.HandOver.Checked := True;
  end;
end;

procedure TAtlasTrackerEndDialog.DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Während des Sendens nicht schließen: Das Ergebnis kommt noch an diesen Dialog.
  CanClose := not FRun.Sending;
end;

procedure TAtlasTrackerEndDialog.DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Im Kommentarfeld sendet der Editor selbst (und schluckt das Zeichen der Taste).
  if ActiveControl = FParts.Comment then
  begin
    Exit;
  end;
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    SendClick(Self);
  end;
end;

procedure TAtlasTrackerEndDialog.SetBusy(AValue: Boolean);
begin
  FRun.Sending := AValue;
  // Geschriebenes bleibt gesperrt: Beim erneuten Senden wird es übersprungen.
  FRows.Lock(AValue, FRun.Progress);
  FParts.Locks.LockState(not AValue);
  FParts.Locks.LockComment(not AValue);
  FParts.Locks.LockHandOver(not AValue);
  FParts.Send.Enabled := not AValue;
  FParts.Cancel.Enabled := not AValue;
  FParts.Close.Lock(AValue, FRun.Progress);
  FParts.Pull.Lock(AValue, FRun.Progress.Pull.Stands);
end;

procedure TAtlasTrackerEndDialog.EditorCancel(Sender: TObject);
begin
  // Esc im Kommentarfeld (ohne offene Vorschlagsliste); der Editor hat den Entwurf schon gesichert.
  if not FRun.Sending then
  begin
    ModalResult := mrCancel;
  end;
end;

/// <summary>Klappliste und Beschriftung nach den Regeln des Zustandsfeldes; Vorwahl nach issues.endStates,
/// Hinweis, wenn der erste Wunsch ab hier nicht erlaubt ist.</summary>
procedure TAtlasTrackerEndDialog.ShowTransitions;
var
  mChoices, mKnown: TArray<string>;
  mPreferred: Integer;
  mCaption: string;
begin
  mCaption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndTransition);
  if FInput.StateRules.Current <> '' then
  begin
    mCaption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndTransitionFrom, [FInput.StateRules.Current]);
  end;
  FParts.Locks.ShowState(mCaption, mCaption);
  mKnown := FInput.Options.EndStates + FInput.States;
  mChoices := TAtlasTrackerEndTexts.TransitionChoices(FInput.StateRules, mKnown);
  FParts.State.SetValues(mChoices);
  mPreferred := TAtlasTrackerTransitions.Preferred(FInput.StateRules, FInput.Options.EndStates);
  FParts.State.Value := mChoices[mPreferred + 1];
  FParts.Note.Caption := '';
  if (Length(FInput.Options.EndStates) > 0) and (FInput.StateRules.Current <> '') and
    (TAtlasTrackerTransitions.Into(FInput.StateRules, TArray<string>.Create(FInput.Options.EndStates[0])) < 0) then
  begin
    FParts.Note.Caption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndNotAllowed,
      [FInput.Options.EndStates[0], FInput.StateRules.Current]);
  end;
end;

/// <summary>Gewählter Übergang (Index in StateRules.Transitions); -1 = Zustand nicht ändern bzw. von Hand
/// eingetragener Text, zu dem kein Übergang passt.</summary>
function TAtlasTrackerEndDialog.ChosenTransition: Integer;
var
  mChoices: TArray<string>;
  mIndex: Integer;
begin
  mChoices := TAtlasTrackerEndTexts.TransitionChoices(FInput.StateRules, FInput.Options.EndStates + FInput.States);
  for mIndex := 1 to High(mChoices) do
  begin
    if SameText(Trim(FParts.State.Value), mChoices[mIndex]) then
    begin
      Exit(mIndex - 1);
    end;
  end;
  // Von Hand eingetragen: Name, Kennung oder Ziel eines Übergangs.
  Result := TAtlasTrackerTransitions.Preferred(FInput.StateRules, TArray<string>.Create(Trim(FParts.State.Value)));
end;

procedure TAtlasTrackerEndDialog.StepsDone(const AProgress: TAtlasTrackerEndProgress);
var
  mField: string;
begin
  FRun.Progress := AProgress;
  SetBusy(False);
  FParts.Steps.Caption := TAtlasTrackerEndTexts.StepsText(FRun.Plan, FRun.Progress);
  if FRun.Progress.Finished(FRun.Plan) then
  begin
    FRun.Sent := True;
    FParts.Locks.CommentSent;
    FParts.Note.Caption := '';
    ModalResult := mrOk;
    Exit;
  end;
  // Kein neuer Versuch von selbst: Der Benutzer ändert und sendet erneut oder bricht ab.
  if FRun.Progress.DuplicateMissing then
  begin
    ShowErrorNote(FParts.Note, TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateUnknown,
      [FRun.Plan.Change.DuplicateOf]));
    Exit;
  end;
  ShowErrorNote(FParts.Note, FInput.EndRules.ErrorText(FInput.Key, FRun.Progress.Outcome));
  if FRun.Progress.FailedStep = TAtlasTrackerEndStep.PullRequest then
  begin
    // Kein Pull Request: ungesicherte Änderungen, Fork bzw. Push gescheitert (#2136).
    mField := FInput.EndRules.PullProblem(FRun.Progress.Pull, FRun.Plan.Pull.Head, FParts.Pull.Offer.Repository);
    if mField <> '' then
    begin
      ShowErrorNote(FParts.Note, mField);
    end;
    Exit;
  end;
  mField := FRows.MarkRejected(FRun.Progress);
  if mField <> '' then
  begin
    FParts.Note.Caption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndFixField,
      [FParts.Note.Caption, mField]);
  end;
end;

function TAtlasTrackerEndDialog.Plan(out APlan: TAtlasTrackerEndPlan): Boolean;
begin
  APlan := TAtlasTrackerEndPlan.Create(Change);
  Result := FRows.Fill(APlan, FRun.Plan.Time, FRun.Progress.TimeBooked);
  // Erst ohne Gesperrtes: Ein gesperrter Abschluss lässt das Issue offen, dann kommt der Pull Request mit.
  APlan := FParts.Locks.Reasons.AllowedPlan(APlan, FRun.Plan, FRun.Progress);
  // Bei „Nicht geplant“ und „Duplikat“ kein Pull Request (#2136).
  if not (APlan.Change.Close in [TAtlasTrackerClose.NotPlanned, TAtlasTrackerClose.Duplicate]) then
  begin
    APlan.Pull := FParts.Pull.Spec;
  end;
end;

procedure TAtlasTrackerEndDialog.SetStates(const AStates: TArray<string>);
var
  mChoices: TArray<string>;
  mState, mChoice: string;
  mFound: Boolean;
begin
  FInput.States := Copy(AStates);
  // Unter einer Zustandsmaschine nur die Übergänge; die Zustände verraten deren Ziele.
  if FInput.StateRules.StateMachine then
  begin
    ShowTransitions;
    Exit;
  end;
  mChoices := TAtlasTrackerEndTexts.StateChoices(FInput.Options);
  for mState in AStates do
  begin
    mFound := False;
    for mChoice in mChoices do
    begin
      if SameText(mChoice, mState) then
      begin
        mFound := True;
      end;
    end;
    if not mFound then
    begin
      mChoices := mChoices + [mState];
    end;
  end;
  FParts.State.SetValues(mChoices);
end;

/// <summary>Name eines Schritts; der letzte heißt unter einer Zustandsmaschine „Übergang“.</summary>
function StepName(const APlan: TAtlasTrackerEndPlan; AStep: TAtlasTrackerEndStep): string;
begin
  case AStep of
    TAtlasTrackerEndStep.Time:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepTime);
    TAtlasTrackerEndStep.Fields:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepFields);
    TAtlasTrackerEndStep.PullRequest:
      Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndPullStep);
    TAtlasTrackerEndStep.Comment:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepComment);
  else
    if APlan.Change.Transition.Id <> '' then
    begin
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepTransition);
    end
    else
    begin
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepState);
    end;
  end;
end;

class function TAtlasTrackerEndTexts.StepsText(const APlan: TAtlasTrackerEndPlan;
  const AProgress: TAtlasTrackerEndProgress): string;
var
  mStep: TAtlasTrackerEndStep;
  mParts: TArray<string>;
  mMark: string;
begin
  mParts := nil;
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    case AProgress.StateOf(APlan, mStep) of
      TAtlasTrackerStepState.Skipped:
        Continue;
      TAtlasTrackerStepState.Done:
        mMark := cDoneMark;
      TAtlasTrackerStepState.Failed:
        mMark := cFailedMark;
    else
      mMark := '';
    end;
    mParts := mParts + [mMark + IntToStr(Length(mParts) + 1) + ' ' + StepName(APlan, mStep)];
  end;
  Result := string.Join('   ', mParts);
end;

procedure TAtlasTrackerEndDialog.SetRules(const ARules: TAtlasTrackerStateRules);
begin
  if not ARules.StateMachine or (ARules.FieldId = '') then
  begin
    Exit;
  end;
  FInput.StateRules := ARules;
  ShowTransitions;
end;

procedure TAtlasTrackerEndDialog.SetUsers(const AUsers: TArray<string>);
begin
  FParts.Assignee.SetValues(AUsers);
  FParts.Pull.SetUsers(AUsers);
end;

function TAtlasTrackerEndDialog.Change: TAtlasTrackerWrite;
var
  mState, mComment: string;
  mTransition: Integer;
begin
  mComment := StringReplace(FParts.Comment.Text, #13#10, #10, [rfReplaceAll]);
  mState := FParts.State.Value;
  if SameText(mState, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState)) then
  begin
    mState := '';
  end;
  mTransition := -1;
  if FInput.StateRules.StateMachine and (mState <> '') then
  begin
    mTransition := ChosenTransition;
  end;
  if mTransition >= 0 then
  begin
    Result := FInput.EndRules.EndTransition(FInput.Options, FInput.StateRules, mTransition, mComment,
      FParts.HandOver.Checked, FParts.Assignee.Value);
  end
  else
  begin
    // Ohne passenden Übergang geht der Text als Wert hinaus; YouTrack begründet die Ablehnung.
    Result := FInput.EndRules.EndChange(FInput.Options, mState, mComment, FParts.HandOver.Checked,
      FParts.Assignee.Value);
  end;
  Result := FParts.Close.Apply(Result);
  Result.Audience := FParts.Editor.Parts.Audience.Audience;
end;

class function TAtlasTrackerEndDialog.Execute(const ARequest: TAtlasTrackerEndRequest;
  const AOnSend: TAtlasTrackerEndSendEvent; const APrepare: TProc<TAtlasTrackerEndDialog>;
  out AOutcome: TAtlasTrackerEndOutcome): Boolean;
var
  mDialog: TAtlasTrackerEndDialog;
  mShow: Boolean;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, ARequest);
  try
    mDialog.OnSend := AOnSend;
    if Assigned(APrepare) then
    begin
      APrepare(mDialog);
    end;
    Result := (mDialog.ShowModal = mrOk) and mDialog.Sent;
    AOutcome.Plan := mDialog.FRun.Plan;
    AOutcome.Progress := mDialog.FRun.Progress;
    AOutcome.Finished := Result;
    AOutcome.TimeSeconds := ARequest.Time.Seconds;
    // Entwurf sichern, solange das Fenster noch lebt (nach Senden ist er schon gelöscht).
    mDialog.FParts.Editor.Unbind;
    mShow := mDialog.FParts.Hints.ShowsAcceptance;
  finally
    mDialog.Free;
  end;
  if mShow then
  begin
    TAtlasCalls.Call(ARequest.Acceptance.Show);
  end;
end;

function TAtlasTrackerEndDialog.FieldNames: TArray<string>;
var
  mRow: TAtlasEndFieldRow;
begin
  Result := nil;
  for mRow in FParts.Fields do
  begin
    Result := Result + [mRow.Name];
  end;
end;

function TAtlasTrackerEndDialog.ShowsTime: Boolean;
begin
  Result := FParts.BookTime <> nil;
end;

procedure TAtlasTrackerEndDialog.SetFieldValues(const AName: string; const AValues: TArray<string>);
begin
  FRows.SetFieldValues(AName, AValues);
end;

procedure TAtlasTrackerEndDialog.SetKnownFields(const ANames: TArray<string>);
begin
  FRows.SetKnownFields(ANames);
end;

procedure TAtlasTrackerEndDialog.SetWorkTypes(const ATypes: TArray<string>);
begin
  FRows.SetWorkTypes(ATypes);
end;

procedure TAtlasTrackerEndDialog.SetTimeOff;
begin
  FRows.SetTimeOff;
end;

procedure TAtlasTrackerEndDialog.BindComment(const AAssist: IAtlasCommentAssist;
  const AAudience: IAtlasAudienceChoice);
begin
  FParts.Editor.Enhanced := AAssist <> nil;
  FParts.Editor.Bind(AAssist);
  FParts.Editor.BindAudience(AAudience);
  // Enhanced nimmt dem Feld den Hinweis mit dem Grund.
  FParts.Locks.LockComment(not FRun.Sending);
end;

procedure TAtlasTrackerEndDialog.SetLocks(const ALocks: TAtlasTrackerWriteLocks);
begin
  FParts.Locks.Reasons := ALocks;
  // Während des Sendens ist ohnehin alles zu; StepsDone sperrt danach nach den neuen Rechten.
  if not FRun.Sending then
  begin
    SetBusy(False);
  end;
end;

{ TAtlasWorkflowDialogs }

constructor TAtlasWorkflowDialogs.Create(const ACommentRules: IAtlasCommentRules);
begin
  inherited Create;
  FCommentRules := ACommentRules;
end;

/// <summary>Dialog vorbereiten: Regeln des Kommentarfelds, dann APrepare der Steuerung. Eigene Routine, damit die
/// Methodenreferenz nur ihre Parameter hält.</summary>
function EndPrepare(const ARules: IAtlasCommentRules; const APrepare: TAtlasEndPrepared):
  TProc<TAtlasTrackerEndDialog>;
begin
  Result :=
    procedure(ADialog: TAtlasTrackerEndDialog)
    begin
      ADialog.Parts.Editor.Rules := ARules;
      if Assigned(APrepare) then
      begin
        APrepare(ADialog);
      end;
    end;
end;

function TAtlasWorkflowDialogs.EndIssue(const ARequest: TAtlasTrackerEndRequest;
  const AOnSend: TAtlasTrackerEndSendEvent; const APrepare: TAtlasEndPrepared;
  out AOutcome: TAtlasTrackerEndOutcome): Boolean;
var
  mPrepare: TProc<TAtlasTrackerEndDialog>;
begin
  mPrepare := EndPrepare(FCommentRules, APrepare);
  Result := TAtlasTrackerEndDialog.Execute(ARequest, AOnSend, mPrepare, AOutcome);
end;

function TAtlasWorkflowDialogs.NewStateDialog(const AKey: string; const ACaptions: TArray<string>;
  const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice): TAtlasTrackerStateDialog;
begin
  Result := TAtlasTrackerStateDialog.CreateDialog(nil, AKey, ACaptions, -1);
  Result.Editor.Rules := FCommentRules;
  Result.Editor.Enhanced := AAssist <> nil;
  Result.Editor.Bind(AAssist);
  Result.Editor.BindAudience(AAudience);
end;

function TAtlasWorkflowDialogs.AskState(const AKey: string; const ACaptions: TArray<string>;
  const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice; out AEntry: Integer;
  out AComment: string): Boolean;
var
  mDialog: TAtlasTrackerStateDialog;
begin
  AEntry := -1;
  AComment := '';
  mDialog := NewStateDialog(AKey, ACaptions, AAssist, AAudience);
  try
    Result := mDialog.ShowModal = mrOk;
    if not Result then
    begin
      mDialog.Editor.Unbind;
      Exit;
    end;
    AEntry := mDialog.Entry;
    AComment := mDialog.Comment;
    mDialog.Editor.Sent;
  finally
    mDialog.Free;
  end;
end;

function TAtlasWorkflowDialogs.NewCommentDialog(const ACaption: string; const AAudience: IAtlasAudienceChoice;
  const AText: string): TAtlasTrackerStateDialog;
begin
  Result := TAtlasTrackerStateDialog.CreateComment(nil, ACaption);
  Result.Editor.Rules := FCommentRules;
  Result.Editor.Enhanced := False;
  Result.Editor.BindAudience(AAudience);
  Result.Editor.SetText(AText);
end;

function TAtlasWorkflowDialogs.AskComment(const ACaption: string; const AAudience: IAtlasAudienceChoice;
  var AComment: string): Boolean;
var
  mDialog: TAtlasTrackerStateDialog;
begin
  mDialog := NewCommentDialog(ACaption, AAudience, AComment);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AComment := mDialog.Comment;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
