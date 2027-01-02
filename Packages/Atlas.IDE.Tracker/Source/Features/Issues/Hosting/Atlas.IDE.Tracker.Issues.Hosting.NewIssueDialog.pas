/// <summary>Dialog „Issue anlegen“ (#1268) mit Vorschau des Textes, bevor etwas an den Tracker geht.</summary>
/// <remarks>
/// Tracker (Klappliste bei mehreren Verbindungen), Projekt, Titel, Beschreibung (Markdown, bearbeitbar), Häkchen
/// „Codeausschnitt mitsenden“ mit dem Ausschnitt darunter (Vorgabe aus issues.create.includeCode), Typ, Priorität und
/// Zuständig (Listen vom Tracker, frei eintippbar), „mir zuweisen“ und „gleich beginnen“.
/// - GitHub (#2137): Klappliste „Vorlage“ mit den Issue-Vorlagen des
///   Repositorys (dazu „Leeres Issue“, wenn config.yml es erlaubt). Ein
///   Formular ersetzt Beschreibung und Codeausschnitt durch seine Felder
///   (TAtlasNewIssueFormPanel), vorbelegt aus Setup.Facts und Setup.Mappings;
///   Pflichtfelder werden vor dem Senden geprüft. Eine Markdown-Vorlage setzt
///   ihren Text vor die Beschreibung. Titel-Präfix, Labels, Zuständige, Typ und
///   Projekte der Vorlage werden übernommen. „Typ“ ist der Issue-Typ, wenn das
///   Repository welche hat; „Meilenstein“ und die Issue-Felder erscheinen nur,
///   wenn es sie gibt. „Im Browser fortsetzen“ öffnet das Formular auf GitHub
///   mit Titel und Werten (Setup.OnBrowse).
/// - Fehler (#2643, Setup.Bug): Typ und Vorlage für Fehler sind vorgewählt, solange dort nichts steht und der Benutzer
///   die Beschreibung noch nicht geändert hat.
/// - Ähnliche Issues (#3805, Setup.Similar): Kasten „Gibt es schon?“ unter dem Titel (TAtlasNewIssueSimilarFlow). Die
///   Suche folgt der Eingabe verzögert und sperrt nichts. „Öffnen“ lässt den Dialog offen; „Stattdessen kommentieren“
///   schließt ihn ohne Anlegen, der Kommentar-Editor öffnet erst danach.
/// - Was der Benutzer in die Beschreibung schreibt, geht nicht verloren, wenn die Listen erst danach kommen oder der
///   Tracker wechselt (TAtlasNewIssueContent.TakeTyped).
/// - Hinweise zu einem Fehlerbericht (#2646, Setup.HintRules): Zeilen unter der Beschreibung, die der Eingabe verzögert
///   folgen (TAtlasNewIssueHintFlow). Sie sperren „Anlegen“ nie; ihre Knöpfe ändern den Text, Strg+Z holt ihn zurück.
/// - Die Zeilen rollen, wenn das Fenster nicht auf den Bildschirm passt; Stand und Knöpfe bleiben darunter stehen
///   (TAtlasNewIssueLayout).
/// - Gesendet wird nur mit „Anlegen“. Das Netz macht der Aufrufer im
///   Hintergrund (OnLoad für die Listen, OnSend für das Anlegen); die
///   Ergebnisse kommen im Hauptthread. Ist der Dialog dann schon zu, verfallen
///   sie (TAtlasNewIssueLink).
/// - Rechte (#2437, Setup.LockOf): Fehlt das Recht im gewählten Projekt, ist „Anlegen“ gesperrt (Schloss, Tooltip);
///   alles andere bleibt bedienbar. Gefragt wird beim Öffnen, nach einem Wechsel des Trackers, beim Verlassen des Felds
///   „Projekt“, nach jedem Lesen der Rechte (Setup.Watch) und vor dem Senden.
/// - Schlägt das Anlegen fehl, bleibt der Dialog offen und nennt die Ursache;
///   der Aufrufer ändert am Code nichts. Während des Sendens lässt er sich
///   nicht schließen, damit kein Issue ohne Kennung im Code entsteht.
/// Reine VCL; Kennung, TODO und Zwischenablage macht der Aufrufer, Vorlagen und Texte zum Ergebnis kommen über
/// Setup.Rules (IAtlasNewIssueRules).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueBox,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueForm,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueSimilar;

