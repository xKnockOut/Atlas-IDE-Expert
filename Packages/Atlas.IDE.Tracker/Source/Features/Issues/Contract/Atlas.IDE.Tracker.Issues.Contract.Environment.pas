/// <summary>Fenster, Dateizugriff und Shell, die das Modul seinen Diensten bereitstellt.</summary>
/// <remarks>
/// TAtlasTrackerWindows füllt die Shell; IAtlasTrackerSetup setzt
/// Atlas.IDE.Tracker.Issues.Providers.Environment um.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Environment;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Fenster des Trackers; nil = keins.</summary>
  TAtlasTrackerWindows = record
    Board: IAtlasBoardWindow;
    Flow: IAtlasFlowWindow;
    /// <summary>Rückfragen und Zwischenablage; nil = stille Fassung (antwortet „Nein“, kopiert nichts).</summary>
    Prompts: IAtlasTrackerPrompts;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; nil = still (kein Takt, nichts vorn, kein Menü).
    /// </summary>
    Host: IAtlasTrackerHost;
    /// <summary>Dialoge der Zeiterfassung; nil = still (Später bzw. Schließen).</summary>
    Time: IAtlasTimeDialogs;
    /// <summary>Dialoge von Beginnen und Beenden; nil = still (Abbrechen).</summary>
    Workflow: IAtlasWorkflowDialogs;
    /// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint; nil = still (Abbrechen).</summary>
    Links: IAtlasLinkDialogs;
    /// <summary>Dialog „Tag setzen“ (#3803); nil = still (abgebrochen).</summary>
    Tags: IAtlasTagDialogs;
    /// <summary>Dialog „An Issue anhängen …“ und Zwischenablage; nil = still (Abbrechen, nichts kopiert).</summary>
    Attach: IAtlasAttachDialogs;
    /// <summary>Dialog „Prüfen“ (#2126); nil = still (kein Dialog).</summary>
    Review: IAtlasReviewDialogs;
    /// <summary>Dialog der Prüfung beim Beenden (#2053); nil = still (kein Dialog, Beenden ohne Prüfung).</summary>
    Finish: IAtlasFinishDialogs;
    /// <summary>Dialog „Befehl auf mehrere Issues“ (#3804); nil = still (nichts angewendet).</summary>
    Bulk: IAtlasBulkDialogs;
    /// <summary>Dialog „Issue anlegen“ (#1268); nil = still (abgebrochen).</summary>
    NewIssue: IAtlasNewIssueDialogs;
    /// <summary>Editor für „Issue anlegen“; nil = still (kein Editor, nichts geschrieben).</summary>
    NewIssueEditor: IAtlasNewIssueEditor;
    /// <summary>Fenster „Atlas-Issue“; nil = still (kein Fenster, kein Inhalt).</summary>
    Issue: IAtlasIssueWindow;
    /// <summary>Dienste von Base (KI, Projektgruppe, …); leere Felder ohne.</summary>
    Services: TAtlasTrackerServices;
    /// <summary>Einblendung der Issue-Meldungen; nil = still (keine Einblendung, IDE nicht minimiert).</summary>
    Notice: IAtlasNoticeView;
    /// <summary>Dialog „Offene Issues verschieben“; nil = still (Abbrechen).</summary>
    Versions: IAtlasTrackerVersionDialogs;
  end;

  /// <summary>Fenster, Dialoge und Dienste für die Steuerung. Wer ihn hält, fragt erst beim Gebrauch: Nach dem Abmelden
  /// kommen nil bzw. stille Fassungen.</summary>
  IAtlasTrackerViews = interface
    ['{5D0C6E21-8B1F-4F3A-9C47-2A7E60D4B913}']
    /// <summary>Fenster „Atlas-Board“; nil ohne.</summary>
    function Board: IAtlasBoardWindow;
    /// <summary>Inhalt des Fensters „Atlas-Board“, falls es existiert; nil ohne Fenster.</summary>
    function BoardView: IAtlasBoardView;
    /// <summary>Fenster „Atlas-Ablauf“; nil ohne.</summary>
    function Flow: IAtlasFlowWindow;
    /// <summary>Inhalt des Fensters „Atlas-Ablauf“, falls es existiert; nil ohne Fenster.</summary>
    function FlowView: IAtlasFlowView;
    /// <summary>Rückfragen und Zwischenablage; ohne Fenster die stille Fassung (nie nil).</summary>
    function Prompts: IAtlasTrackerPrompts;
    /// <summary>Alle unter AIID in der Registry von Base bereitgestellten Objekte; leer ohne Registry.</summary>
    function Registered(const AIID: TGUID): TArray<IInterface>;
    /// <summary>Treffer oder Rechte der bekannten Fehler (#2460) sind neu: allen Ansichten (Debugger) melden.</summary>
    procedure KnownErrorsChanged;
    /// <summary>Takt, Zustand der IDE und Kontextmenüs; ohne IDE die stille Fassung (nie nil).</summary>
    function Host: IAtlasTrackerHost;
    /// <summary>Dialoge der Zeiterfassung; ohne Fenster die stille Fassung (nie nil).</summary>
    function Time: IAtlasTimeDialogs;
    /// <summary>Dialoge von Beginnen und Beenden; ohne Fenster die stille Fassung (nie nil).</summary>
    function Workflow: IAtlasWorkflowDialogs;
    /// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint; ohne Fenster die stille Fassung (nie nil).
    /// </summary>
    function Links: IAtlasLinkDialogs;
    /// <summary>Dialog „Tag setzen“; ohne Fenster die stille Fassung (nie nil).</summary>
    function Tags: IAtlasTagDialogs;
    /// <summary>Dialog „An Issue anhängen …“; ohne Fenster die stille Fassung (nie nil).</summary>
    function Attach: IAtlasAttachDialogs;
    /// <summary>Dialog „Prüfen“; ohne Fenster die stille Fassung (nie nil, Open liefert nil).</summary>
    function Review: IAtlasReviewDialogs;
    /// <summary>Dialog der Prüfung beim Beenden; ohne Fenster die stille Fassung (nie nil, Open liefert nil).
    /// </summary>
    function Finish: IAtlasFinishDialogs;
    /// <summary>Dialog „Befehl auf mehrere Issues“; ohne Fenster die stille Fassung (nie nil, alles bleibt
    /// ausgewählt).</summary>
    function Bulk: IAtlasBulkDialogs;
    /// <summary>Dialog „Issue anlegen“; ohne Fenster die stille Fassung (nie nil).</summary>
    function NewIssue: IAtlasNewIssueDialogs;
    /// <summary>Editor für „Issue anlegen“; ohne IDE die stille Fassung (nie nil).</summary>
    function NewIssueEditor: IAtlasNewIssueEditor;
    /// <summary>Fenster „Atlas-Issue“; ohne IDE die stille Fassung (nie nil).</summary>
    function Issue: IAtlasIssueWindow;
    /// <summary>Inhalt des Fensters „Atlas-Issue“, falls es existiert; nil ohne Fenster.</summary>
    function IssueView: IAtlasIssueView;
    /// <summary>Dienste von Base; ohne Anmeldung leer.</summary>
    function Services: TAtlasTrackerServices;
    /// <summary>Einblendung der Issue-Meldungen; ohne IDE die stille Fassung (nie nil).</summary>
    function Notice: IAtlasNoticeView;
    /// <summary>Dialog „Offene Issues verschieben“; ohne Fenster die stille Fassung (nie nil).</summary>
    function Versions: IAtlasTrackerVersionDialogs;
  end;

  /// <summary>Was das Modul seinen Diensten bereitstellt: Platte, Shell und Fenster. Jeder bekommt sie über seinen
  /// Konstruktor; nach dem Abmelden geschieht über alle drei nichts mehr.</summary>
  IAtlasTrackerEnvironment = interface
    ['{B5A80E1C-39F7-4D62-8C0B-7E14D9F2A683}']
    /// <summary>Dateizugriff; ohne gesetzten findet und schreibt er nichts.</summary>
    function Files: IAtlasTrackerFiles;
    /// <summary>Shellzugriff; ohne gesetzten öffnet er nichts.</summary>
    function Shell: IAtlasTrackerShell;
    /// <summary>Fenster, Dialoge und Dienste.</summary>
    function Views: IAtlasTrackerViews;
  end;

  /// <summary>Umgebung aus Sicht der Komposition: setzen und lösen.</summary>
  IAtlasTrackerSetup = interface(IAtlasTrackerEnvironment)
    ['{E3F49A07-6C52-4B8D-A1E6-94D07C3B5F28}']
    /// <summary>Dateizugriff und Shell setzen; vor allen Teilen.</summary>
    procedure Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
    /// <summary>Beides lösen; danach findet und öffnet niemand mehr etwas im Namen des Moduls.</summary>
    procedure Uninstall;
    /// <summary>Fenster und Dialoge setzen; Default(TAtlasTrackerWindows) löst sie.</summary>
    procedure UseWindows(const AWindows: TAtlasTrackerWindows);
  end;

implementation

end.
