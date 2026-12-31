/// <summary>Fenster, Dateizugriff und Shell, die das Modul seinen Diensten bereitstellt.</summary>
/// <remarks>
/// TAtlasTrackerWindows füllt die Shell; IAtlasTrackerEnvironment setzt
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

  /// <summary>Was das Modul seinen Diensten bereitstellt: Platte, Shell und Fenster. Die Dienste lesen sie von
  /// überall; gesetzt wird sie nur beim An- und Abmelden.</summary>
  IAtlasTrackerEnvironment = interface
    ['{B5A80E1C-39F7-4D62-8C0B-7E14D9F2A683}']
    /// <summary>Dateizugriff und Shell setzen; vor allen Teilen.</summary>
    procedure Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
    /// <summary>Beides lösen; danach findet und öffnet niemand mehr etwas im Namen des Moduls.</summary>
    procedure Uninstall;
    /// <summary>Fenster und Dialoge setzen; Default(TAtlasTrackerWindows) löst sie.</summary>
    procedure UseWindows(const AWindows: TAtlasTrackerWindows);
    /// <summary>Gesetzter Dateizugriff; ohne einen, der nichts findet und nichts schreibt.</summary>
    function Files: IAtlasTrackerFiles;
    /// <summary>AUrl im Browser öffnen; False, wenn es nicht ging.</summary>
    function OpenPage(const AUrl: string): Boolean;
  end;

implementation

end.