type
  TAtlasNewIssueDialog = class;

  /// <summary>Verbindung von laufenden Anfragen zum Dialog; nil, sobald der Dialog weg ist.</summary>
  TAtlasNewIssueLink = class(TInterfacedObject)
  private
    FDialog: TAtlasNewIssueDialog;
  public
    /// <summary>Dialog, solange er besteht; danach nil.</summary>
    property Dialog: TAtlasNewIssueDialog read FDialog write FDialog;
  end;

  /// <summary>Aufbau der Zeilen im Dialog: Beschriftung links, Steuerelement rechts, Höhen skaliert; Zeilen
  /// wachsen und schrumpfen mit dem Fenster. Sie liegen in Body und rollen, wenn das Fenster nicht hoch genug sein
  /// kann; Stand und Knöpfe bleiben darunter stehen.</summary>
  TAtlasNewIssueLayout = class
  private
    FForm: TForm;
    /// <summary>Alles über den Knöpfen: Body und darunter der Stand. Eigener Bereich, weil die VCL mehrere untere
    /// Elemente nach ihrer Unterkante ordnet: Ein hoher Stand rutschte sonst unter die Knöpfe.</summary>
    FArea: TPanel;
    FBody: TScrollBox;
    /// <summary>So viel Höhe fehlt dem Fenster, weil es sonst über den Bildschirm hinausginge.</summary>
    FMissing: Integer;
    /// <summary>Fenster um AMore höher machen, aber nicht über den Bildschirm hinaus: hochrücken, sonst weniger
    /// wachsen; dann rollen die Zeilen.</summary>
    procedure Grow(AMore: Integer);
    /// <summary>Mausrad über den Zeilen, solange sie nicht alle ins Fenster passen; ein Textfeld mit der Schreibmarke
    /// und eigener Bildlaufleiste rollt selbst.</summary>
    procedure BodyWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
      var Handled: Boolean);
  protected
    /// <summary>AValue auf die Bildschirmauflösung skaliert.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Klappliste mit Beschriftung ACaption und Stil AStyle anlegen.</summary>
    function AddBox(const ACaption: string; AStyle: TComboBoxStyle): TAtlasNewIssueBox;
  public
    /// <summary>Anordnung im Formular AForm mit dem noch leeren Bereich für die Zeilen.</summary>
    constructor Create(AForm: TForm);
    /// <summary>Zeile mit Beschriftung ACaption (leer = ohne) und AControl unter dem bisher untersten Element von
    /// AParent.</summary>
    function AddRow(AParent: TWinControl; const ACaption: string; AControl: TWinControl; AHeight: Integer): TPanel;
    /// <summary>Knopf in AParent, so breit wie seine Beschriftung (mindestens cButtonMinWidth).</summary>
    function AddButton(AParent: TWinControl; const ACaption: string): TButton;
    /// <summary>Höhe einer Zeile ändern (0 = ausgeblendet, ihre Steuerelemente unsichtbar); das Fenster wächst bzw.
    /// schrumpft mit.</summary>
    procedure Resize(ARow: TWinControl; AHeight: Integer);
    /// <summary>Fenster um AMore höher machen (0 = nur einpassen) und in der Arbeitsfläche AArea halten; was fehlt,
    /// rollen die Zeilen.</summary>
    procedure FitIn(const AArea: TRect; AMore: Integer);
    /// <summary>Lage ABounds in der Arbeitsfläche AArea: ragt sie unten hinaus, höher gerückt (nicht über den oberen
    /// Rand), dann niedriger.</summary>
    class function InArea(const ABounds, AArea: TRect): TRect; static;
    /// <summary>Formular.</summary>
    property Form: TForm read FForm;
    /// <summary>Alles über den Knöpfen.</summary>
    property Area: TPanel read FArea;
    /// <summary>Bereich der Zeilen.</summary>
    property Body: TScrollBox read FBody;
  end;

  /// <summary>Bereich für Beschreibung und Codeausschnitt oder, bei einer Vorlage (#2137), für ihre Felder; je eins
  /// ist sichtbar.</summary>
  TAtlasNewIssueContent = class(TPanel)
  private
    FLayout: TAtlasNewIssueLayout;
    FFree: TPanel;
    FDescription: TMemo;
    FIncludeCode: TCheckBox;
    FCode: TMemo;
    FFormPanel: TAtlasNewIssueFormPanel;
    FHintRow: TAtlasNewIssueHintRow;
    /// <summary>Beschreibung (Zeilen mit #10), wie der Dialog sie zuletzt gesetzt bzw. übernommen hat.</summary>
    FShownText: string;
    /// <summary>Wert von Typed.</summary>
    FTyped: Boolean;
  public
    /// <summary>Baut den Bereich als Zeile von ALayout, darunter die noch leeren „Hinweise“.</summary>
    constructor CreateIn(ALayout: TAtlasNewIssueLayout);
    /// <summary>Formular statt Beschreibung zeigen (bzw. zurück).</summary>
    procedure ShowFormPanel(AShow: Boolean);
    /// <summary>AText (Umbrüche beliebig) als Beschreibung zeigen: Entwurf bzw. Text einer Vorlage.</summary>
    procedure ShowText(const AText: string);
    /// <summary>Hat der Benutzer die Beschreibung geändert, ist sie ab jetzt Entwurf und Befund in ASetup; Vorlagen
    /// nehmen dann seinen Text statt des ersten. True, wenn er sie seit dem Öffnen einmal geändert hat.</summary>
    function TakeTyped(var ASetup: TAtlasNewIssueSetup): Boolean;
    /// <summary>Breite des Inhalts im Formularbereich.</summary>
    function FormWidth: Integer;
    /// <summary>Eingabe der Beschreibung.</summary>
    property DescriptionMemo: TMemo read FDescription;
    /// <summary>Hat der Benutzer die Beschreibung geändert? Stand des letzten TakeTyped.</summary>
    property Typed: Boolean read FTyped;
    /// <summary>Haken „Codeausschnitt anhängen“.</summary>
    property IncludeCodeBox: TCheckBox read FIncludeCode;
    /// <summary>Codeausschnitt.</summary>
    property CodeMemo: TMemo read FCode;
    /// <summary>Felder der Issue-Vorlage.</summary>
    property FormPanel: TAtlasNewIssueFormPanel read FFormPanel;
    /// <summary>Zeilen „Hinweise“ unter diesem Bereich (#2646); Höhe 0 ohne.</summary>
    property HintRow: TAtlasNewIssueHintRow read FHintRow;
  end;

  /// <summary>Leiste unten mit „Im Browser fortsetzen“, „Anlegen“ und „Abbrechen“.</summary>
  TAtlasNewIssueButtons = class(TPanel)
  private
    FBrowse: TButton;
    FCreate: TButton;
    FCancel: TButton;
    /// <summary>Sperrt „Anlegen“ mit Schloss und Tooltip (#2437).</summary>
    FLocks: TAtlasControlLocks;
    /// <summary>Warum im gewählten Projekt kein Issue entstehen darf; '' = erlaubt bzw. unbekannt.</summary>
    FLock: string;
    /// <summary>Ist „Anlegen“ ohne Sperre bedienbar?</summary>
    FReady: Boolean;
    /// <summary>Liefert FLock für das gewählte Projekt.</summary>
    FOnLock: TFunc<string>;
    /// <summary>AReason merken und „Anlegen“ danach sperren bzw. freigeben.</summary>
    procedure ShowLock(const AReason: string);
  public
    /// <summary>Baut die Leiste am unteren Rand des Formulars von ALayout.</summary>
    constructor CreateIn(ALayout: TAtlasNewIssueLayout);
    /// <summary>„Anlegen“ ist bedienbar (AReady), wenn das Recht nicht fehlt.</summary>
    procedure EnableCreate(AReady: Boolean);
    /// <summary>Nach dem Recht im gewählten Projekt fragen (OnLock).</summary>
    procedure AskLock(Sender: TObject);
    /// <summary>Anderes Projekt eingetippt: bis zur nächsten Frage unbekannt, also frei.</summary>
    procedure ForgetLock;
    /// <summary>Fehlt das Recht im gewählten Projekt? (Nicht „Locked“: So heißt schon eine Eigenschaft von TPanel.)
    /// </summary>
    function RightMissing: Boolean;
    /// <summary>Grund der Sperre im gewählten Projekt, '' = frei; nil = nie gesperrt.</summary>
    property OnLock: TFunc<string> read FOnLock write FOnLock;
    /// <summary>Schalter Im Browser.</summary>
    property BrowseButton: TButton read FBrowse;
    /// <summary>Schalter Anlegen.</summary>
    property CreateButton: TButton read FCreate;
    /// <summary>Schalter Abbrechen.</summary>
    property CancelButton: TButton read FCancel;
  end;

  /// <summary>Steuerelemente des Dialogs (Zeilen mit Beschriftung, Häkchen, Stand, Knöpfe).</summary>
  TAtlasNewIssueParts = class(TAtlasNewIssueLayout)
  private
    FTracker: TAtlasNewIssueBox;
    FProject: TEdit;
    FTemplateRow: TPanel;
    FTemplate: TAtlasNewIssueBox;
    FTitle: TEdit;
    FContent: TAtlasNewIssueContent;
    FType: TAtlasNewIssueBox;
    FPriority: TAtlasNewIssueBox;
    FAssignee: TAtlasNewIssueBox;
    FMilestoneRow: TPanel;
    FMilestone: TAtlasNewIssueBox;
    FFieldRows: TAtlasNewIssueFieldRows;
    FAssignToMe: TCheckBox;
    FStartNow: TCheckBox;
    FSimilarRow: TAtlasNewIssueSimilarRow;
    FStatus: TLabel;
    FButtons: TAtlasNewIssueButtons;
    /// <summary>Zeilen Tracker, Projekt, Vorlage und Titel anlegen, darunter den noch leeren Kasten „Gibt es
    /// schon?“.</summary>
    procedure CreateRows;
    /// <summary>Klapplisten Typ, Priorität, Zuständig und Meilenstein anlegen.</summary>
    procedure CreateLists;
    /// <summary>Häkchen anlegen.</summary>
    procedure CreateOptions;
    /// <summary>Statuszeile über den Schaltern anlegen; beide rollen nicht mit.</summary>
    procedure CreateStatus;
    /// <summary>Alles steht: Fenster so hoch wie alle Zeilen, Reihenfolge für Tab.</summary>
    procedure Finish;
  public
    /// <summary>Baut alle Steuerelemente in AForm (Besitzer und Eltern ist AForm).</summary>
    constructor Create(AForm: TForm);
    /// <summary>Klappliste Tracker.</summary>
    property TrackerBox: TAtlasNewIssueBox read FTracker;
    /// <summary>Eingabe Projekt.</summary>
    property ProjectEdit: TEdit read FProject;
    /// <summary>Zeile der Vorlage.</summary>
    property TemplateRow: TPanel read FTemplateRow;
    /// <summary>Klappliste Vorlage.</summary>
    property TemplateBox: TAtlasNewIssueBox read FTemplate;
    /// <summary>Eingabe Titel.</summary>
    property TitleEdit: TEdit read FTitle;
    /// <summary>Beschreibung und Codeausschnitt.</summary>
    property Content: TAtlasNewIssueContent read FContent;
    /// <summary>Klappliste Typ.</summary>
    property TypeBox: TAtlasNewIssueBox read FType;
    /// <summary>Klappliste Priorität.</summary>
    property PriorityBox: TAtlasNewIssueBox read FPriority;
    /// <summary>Klappliste Zuständig.</summary>
    property AssigneeBox: TAtlasNewIssueBox read FAssignee;
    /// <summary>Zeile des Meilensteins.</summary>
    property MilestoneRow: TPanel read FMilestoneRow;
    /// <summary>Klappliste Meilenstein.</summary>
    property MilestoneBox: TAtlasNewIssueBox read FMilestone;
    /// <summary>Zeilen der Felder.</summary>
    property FieldRows: TAtlasNewIssueFieldRows read FFieldRows;
    /// <summary>Haken „Mir zuweisen“.</summary>
    property AssignToMeBox: TCheckBox read FAssignToMe;
    /// <summary>Haken „Gleich beginnen“.</summary>
    property StartNowBox: TCheckBox read FStartNow;
    /// <summary>Kasten „Gibt es schon?“ (#3805) unter dem Titel; Höhe 0 ohne Treffer.</summary>
    property SimilarRow: TAtlasNewIssueSimilarRow read FSimilarRow;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FStatus;
    /// <summary>Schalter.</summary>
    property Buttons: TAtlasNewIssueButtons read FButtons;
  end;

  /// <summary>Hinweise zu einem Fehlerbericht (#2646): sammelt die Eingaben, zeigt die Zeilen und führt ihre Knöpfe
  /// aus. Ohne Setup.HintRules untätig.</summary>
  TAtlasNewIssueHintFlow = class
  private
    FDialog: TAtlasNewIssueDialog;
    /// <summary>Was gerade in den Feldern steht.</summary>
    function Input: TAtlasNewIssueHintInput;
    /// <summary>Seit der letzten Eingabe ist Ruhe: Hinweise und Markierungen erneuern.</summary>
    procedure Due(Sender: TObject);
    /// <summary>Knopf zu AHint: Text ändern bzw. zur leeren Stelle gehen. Die Zeilen folgen verzögert.</summary>
    procedure Fix(const AHint: TAtlasNewIssueHint);
  public
    /// <summary>Hinweise von ADialog; ihm gehört auch dieses Objekt.</summary>
    constructor Create(ADialog: TAtlasNewIssueDialog);
    /// <summary>Eine Eingabe hat sich geändert.</summary>
    procedure Restart;
  end;

  /// <summary>Statt eines neuen Issues ein vorhandenes kommentieren.</summary>
  TAtlasNewIssueInstead = record
    /// <summary>Kennung des Issues; '' = nein.</summary>
    Key: string;
    /// <summary>Entwurf beim Klick, Zeilenenden #10.</summary>
    Input: TAtlasNewIssueSimilarInput;
  end;

  /// <summary>Ähnliche Issues zum Entwurf (#3805): meldet die Eingabe an Setup.Similar, zeigt die Treffer und führt die
  /// Knöpfe des Kastens aus. Ohne Setup.Similar untätig.</summary>
  TAtlasNewIssueSimilarFlow = class
  private
    FDialog: TAtlasNewIssueDialog;
    FInstead: TAtlasNewIssueInstead;
    /// <summary>Was gerade in den Feldern steht.</summary>
    function Input: TAtlasNewIssueSimilarInput;
    /// <summary>Rückruf für neue Treffer; ohne Wirkung, sobald der Dialog weg ist.</summary>
    function ShowHook: TAtlasNewIssueSimilarDone;
    /// <summary>Kasten mit AIssues zeigen; leer blendet ihn aus.</summary>
    procedure ShowIssues(const AIssues: TArray<TAtlasNewIssueSimilar>);
    /// <summary>„Öffnen“: AIssue zeigen, der Dialog bleibt offen.</summary>
    procedure OpenIssue(const AIssue: TAtlasNewIssueSimilar; ABrowser: Boolean);
    /// <summary>„Stattdessen kommentieren“: Entwurf für AIssue merken und den Dialog ohne Anlegen schließen.</summary>
    procedure CommentIssue(const AIssue: TAtlasNewIssueSimilar);
  public
    /// <summary>Ähnliche Issues für ADialog; ihm gehört auch dieses Objekt.</summary>
    constructor Create(ADialog: TAtlasNewIssueDialog);
    destructor Destroy; override;
    /// <summary>Eine Eingabe hat sich geändert.</summary>
    procedure Restart;
    /// <summary>Gewählt mit „Stattdessen kommentieren“; der Aufrufer öffnet den Editor nach dem Schließen.</summary>
    property Instead: TAtlasNewIssueInstead read FInstead;
  end;

  /// <summary>Vorlagen, Meilensteine und Felder zum gewählten Projekt: laden, verwerfen und bis dahin „Anlegen“
  /// zurückhalten.</summary>
  TAtlasNewIssueListFlow = class
  private
    FDialog: TAtlasNewIssueDialog;
    /// <summary>Zählt Ladevorgänge; ein älteres Ergebnis nach einem Wechsel des Trackers verfällt.</summary>
    FTicket: Integer;
    /// <summary>Wert von Project.</summary>
    FProject: string;
    /// <summary>Wert von Waiting.</summary>
    FWaiting: Boolean;
  public
    /// <summary>Listen von ADialog; ihm gehört auch dieses Objekt.</summary>
    constructor Create(ADialog: TAtlasNewIssueDialog);
    /// <summary>Listen für den gewählten Tracker und sein Projekt laden.</summary>
    procedure Load;
    /// <summary>Die geladenen Listen sind da.</summary>
    procedure Arrived;
    /// <summary>Vorlagen und Felder des vorigen Trackers bzw. Projekts verwerfen; selbst Geschriebenes bleibt.
    /// </summary>
    procedure Drop;
    /// <summary>Feld „Projekt“ verlassen bzw. vor dem Anlegen: nach dem Recht fragen; bei einem anderen Projekt gelten
    /// die bisherigen Listen nicht mehr, seine werden geladen.</summary>
    procedure ProjectLeft(Sender: TObject);
    /// <summary>Projekt, zu dem die Listen gehören bzw. gerade geladen werden.</summary>
    property Project: string read FProject write FProject;
    /// <summary>Listen des vorigen Projekts sind verworfen, die des neuen laden noch: „Anlegen“ wartet.</summary>
    property Waiting: Boolean read FWaiting;
  end;

  TAtlasNewIssueDialog = class(TAtlasDialog)
  private
    FParts: TAtlasNewIssueParts;
    FHints: TAtlasNewIssueHintFlow;
    FSimilar: TAtlasNewIssueSimilarFlow;
    FSetup: TAtlasNewIssueSetup;
    FFields: TAtlasNewIssueFields;
    FResult: TAtlasNewIssueResult;
    FOnLoad: TAtlasNewIssueLoadEvent;
    FOnSend: TAtlasNewIssueSendEvent;
    FLink: TAtlasNewIssueLink;
    FLinkRef: IInterface;
    FSending: Boolean;
    FLists: TAtlasNewIssueListFlow;
    /// <summary>Gewählte Vorlage (Index in FFields.GitHub.Forms); -1 = leeres Issue bzw. keine.</summary>
    FFormIndex: Integer;
    /// <summary>Vorbelegung aus FSetup in die Felder und Ereignisse verbinden.</summary>
    procedure ApplySetup;
    /// <summary>Eingabe geändert: Anlegen nur mit Tracker und Titel, Hinweise und ähnliche Issues verzögert
    /// erneuern.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Anderer Tracker gewählt.</summary>
    procedure TrackerChange(Sender: TObject);
    /// <summary>Andere Vorlage gewählt.</summary>
    procedure TemplateChange(Sender: TObject);
    /// <summary>Issue anlegen.</summary>
    procedure CreateClick(Sender: TObject);
    /// <summary>Im Browser anlegen.</summary>
    procedure BrowseClick(Sender: TObject);
    /// <summary>Abbrechen, außer beim Senden.</summary>
    procedure CancelClick(Sender: TObject);
    /// <summary>Während des Sendens nicht schließen.</summary>
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    /// <summary>Vorlagen, Typen, Meilensteine und Issue-Felder aus FFields.GitHub zeigen.</summary>
    procedure ShowGitHub;
    /// <summary>Klappliste „Vorlage“ aus FFields.GitHub füllen und die erste bzw. die für Fehler anwenden.</summary>
    procedure ShowTemplates;
    /// <summary>Bei einem Fehler (#2643) den Typ dafür vorwählen, wenn noch keiner dasteht.</summary>
    procedure PreselectBugType;
    /// <summary>Titel, Beschreibung bzw. Formular für die Vorlage AIndex (-1 = leeres Issue).</summary>
    procedure ApplyTemplate(AIndex: Integer);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog mit der Einrichtung ASetup.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASetup: TAtlasNewIssueSetup;
      const AOnLoad: TAtlasNewIssueLoadEvent; const AOnSend: TAtlasNewIssueSendEvent);
    destructor Destroy; override;
    /// <summary>Gewählter Tracker mit dem Projekt aus dem Feld; False ohne Tracker.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Gewählte Vorlage; False beim leeren Issue bzw. ohne Vorlagen.</summary>
    function CurrentForm(out AForm: TAtlasIssueForm): Boolean;
    /// <summary>Was „Anlegen“ sendet: Titel, Beschreibung (mit Codeausschnitt nur bei Häkchen, bei einem Formular
    /// dessen Felder), Felder; bei GitHub Vorlage, Meilenstein, Issue-Typ und Issue-Felder.</summary>
    function Draft: TAtlasNewIssueDraft;
    /// <summary>Adresse für „Im Browser fortsetzen“; '' ohne GitHub-Tracker.</summary>
    function BrowserUrl: string;
    /// <summary>Listen des Trackers für den gewählten Tracker laden (beim Anzeigen und nach einem Wechsel).
    /// </summary>
    procedure LoadFields;
    /// <summary>Listen übernehmen; was schon eingetippt ist, bleibt.</summary>
    procedure ShowFields(const AFields: TAtlasNewIssueFields; ALoaded: Boolean);
    /// <summary>Ergebnis von „Anlegen“: bei Erfolg schließt der Dialog mit mrOk, sonst bleibt er mit der Ursache.
    /// </summary>
    procedure ShowResult(const AResult: TAtlasNewIssueResult);
    /// <summary>Modal; True mit dem angelegten Issue in AResult, AStartNow für „gleich beginnen“.</summary>
    class function Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
      const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
      static;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasNewIssueParts read FParts;
    /// <summary>Ähnliche Issues zum Entwurf.</summary>
    property Similar: TAtlasNewIssueSimilarFlow read FSimilar;
    /// <summary>Wird gesendet?</summary>
    property Sending: Boolean read FSending;
    /// <summary>Ergebnis des Anlegens.</summary>
    property IssueResult: TAtlasNewIssueResult read FResult;
  end;

  /// <summary>IAtlasNewIssueDialogs mit dem VCL-Dialog.</summary>
  TAtlasNewIssueDialogs = class(TInterfacedObject, IAtlasNewIssueDialogs)
  public
    /// <inheritdoc/>
    function Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
      const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog.Choices,
  System.Math,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Text.Lines,
  Atlas.Vcl.Controls.WrapLabel;

