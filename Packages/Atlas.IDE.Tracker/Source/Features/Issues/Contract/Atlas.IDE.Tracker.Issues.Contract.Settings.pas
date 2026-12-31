/// <summary>Vertrag der Einstellungen für Issues und Tracker, soweit die Oberfläche sie braucht.</summary>
/// <remarks>
/// Welche Befehle und Fenster angeboten werden und welche Namen die Auswahlfelder speichern;
/// ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Settings;

interface

uses
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Gespeicherte Namen der Auswahlfelder, wie im Schema.</summary>
  TAtlasIssuesOptionNames = record
  public const
    /// <summary>Werte von issues.start (#765); wie TAtlasMyIssues.StartName.</summary>
    cIssuesStartBranch = 'branch';
    cIssuesStartRemember = 'remember';
    /// <summary>Werte von issues.sprintOnStart (#2128): fragen, ohne Frage aufnehmen, nie.</summary>
    cIssuesSprintAsk = 'ask';
    cIssuesSprintAlways = 'always';
    cIssuesSprintNever = 'never';
    /// <summary>Werte von issues.mentions.minimumKind (#2139): jede Nennung der Unit, Klassen und Methoden, nur
    /// genannte Zeilen.</summary>
    cIssuesMentionUnit = 'unit';
    cIssuesMentionSymbol = 'symbol';
    cIssuesMentionLine = 'line';
  end;

  /// <summary>Geltende Einstellungen des Moduls; jeder Aufruf liest den aktuellen Stand.</summary>
  IAtlasIssuesSettings = interface
    ['{BB2ABB15-25DF-4164-8D41-859BC682419B}']
    /// <summary>Grenzen der Werte anmelden; gehört in den Scope des Moduls.</summary>
    function AddRule: IAtlasRegistration;
    /// <summary>issues.login: Befehl „Zugang zum Issue-Tracker hinterlegen …“ anbieten.</summary>
    function LoginOffered: Boolean;
    /// <summary>issues.preview: Issue-Vorschau anbieten.</summary>
    function PreviewOffered: Boolean;
    /// <summary>issues.timeTracking: Zeiterfassung anbieten.</summary>
    function TimeTrackingOffered: Boolean;
    /// <summary>issues.board: Fenster „Atlas-Board“ anbieten.</summary>
    function BoardOffered: Boolean;
    /// <summary>issues.flowMap: Fenster „Atlas-Ablauf“ anbieten.</summary>
    function FlowMapOffered: Boolean;
    /// <summary>issues.attach: „An Issue anhängen …“ anbieten.</summary>
    function AttachOffered: Boolean;
    /// <summary>Taste für „Issue anlegen“ (#1268); 0 = keine.</summary>
    function CreateIssueKey: Integer;
    /// <summary>issues.commitPattern: Anfang der Commit-Nachricht; '' = aus.</summary>
    function CommitPattern: string;
    /// <summary>welcomePage.tests.ci.provider: Anbieter, wenn .atlas keinen nennt.</summary>
    function CiProvider: string;
  end;

implementation

end.
