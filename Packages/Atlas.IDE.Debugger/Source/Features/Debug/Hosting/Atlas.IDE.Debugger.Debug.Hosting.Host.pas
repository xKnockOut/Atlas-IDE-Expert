/// <summary>Dienste von Base für das Hosting des Debuggers, von der Shell als Methodenreferenzen gereicht.</summary>
/// <remarks>
/// Dienste von Base für das Hosting des Debuggers (#3093): Das Hosting bindet von Base nur die Verträge
/// (Atlas.IDE.Base.Foundation.*) ein. Meldungen, Server, Befehle, Registry, Rinne, Ergebnisliste, Startoptionen,
/// Projektkontext, Teamdatei, Versionsverwaltung und Arbeitsbereichsänderungen reicht die Shell
/// (Atlas.IDE.Debugger.Shell.Host) als Methodenreferenzen herein: Sie legt den Record beim Anmelden des Moduls hier ab
/// und nimmt ihn beim Abmelden zurück (Modulregel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Host;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.ExpressionCompletion,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  /// <summary>Text weitergeben (Meldung, Diagnoselog, Befehl).</summary>
  TAtlasDebugHostText = reference to procedure(const AText: string);
  /// <summary>Gruppe AName der Meldungsansicht.</summary>
  TAtlasDebugHostMessageGroup = reference to function(const AMessages: IOTAMessageServices;
    const AName: string): IOTAMessageGroup;
  /// <summary>Zusatzfeld AId im Atlas-Statusfeld; leerer Text entfernt es.</summary>
  TAtlasDebugHostStatus = reference to procedure(const AId, AText: string);
  /// <summary>Serverbefehl im Hintergrund, nebenläufig zu anderen; ADone läuft im Hauptthread und nur, solange AScope
  /// offen ist. False = nicht gestartet (kein Server).</summary>
  TAtlasDebugHostCommand = reference to function(const AScope: IAtlasModuleScope; const ACommand,
    AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
  /// <summary>Serverbefehl im Hintergrund über einen festen Scope (Antwort im Hauptthread); False = nicht gestartet.
  /// </summary>
  TAtlasDebugHostRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Bietet ein Modul den Befehl ACommand an?</summary>
  TAtlasDebugHostOffered = reference to function(const ACommand: string): Boolean;
  /// <summary>Zeile des letzten Rechtsklicks in die Rinne, wenn er zu AFileName gehört (vergisst ihn).</summary>
  TAtlasDebugHostTakeLine = reference to function(const AFileName: string; out ALine: Integer): Boolean;
  /// <summary>Rechtsklick in die Rinne an ALine von AFileName merken.</summary>
  TAtlasDebugHostRememberLine = reference to procedure(const AFileName: string; ALine: Integer);
  /// <summary>Liste im Ergebnisfenster zeigen.</summary>
  TAtlasDebugHostShowResults = reference to procedure(const AList: TAtlasResultsItemList);
  /// <summary>Änderung anwenden; APolicy für nicht geöffnete Dateien, AAction für das Änderungsprotokoll.</summary>
  TAtlasDebugHostApplyEdit = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;
  /// <summary>Projekt zur Datei AFileName.</summary>
  TAtlasDebugHostProjectOf = reference to function(const AFileName: string): IOTAProject;
  /// <summary>Projekt AProject betreffend.</summary>
  TAtlasDebugHostProjectProc = reference to procedure(const AProject: IOTAProject);
  /// <summary>Startoptionen von AProject lesen; False, wenn nicht lesbar.</summary>
  TAtlasDebugHostReadStart = reference to function(const AProject: IOTAProject;
    out AOptions: TAtlasStartOptions): Boolean;
  /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ auslösen; False mit Grund.</summary>
  TAtlasDebugHostExecute = reference to function(ADebugger: Boolean; out AReason: string): Boolean;
  /// <summary>Mit vorübergehenden Parametern starten (TAtlasIdeStartOptions.RunTemporary).</summary>
  TAtlasDebugHostRunTemporary = reference to function(const AProject: string;
    const AParameters: TFunc<string, string>; ADebugger: Boolean; out AReason: string): Boolean;
  /// <summary>Vorübergehende Parameter von AProject zurückstellen.</summary>
  TAtlasDebugHostEndTemporary = reference to function(const AProject: string; out AChanged: Boolean): Boolean;
  /// <summary>Teameinstellungen des Projekts AProject.</summary>
  TAtlasDebugHostTeamFor = reference to function(const AProject: string): TAtlasTeamSettings;
  /// <summary>Kontext (Pfade, Konfiguration) von AProject.</summary>
  TAtlasDebugHostReadContext = reference to function(const AProject: IOTAProject): TAtlasProjectContext;
  /// <summary>Werte für $(…) zum Kontext AContext.</summary>
  TAtlasDebugHostMacros = reference to function(const AContext: TAtlasProjectContext): TAtlasPathMacros;
  /// <summary>Wert der Option AName in Konfiguration AConfiguration und Plattform APlatform von AProject.</summary>
  TAtlasDebugHostConfigurationValue = reference to function(const AProject: IOTAProject; const AConfiguration,
    APlatform, AName: string): string;
  /// <summary>Namen der Build-Konfigurationen von AProject.</summary>
  TAtlasDebugHostConfigurations = reference to function(const AProject: IOTAProject): TArray<string>;
  /// <summary>Build-Konfiguration AName von AProject; nil ohne.</summary>
  TAtlasDebugHostBuildConfiguration = reference to function(const AProject: IOTAProject;
    const AName: string): IOTABuildConfiguration;
  /// <summary>Versionsverwaltung des Ordners AFolder.</summary>
  TAtlasDebugHostVcsFor = reference to function(const AFolder: string): IAtlasVersionControl;
  /// <summary>AWork im Hintergrund der Versionsverwaltung, danach ADone im Hauptthread; False = nicht gestartet.
  /// </summary>
  TAtlasDebugHostVcsRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Dienste von Base für das Hosting; die Shell füllt jedes Feld.</summary>
  TAtlasDebugHost = record
    // Meldungen, Server und Befehle
    Message: TAtlasDebugHostText;
    Log: TAtlasDebugHostText;
    MessageGroup: TAtlasDebugHostMessageGroup;
    ShowMessages: TProc;
    ExecuteCommand: TAtlasDebugHostText;
    SetStatusExtra: TAtlasDebugHostStatus;
    /// <summary>Server bei Bedarf starten; False, wenn er nicht läuft.</summary>
    StartSession: TFunc<Boolean>;
    /// <summary>Läuft der Server gerade (ohne ihn zu starten)?</summary>
    SessionRunning: TFunc<Boolean>;
    /// <summary>Laufende Serversitzung; nil ohne (startet keine).</summary>
    RunningSession: TFunc<TLspSession>;
    RunServerCommand: TAtlasDebugHostCommand;
    // Beiträge anderer Module aus der Registry, bei jedem Aufruf neu gefragt
    CommandOffered: TAtlasDebugHostOffered;
    ExpressionCompletion: TFunc<IAtlasExpressionCompletion>;
    KnownErrors: TFunc<IAtlasKnownErrors>;
    IssueDrafts: TFunc<IAtlasIssueDrafts>;
    // Editor
    TakeGutterLine: TAtlasDebugHostTakeLine;
    RememberGutterLine: TAtlasDebugHostRememberLine;
    InvalidateGutter: TProc;
    ShowResults: TAtlasDebugHostShowResults;
    ReleaseResults: TAtlasDebugHostText;
    ApplyEdit: TAtlasDebugHostApplyEdit;
    // Projekte und Start
    StartFolder: TFunc<string>;
    ActiveProject: TFunc<IOTAProject>;
    OpenProject: TAtlasDebugHostProjectOf;
    FindProject: TAtlasDebugHostProjectOf;
    MakeActive: TAtlasDebugHostProjectProc;
    ReadStartOptions: TAtlasDebugHostReadStart;
    Execute: TAtlasDebugHostExecute;
    RunTemporary: TAtlasDebugHostRunTemporary;
    EndTemporary: TAtlasDebugHostEndTemporary;
    ReadContext: TAtlasDebugHostReadContext;
    Macros: TAtlasDebugHostMacros;
    ConfigurationValue: TAtlasDebugHostConfigurationValue;
    Configurations: TAtlasDebugHostConfigurations;
    BuildConfiguration: TAtlasDebugHostBuildConfiguration;
    // Teamdatei .atlas
    Team: TFunc<TAtlasTeamSettings>;
    TeamVersion: TFunc<Integer>;
    TeamFor: TAtlasDebugHostTeamFor;
    RefreshTeam: TProc;
    OpenTeamFile: TProc;
    TeamTargetFile: TFunc<string>;
    // Versionsverwaltung
    VcsFor: TAtlasDebugHostVcsFor;
    VcsRun: TAtlasDebugHostVcsRun;
  end;

  /// <summary>Dienste von Base; wie in Atlas.IDE.Debugger.Debug.Hosting.Logic nur über diesen Namen zugreifen.
  /// </summary>
  TAtlasDebugHostSlot = TAtlasDebugLogic<TAtlasDebugHost>;

implementation

end.