const
  cGap = 8;
  cLabelWidth = 110;
  cDialogWidth = 720;
  cRowHeight = 30;
  cCodeFontName = 'Consolas';
  cMemoHeight = 120;
  cCheckHeight = 26;
  /// <summary>Höhe des Bereichs für Beschreibung und Code bzw. für die Felder einer Vorlage.</summary>
  cContentHeight = cMemoHeight + cCheckHeight + cMemoHeight;
  cFormHeight = 340;
  cOptionsHeight = 28;
  cControlTop = 4;
  cAssignToMeWidth = 180;
  cStartNowWidth = 200;
  cBottomHeight = 44;
  /// <summary>Höhe der Statuszeile: zwei Zeilen Text.</summary>
  cStatusHeight = 44;
  cButtonExtra = 32;
  cButtonMinWidth = 90;
  cButtonHeight = 28;
  /// <summary>Breite der senkrechten Bildlaufleiste, die der Formularbereich freihält.</summary>
  cScrollBarSpace = 24;

/// <summary>AText für ein Memo, jeder Umbruch als #13#10: Entwürfe kommen mit #10 (Editor, Vorlagen) oder schon mit
/// #13#10 (Fehlerbericht, Notizen).</summary>
function MemoText(const AText: string): string;
begin
  Result := TTextLines.NormalizeLineBreaks(AText, #13#10);
end;

/// <summary>AControl ist ein Textfeld mit senkrechter Bildlaufleiste: Das Mausrad gehört ihm.</summary>
function ScrollsItself(AControl: TWinControl): Boolean;
begin
  Result := (AControl is TMemo) and
    (TMemo(AControl).ScrollBars in [ssVertical, ssBoth]);
end;

{ TAtlasNewIssueLayout }

constructor TAtlasNewIssueLayout.Create(AForm: TForm);
begin
  inherited Create;
  FForm := AForm;
  FArea := TPanel.Create(AForm);
  FArea.BevelOuter := bvNone;
  FArea.Align := alClient;
  FArea.Parent := AForm;
  // Fenster gleich anlegen: Ohne eins ordnet die VCL nicht an, und jede Zeile braucht die Lage der vorigen.
  FArea.HandleNeeded;
  FBody := TScrollBox.Create(AForm);
  FBody.BorderStyle := bsNone;
  FBody.HorzScrollBar.Visible := False;
  FBody.VertScrollBar.Tracking := True;
  // Erst Finish macht das Fenster hoch genug; bis dahin keine Bildlaufleiste, die den Zeilen Breite nimmt.
  FBody.AutoScroll := False;
  FBody.Align := alClient;
  FBody.Parent := FArea;
  FBody.OnMouseWheel := BodyWheel;
  FBody.HandleNeeded;
end;

procedure TAtlasNewIssueLayout.BodyWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
  var Handled: Boolean);
begin
  Handled := FBody.VertScrollBar.IsScrollBarVisible and not ScrollsItself(FForm.ActiveControl);
  if Handled then
  begin
    FBody.VertScrollBar.Position := FBody.VertScrollBar.Position - WheelDelta div 2;
  end;
end;

function TAtlasNewIssueLayout.Scaled(AValue: Integer): Integer;
begin
  Result := FForm.ScaleValue(AValue);
end;

/// <summary>Unter dem bisher untersten Element von AParent (alTop stapelt nach Top).</summary>
function NextTop(AParent: TWinControl): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    Result := Max(Result, AParent.Controls[mIndex].Top + AParent.Controls[mIndex].Height + 1);
  end;
end;

/// <summary>Neue Zeile alTop unter dem bisher Untersten von AParent; Lage vor Align und Parent.</summary>
function NewRow(AForm: TForm; AParent: TWinControl; AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(AForm);
  Result.Top := NextTop(AParent);
  Result.Height := AHeight;
  Result.Align := alTop;
  Result.Parent := AParent;
  Result.BevelOuter := bvNone;
end;

function TAtlasNewIssueLayout.AddBox(const ACaption: string; AStyle: TComboBoxStyle): TAtlasNewIssueBox;
begin
  Result := TAtlasNewIssueBox.Create(FForm);
  Result.Style := AStyle;
  AddRow(FBody, ACaption, Result, cRowHeight);
end;

function TAtlasNewIssueLayout.AddRow(AParent: TWinControl; const ACaption: string; AControl: TWinControl;
  AHeight: Integer): TPanel;
var
  mLabel: TLabel;
begin
  Result := NewRow(FForm, AParent, Scaled(AHeight));
  AControl.Parent := Result;
  AControl.Left := Scaled(cGap + cLabelWidth);
  AControl.Top := Scaled(cControlTop);
  AControl.Width := Result.ClientWidth - AControl.Left - Scaled(cGap);
  if AHeight > cRowHeight then
  begin
    AControl.Height := Result.ClientHeight - Scaled(cGap);
    AControl.Anchors := [akLeft, akTop, akRight, akBottom];
  end
  else
  begin
    AControl.Anchors := [akLeft, akTop, akRight];
  end;
  if ACaption <> '' then
  begin
    mLabel := TLabel.Create(FForm);
    mLabel.Parent := Result;
    mLabel.Left := Scaled(cGap);
    mLabel.Top := Scaled(cGap);
    mLabel.Caption := ACaption;
    mLabel.ShowAccelChar := False;
    mLabel.FocusControl := AControl;
  end;
end;

function TAtlasNewIssueLayout.AddButton(AParent: TWinControl; const ACaption: string): TButton;
begin
  Result := TButton.Create(FForm);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  FForm.Canvas.Font := FForm.Font;
  Result.Width := Max(FForm.Canvas.TextWidth(ACaption) + Scaled(cButtonExtra), Scaled(cButtonMinWidth));
  Result.Top := Scaled(cGap div 2);
  Result.Height := Scaled(cButtonHeight);
  Result.Anchors := [akTop, akRight];
end;

procedure TAtlasNewIssueLayout.Resize(ARow: TWinControl; AHeight: Integer);
var
  mDelta, mIndex, mBack: Integer;
begin
  mDelta := AHeight - ARow.Height;
  // Die Feldzeilen blenden ihre Steuerelemente selbst ein und aus.
  if not (ARow is TAtlasNewIssueFieldRows) then
  begin
    for mIndex := 0 to ARow.ControlCount - 1 do
    begin
      ARow.Controls[mIndex].Visible := AHeight > 0;
    end;
  end;
  if mDelta = 0 then
  begin
    Exit;
  end;
  if mDelta > 0 then
  begin
    // Erst das Fenster: Vorher passte die höhere Zeile nicht, und die Bildlaufleiste blitzte auf.
    Grow(mDelta);
    ARow.Height := AHeight;
  end
  else
  begin
    ARow.Height := AHeight;
    // Beim Schrumpfen bekommen die Zeilen zuerst zurück, was ihnen der Bildschirm nahm.
    mBack := Min(FMissing, -mDelta);
    Dec(FMissing, mBack);
    Inc(mDelta, mBack);
    // Erst die Mindesthöhe senken, damit die Grenze das Fenster nicht festhält.
    FForm.Constraints.MinHeight := Max(0, FForm.Constraints.MinHeight + mDelta);
    FForm.ClientHeight := FForm.ClientHeight + mDelta;
  end;
end;

class function TAtlasNewIssueLayout.InArea(const ABounds, AArea: TRect): TRect;
begin
  Result := ABounds;
  if Result.Bottom > AArea.Bottom then
  begin
    Result.Offset(0, Min(0, Max(AArea.Top - Result.Top, AArea.Bottom - Result.Bottom)));
    Result.Bottom := AArea.Bottom;
  end;
end;

procedure TAtlasNewIssueLayout.Grow(AMore: Integer);
var
  mArea: TRect;
begin
  // Vor dem Zeigen steht die Lage noch nicht fest; DoShow passt das Fenster ein.
  mArea := FForm.BoundsRect;
  Inc(mArea.Bottom, AMore);
  if FForm.Showing then
  begin
    mArea := FForm.Monitor.WorkareaRect;
  end;
  FitIn(mArea, AMore);
end;

procedure TAtlasNewIssueLayout.FitIn(const AArea: TRect; AMore: Integer);
var
  mBounds: TRect;
  mMissing, mMinimum: Integer;
begin
  mBounds := FForm.BoundsRect;
  Inc(mBounds.Bottom, AMore);
  mBounds := InArea(mBounds, AArea);
  // Aus der gewünschten Höhe, nicht aus der danach: Windows kappt ein zu hohes Fenster selbst, dann fehlte scheinbar
  // weniger, und die Mindesthöhe hielte es unter der Taskleiste fest.
  mMissing := FForm.Height + AMore - mBounds.Height;
  Inc(FMissing, mMissing);
  mMinimum := Max(0, FForm.Constraints.MinHeight + AMore - mMissing);
  // Zuerst senken: Ein schon zu hohes Fenster hielte die alte Mindesthöhe fest.
  FForm.Constraints.MinHeight := Min(FForm.Constraints.MinHeight, mMinimum);
  FForm.BoundsRect := mBounds;
  FForm.Constraints.MinHeight := mMinimum;
end;

{ TAtlasNewIssueContent }

constructor TAtlasNewIssueContent.CreateIn(ALayout: TAtlasNewIssueLayout);
var
  mForm: TForm;
  mBody: TScrollBox;
begin
  mBody := ALayout.Body;
  mForm := ALayout.Form;
  inherited Create(mForm);
  FLayout := ALayout;
  // Lage vor Align und Parent (alTop unter dem bisher Untersten).
  Top := NextTop(mBody);
  Height := ALayout.Scaled(cContentHeight);
  Align := alTop;
  Parent := mBody;
  BevelOuter := bvNone;
  FFree := TPanel.Create(mForm);
  FFree.BevelOuter := bvNone;
  FFree.Align := alClient;
  FFree.Parent := Self;
  FDescription := TMemo.Create(mForm);
  FDescription.ScrollBars := ssVertical;
  FDescription.WantReturns := True;
  ALayout.AddRow(FFree, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueDescription), FDescription,
    cMemoHeight);
  FIncludeCode := TCheckBox.Create(mForm);
  FIncludeCode.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueIncludeCode);
  ALayout.AddRow(FFree, '', FIncludeCode, cCheckHeight);
  FCode := TMemo.Create(mForm);
  FCode.ScrollBars := ssBoth;
  FCode.WordWrap := False;
  FCode.WantReturns := True;
  FCode.Font.Name := cCodeFontName;
  ALayout.AddRow(FFree, '', FCode, cMemoHeight);
  FFormPanel := TAtlasNewIssueFormPanel.Create(mForm);
  FFormPanel.Visible := False;
  FFormPanel.AlignWithMargins := True;
  FFormPanel.Margins.SetBounds(ALayout.Scaled(cGap + cLabelWidth), ALayout.Scaled(cControlTop),
    ALayout.Scaled(cGap), ALayout.Scaled(cControlTop));
  FFormPanel.Align := alClient;
  FFormPanel.Parent := Self;
  FHintRow := TAtlasNewIssueHintRow.Create(mForm);
  FHintRow.PlaceIn(mBody, NextTop(mBody));
end;

procedure TAtlasNewIssueContent.ShowFormPanel(AShow: Boolean);
begin
  if AShow then
  begin
    FLayout.Resize(Self, FLayout.Scaled(cFormHeight));
  end
  else
  begin
    FLayout.Resize(Self, FLayout.Scaled(cContentHeight));
  end;
  // Erst nach Resize: Resize blendet alle Kinder der Zeile ein (Höhe > 0), also auch die gerade verborgene Seite.
  FFree.Visible := not AShow;
  FFormPanel.Visible := AShow;
end;

procedure TAtlasNewIssueContent.ShowText(const AText: string);
begin
  FDescription.Text := MemoText(AText);
  FShownText := TAtlasUndoableText.Get(FDescription);
end;

function TAtlasNewIssueContent.TakeTyped(var ASetup: TAtlasNewIssueSetup): Boolean;
var
  mText: string;
begin
  mText := TAtlasUndoableText.Get(FDescription);
  if mText <> FShownText then
  begin
    FTyped := True;
    FShownText := mText;
    ASetup.Description := mText;
    ASetup.Facts.Finding := mText;
  end;
  Result := FTyped;
end;

function TAtlasNewIssueContent.FormWidth: Integer;
begin
  Result := Max(FLayout.Scaled(cLabelWidth), ClientWidth - FLayout.Scaled(2 * cGap + cLabelWidth + cScrollBarSpace));
end;

{ TAtlasNewIssueButtons }

constructor TAtlasNewIssueButtons.CreateIn(ALayout: TAtlasNewIssueLayout);
begin
  inherited Create(ALayout.Form);
  Parent := ALayout.Form;
  Align := alBottom;
  Height := ALayout.Scaled(cBottomHeight);
  BevelOuter := bvNone;
  // Kein Default-Knopf: Enter in der Beschreibung ist ein Zeilenumbruch, nie ein Senden.
  FCancel := ALayout.AddButton(Self, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueCancel));
  FCancel.Cancel := True;
  FCancel.Left := ClientWidth - FCancel.Width - ALayout.Scaled(cGap);
  FCreate := ALayout.AddButton(Self, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueCreate));
  FCreate.Left := FCancel.Left - FCreate.Width - ALayout.Scaled(cGap);
  FBrowse := ALayout.AddButton(Self, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueBrowser));
  FBrowse.Left := FCreate.Left - FBrowse.Width - ALayout.Scaled(cGap);
  FLocks := TAtlasControlLocks.Create(Self);
end;

procedure TAtlasNewIssueButtons.ShowLock(const AReason: string);
begin
  FLock := AReason;
  FLocks.Apply(FCreate, FReady, FLock);
end;

procedure TAtlasNewIssueButtons.EnableCreate(AReady: Boolean);
begin
  FReady := AReady;
  ShowLock(FLock);
end;

procedure TAtlasNewIssueButtons.AskLock(Sender: TObject);
var
  mReason: string;
begin
  mReason := '';
  if Assigned(FOnLock) then
  begin
    mReason := FOnLock();
  end;
  ShowLock(mReason);
end;

procedure TAtlasNewIssueButtons.ForgetLock;
begin
  ShowLock('');
end;

function TAtlasNewIssueButtons.RightMissing: Boolean;
begin
  Result := FLock <> '';
end;

{ TAtlasNewIssueParts }

constructor TAtlasNewIssueParts.Create(AForm: TForm);
begin
  inherited Create(AForm);
  CreateRows;
  FContent := TAtlasNewIssueContent.CreateIn(Self);
  CreateLists;
  CreateOptions;
  FButtons := TAtlasNewIssueButtons.CreateIn(Self);
  CreateStatus;
  Finish;
end;

procedure TAtlasNewIssueParts.CreateRows;
begin
  FTracker := AddBox(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueTracker), csDropDownList);
  FProject := TEdit.Create(FForm);
  AddRow(FBody, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueProject), FProject, cRowHeight);
  // Vorlagen (#2137): erst sichtbar, wenn der Tracker welche hat.
  FTemplate := TAtlasNewIssueBox.Create(FForm);
  FTemplate.Style := csDropDownList;
  FTemplateRow := AddRow(FBody, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueTemplate), FTemplate,
    cRowHeight);
  Resize(FTemplateRow, 0);
  FTitle := TEdit.Create(FForm);
  AddRow(FBody, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueSummary), FTitle, cRowHeight);
  FSimilarRow := TAtlasNewIssueSimilarRow.Create(FForm);
  FSimilarRow.PlaceIn(FBody, NextTop(FBody));
end;

procedure TAtlasNewIssueParts.CreateLists;
begin
  FType := AddBox(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueType), csDropDown);
  FPriority := AddBox(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssuePriority), csDropDown);
  FAssignee := AddBox(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueAssignee), csDropDown);
  // Meilenstein und Issue-Felder (#2137): nur, wenn das Repository sie hat.
  FMilestone := TAtlasNewIssueBox.Create(FForm);
  FMilestone.Style := csDropDownList;
  FMilestoneRow := AddRow(FBody, TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueMilestone), FMilestone,
    cRowHeight);
  Resize(FMilestoneRow, 0);
  FFieldRows := TAtlasNewIssueFieldRows.Create(FForm);
  FFieldRows.Top := NextTop(FBody);
  FFieldRows.Height := 0;
  FFieldRows.Align := alTop;
  FFieldRows.Parent := FBody;
  FFieldRows.BevelOuter := bvNone;
end;

procedure TAtlasNewIssueParts.CreateOptions;
var
  mOptions: TPanel;
begin
  mOptions := NewRow(FForm, FBody, Scaled(cOptionsHeight));
  FAssignToMe := TCheckBox.Create(FForm);
  FAssignToMe.Parent := mOptions;
  FAssignToMe.Left := Scaled(cGap + cLabelWidth);
  FAssignToMe.Top := Scaled(cControlTop);
  FAssignToMe.Width := Scaled(cAssignToMeWidth);
  FAssignToMe.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueAssignToMe);
  FStartNow := TCheckBox.Create(FForm);
  FStartNow.Parent := mOptions;
  FStartNow.Left := FAssignToMe.Left + FAssignToMe.Width + Scaled(cGap);
  FStartNow.Top := Scaled(cControlTop);
  FStartNow.Width := Scaled(cStartNowWidth);
  FStartNow.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueStartNow);
end;

procedure TAtlasNewIssueParts.CreateStatus;
begin
  // Am unteren Rand: Ein längerer Text wächst nach oben und nimmt den Zeilen Platz.
  FStatus := TAtlasWrapLabel.Create(FForm);
  FStatus.Align := alBottom;
  FStatus.Parent := FArea;
  FStatus.AlignWithMargins := True;
  FStatus.Margins.SetBounds(Scaled(cGap + cLabelWidth), Scaled(cControlTop), Scaled(cGap), Scaled(cControlTop));
  FStatus.ShowAccelChar := False;
  FStatus.Caption := '';
end;

procedure TAtlasNewIssueParts.Finish;
begin
  FForm.ClientHeight := FAssignToMe.Parent.BoundsRect.Bottom + Scaled(cStatusHeight) + FButtons.Height;
  FBody.AutoScroll := True;
  FForm.Constraints.MinWidth := FForm.Width;
  FForm.Constraints.MinHeight := FForm.Height;
  // Der Kasten steht oben, kommt mit Tab aber erst nach den Feldern: Sonst lägen bis zu zehn Knöpfe zwischen Titel
  // und Beschreibung.
  FSimilarRow.TabOrder := Pred(FBody.ControlCount);
end;

{ TAtlasNewIssueHintFlow }

constructor TAtlasNewIssueHintFlow.Create(ADialog: TAtlasNewIssueDialog);
begin
  inherited Create;
  FDialog := ADialog;
  FDialog.Parts.Content.HintRow.OnDue := Due;
  FDialog.Parts.Content.HintRow.OnFix := Fix;
end;

procedure TAtlasNewIssueHintFlow.Restart;
begin
  if FDialog.FSetup.HintRules <> nil then
  begin
    FDialog.Parts.Content.HintRow.Restart;
  end;
end;

function TAtlasNewIssueHintFlow.Input: TAtlasNewIssueHintInput;
begin
  Result := Default(TAtlasNewIssueHintInput);
  FDialog.Target(Result.Target);
  Result.IssueType := Trim(FDialog.Parts.TypeBox.Text);
  Result.Text := TAtlasUndoableText.Get(FDialog.Parts.Content.DescriptionMemo);
  Result.UsesForm := FDialog.CurrentForm(Result.Form) and not Result.Form.IsMarkdown;
  if Result.UsesForm then
  begin
    Result.Answers := FDialog.Parts.Content.FormPanel.Answers;
  end;
  Result.Mappings := FDialog.FSetup.Mappings;
  Result.Facts := FDialog.FSetup.HintFacts;
end;

procedure TAtlasNewIssueHintFlow.Due(Sender: TObject);
var
  mParts: TAtlasNewIssueParts;
  mHints: TArray<TAtlasNewIssueHint>;
begin
  mParts := FDialog.Parts;
  mHints := FDialog.FSetup.HintRules.Hints(Input);
  mParts.Content.FormPanel.MarkEmpty(TAtlasNewIssueHintChoice.EmptyFields(mHints));
  if mParts.Content.HintRow.Accept(mHints) then
  begin
    mParts.Resize(mParts.Content.HintRow, mParts.Content.HintRow.NeededHeight);
    mParts.Content.HintRow.Rebuild(mParts.Scaled(cGap + cLabelWidth));
  end;
end;

procedure TAtlasNewIssueHintFlow.Fix(const AHint: TAtlasNewIssueHint);
var
  mContent: TAtlasNewIssueContent;
  mInput, mFixed: TAtlasNewIssueHintInput;
  mHint: TAtlasNewIssueHint;
begin
  mContent := FDialog.Parts.Content;
  mInput := Input;
  mHint := AHint;
  // Die Zeilen folgen dem Text verzögert: Schon behoben (Doppelklick, von Hand), dann nichts tun.
  if not TAtlasNewIssueHintChoice.Current(FDialog.FSetup.HintRules.Hints(mInput), mHint) then
  begin
    Exit;
  end;
  if mHint.Kind = TAtlasNewIssueHintKind.FieldEmpty then
  begin
    mContent.FormPanel.FocusCaption(mHint.Detail);
    Exit;
  end;
  mFixed := FDialog.FSetup.HintRules.Fixed(mInput, mHint.Kind);
  if mFixed.UsesForm then
  begin
    mContent.FormPanel.ChangeTexts(mFixed.Answers);
    Exit;
  end;
  TAtlasUndoableText.Replace(mContent.DescriptionMemo, mFixed.Text);
  if mHint.IsEmptySection then
  begin
    // Die Zeile unter der Überschrift; mHint.Line zählt ab 1.
    TAtlasUndoableText.GoToLine(mContent.DescriptionMemo, mHint.Line);
  end
  else
  begin
    TAtlasUndoableText.Focus(mContent.DescriptionMemo);
  end;
end;

/// <summary>Gewählter Tracker aus ATrackers mit dem Projekt aus dem Feld.</summary>
function GoalOf(AParts: TAtlasNewIssueParts; const ATrackers: TArray<TAtlasNewIssueTracker>): TAtlasNewIssueGoal;
begin
  Result := TAtlasNewIssueGoal.Create(ATrackers, AParts.TrackerBox.Choice, AParts.ProjectEdit.Text);
end;

/// <summary>Was in den Feldern von ADialog steht.</summary>
function InputOf(ADialog: TAtlasNewIssueDialog): TAtlasNewIssueInput;
begin
  Result := Default(TAtlasNewIssueInput);
  Result.Title := ADialog.Parts.TitleEdit.Text;
  Result.Description := ADialog.Parts.Content.DescriptionMemo.Text;
  Result.Code := ADialog.Parts.Content.CodeMemo.Text;
  Result.IncludeCode := ADialog.Parts.Content.IncludeCodeBox.Checked;
  Result.IssueType := ADialog.Parts.TypeBox.Text;
  Result.Priority := ADialog.Parts.PriorityBox.Text;
  Result.Assignee := ADialog.Parts.AssigneeBox.Text;
  Result.AssignToMe := ADialog.Parts.AssignToMeBox.Checked;
  Result.Milestone := ADialog.Parts.MilestoneBox.Choice;
  Result.FieldValues := ADialog.Parts.FieldRows.Values;
  Result.HasForm := ADialog.CurrentForm(Result.Form);
  if Result.HasForm then
  begin
    Result.Answers := ADialog.Parts.Content.FormPanel.Answers;
  end;
end;

/// <summary>Was in ADialog vor dem Senden noch fehlt oder nicht stimmt, als Meldung; '' = nichts. Setzt den Fokus in
/// das betroffene Feld der Vorlage.</summary>
function InputProblem(ADialog: TAtlasNewIssueDialog; const ARules: IAtlasNewIssueRules): string;
var
  mFocus: string;
begin
  if Trim(ADialog.Parts.TitleEdit.Text) = '' then
  begin
    Exit(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNoTitle));
  end;
  // Pflichtfelder der Vorlage und Werte der Issue-Felder vor dem Senden (#2137).
  Result := TAtlasNewIssueCheck.Problem(ARules, InputOf(ADialog),
    ADialog.Parts.FieldRows.InvalidField(ARules), mFocus);
  if mFocus <> '' then
  begin
    ADialog.Parts.Content.FormPanel.FocusCaption(mFocus);
  end;
end;

{ TAtlasNewIssueSimilarFlow }

constructor TAtlasNewIssueSimilarFlow.Create(ADialog: TAtlasNewIssueDialog);
begin
  inherited Create;
  FDialog := ADialog;
  FDialog.Parts.SimilarRow.OnOpen := OpenIssue;
  FDialog.Parts.SimilarRow.OnComment := CommentIssue;
  if FDialog.FSetup.Similar <> nil then
  begin
    FDialog.FSetup.Similar.Open(FDialog.FSetup.Title, FDialog.FSetup.SimilarQuery, ShowHook());
  end;
end;

destructor TAtlasNewIssueSimilarFlow.Destroy;
begin
  if FDialog.FSetup.Similar <> nil then
  begin
    FDialog.FSetup.Similar.Close;
  end;
  inherited Destroy;
end;

function TAtlasNewIssueSimilarFlow.ShowHook: TAtlasNewIssueSimilarDone;
var
  mLinkRef: IInterface;
  mLink: TAtlasNewIssueLink;
begin
  mLinkRef := FDialog.FLinkRef;
  mLink := FDialog.FLink;
  Result :=
    procedure(const AIssues: TArray<TAtlasNewIssueSimilar>)
    begin
      if (mLinkRef <> nil) and (mLink.Dialog <> nil) and (mLink.Dialog.FSimilar <> nil) then
      begin
        mLink.Dialog.FSimilar.ShowIssues(AIssues);
      end;
    end;
end;

function TAtlasNewIssueSimilarFlow.Input: TAtlasNewIssueSimilarInput;
begin
  Result := FDialog.FSetup.Rules.SimilarInput(InputOf(FDialog), FDialog.FFields,
    GoalOf(FDialog.Parts, FDialog.FSetup.Trackers).Target, FDialog.FSetup.Mappings, FDialog.FSetup.Facts);
end;

procedure TAtlasNewIssueSimilarFlow.Restart;
begin
  if (FDialog.FSetup.Similar <> nil) and not FDialog.Sending then
  begin
    FDialog.FSetup.Similar.Changed(Input);
  end;
end;

procedure TAtlasNewIssueSimilarFlow.ShowIssues(const AIssues: TArray<TAtlasNewIssueSimilar>);
var
  mParts: TAtlasNewIssueParts;
  mRow: TAtlasNewIssueSimilarRow;
  mTarget: TAtlasTrackerTarget;
begin
  mParts := FDialog.Parts;
  mRow := mParts.SimilarRow;
  if not mRow.Accept(AIssues, FDialog.Target(mTarget) and FDialog.FSetup.Similar.CanComment(mTarget)) then
  begin
    Exit;
  end;
  if (FDialog.ActiveControl <> nil) and mRow.ContainsControl(FDialog.ActiveControl) then
  begin
    // Der Knopf mit dem Fokus wird gleich freigegeben.
    FDialog.ActiveControl := mParts.TitleEdit;
  end;
  // Leer hat der Kasten dieselbe Oberkante wie der Bereich darunter und kann beim Ausrichten dahinter geraten.
  mRow.Top := mParts.TitleEdit.Parent.BoundsRect.Bottom;
  mParts.Resize(mRow, mRow.NeededHeight);
  mRow.Rebuild(TTimeZone.Local.ToUniversalTime(Now));
end;

procedure TAtlasNewIssueSimilarFlow.OpenIssue(const AIssue: TAtlasNewIssueSimilar; ABrowser: Boolean);
var
  mTarget: TAtlasTrackerTarget;
begin
  if not FDialog.Sending and FDialog.Target(mTarget) then
  begin
    FDialog.FSetup.Similar.ShowIssue(mTarget, AIssue.Key, ABrowser);
  end;
end;

procedure TAtlasNewIssueSimilarFlow.CommentIssue(const AIssue: TAtlasNewIssueSimilar);
begin
  if FDialog.Sending then
  begin
    Exit;
  end;
  FInstead.Key := AIssue.Key;
  FInstead.Input := Input;
  FDialog.ModalResult := mrCancel;
end;

/// <summary>„Anlegen“ von ADialog folgt dem Recht im gewählten Projekt (#2437): jetzt und nach jedem Lesen der
/// Rechte; beim Verlassen des Felds „Projekt“ fragt TAtlasNewIssueListFlow. ALockOf und AWatch wie in
/// TAtlasNewIssueSetup.</summary>
procedure FollowRights(ADialog: TAtlasNewIssueDialog; const ALockOf: TFunc<TAtlasTrackerTarget, string>;
  const AWatch: TProc<TProc>);
var
  mButtons: TAtlasNewIssueButtons;
begin
  mButtons := ADialog.Parts.Buttons;
  mButtons.OnLock :=
    function: string
    var
      mTarget: TAtlasTrackerTarget;
    begin
      Result := '';
      if Assigned(ALockOf) and ADialog.Target(mTarget) and mTarget.Configured then
      begin
        Result := ALockOf(mTarget);
      end;
    end;
  if Assigned(AWatch) then
  begin
    AWatch(
      procedure
      begin
        mButtons.AskLock(nil);
      end);
  end;
  mButtons.AskLock(nil);
end;

{ TAtlasNewIssueListFlow }

constructor TAtlasNewIssueListFlow.Create(ADialog: TAtlasNewIssueDialog);
begin
  inherited Create;
  FDialog := ADialog;
end;

procedure TAtlasNewIssueListFlow.Arrived;
begin
  FWaiting := False;
end;

procedure TAtlasNewIssueListFlow.Drop;
begin
  // Zuerst Präfix und Text der gewählten Vorlage zurücknehmen, solange es sie noch gibt; selbst Geschriebenes bleibt.
  FDialog.FParts.Content.TakeTyped(FDialog.FSetup);
  FDialog.ApplyTemplate(-1);
  FDialog.FFields.GitHub := TAtlasNewIssueFields.Empty.GitHub;
  FDialog.ShowGitHub;
  // Erst danach: ShowGitHub schlägt aus der bisherigen Liste noch einmal vor.
  FDialog.FParts.TypeBox.DropSuggestion;
  // Was noch lädt, gehört zum vorigen Stand: Seine Antwort verfällt und räumt den Text nicht mehr auf.
  if not FDialog.FSending then
  begin
    FDialog.FParts.StatusLabel.Caption := '';
  end;
end;

procedure TAtlasNewIssueListFlow.ProjectLeft(Sender: TObject);
var
  mGitHub: TAtlasGitHubIssueMeta;
begin
  if not FDialog.FSending and not SameText(Trim(FDialog.FParts.ProjectEdit.Text), FProject) then
  begin
    // Meilensteine und Felder tragen Nummern des Repositorys: Ohne die neuen Listen darf nichts hinaus.
    mGitHub := FDialog.FFields.GitHub;
    FWaiting := FWaiting or (Length(mGitHub.Forms) > 0) or (Length(mGitHub.Milestones) > 0) or
      (Length(mGitHub.IssueTypes) > 0) or (Length(mGitHub.Fields) > 0);
    Drop;
    Load;
    FDialog.Changed(nil);
  end;
  FDialog.FParts.Buttons.AskLock(Sender);
end;

procedure TAtlasNewIssueListFlow.Load;
var
  mTarget: TAtlasTrackerTarget;
  mLinkRef: IInterface;
  mLink: TAtlasNewIssueLink;
  mTicket: Integer;
begin
  // Auch ohne neues Laden: Antworten zum vorigen Tracker verfallen.
  Inc(FTicket);
  FProject := Trim(FDialog.FParts.ProjectEdit.Text);
  if not FDialog.Target(mTarget) or not mTarget.Configured or not Assigned(FDialog.FOnLoad) then
  begin
    FWaiting := False;
    Exit;
  end;
  mTicket := FTicket;
  mLinkRef := FDialog.FLinkRef;
  mLink := FDialog.FLink;
  FDialog.FParts.StatusLabel.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueLoading);
  FDialog.FOnLoad(mTarget,
    procedure(const AFields: TAtlasNewIssueFields; ALoaded: Boolean)
    begin
      if (mLinkRef <> nil) and (mLink.Dialog <> nil) and (mLink.Dialog.FLists.FTicket = mTicket) then
      begin
        mLink.Dialog.ShowFields(AFields, ALoaded);
      end;
    end);
end;

{ TAtlasNewIssueDialog }

constructor TAtlasNewIssueDialog.CreateDialog(AOwner: TComponent; const ASetup: TAtlasNewIssueSetup;
  const AOnLoad: TAtlasNewIssueLoadEvent; const AOnSend: TAtlasNewIssueSendEvent);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FSetup := ASetup;
  FOnLoad := AOnLoad;
  FOnSend := AOnSend;
  FFields := TAtlasNewIssueFields.Empty;
  FFormIndex := -1;
  FResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  FLink := TAtlasNewIssueLink.Create;
  FLink.Dialog := Self;
  FLinkRef := FLink;
  Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueDialogTitle);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  OnCloseQuery := FormCloseQuery;
  FParts := TAtlasNewIssueParts.Create(Self);
  FHints := TAtlasNewIssueHintFlow.Create(Self);
  FLists := TAtlasNewIssueListFlow.Create(Self);
  FSimilar := TAtlasNewIssueSimilarFlow.Create(Self);
  FParts.Buttons.CancelButton.OnClick := CancelClick;
  FParts.Buttons.CreateButton.OnClick := CreateClick;
  FParts.Buttons.BrowseButton.OnClick := BrowseClick;
  ApplySetup;
  FollowRights(Self, FSetup.LockOf, FSetup.Watch);
  Changed(nil);
end;

destructor TAtlasNewIssueDialog.Destroy;
begin
  // Antworten, die danach kommen, finden keinen Dialog mehr.
  if FLink <> nil then
  begin
    FLink.Dialog := nil;
  end;
  FLinkRef := nil;
  if Assigned(FSetup.Watch) then
  begin
    FSetup.Watch(nil);
  end;
  // Vor der Einrichtung: meldet der Suche, dass der Dialog zu ist.
  FreeAndNil(FSimilar);
  FSetup := TAtlasNewIssueSetup.Empty;
  FFields := TAtlasNewIssueFields.Empty;
  FResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  // Die Steuerelemente gehören dem Formular; hier geht nur die Hülle.
  if FParts <> nil then
  begin
    FParts.ProjectEdit.OnExit := nil;
  end;
  FreeAndNil(FLists);
  FreeAndNil(FHints);
  FreeAndNil(FParts);
  inherited Destroy;
end;

procedure TAtlasNewIssueDialog.DoShow;
begin
  inherited DoShow;
  // Auf einem niedrigen Bildschirm ist schon der leere Dialog zu hoch.
  FParts.FitIn(Monitor.WorkareaRect, 0);
  LoadFields;
end;

procedure TAtlasNewIssueDialog.ApplySetup;
var
  mTracker: TAtlasNewIssueTracker;
  mCaptions: TArray<string>;
begin
  mCaptions := nil;
  for mTracker in FSetup.Trackers do
  begin
    mCaptions := mCaptions + [mTracker.Caption];
  end;
  FParts.TrackerBox.SetValues(mCaptions);
  if (FSetup.TrackerIndex >= 0) and (FSetup.TrackerIndex <= High(FSetup.Trackers)) then
  begin
    FParts.TrackerBox.Choice := FSetup.TrackerIndex;
  end
  else if Length(FSetup.Trackers) > 0 then
  begin
    FParts.TrackerBox.Choice := 0;
  end;
  if FParts.TrackerBox.Choice >= 0 then
  begin
    FParts.ProjectEdit.Text := FSetup.Trackers[FParts.TrackerBox.Choice].Target.Project;
  end;
  FLists.Project := Trim(FParts.ProjectEdit.Text);
  FParts.TitleEdit.Text := FSetup.Title;
  FParts.Content.ShowText(FSetup.Description);
  FParts.Content.CodeMemo.Text := MemoText(FSetup.Code);
  FParts.Content.IncludeCodeBox.Checked := FSetup.IncludeCode and (Trim(FSetup.Code) <> '');
  FParts.Content.IncludeCodeBox.Enabled := Trim(FSetup.Code) <> '';
  FParts.StartNowBox.Enabled := FSetup.CanStart;
  FParts.Buttons.BrowseButton.Visible := Assigned(FSetup.OnBrowse);
  FParts.TrackerBox.OnChange := TrackerChange;
  FParts.TemplateBox.OnChange := TemplateChange;
  FParts.TitleEdit.OnChange := Changed;
  FParts.ProjectEdit.OnChange := Changed;
  FParts.ProjectEdit.OnExit := FLists.ProjectLeft;
  FParts.TypeBox.OnChange := Changed;
  FParts.Content.DescriptionMemo.OnChange := Changed;
  FParts.Content.FormPanel.OnInput := Changed;
  FParts.Content.IncludeCodeBox.OnClick := Changed;
  FParts.AssignToMeBox.OnClick := Changed;
  if FSetup.Title = '' then
  begin
    ActiveControl := FParts.TitleEdit;
  end
  else
  begin
    ActiveControl := FParts.Content.DescriptionMemo;
  end;
end;

procedure TAtlasNewIssueDialog.Changed(Sender: TObject);
var
  mPlace: TAtlasNewIssueGoal;
begin
  mPlace := GoalOf(FParts, FSetup.Trackers);
  if Sender = FParts.ProjectEdit then
  begin
    FParts.Buttons.ForgetLock;
  end;
  FParts.Buttons.EnableCreate(not FSending and not FLists.Waiting and mPlace.Ready and
    (Trim(FParts.TitleEdit.Text) <> '') and Assigned(FOnSend));
  FParts.Buttons.CancelButton.Enabled := not FSending;
  FParts.Buttons.BrowseButton.Enabled := not FSending and mPlace.Ready and mPlace.IsGitHub and
    Assigned(FSetup.OnBrowse);
  // Das Ziel steht beim Senden fest: ShowResult nennt es in der Meldung.
  FParts.TrackerBox.Enabled := not FSending;
  FParts.ProjectEdit.Enabled := not FSending;
  FParts.Content.CodeMemo.Enabled := FParts.Content.IncludeCodeBox.Checked;
  FParts.AssigneeBox.Enabled := not FParts.AssignToMeBox.Checked;
  FHints.Restart;
  FSimilar.Restart;
  if not FSending and (Length(FSetup.Trackers) = 0) then
  begin
    FParts.StatusLabel.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNoTracker);
  end;
end;

procedure TAtlasNewIssueDialog.TrackerChange(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FParts.TrackerBox.Choice;
  if (mIndex >= 0) and (mIndex <= High(FSetup.Trackers)) then
  begin
    FParts.ProjectEdit.Text := FSetup.Trackers[mIndex].Target.Project;
  end;
  FLists.Drop;
  FParts.Buttons.AskLock(Sender);
  Changed(Sender);
  LoadFields;
end;

procedure TAtlasNewIssueDialog.TemplateChange(Sender: TObject);
begin
  FParts.Content.TakeTyped(FSetup);
  ApplyTemplate(FParts.TemplateBox.Choice - FParts.TemplateBox.Tag);
end;

procedure TAtlasNewIssueDialog.CreateClick(Sender: TObject);
var
  mTarget: TAtlasTrackerTarget;
  mLinkRef: IInterface;
  mLink: TAtlasNewIssueLink;
  mProblem: string;
begin
  // Das Projekt kann noch ungefragt sein (Klick ohne Verlassen des Felds).
  FLists.ProjectLeft(Sender);
  if FSending or FLists.Waiting or not Assigned(FOnSend) or not Target(mTarget) or
    FParts.Buttons.RightMissing then
  begin
    Exit;
  end;
  mProblem := InputProblem(Self, FSetup.Rules);
  if mProblem <> '' then
  begin
    FParts.StatusLabel.Caption := mProblem;
    Exit;
  end;
  FSending := True;
  FParts.StatusLabel.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueSending);
  Changed(Sender);
  mLinkRef := FLinkRef;
  mLink := FLink;
  FOnSend(mTarget, Draft,
    procedure(const AResult: TAtlasNewIssueResult)
    begin
      if (mLinkRef <> nil) and (mLink.Dialog <> nil) then
      begin
        mLink.Dialog.ShowResult(AResult);
      end;
    end);
end;

procedure TAtlasNewIssueDialog.BrowseClick(Sender: TObject);
var
  mUrl: string;
begin
  mUrl := BrowserUrl;
  if (mUrl <> '') and Assigned(FSetup.OnBrowse) then
  begin
    FSetup.OnBrowse(mUrl);
  end;
end;

procedure TAtlasNewIssueDialog.CancelClick(Sender: TObject);
begin
  if FSending then
  begin
    Exit;
  end;
  ModalResult := mrCancel;
end;

procedure TAtlasNewIssueDialog.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Während des Sendens nicht schließen: Sonst entstünde ein Issue, dessen Kennung nicht in den Code kommt.
  CanClose := not FSending;
end;

procedure TAtlasNewIssueDialog.ShowGitHub;
var
  mNames: TArray<string>;
  mMilestone: TAtlasGitHubMilestone;
begin
  // Typ: Issue-Typen des Repositorys statt Labels.
  if Length(FFields.GitHub.IssueTypes) > 0 then
  begin
    FParts.TypeBox.SetValues(FFields.GitHub.IssueTypes);
  end;
  mNames := [TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNone)];
  for mMilestone in FFields.GitHub.Milestones do
  begin
    mNames := mNames + [mMilestone.Title];
  end;
  FParts.MilestoneBox.SetValues(mNames);
  FParts.MilestoneBox.Choice := 0;
  if Length(FFields.GitHub.Milestones) > 0 then
  begin
    FParts.Resize(FParts.MilestoneRow, FParts.Scaled(cRowHeight));
  end
  else
  begin
    FParts.Resize(FParts.MilestoneRow, 0);
  end;
  // Erst die Höhe, dann die Zeilen: ShowFields setzt sie selbst, und das Fenster wüchse nicht mit.
  FParts.Resize(FParts.FieldRows, Integer(Length(FFields.GitHub.Fields)) * FParts.Scaled(cRowHeight));
  FParts.FieldRows.ShowFields(FFields.GitHub.Fields, cLabelWidth, cRowHeight);
  ShowTemplates;
  PreselectBugType;
end;

procedure TAtlasNewIssueDialog.ShowTemplates;
var
  mTemplates: TAtlasNewIssueTemplates;
  mIndex, mHeight: Integer;
begin
  // „Leeres Issue“ zuerst, wenn erlaubt; sonst ist die erste Vorlage gewählt, bei einem Fehler die dafür. Wer schon
  // schreibt, wenn die Listen kommen, bleibt beim leeren Issue; muss es eine Vorlage sein, nimmt sie seinen Text auf.
  mTemplates := TAtlasNewIssueTemplates.Create(FFields.GitHub);
  mIndex := mTemplates.Preset(FSetup.Rules, FSetup.Bug, FParts.Content.TakeTyped(FSetup));
  FParts.TemplateBox.SetValues(mTemplates.Names);
  FParts.TemplateBox.Choice := mIndex + mTemplates.Offset;
  FParts.TemplateBox.Tag := mTemplates.Offset;
  mHeight := 0;
  if Length(FFields.GitHub.Forms) > 0 then
  begin
    mHeight := FParts.Scaled(cRowHeight);
  end;
  FParts.Resize(FParts.TemplateRow, mHeight);
  ApplyTemplate(mIndex);
end;

procedure TAtlasNewIssueDialog.PreselectBugType;
begin
  if FSetup.Bug and (Trim(FParts.TypeBox.Text) = '') then
  begin
    FParts.TypeBox.Suggest(FSetup.Rules.BugType(FParts.TypeBox.Values));
  end;
end;

procedure TAtlasNewIssueDialog.ApplyTemplate(AIndex: Integer);
var
  mOld, mForm: TAtlasIssueForm;
  mText: string;
begin
  CurrentForm(mOld);
  FFormIndex := AIndex;
  CurrentForm(mForm);
  // Titel: Präfix der vorigen Vorlage weg, das der neuen davor (Eingetipptes bleibt).
  FParts.TitleEdit.Text := FSetup.Rules.TitleOf(mForm,
    mOld.WithoutPrefix(FParts.TitleEdit.Text));
  if (mForm.IssueType <> '') and (Length(FFields.GitHub.IssueTypes) > 0) then
  begin
    FParts.TypeBox.Suggest(mForm.IssueType);
  end;
  // Markdown-Vorlage: ihr Text vor der Beschreibung von Atlas; Code bleibt beim Häkchen. Ohne Markdown-Vorlage
  // vorher und nachher bleibt die Beschreibung, wie sie ist.
  if TAtlasNewIssueTemplateText.Description(mOld, mForm, FSetup, mText) then
  begin
    FParts.Content.ShowText(mText);
  end;
  FParts.Content.ShowFormPanel((AIndex >= 0) and not mForm.IsMarkdown);
  if (AIndex < 0) or mForm.IsMarkdown then
  begin
    Changed(nil);
    Exit;
  end;
  FParts.Content.FormPanel.ShowForm(mForm, TAtlasNewIssueTemplateText.Prefill(FSetup, mForm,
    FParts.Content.IncludeCodeBox.Checked, FParts.Content.Typed), FParts.Content.FormWidth,
    TAtlasNewIssueTemplateText.Note(mForm));
  Changed(nil);
end;

function TAtlasNewIssueDialog.Target(out ATarget: TAtlasTrackerTarget): Boolean;
var
  mPlace: TAtlasNewIssueGoal;
begin
  mPlace := GoalOf(FParts, FSetup.Trackers);
  ATarget := mPlace.Target;
  Result := mPlace.Chosen;
end;

function TAtlasNewIssueDialog.CurrentForm(out AForm: TAtlasIssueForm): Boolean;
begin
  Result := TAtlasNewIssueTemplates.Create(FFields.GitHub).FormAt(FFormIndex, AForm);
end;

function TAtlasNewIssueDialog.Draft: TAtlasNewIssueDraft;
begin
  Result := FSetup.Rules.Draft(InputOf(Self), FFields);
end;

function TAtlasNewIssueDialog.BrowserUrl: string;
begin
  Result := FSetup.Rules.BrowserUrl(InputOf(Self), FFields, GoalOf(FParts, FSetup.Trackers).Target);
end;

procedure TAtlasNewIssueDialog.LoadFields;
begin
  FLists.Load;
end;

procedure TAtlasNewIssueDialog.ShowFields(const AFields: TAtlasNewIssueFields; ALoaded: Boolean);
begin
  FLists.Arrived;
  FFields := AFields;
  FParts.TypeBox.SetValues(AFields.Types);
  FParts.PriorityBox.SetValues(AFields.Priorities);
  FParts.AssigneeBox.SetValues(AFields.Assignees);
  ShowGitHub;
  if FSending then
  begin
    Exit;
  end;
  if ALoaded then
  begin
    FParts.StatusLabel.Caption := '';
  end
  else
  begin
    FParts.StatusLabel.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueLoadFailed);
  end;
end;

procedure TAtlasNewIssueDialog.ShowResult(const AResult: TAtlasNewIssueResult);
var
  mTarget: TAtlasTrackerTarget;
begin
  FSending := False;
  FResult := AResult;
  if AResult.Outcome = TAtlasNewIssueOutcome.Created then
  begin
    ModalResult := mrOk;
    Exit;
  end;
  Target(mTarget);
  FParts.StatusLabel.Caption := FSetup.Rules.ResultText(AResult, mTarget.Project, mTarget.Server);
  Changed(nil);
end;

class function TAtlasNewIssueDialog.Execute(const ASetup: TAtlasNewIssueSetup;
  const AOnLoad: TAtlasNewIssueLoadEvent; const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult;
  out AStartNow: Boolean): Boolean;
var
  mDialog: TAtlasNewIssueDialog;
  mInstead: TAtlasNewIssueInstead;
begin
  AResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  AStartNow := False;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, ASetup, AOnLoad, AOnSend);
  try
    Result := (mDialog.ShowModal = mrOk) and (mDialog.IssueResult.Outcome = TAtlasNewIssueOutcome.Created);
    if Result then
    begin
      AResult := mDialog.IssueResult;
      AStartNow := mDialog.Parts.StartNowBox.Checked and mDialog.Parts.StartNowBox.Enabled;
    end;
    mInstead := mDialog.Similar.Instead;
  finally
    mDialog.Free;
  end;
  if mInstead.Key <> '' then
  begin
    // Erst nach dem modalen Dialog: Vorher wäre das Fenster mit dem Editor gesperrt.
    ASetup.Similar.CommentInstead(mInstead.Key, mInstead.Input);
  end;
end;

{ TAtlasNewIssueDialogs }

function TAtlasNewIssueDialogs.Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
  const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
begin
  Result := TAtlasNewIssueDialog.Execute(ASetup, AOnLoad, AOnSend, AResult, AStartNow);
end;

end.
